"""part-crafter critic, vision pass: a vision model looks at the contact sheet and per-child zoom crops and FLAGS defects.

Advisory only. Geometry (critic.py / critic_rules.py) decides pass/fail; research on agentic 3D work found model
self-assessment of renders unreliable (it says "looks right" when it does not), so nothing here can clear a geometric
failure or fail a build on its own. Findings become "[vision] ..." warnings and a block in the report.

Endpoint: any OpenAI-compatible /chat/completions with image input.
  PC_VISION_URL    default https://openrouter.ai/api/v1
  PC_VISION_MODEL  default deepseek/deepseek-v4.1-flash-1214 (the crew's cloud reviewer model, reads images)
  PC_VISION_KEY    else OPENROUTER_API_KEY from ~/.hermes/.env
Only the rendered PNGs and part ids/geometry numbers are sent: no paths, no personal data. The key is never logged.
"""
from __future__ import annotations

import base64
import json
import os
import re
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any

DEFAULT_URL = "https://openrouter.ai/api/v1"
DEFAULT_MODEL = "deepseek/deepseek-v4.1-flash-1214"
ISSUE_TYPES = ("floating", "buried", "wrong_scale", "wrong_orientation", "clipping", "texture", "silhouette", "other")
MAX_CROPS = 8
# This model reasons for thousands of tokens by default and ignores effort="low"; reasoning off gives a short, direct answer.
_REASONING = {"enabled": os.environ.get("PC_VISION_REASONING") == "1"}


def api_key() -> str | None:
    k = os.environ.get("PC_VISION_KEY")
    if k:
        return k
    env = Path.home() / ".hermes" / ".env"
    if env.is_file():
        for line in env.read_text(encoding="utf-8", errors="ignore").splitlines():
            m = re.match(r"\s*(?:export\s+)?OPENROUTER_API_KEY\s*=\s*(.+?)\s*$", line)
            if m:
                return m.group(1).strip().strip("\"'")
    return None


def describe_parts(spec: dict[str, Any], report: dict[str, Any]) -> list[str]:
    """One line per part: what it is meant to be plus the measured geometry, so the model can sanity-check intent."""
    crit = (report.get("critic") or {})
    vis = {p["id"]: p for p in crit.get("parts", [])}
    pairs = {p["child"]: p for p in crit.get("pairs", [])}
    lines = []
    for part in spec.get("parts", []):
        pid = part["id"]
        what = part.get("primitive") or "imported mesh"
        bits = [f"{pid}: {what}"]
        if part.get("attach_to"):
            bits.append(f"attached to {part['attach_to']} at its {part.get('anchor', 'top')}")
        if pid in vis:
            bits.append(f"{vis[pid]['visible_frac']*100:.0f}% of surface visible")
        if pid in pairs:
            bits.append(f"surface gap to parent {pairs[pid]['surface_gap_m']:.3f} m")
        lines.append("- " + "; ".join(bits))
    return lines


def build_prompt(name: str, spec: dict[str, Any], report: dict[str, Any], crop_ids: list[str]) -> str:
    size = report.get("size_m", {})
    return (
        f"You are a strict QA reviewer for a low-poly game prop called '{name}' "
        f"({size.get('width')} x {size.get('depth')} x {size.get('height')} m, built from separate parts).\n"
        "Image 1 is a 6-view contact sheet (top row: right side, back, top; bottom row: 3/4, front, bottom). "
        f"The next images are zoomed strips (3/4, front, right side) of attached parts: {', '.join(crop_ids) or 'none'}.\n"
        "Parts:\n" + "\n".join(describe_parts(spec, report)) + "\n\n"
        "STEP 1, observations: for EVERY attached part listed above, look at its zoomed strip and write what you actually see: "
        "is it touching/seated on its parent, does it wrap, sit on, or poke out of the parent, is its size plausible next to "
        "the parent, does it look like it belongs there.\n"
        "STEP 2, issues: from those observations list ONLY real defects: parts floating off or not touching what they hang "
        "from, parts that poke out or sit wrongly (e.g. a strap that sticks up like a tab instead of wrapping the beam), "
        "parts hidden inside others, wrong scale or proportion, wrong orientation (e.g. an arrow pointing the wrong way), "
        "clipping, texture artifacts (stray blobs, wrong colours), broken silhouette. Do not invent problems.\n"
        "Answer with JSON only, no prose, exactly this shape:\n"
        '{"observations": [{"id": "<part id>", "note": "<what you see, one sentence>"}], '
        '"overall": "ok" | "issues", "parts": [{"id": "<part id>", "issues": [{"type": '
        + "|".join(ISSUE_TYPES) + ', "severity": "info" | "warn", "note": "<what is wrong, one sentence>"}]}]}\n'
        'List only parts that have issues under "parts". If there are none: "overall": "ok", "parts": [].'
    )


