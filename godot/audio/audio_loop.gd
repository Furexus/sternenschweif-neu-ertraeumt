class_name AudioLoop
extends RefCounted
## Schleife für Klänge, egal welches Format (MP3, Ogg Vorbis, WAV): Musik und Umgebungsgeräusche laufen
## endlos, ohne dass die Importeinstellung jeder Datei stimmen muss.


static func set_looping(stream: AudioStream, loop: bool) -> void:
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = loop
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = loop
	elif stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD if loop else AudioStreamWAV.LOOP_DISABLED
		if loop:
			wav.loop_begin = 0
			wav.loop_end = _frames(wav)


## Länge eines WAV in Abtastwerten
static func _frames(wav: AudioStreamWAV) -> int:
	var bytes_per_frame := (2 if wav.stereo else 1) * (2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1)
	@warning_ignore("integer_division")
	return wav.data.size() / bytes_per_frame
