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
@onready var stamina_bar: ProgressBar = $HUD/StaminaBar
@onready var wash_hint: Label = $HUD/WashHint
@onready var controls_hint: Label = $HUD/ControlsHint

var _toast_t := 0.0
var _alert_t := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	play_btn.pressed.connect(_on_play_pressed)
	restart_btn.pressed.connect(_on_restart_pressed)
	_style_cta(play_btn)
	_style_cta(restart_btn)
	_style_stamina()
	show_start()


func _on_play_pressed() -> void:
	play_pressed.emit()


func _on_restart_pressed() -> void:
	restart_pressed.emit()


func _style_stamina() -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.12, 0.12, 0.12, 0.55)
	bg.corner_radius_top_left = 4
	bg.corner_radius_top_right = 4
	bg.corner_radius_bottom_left = 4
	bg.corner_radius_bottom_right = 4
	stamina_bar.add_theme_stylebox_override("background", bg)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.45, 0.78, 0.55, 0.95)
	fill.corner_radius_top_left = 4
	fill.corner_radius_top_right = 4
	fill.corner_radius_bottom_left = 4
	fill.corner_radius_bottom_right = 4
	stamina_bar.add_theme_stylebox_override("fill", fill)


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
	start_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	start_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_set_mouse_filters(start_panel, Control.MOUSE_FILTER_STOP)
	# Dim still stops so PLAY receives clicks; labels can ignore.
	hud.visible = false
	game_over.visible = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func show_playing() -> void:
	# Fully disable start overlay so it cannot steal input after PLAY.
	start_panel.visible = false
	start_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	start_panel.process_mode = Node.PROCESS_MODE_DISABLED
	_set_mouse_filters(start_panel, Control.MOUSE_FILTER_IGNORE)
	if get_viewport():
		get_viewport().gui_release_focus()
	hud.visible = true
	game_over.visible = false
	game_over.process_mode = Node.PROCESS_MODE_DISABLED
	lock_hint.visible = false
	_set_mouse_filters(hud, Control.MOUSE_FILTER_IGNORE)


func show_game_over(score: int, text: String) -> void:
	hud.visible = false
	game_over.visible = true
	game_over.process_mode = Node.PROCESS_MODE_ALWAYS
	game_over.mouse_filter = Control.MOUSE_FILTER_STOP
	_set_mouse_filters(game_over, Control.MOUSE_FILTER_STOP)
	# Keep restart button clickable
	if restart_btn:
		restart_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	final_score.text = "SCORE  %d" % score
	flavor.text = text


func _set_mouse_filters(node: Node, mode: Control.MouseFilter) -> void:
	if node is Control:
		(node as Control).mouse_filter = mode
	for child in node.get_children():
		_set_mouse_filters(child, mode)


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


func set_stamina(value: float, maximum: float) -> void:
	stamina_bar.max_value = maximum
	stamina_bar.value = value
	var ratio := value / maximum if maximum > 0.0 else 0.0
	var fill := stamina_bar.get_theme_stylebox("fill")
	if fill is StyleBoxFlat:
		(fill as StyleBoxFlat).bg_color = Color(0.85, 0.35, 0.3) if ratio < 0.25 else Color(0.45, 0.78, 0.55)


func set_wash_hint(active: bool) -> void:
	wash_hint.visible = active
	if active:
		controls_hint.text = "클릭 세척 · Space 점프 · Shift 질주 · E 상호작용"
	else:
		controls_hint.text = "E 집기 · 구멍→둥지 싱크 배치 · Space 점프 · 권총은 싱크에서만"


func _process(delta: float) -> void:
	if _toast_t > 0.0:
		_toast_t -= delta
		toast_label.modulate.a = clampf(_toast_t / 0.3, 0.0, 1.0)
	if _alert_t > 0.0:
		_alert_t -= delta
		alert_label.modulate.a = clampf(_alert_t / 0.35, 0.0, 1.0)
