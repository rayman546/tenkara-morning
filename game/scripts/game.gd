extends Node
# Global game singleton (autoload "Game"). Phase-1 foundations grow here.
func state_summary() -> Dictionary:
	return {"scene": get_tree().current_scene.name if get_tree().current_scene else "", "frame": Engine.get_frames_drawn()}
