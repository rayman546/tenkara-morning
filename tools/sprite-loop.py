#!/usr/bin/env python3
"""sprite-loop.py <spec.json> [--hq] [--dry-run]
Chained, reference-conditioned sprite generation with Qwen-Image 2.1 (ONE ComfyUI session = one model swap).
Spec: {"out_dir": "...", "character": "<text for frame 0 and the identity line>", "bg": "plain flat solid magenta background #FF00FF",
       "seed": 101, "refs": "anchor+prev"|"anchor"|"prev",
       "frames": [{"id":"idle","pose":"standing idle ..."}, {"id":"walk_0","pose":"..."}, ...]}
Frame 0 is generated from text. Every later frame is an EDIT: reference images (frame 0 = identity anchor, previous frame = pose anchor)
+ "Keep exactly the same character ... only change the pose: <pose>". Writes <out_dir>/<id>.png and prints one JSON line.
Extra spec keys: "anchor_image": reuse an existing image as frame 0 (no generation); "candidates": N renders per edited frame, best chosen by
sprite_score (identity / no-ghost / pose-changed) and ALL candidates + scores kept in <id>.candK.png / report.json; per frame "guide": path of a
pose-guide image (e.g. a Blender render) given as a SECOND reference with a "redraw in picture 2's pose" prompt (refs mode "guide").
Safety: shared lock with make_image, idle-guard (refuses if a local LLM was active < 120 s ago), restores the LLM unit afterwards."""
import copy, fcntl, json, random, shutil, sys, time
from pathlib import Path
sys.path.insert(0, str(Path.home() / "imagegen"))
import imagegen_core as core
import make_image as mi
sys.path.insert(0, str(Path(__file__).resolve().parent))
import sprite_score as ss
from PIL import Image
GUIDE = ("Picture 1 is the character: keep exactly its face, hat, vest, shirt, trousers, boots, tenkara rod (no reel), pixel-art style and colours. "
         "Picture 2 is ONLY a pose reference (ignore its colours, clothes and style). Redraw the character from picture 1 in the exact body pose of picture 2, "
         "same size, on the {bg}. Pose: ")

INPUT = Path.home() / "ComfyUI" / "input"
DROPIN = Path.home() / ".config/systemd/user/comfyui.service.d/sprite-loop.conf"   # temporary, removed after the run
# gfx1031: the vision tower (reference images) crashes with MIOpen's default hipBLASLt GEMM backend; rocBLAS (=1) works (tested with a Conv3d probe).
DROPIN_TEXT = "[Service]\nEnvironment=MIOPEN_GEMM_ENFORCE_BACKEND=1\n"
KEEP = ("Keep exactly the same character: same face, hat, vest, shirt, trousers, boots, tenkara rod (no reel), same pixel-art style, "
        "same colours, same size and same position on the {bg}. Change ONLY the pose: ")

def workflow(template, prompt, refs, seed, hq, prefix, aspect="portrait", res=640, size=None):
    wf = copy.deepcopy(template); model = core.BASE if hq else core.TURBO
    wf["1"]["inputs"]["unet_name"] = model["unet"]; wf["2"]["inputs"]["clip_name"] = core.CLIP_NAME; wf["3"]["inputs"]["vae_name"] = core.VAE_NAME
    wf["4"]["inputs"].update(prompt=prompt, negative_prompt="")
    wf["6"]["inputs"].update(seed=int(seed), steps=model["steps"], cfg=1.0, sampler_name="euler", scheduler="simple", denoise=1.0)
    wf["8"]["inputs"]["filename_prefix"] = prefix
    if refs:                                   # edit mode: references go into the encoder node, latent comes from it
        wf["4"]["inputs"]["vae"] = ["3", 0]; wf["4"]["inputs"]["resolution"] = int(res)   # refs+output ~res x res px; sprites shrink to 48x64 anyway
        for i, name in enumerate(refs, 1):
            nid = str(20 + i); wf[nid] = {"class_type": "LoadImage", "inputs": {"image": name}}
            wf["4"]["inputs"][f"images.image_{i}"] = [nid, 0]
        wf["6"]["inputs"]["latent_image"] = ["4", 2]; wf.pop("5", None)
    else:
        w, h = size if size else core.SIZES[aspect]; wf["5"]["inputs"].update(width=int(w), height=int(h), batch_size=1)
    return wf

def run(wf, hq):
    pid = mi.post(f"{mi.COMFY}/prompt", {"prompt": wf}, 30)["prompt_id"]; end = time.time() + (900 if hq else 360)
    while time.time() < end:
        time.sleep(2); hist = mi.get(f"{mi.COMFY}/history/{pid}", 10)
        if pid in hist:
            st = hist[pid]["status"]
            if st.get("status_str") != "success":
                errs = [m[1].get("exception_message", "") for m in st.get("messages", []) if m[0] == "execution_error"]
                raise core.ImageGenError("render_failed", (errs[0] if errs else "ComfyUI error")[:300])
            for node in hist[pid]["outputs"].values():
                for im in node.get("images", []): return mi.COMFY_OUT / im.get("subfolder", "") / im["filename"]
    raise core.ImageGenError("timeout", "render took too long")

