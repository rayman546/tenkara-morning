extends Control

# Minimal tension arc (docs/design/2026-12-16-fight-cues-fish-loss.md, cue 5):
# shape + colour, never colour alone. Arc length = line tension along a
# semicircle, a notch marks the 1.0 redline (top), the arc pulses red while
# over-tension accrues, and a thin inner arc shows the line out. Drawn with
# draw_arc / draw_rect only (no textures). The HUD drives set_values() each
# refresh while FIGHTING and the gauge setting is "arc".

var tension: float = 0.0
var line_out: float = 0.0
var accruing: bool = false
var surging: bool = false
var _pulse: float = 0.0


## The centre _draw() actually draws around, in the same space as
## Camera3D.unproject_position() output (viewport/canvas pixels): _draw() uses
## `size * 0.5` in local space, so the drawn centre is the global transform of
## that local point. Tests assert this sits next to the angler.
func drawn_center_global() -> Vector2:
	return get_global_transform() * (size * 0.5)


func set_values(p_tension: float, p_line_out: float, p_accruing: bool, p_surging: bool) -> void:
	tension = clampf(p_tension, 0.0, 1.2)
	line_out = clampf(p_line_out, 0.0, 1.0)
	accruing = p_accruing
	surging = p_surging
	queue_redraw()


func _process(delta: float) -> void:
	if visible and accruing:
		_pulse += delta * 7.0
		queue_redraw()


func _draw() -> void:
	var c: Vector2 = size * 0.5
	var r: float = minf(size.x, size.y) * 0.5 - 5.0
	if r <= 3.0:
		return
	# Colour by tension (shape carries the read; colour supports it).
	var col := Color(0.45, 0.9, 0.55, 0.95)
	if tension > 1.0:
		var flash: float = 0.5 + 0.5 * sin(_pulse * TAU)
		col = Color(1.0, 0.25, 0.2, 0.55 + 0.45 * flash)
	elif tension > 0.75:
		col = Color(1.0, 0.85, 0.3, 0.95)
	# Main arc: the semicircle (left -> over the top -> right); tension 1.0
	# sweeps exactly half, past the redline it overshoots toward the right.
	var sweep := PI * clampf(tension, 0.0, 1.0)
	draw_arc(c, r, PI, PI + sweep, 28, col, 5.0, true)
	# Redline notch at the top of the semicircle.
	var notch := c + Vector2(0.0, -r)
	draw_rect(Rect2(notch + Vector2(-1.0, -7.0), Vector2(2.0, 7.0)), Color(0.95, 0.95, 0.95, 0.9))
	# Thin second arc: line out (inner radius, right edge sweeping clockwise).
	var r2: float = r - 9.0
	if r2 > 3.0 and line_out > 0.0:
		var line_col := Color(0.55, 0.7, 0.9, 0.75)
		if line_out > 0.8:
			line_col = Color(1.0, 0.45, 0.3, 0.85)
		draw_arc(c, r2, 0.0, PI * clampf(line_out, 0.0, 1.0), 20, line_col, 2.0, true)