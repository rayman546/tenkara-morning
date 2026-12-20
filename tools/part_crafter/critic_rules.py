"""part-crafter critic: the verdict rules (pure Python, no Blender, unit-testable).

The geometry numbers come from critic.py (Blender side). The rules here turn them into warnings and errors.
Design (2026-12-19): geometry decides, vision only flags. A buried or floating part is a number, not an opinion.
Research note: model self-assessment of renders is unreliable (agents say "looks right" when it does not), so
nothing in the vision pass (critic_vision.py) can clear a geometric failure.
"""
from __future__ import annotations

from typing import Any

DEFAULTS: dict[str, float] = {
    "min_visible": 0.15,        # below this fraction of a part's surface visible from outside: ERROR (buried)
    "warn_visible": 0.50,       # below this: warning (mostly hidden)
    "max_penetration_m": 0.05,  # a child sunk deeper than this into its parent: warning (embedded)
    "fragmented_islands": 50,   # at or above this many islands a part is "fragmented" (lattice / broken bake), not floaters
    "floater_frac": 0.02,       # a mesh island smaller than this share of a part's triangles is a floater
    "max_samples": 1500,        # vertices sampled per part for gap/penetration
    "vis_samples": 400,         # surface points sampled per part for the visibility test
}


def thresholds(spec: dict[str, Any]) -> dict[str, float]:
    """Defaults overridden by the optional top-level "critic" object of assembly.json."""
    out = dict(DEFAULTS)
    for k, v in (spec.get("critic") or {}).items():
        if k in out and isinstance(v, (int, float)):
            out[k] = float(v)
    return out


def evaluate_pair(m: dict[str, Any], max_gap_m: float, th: dict[str, float]) -> tuple[list[str], list[str]]:
    """warnings, errors for one child->parent attachment. m: surface_gap_m, penetration_max_m, child, parent."""
    warns: list[str] = []
    errs: list[str] = []
    c, p = m["child"], m["parent"]
    if m["surface_gap_m"] > max_gap_m:
        warns.append(f"floating: {c} is {m['surface_gap_m']:.3f} m from the surface of {p} (max_gap_m {max_gap_m:.3f})")
    if m["penetration_max_m"] > th["max_penetration_m"]:
        warns.append(f"embedded: {c} sinks {m['penetration_max_m']:.3f} m into {p} (max {th['max_penetration_m']:.3f})")
    return warns, errs


def evaluate_part(m: dict[str, Any], th: dict[str, float]) -> tuple[list[str], list[str]]:
    """warnings, errors for one part. m: id, visible_frac, floaters (list of tri counts)."""
    warns: list[str] = []
    errs: list[str] = []
    pid, vis = m["id"], m["visible_frac"]
    if vis < th["min_visible"]:
        errs.append(f"buried: only {vis*100:.0f}% of {pid} is visible from outside (min {th['min_visible']*100:.0f}%)")
    elif vis < th["warn_visible"]:
        warns.append(f"mostly hidden: {vis*100:.0f}% of {pid} is visible from outside")
    if m.get("islands", 1) >= th["fragmented_islands"]:
        warns.append(f"fragmented: {pid} is {m['islands']} separate mesh islands (lattice bars, or a broken bake)")
    elif m.get("floaters"):
        warns.append(f"floaters: {pid} has small detached mesh island(s) ({m.get('floater_tris', sum(m['floaters']))} tris total)")
    return warns, errs


def summarize(pairs: list[dict[str, Any]], parts: list[dict[str, Any]]) -> dict[str, Any]:
    return {
        "pairs_checked": len(pairs),
        "parts_checked": len(parts),
        "worst_gap_m": max((p["surface_gap_m"] for p in pairs), default=0.0),
        "worst_penetration_m": max((p["penetration_max_m"] for p in pairs), default=0.0),
        "min_visible_frac": min((p["visible_frac"] for p in parts), default=1.0),
    }
