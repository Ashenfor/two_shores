class_name AlarmSound
extends AudioStreamPlayer
## The alarm clock after the credits (the teaser). It plays `res://assets/audio/alarm.ogg`
## if Ashenfor adds one; until then, a placeholder beep-beep-beep-beep made in code.
## ring() fades it in; stop_ringing() fades it out.

const FILE := "res://assets/audio/alarm.ogg"
const RATE := 22050.0
const PITCH := 2100.0      # Hz of the beep
const BEEP := 0.07         # s per beep
const GAP := 0.06          # s between two beeps
const BEEPS := 4           # beeps in a burst
const PAUSE := 0.55        # s of silence between two bursts
const QUIET_DB := -40.0

var _gen: AudioStreamGeneratorPlayback
var _t := 0.0


func _ready() -> void:
	volume_db = QUIET_DB
	if ResourceLoader.exists(FILE):
		stream = load(FILE)
		if stream is AudioStreamOggVorbis:
			(stream as AudioStreamOggVorbis).loop = true
	else:
		var g := AudioStreamGenerator.new()
		g.mix_rate = RATE
		g.buffer_length = 0.3
		stream = g
	set_process(false)


func ring(fade_in: float, loud_db := -10.0) -> void:
	play()
	if stream is AudioStreamGenerator:
		_gen = get_stream_playback()
		set_process(true)
	create_tween().tween_property(self, "volume_db", loud_db, fade_in).set_trans(Tween.TRANS_SINE)


func stop_ringing(fade_out: float) -> void:
	var tw := create_tween()
	tw.tween_property(self, "volume_db", QUIET_DB, fade_out)
	tw.tween_callback(stop)


func _process(_dt: float) -> void:
	if not _gen:
		return
	var burst := BEEPS * (BEEP + GAP) + PAUSE
	for i in _gen.get_frames_available():
		var in_burst := fmod(_t, burst)
		var on := in_burst < BEEPS * (BEEP + GAP) and fmod(in_burst, BEEP + GAP) < BEEP
		var s := 0.0
		if on:  # a square-ish digital beep, softened
			s = 0.35 * signf(sin(TAU * PITCH * _t)) * 0.6 + 0.35 * sin(TAU * PITCH * _t) * 0.4
		_gen.push_frame(Vector2(s, s))
		_t += 1.0 / RATE
