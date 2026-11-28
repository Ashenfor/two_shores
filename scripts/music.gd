class_name Music
extends Node
## Layered music + bells. Main track: Ashenfor's "Whispers from the Void" (A minor).
## Extra layers (memory stems) must have the same length as the main track to stay in sync.

const MAIN_TRACK := "res://assets/audio/whispers_from_the_void.ogg"
# Notes the bells may play: A minor pentatonic (A C D E G), in tune with the main track
const SCALE := [57, 60, 62, 64, 67]
const BELL_ROOT := 74  # the recorded bell is a D5
# Random bells over the music: off, the main track is complete on its own
const AMBIENT_BELLS := false
# Mix levels (dB). The main track is already loud, so it sits below 0 to leave headroom.
const MAIN_VOLUME_DB := -7.0
const WATER_VOLUME_DB := -16.0
const MEMORY_LAYER_DB := -12.0

var layers: Array[AudioStreamPlayer] = []
var bells: Array[AudioStreamPlayer] = []
var bell_index := 0
var mirror := false
var lowpass: AudioEffectLowPassFilter
var reverb: AudioEffectReverb
var _bell_timer := 2.0
var _tween: Tween

func _ready() -> void:
	_setup_buses()
	add_layer(load(MAIN_TRACK), MAIN_VOLUME_DB)
	add_layer(load("res://assets/audio/water.ogg"), WATER_VOLUME_DB)
	var bell_stream: AudioStream = load("res://assets/audio/bell.ogg")
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.stream = bell_stream
		p.bus = "Bells"
		add_child(p)
		bells.append(p)
	for l in layers:
		l.play()

func _setup_buses() -> void:
	var amb := AudioServer.bus_count
	AudioServer.add_bus(amb)
	AudioServer.set_bus_name(amb, "Ambiance")
	AudioServer.set_bus_send(amb, "Master")
	lowpass = AudioEffectLowPassFilter.new()
	lowpass.cutoff_hz = 12000.0
	AudioServer.add_bus_effect(amb, lowpass)
	reverb = AudioEffectReverb.new()
	reverb.room_size = 0.85
	reverb.damping = 0.4
	reverb.wet = 0.18
	reverb.dry = 1.0
	AudioServer.add_bus_effect(amb, reverb)
	# Safety net: a limiter at the end of the chain, so layers + reverb never clip
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.0
	AudioServer.add_bus_effect(amb, limiter)
	var cl := AudioServer.bus_count
	AudioServer.add_bus(cl)
	AudioServer.set_bus_name(cl, "Bells")
	AudioServer.set_bus_send(cl, "Ambiance")
	var delay := AudioEffectDelay.new()
	delay.tap1_delay_ms = 480.0
	delay.tap1_level_db = -7.0
	delay.tap2_active = false
	delay.feedback_active = true
	delay.feedback_delay_ms = 480.0
	delay.feedback_level_db = -9.0
	AudioServer.add_bus_effect(cl, delay)

func add_layer(stream: AudioStream, volume_db := 0.0) -> AudioStreamPlayer:
	if stream is AudioStreamOggVorbis:
		stream.loop = true
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = "Ambiance"
	p.volume_db = volume_db
	add_child(p)
	layers.append(p)
	return p

## Fade a layer (for music that builds up as the game goes on)
func set_layer_volume(i: int, volume_db: float, seconds := 3.0) -> void:
	if i < layers.size():
		create_tween().tween_property(layers[i], "volume_db", volume_db, seconds)

func _process(dt: float) -> void:
	if not AMBIENT_BELLS:
		return
	_bell_timer -= dt
	if _bell_timer <= 0.0:
		_bell_timer = randf_range(3.0, 7.0)
		var m: int = SCALE[randi() % SCALE.size()] + (24 if randf() < 0.5 else 12)
		play_bell(m, randf_range(-18.0, -12.0))

func play_bell(midi: int, volume_db := -10.0) -> void:
	var p := bells[bell_index]
	bell_index = (bell_index + 1) % bells.size()
	p.pitch_scale = pow(2.0, (midi - BELL_ROOT) / 12.0)
	p.volume_db = volume_db
	p.play()

## Into the reflection: everything gets muffled and more reverberant
func set_mirror(on: bool) -> void:
	mirror = on
	if _tween: _tween.kill()
	_tween = create_tween().set_parallel()
	_tween.tween_property(lowpass, "cutoff_hz", 1300.0 if on else 12000.0, 1.6).set_trans(Tween.TRANS_EXPO)
	_tween.tween_property(reverb, "wet", 0.4 if on else 0.18, 1.6)
	# more reverb means more energy: lower the dry signal to keep the same loudness
	_tween.tween_property(reverb, "dry", 0.75 if on else 1.0, 1.6)

## A memory is complete: a layer joins the music.
## Ashenfor's stem for it goes in assets/audio/memory_<id>.ogg (same length as the main track);
## until it exists, a short rising arpeggio of bells marks the moment.
func memory_completed(id: String) -> void:
	var path := "res://assets/audio/memory_%s.ogg" % id
	if ResourceLoader.exists(path):
		var layer := add_layer(load(path), -40.0)
		layer.play(layers[0].get_playback_position())  # in sync with the main track
		create_tween().tween_property(layer, "volume_db", MEMORY_LAYER_DB, 4.0)
	for k in SCALE.size():
		get_tree().create_timer(0.22 * k).timeout.connect(func(): play_bell(SCALE[k] + 12, -10.0))

## Dive: the filter closes halfway through the Shift
func dive(duration: float) -> void:
	if _tween: _tween.kill()
	_tween = create_tween()
	_tween.tween_property(lowpass, "cutoff_hz", 380.0, duration * 0.5).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	get_tree().create_timer(duration * 0.5).timeout.connect(func(): play_bell(57 + 12, -6.0))  # A4