def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]; hq = "--hq" in sys.argv
    if not args: print(__doc__); return 2
    spec = json.load(open(args[0])); out = Path(spec["out_dir"]).expanduser(); out.mkdir(parents=True, exist_ok=True)
    frames = spec["frames"]; mode = spec.get("refs", "anchor+prev"); bg = spec.get("bg", "plain flat solid magenta background #FF00FF")
    seed0 = int(spec.get("seed", random.randrange(10**6)))
    unit = mi.active_llm_unit()
    if "--dry-run" in sys.argv:
        print(json.dumps({"dry_run": True, "frames": len(frames), "would_stop": unit, "model_idle_s": round(mi.model_idle_s())})); return 0
    mi.LOCK.parent.mkdir(parents=True, exist_ok=True); lock = open(mi.LOCK, "w")
    try: fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError: print(json.dumps({"success": False, "error": "another image is already rendering"})); return 1
    if unit and mi.model_idle_s() < 120:
        print(json.dumps({"success": False, "error": f"model_busy: {unit} active {mi.model_idle_s():.0f}s ago"})); return 1
    template = json.loads((mi.HERE / "qwen-image-2.1-t2i-api.json").read_text()); t0 = time.time(); done = []; result = {"success": False}
    try:
        DROPIN.parent.mkdir(parents=True, exist_ok=True); DROPIN.write_text(DROPIN_TEXT); mi.sh("systemctl", "--user", "daemon-reload", timeout=30)
        if mi.sh("systemctl", "--user", "start", "comfyui.service", timeout=90).returncode != 0: raise core.ImageGenError("comfy_start", "comfyui.service failed")
        if not mi.wait(lambda: mi.get(f"{mi.COMFY}/system_stats") is not None, 180): raise core.ImageGenError("comfy_boot", "ComfyUI did not come up")
        report = []; N = int(spec.get("candidates", 1)); anchor_im = None
        for i, fr in enumerate(frames):
            dest = out / f"{fr['id']}.png"
            if i == 0 and spec.get("anchor_image"):
                shutil.copy(Path(spec["anchor_image"]).expanduser(), dest); done.append(dest); anchor_im = Image.open(dest); print(f"[sprite-loop] 1/{len(frames)} {fr['id']} (reused anchor)", file=sys.stderr, flush=True); continue
            pref = f"sl-{int(time.time())}-{i}"
            if i == 0:
                prompt = f"{spec['character']}, {fr['pose']}, {bg}, no shadow, no text"; B = int(spec.get("base_candidates", 1)); sz = spec.get("base_size")
                for k in range(B):
                    t1 = time.time(); src = run(workflow(template, prompt, [], seed0 + k, hq, f"{pref}-b{k}", size=sz), hq)
                    cp = out / (f"{fr['id']}.cand{k}.png" if B > 1 else f"{fr['id']}.png"); shutil.copy(src, cp)
                    print(f"[sprite-loop]   base cand{k}: {time.time()-t1:.1f}s {Image.open(cp).size}", file=sys.stderr, flush=True)
                if B > 1: shutil.copy(out / f"{fr['id']}.cand0.png", dest)    # cand0 is a placeholder: a human picks the real base by eye
                done.append(dest); anchor_im = Image.open(dest); print(f"[sprite-loop] 1/{len(frames)} {fr['id']}", file=sys.stderr, flush=True); continue
            anchor = done[0]; prev = done[-1]
            if fr.get("guide"):
                refs_src = [anchor, Path(fr["guide"]).expanduser()]; prompt = GUIDE.format(bg=bg) + fr["pose"] + "."
            else:
                refs_src = {"anchor+prev": [anchor, prev] if prev != anchor else [anchor], "anchor": [anchor], "prev": [prev]}[mode]; prompt = KEEP.format(bg=bg) + fr["pose"] + "."
            names = []
            for j, pth in enumerate(refs_src):
                nm = f"tm_ref_{pref}_{j}.png"; shutil.copy(pth, INPUT / nm); names.append(nm)
            cands = []; scores = []
            for k in range(max(1, N)):
                t1 = time.time(); src = run(workflow(template, prompt, names, seed0 + i * 100 + k, hq, f"{pref}-{k}", res=spec.get("edit_resolution", 640)), hq)
                cp = out / f"{fr['id']}.cand{k}.png"; shutil.copy(src, cp); cands.append(cp); scores.append(ss.score(Image.open(cp), anchor_im))
                print(f"[sprite-loop]   {fr['id']} cand{k}: {time.time()-t1:.1f}s {Image.open(cp).size} {scores[-1]}", file=sys.stderr, flush=True)
            best = ss.pick_best(scores); shutil.copy(cands[best], dest); done.append(dest)
            report.append({"id": fr["id"], "chosen": best, "any_ok": any(sc["ok"] for sc in scores), "scores": scores})
            print(f"[sprite-loop] {i+1}/{len(frames)} {fr['id']} -> cand{best} ({'ok' if scores[best]['ok'] else 'NO CANDIDATE PASSED'})", file=sys.stderr, flush=True)
        (out / "report.json").write_text(json.dumps(report, indent=1))
        result = {"success": True, "frames": [str(d) for d in done], "model": (core.BASE if hq else core.TURBO)["label"]}
    except core.ImageGenError as e: result = {"success": False, "error": f"{e.code}: {e.message}", "frames_done": [str(d) for d in done]}
    except Exception as e: result = {"success": False, "error": f"unexpected: {e}", "frames_done": [str(d) for d in done]}
    finally:
        mi.sh("systemctl", "--user", "stop", "comfyui.service", timeout=60)
        DROPIN.unlink(missing_ok=True); mi.sh("systemctl", "--user", "daemon-reload", timeout=30)
        for f in INPUT.glob("tm_ref_*"): f.unlink(missing_ok=True)
        if unit:
            mi.sh("systemctl", "--user", "start", unit, timeout=90); result["llm_restored"] = mi.wait(mi.llm_healthy, 420, 2)
    result["seconds"] = round(time.time() - t0); print(json.dumps(result)); return 0 if result["success"] else 1
sys.exit(main())
