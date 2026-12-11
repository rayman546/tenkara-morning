#!/usr/bin/env bash
# crew setup hook (crew.toml [setup]): runs in each job's fresh worktree, with $CREW_REPO = the main checkout.
# *.import files are gitignored, so copy the main checkout's import settings in (a fresh worktree would
# regenerate defaults: the ambience .wav files lost loop_mode=2), then build the .godot import cache once,
# and again only when those settings changed.
set -euo pipefail
: "${CREW_REPO:?CREW_REPO is not set (crew sets it)}"
changed=$(python3 - "$CREW_REPO" "$PWD" <<'PY'
import shutil, sys
from pathlib import Path
root, wt = Path(sys.argv[1]), Path(sys.argv[2])
changed = 0
for src in root.rglob("*.import"):
    rel = src.relative_to(root)
    if rel.parts[0] in (".godot", ".git") or "tm-crew" in rel.parts:
        continue
    dst = wt / rel
    if not dst.parent.is_dir():
        continue  # the asset is not in this worktree's branch
    if dst.exists() and dst.read_bytes() == src.read_bytes():
        continue
    shutil.copy2(src, dst)
    changed += 1
print(changed)
PY
)
if [ -d .godot/imported ] && [ "$changed" = 0 ]; then
  exit 0
fi
godot --headless --path . --import >/dev/null 2>&1 || true   # import warnings are not a setup failure
