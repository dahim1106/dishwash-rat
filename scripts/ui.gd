extends CanvasLayer

signal play_pressed
signal restart_pressed

@onready var start_panel: Control = $Start
@onready var hud: Control = $HUD
@onready var game_over: Control = $GameOver
@onready var play_btn: Button = $Start/Center/PlayBtn
@onready var restart_btn: Button = $GameOver/Box/RestartBtn
@onready var score_label: Label = $HUD/ScoreChip/ScoreLabel
@onready var lives_label: Label = $HUD/LivesChip/LivesLabel
@onready var toast_label: Label = $HUD/Toast
@onready var alert_label: Label = $HUD/Alert
@onready var final_score: Label = $GameOver/Box/FinalScore
@onready var flavor: Label = $GameOver/Box/Flavor
@onready var lock_hint: Label = $HUD/LockHint

var _toast_t := 0.0
var _alert_t := 0.0

func _ready() -> void:
	play_btn.pressed.connect(func() -> void: play_pressed.emit())
	restart_btn.pressed.connect(func() -> void: restart_pressed.emit())
	_style_cta(play_btn)
	_style_cta(restart_btn)
	show_start()


func _style_cta(btn: Button) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.84, 0.42, 0.32)
	sb.corner_radius_top_left = 28
	sb.corner_radius_top_right = 28
	sb.corner_radius_bottom_left = 28
	sb.corner_radius_bottom_right = 28
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	btn.add_theme_stylebox_override("normal", sb)
	var sb_h := sb.duplicate()
	sb_h.bg_color = Color(0.9, 0.5, 0.4)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_color_override("font_color", Color(0.95, 0.93, 0.89))


func show_start() -> void:
	start_panel.visible = true
	hud.visible = false
	game_over.visible = false


func show_playing() -> void:
	start_panel.visible = false
	hud.visible = true
	game_over.visible = false
	lock_hint.visible = false


func show_game_over(score: int, text: String) -> void:
	hud.visible = false
	game_over.visible = true
	final_score.text = "SCORE  %d" % score
	flavor.text = text


func set_score(v: int) -> void:
	score_label.text = "SCORE  %d" % v


func set_lives(v: int) -> void:
	var filled := ""
	for i in 3:
		filled += "●" if i < v else "○"
	lives_label.text = "LIFE  " + filled


func toast(msg: String) -> void:
	toast_label.text = msg
	toast_label.modulate.a = 1.0
	_toast_t = 0.7


func alert(msg: String) -> void:
	alert_label.text = msg
	alert_label.modulate.a = 1.0
	_alert_t = 1.1


func set_lock_hint(v: bool) -> void:
	lock_hint.visible = v


func _process(delta: float) -> void:
	if _toast_t > 0.0:
		_toast_t -= delta
		toast_label.modulate.a = clampf(_toast_t / 0.3, 0.0, 1.0)
	if _alert_t > 0.0:
		_alert_t -= delta
		alert_label.modulate.a = clampf(_alert_t / 0.35, 0.0, 1.0)
