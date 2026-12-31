extends Node
class_name ParkourFlowTracker

signal score_changed(total_score: int, combo_count: int)

@export_range(0.5, 5.0, 0.1) var combo_window: float = 2.4
@export_range(1, 10, 1) var combo_multiplier_cap: int = 5

@onready var player: ExplorationPlayer = get_parent().get_node_or_null("Player") as ExplorationPlayer

var _score: int = 0
var _combo: int = 0
var _best_combo: int = 0
var _combo_remaining: float = 0.0
var _elapsed_time: float = 0.0
var _run_started: bool = false
var _run_finished: bool = false
var _ui_refresh_remaining: float = 0.0
var _score_label: Label
var _combo_label: Label
var _timer_label: Label
var _trick_label: Label
var _last_trick: String = "Comece a correr"


func _ready() -> void:
    _build_hud()
    if player != null:
        player.movement_state_changed.connect(_on_movement_state_changed)
    else:
        push_warning("ParkourFlowTracker: jogador não encontrado; placar desativado.")
    call_deferred("_connect_run_gates")
    _refresh_hud()


func _connect_run_gates() -> void:
    for area_node: Node in get_tree().get_nodes_in_group("run_start"):
        var start_area: Area3D = area_node as Area3D
        if start_area != null and not start_area.body_entered.is_connected(_on_start_gate_body_entered):
            start_area.body_entered.connect(_on_start_gate_body_entered)
    for area_node: Node in get_tree().get_nodes_in_group("run_finish"):
        var finish_area: Area3D = area_node as Area3D
        if finish_area != null and not finish_area.body_entered.is_connected(_on_finish_gate_body_entered):
            finish_area.body_entered.connect(_on_finish_gate_body_entered)


func _process(delta: float) -> void:
    if _run_started:
        _elapsed_time += delta
    _combo_remaining = maxf(_combo_remaining - delta, 0.0)
    if _combo_remaining <= 0.0 and _combo > 0:
        _combo = 0
        score_changed.emit(_score, _combo)
        _refresh_hud()

    _ui_refresh_remaining -= delta
    if _ui_refresh_remaining <= 0.0:
        _ui_refresh_remaining = 0.2
        _update_timer_label()


func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey:
        var key_event: InputEventKey = event as InputEventKey
        if key_event.pressed and not key_event.echo and key_event.keycode == KEY_R:
            reset_run()


func _on_start_gate_body_entered(body: Node3D) -> void:
    if body == player:
        start_run()


func _on_finish_gate_body_entered(body: Node3D) -> void:
    if body == player:
        finish_run()


func start_run() -> void:
    _score = 0
    _combo = 0
    _best_combo = 0
    _combo_remaining = 0.0
    _elapsed_time = 0.0
    _run_started = true
    _run_finished = false
    _last_trick = "Percurso iniciado"
    score_changed.emit(_score, _combo)
    _refresh_hud()


func finish_run() -> void:
    if not _run_started:
        return
    _run_started = false
    _run_finished = true
    _combo_remaining = 0.0
    _last_trick = "Percurso concluído"
    score_changed.emit(_score, _combo)
    _refresh_hud()


func _on_movement_state_changed(previous_state: StringName, current_state: StringName) -> void:
    if not _run_started:
        return
    var trick_points: int = _get_trick_points(current_state)
    if trick_points > 0:
        if _combo_remaining <= 0.0:
            _combo = 0
        _combo += 1
        _best_combo = maxi(_best_combo, _combo)
        var multiplier: int = mini(_combo, combo_multiplier_cap)
        _score += trick_points * multiplier
        _combo_remaining = combo_window
        _last_trick = _get_trick_name(current_state)
    elif current_state == &"landing":
        if previous_state in [&"jump", &"fall", &"vault", &"mantle", &"wall_run", &"rail_run"]:
            var landing_multiplier: int = maxi(1, mini(_combo, combo_multiplier_cap))
            _score += 45 * landing_multiplier
            _last_trick = "Aterrissagem limpa"
            _combo_remaining = combo_window
    elif current_state == &"blocked":
        _combo_remaining = 0.0
        _combo = 0
        _last_trick = "Fluxo interrompido"

    score_changed.emit(_score, _combo)
    _refresh_hud()