def parse_response(text: str) -> dict[str, Any]:
    """Lenient JSON extraction (code fences, stray prose). Always returns a dict; failures carry an 'error' key."""
    if not text:
        return {"error": "empty response", "parts": []}
    t = text.strip()
    fence = re.search(r"```(?:json)?\s*(.*?)```", t, re.S)
    if fence:
        t = fence.group(1).strip()
    start, end = t.find("{"), t.rfind("}")
    if start < 0 or end <= start:
        return {"error": "no JSON object in response", "parts": [], "raw": text[:300]}
    try:
        data = json.loads(t[start:end + 1])
    except json.JSONDecodeError as exc:
        return {"error": f"bad JSON: {exc}", "parts": [], "raw": text[:300]}
    clean = []
    for p in data.get("parts", []) if isinstance(data, dict) else []:
        if not isinstance(p, dict) or "id" not in p:
            continue
        issues = []
        for i in p.get("issues", []):
            if isinstance(i, dict) and i.get("note"):
                typ = i.get("type") if i.get("type") in ISSUE_TYPES else "other"
                sev = i.get("severity") if i.get("severity") in ("info", "warn") else "info"
                issues.append({"type": typ, "severity": sev, "note": str(i["note"])[:300]})
        if issues:
            clean.append({"id": str(p["id"]), "issues": issues})
    obs = [{"id": str(o["id"]), "note": str(o["note"])[:300]} for o in (data.get("observations") or [])
           if isinstance(o, dict) and "id" in o and o.get("note")] if isinstance(data, dict) else []
    return {"overall": "issues" if clean else "ok", "parts": clean, "observations": obs}


def to_warnings(result: dict[str, Any]) -> list[str]:
    """Only severity=warn findings become report warnings; info stays in the block."""
    out = []
    for p in result.get("parts", []):
        for i in p["issues"]:
            if i["severity"] == "warn":
                out.append(f"[vision] {p['id']}: {i['type']}: {i['note']}")
    return out


def _img(path: Path) -> dict[str, Any]:
    b64 = base64.b64encode(path.read_bytes()).decode("ascii")
    return {"type": "image_url", "image_url": {"url": f"data:image/png;base64,{b64}"}}


def review(out_dir: Path, name: str, spec: dict[str, Any], report: dict[str, Any], *, url: str | None = None,
           model: str | None = None, key: str | None = None, timeout: int = 180) -> dict[str, Any]:
    """Send sheet + crops to the vision model; returns the parsed block (never raises)."""
    url = (url or os.environ.get("PC_VISION_URL") or DEFAULT_URL).rstrip("/")
    model = model or os.environ.get("PC_VISION_MODEL") or DEFAULT_MODEL
    key = key or api_key()
    if not key:
        return {"error": "no API key (set PC_VISION_KEY or OPENROUTER_API_KEY in ~/.hermes/.env)", "parts": [], "model": model}
    sheet = out_dir / f"{name}_sheet.png"
    crops_dir = out_dir / f"{name}_crops"
    crops = sorted(crops_dir.glob("*.png"))[:MAX_CROPS] if crops_dir.is_dir() else []
    if not sheet.is_file():
        return {"error": f"no contact sheet at {sheet.name} (build without --no-sheet)", "parts": [], "model": model}
    content: list[dict[str, Any]] = [{"type": "text", "text": build_prompt(name, spec, report, [c.stem for c in crops])}, _img(sheet)]
    content += [_img(c) for c in crops]
    body = json.dumps({"model": model, "temperature": 0, "max_tokens": 4000, "reasoning": _REASONING,
                       "messages": [{"role": "user", "content": content}]}).encode()
    req = urllib.request.Request(url + "/chat/completions", data=body, method="POST",
                                 headers={"Content-Type": "application/json", "Authorization": f"Bearer {key}"})
    try:
        with urllib.request.urlopen(req, timeout=timeout) as r:
            data = json.loads(r.read())
        choice = data["choices"][0]
        text = choice["message"].get("content") or ""
        if not text.strip() and choice.get("finish_reason") == "length":
            return {"error": "vision reply truncated (reasoning model ran out of max_tokens)", "parts": [], "model": model}
    except urllib.error.HTTPError as exc:
        return {"error": f"HTTP {exc.code} from vision endpoint", "parts": [], "model": model}
    except Exception as exc:  # network, parse, shape: advisory pass must never break a build
        return {"error": f"vision call failed: {type(exc).__name__}", "parts": [], "model": model}
    result = parse_response(text)
    result["model"] = model
    result["images_sent"] = 1 + len(crops)
    return result
