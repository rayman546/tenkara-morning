-- char-snap.lua: snap every PNG in CHAR_BUILD_OUT to the palette in SPRITE_PALETTE.
-- Run via sprite-kit so `S` is the sprite.lua library and SPRITE_PALETTE is loaded:
--   SPRITE_PALETTE=<pal.gpl> CHAR_BUILD_OUT=<dir> sprite.sh run tools/char-snap.lua
-- Each PNG is loaded, snapped with S.snap_images (nearest Oklab colour, alpha forced
-- to 0/255) and written back in place. Alpha is preserved; no resizing.
local dir = os.getenv("CHAR_BUILD_OUT") or OUT
if not dir then
  print("char-snap: CHAR_BUILD_OUT (or sprite.sh outdir) not set")
  os.exit(1)
end
local n = 0
local p = io.popen('ls "' .. dir .. '"/*.png 2>/dev/null')
if not p then
  print("char-snap: cannot list " .. dir)
  os.exit(1)
end
for path in p:lines() do
  local img = S.load(path)
  S.snap_images({ img })
  S.write_png(img, path)
  n = n + 1
end
p:close()
print("char-snap: snapped " .. n .. " PNG in " .. dir)