func _get_trick_points(state: StringName) -> int:
    match state:
        &"slide":
            return 55
        &"jump":
            return 20
        &"vault":
            return 100
        &"mantle":
            return 140
        &"wall_run":
            return 160
        &"rail_run":
            return 125
        _:
            return 0


func _get_trick_name(state: StringName) -> String:
    match state:
        &"slide":
            return "Slide"
        &"jump":
            return "Salto"
        &"vault":
            return "Vault"
        &"mantle":
            return "Mantle"
        &"wall_run":
            return "Wall Run"
        &"rail_run":
            return "Rail Run"
        _:
            return "Movimento"


func _build_hud() -> void:
    var layer: CanvasLayer = CanvasLayer.new()
    layer.name = "ParkourFlowHUD"
    layer.layer = 5
    add_child(layer)

    var root_control: Control = Control.new()
    root_control.name = "HUDRoot"
    root_control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(root_control)

    var panel: PanelContainer = PanelContainer.new()
    panel.name = "FlowPanel"
    panel.position = Vector2(18.0, 18.0)
    panel.custom_minimum_size = Vector2(220.0, 118.0)
    var panel_style: StyleBoxFlat = StyleBoxFlat.new()
    panel_style.bg_color = Color(0.025, 0.045, 0.075, 0.82)
    panel_style.border_color = Color(0.35, 0.68, 0.88, 0.72)
    panel_style.set_border_width_all(1)
    panel_style.set_corner_radius_all(9)
    panel_style.content_margin_left = 12.0
    panel_style.content_margin_top = 9.0
    panel_style.content_margin_right = 12.0
    panel_style.content_margin_bottom = 9.0
    panel.add_theme_stylebox_override("panel", panel_style)
    root_control.add_child(panel)

    var column: VBoxContainer = VBoxContainer.new()
    column.add_theme_constant_override("separation", 3)
    panel.add_child(column)

    _score_label = _make_hud_label("PONTOS  000000", 21, true)
    _combo_label = _make_hud_label("FLUXO  —", 17, true)
    _trick_label = _make_hud_label("Comece a correr", 14, false)
    _timer_label = _make_hud_label("TEMPO  00:00.0", 14, false)
    column.add_child(_score_label)
    column.add_child(_combo_label)
    column.add_child(_trick_label)
    column.add_child(_timer_label)


func _make_hud_label(initial_text: String, font_size: int, strong: bool) -> Label:
    var label: Label = Label.new()
    label.text = initial_text
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", Color(0.94, 0.97, 1.0, 1.0))
    if strong:
        label.add_theme_color_override("font_shadow_color", Color(0.02, 0.04, 0.07, 0.85))
        label.add_theme_constant_override("shadow_offset_x", 1)
        label.add_theme_constant_override("shadow_offset_y", 1)
    return label


func _refresh_hud() -> void:
    if _score_label == null:
        return
    _score_label.text = "PONTOS  %06d" % _score
    _combo_label.text = "FLUXO  x%d" % _combo if _combo > 1 else "FLUXO  —"
    _trick_label.text = _last_trick
    _update_timer_label()


func _update_timer_label() -> void:
    if _timer_label == null:
        return
    var total_tenths: int = int(_elapsed_time * 10.0)
    var minutes: int = floori(float(total_tenths) / 600.0)
    var seconds: int = floori(float(total_tenths) / 10.0) % 60
    var tenths: int = total_tenths % 10
    var timer_text: String = "INÍCIO: ENTRE NO PORTAL"
    if _run_finished:
        timer_text = "FINAL  %02d:%02d.%d" % [minutes, seconds, tenths]
    elif _run_started:
        timer_text = "TEMPO  %02d:%02d.%d" % [minutes, seconds, tenths]
    _timer_label.text = timer_text


func get_score() -> int:
    return _score


func get_combo() -> int:
    return _combo


func get_best_combo() -> int:
    return _best_combo


func is_run_started() -> bool:
    return _run_started


func is_run_finished() -> bool:
    return _run_finished


func reset_run() -> void:
    _score = 0
    _combo = 0
    _best_combo = 0
    _combo_remaining = 0.0
    _elapsed_time = 0.0
    _run_started = false
    _run_finished = false
    _last_trick = "Atravesse o portal de início"
    score_changed.emit(_score, _combo)
    _refresh_hud()
