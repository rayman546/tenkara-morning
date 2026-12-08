extends Node

signal audio_ready(stream: AudioStreamWAV, path: String)


func say_async(text: String, voice: String = "af_heart", out_path: String = "") -> void:
	var target := out_path if out_path != "" else ProjectSettings.globalize_path("user://tts_line.wav")
	WorkerThreadPool.add_task(func() -> void:
		var stream := say(text, voice, target)
		call_deferred("_emit_ready", stream, target)
	)


func _emit_ready(stream: AudioStreamWAV, path: String) -> void:
	audio_ready.emit(stream, path)


func say(text: String, voice: String = "af_heart", out_path: String = "") -> AudioStreamWAV:
	var target := out_path if out_path != "" else ProjectSettings.globalize_path("user://tts_line.wav")
	var tool_path := ProjectSettings.globalize_path("res://tools/kokoro-say")
	var out_arr: Array = []
	var code := OS.execute(tool_path, [text, "--voice", voice, "-o", target], out_arr, true)
	if code != 0 or not FileAccess.file_exists(target):
		return null
	return _load_wav(target)


func _load_wav(path: String) -> AudioStreamWAV:
	var bytes := FileAccess.get_file_as_bytes(path)
	if bytes.size() < 44:
		return null
	var sr: int = bytes.decode_u32(24)
	var bits: int = bytes.decode_u16(34)
	var data_pos := -1
	for i in range(12, bytes.size() - 8):
		if bytes[i] == 100 and bytes[i + 1] == 97 and bytes[i + 2] == 116 and bytes[i + 3] == 97:
			data_pos = i
			break
	if data_pos < 0 or data_pos + 8 > bytes.size():
		return null
	var data_size: int = bytes.decode_u32(data_pos + 4)
	var pcm := bytes.slice(data_pos + 8, mini(bytes.size(), data_pos + 8 + data_size))
	var wav := AudioStreamWAV.new()
	wav.mix_rate = sr if sr > 0 else 24000
	wav.format = AudioStreamWAV.FORMAT_16_BITS if bits == 16 else AudioStreamWAV.FORMAT_8_BITS
	wav.data = pcm
	return wav
