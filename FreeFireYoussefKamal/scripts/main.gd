extends Node3D

const BOT_COUNT := 49
const ROUND_REWARD := 100
const ARENA_SIZE := 90.0
var player: CharacterBody3D
var bots: Array[Node3D] = []
var match_started := false
var round_over := false
var safe_radius := 44.0
var shrink_timer := 0.0
var gems := 0
var player_health := 100.0
var bot_attack_timers: Dictionary = {}
var hud: Label
var status_label: Label
var gem_label: Label
var start_button: Button
var mobile_controls: Control

func _ready() -> void:
    _load_gems()
    _build_world()
    _build_ui()
    _show_menu()

func _build_world() -> void:
    var world_env := WorldEnvironment.new()
    var env := Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color(0.08, 0.12, 0.16)
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.7, 0.75, 0.8)
    env.ambient_light_energy = 0.8
    world_env.environment = env
    add_child(world_env)

    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-55, -25, 0)
    sun.light_energy = 1.25
    add_child(sun)

    _make_box("Ground", Vector3(0, -0.6, 0), Vector3(ARENA_SIZE, 1, ARENA_SIZE), Color(0.20, 0.34, 0.20))
    for i in range(24):
        var x := randf_range(-40, 40)
        var z := randf_range(-40, 40)
        _make_box("Cover", Vector3(x, 0.8, z), Vector3(randf_range(2, 4), randf_range(1.5, 3), randf_range(2, 4)), Color(0.36, 0.31, 0.23))
    for i in range(18):
        var x := randf_range(-42, 42)
        var z := randf_range(-42, 42)
        _make_cylinder("Tree trunk", Vector3(x, 1.0, z), Vector3(0.45, 2.0, 0.45), Color(0.25, 0.16, 0.09))
        _make_sphere("Tree top", Vector3(x, 3.0, z), Vector3(1.8, 2.0, 1.8), Color(0.10, 0.30, 0.14))

func _make_box(label: String, pos: Vector3, size: Vector3, color: Color) -> void:
    var body := StaticBody3D.new()
    body.name = label
    body.position = pos
    var mesh := BoxMesh.new()
    mesh.size = size
    var visual := MeshInstance3D.new()
    visual.mesh = mesh
    visual.material_override = _material(color)
    body.add_child(visual)
    var shape := CollisionShape3D.new()
    var box := BoxShape3D.new()
    box.size = size
    shape.shape = box
    body.add_child(shape)
    add_child(body)

func _make_cylinder(label: String, pos: Vector3, size: Vector3, color: Color) -> void:
    var visual := MeshInstance3D.new()
    visual.name = label
    var mesh := CylinderMesh.new()
    mesh.top_radius = size.x
    mesh.bottom_radius = size.x
    mesh.height = size.y
    visual.mesh = mesh
    visual.position = pos
    visual.material_override = _material(color)
    add_child(visual)

func _make_sphere(label: String, pos: Vector3, size: Vector3, color: Color) -> void:
    var visual := MeshInstance3D.new()
    visual.name = label
    var mesh := SphereMesh.new()
    mesh.radius = 1.0
    mesh.height = 2.0
    visual.mesh = mesh
    visual.scale = size
    visual.position = pos
    visual.material_override = _material(color)
    add_child(visual)

func _material(color: Color) -> StandardMaterial3D:
    var mat := StandardMaterial3D.new()
    mat.albedo_color = color
    return mat

func _build_ui() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    var panel := PanelContainer.new()
    panel.position = Vector2(24, 20)
    panel.custom_minimum_size = Vector2(310, 100)
    layer.add_child(panel)
    var vbox := VBoxContainer.new()
    panel.add_child(vbox)
    gem_label = Label.new()
    gem_label.add_theme_font_size_override("font_size", 22)
    vbox.add_child(gem_label)
    hud = Label.new()
    hud.add_theme_font_size_override("font_size", 18)
    vbox.add_child(hud)
    status_label = Label.new()
    status_label.position = Vector2(0, 130)
    status_label.size = Vector2(1280, 60)
    status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    status_label.add_theme_font_size_override("font_size", 28)
    layer.add_child(status_label)

    var menu := PanelContainer.new()
    menu.name = "Menu"
    menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
    menu.position = Vector2(-180, -110)
    menu.custom_minimum_size = Vector2(360, 220)
    layer.add_child(menu)
    var menu_box := VBoxContainer.new()
    menu.add_child(menu_box)
    var title := Label.new()
    title.text = "FREE FIRE\nYOUSSEF KAMAL"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 28)
    menu_box.add_child(title)
    var info := Label.new()
    info.text = "طور أوفلاين تجريبي • أنت و49 بوت"
    info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    menu_box.add_child(info)
    start_button = Button.new()
    start_button.text = "ابدأ المباراة"
    start_button.custom_minimum_size.y = 54
    start_button.pressed.connect(_start_match)
    menu_box.add_child(start_button)
    mobile_controls = _build_mobile_controls(layer)
    mobile_controls.visible = false
    _refresh_hud()

func _build_mobile_controls(layer: CanvasLayer) -> Control:
    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    layer.add_child(root)
    var hint := Label.new()
    hint.text = "حرّك بالأزرار اليسرى • اضغط إطلاق لمهاجمة أقرب خصم"
    hint.position = Vector2(24, 675)
    hint.add_theme_font_size_override("font_size", 18)
    root.add_child(hint)
    _add_move_button(root, "↑", "move_forward", Vector2(112, 500))
    _add_move_button(root, "↓", "move_back", Vector2(112, 620))
    _add_move_button(root, "←", "move_left", Vector2(42, 560))
    _add_move_button(root, "→", "move_right", Vector2(182, 560))
    var fire := Button.new()
    fire.text = "إطلاق"
    fire.position = Vector2(1070, 555)
    fire.size = Vector2(165, 110)
    fire.add_theme_font_size_override("font_size", 26)
    fire.focus_mode = Control.FOCUS_NONE
    fire.pressed.connect(_player_attack)
    root.add_child(fire)
    return root

func _add_move_button(parent: Control, caption: String, action: String, pos: Vector2) -> void:
    var button := Button.new()
    button.text = caption
    button.position = pos
    button.size = Vector2(68, 68)
    button.add_theme_font_size_override("font_size", 30)
    button.focus_mode = Control.FOCUS_NONE
    button.button_down.connect(func(): Input.action_press(action))
    button.button_up.connect(func(): Input.action_release(action))
    parent.add_child(button)

func _show_menu() -> void:
    var menu := get_node_or_null("CanvasLayer/Menu")
    if menu:
        menu.visible = true

func _start_match() -> void:
    if match_started:
        return
    match_started = true
    round_over = false
    safe_radius = 44.0
    shrink_timer = 0.0
    player_health = 100
    bot_attack_timers.clear()
    if player and is_instance_valid(player):
        player.queue_free()
    for old_bot in bots:
        if is_instance_valid(old_bot):
            old_bot.queue_free()
    bots.clear()
    var menu := get_node_or_null("CanvasLayer/Menu")
    if menu:
        menu.visible = false
    mobile_controls.visible = true
    _spawn_player()
    _spawn_bots()
    status_label.text = "ابقَ داخل المنطقة الآمنة وكن آخر لاعب!"
    _refresh_hud()

func _spawn_player() -> void:
    player = CharacterBody3D.new()
    player.name = "Player"
    player.position = Vector3(0, 1.2, 0)
    var mesh := MeshInstance3D.new()
    var capsule := CapsuleMesh.new()
    capsule.radius = 0.48
    capsule.height = 1.8
    mesh.mesh = capsule
    mesh.material_override = _material(Color(0.1, 0.55, 0.95))
    player.add_child(mesh)
    var collision := CollisionShape3D.new()
    var shape := CapsuleShape3D.new()
    shape.radius = 0.48
    shape.height = 1.8
    collision.shape = shape
    player.add_child(collision)
    var camera := Camera3D.new()
    camera.position = Vector3(0, 7, 10)
    camera.rotation_degrees = Vector3(-28, 0, 0)
    camera.current = true
    player.add_child(camera)
    add_child(player)

func _spawn_bots() -> void:
    for i in range(BOT_COUNT):
        var bot := Node3D.new()
        bot.name = "Bot_%02d" % i
        bot.position = Vector3(randf_range(-38, 38), 0.95, randf_range(-38, 38))
        var body := MeshInstance3D.new()
        var capsule := CapsuleMesh.new()
        capsule.radius = 0.42
        capsule.height = 1.7
        body.mesh = capsule
        body.material_override = _material(Color(0.75, randf_range(0.12, 0.35), 0.12))
        bot.add_child(body)
        add_child(bot)
        bots.append(bot)

func _physics_process(delta: float) -> void:
    if not match_started or round_over or player == null:
        return
    var input_dir := Vector2(
        Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
        Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
    )
    if input_dir.length() > 1.0:
        input_dir = input_dir.normalized()
    player.velocity.x = input_dir.x * 8.0
    player.velocity.z = input_dir.y * 8.0
    player.velocity.y -= 22.0 * delta
    player.move_and_slide()

    shrink_timer += delta
    if shrink_timer > 12.0:
        shrink_timer = 0.0
        safe_radius = max(9.0, safe_radius - 3.0)
        status_label.text = "المنطقة الآمنة تصغر! تحرك للداخل"
    for bot in bots:
        if not is_instance_valid(bot):
            continue
        var toward := player.global_position - bot.global_position
        toward.y = 0
        if toward.length() > 1.8:
            bot.position += toward.normalized() * delta * 1.15
        else:
            var attack_time: float = bot_attack_timers.get(bot.get_instance_id(), 0.0)
            attack_time += delta
            if attack_time >= 1.2:
                player_health = max(0.0, player_health - 6.0)
                attack_time = 0.0
                status_label.text = "الخصوم يهاجمونك! ابتعد عنهم"
            bot_attack_timers[bot.get_instance_id()] = attack_time
        if Vector2(bot.position.x, bot.position.z).length() > safe_radius:
            bot.queue_free()
    bots = bots.filter(func(b): return is_instance_valid(b))
    if Vector2(player.position.x, player.position.z).length() > safe_radius:
        player_health = max(0.0, player_health - 8.0 * delta)
        status_label.text = "أنت خارج المنطقة الآمنة! ارجع للداخل"
    _refresh_hud()
    if player_health <= 0:
        _finish_match(false)
        return
    if bots.is_empty():
        _finish_match(true)

func _player_attack() -> void:
    if not match_started or round_over or player == null:
        return
    var closest: Node3D = null
    var best := 8.0
    for bot in bots:
        if not is_instance_valid(bot):
            continue
        var distance := player.global_position.distance_to(bot.global_position)
        if distance < best:
            best = distance
            closest = bot
    if closest:
        closest.queue_free()
        bots.erase(closest)
        if bots.is_empty():
            _finish_match(true)
        _refresh_hud()

func _finish_match(won: bool) -> void:
    round_over = true
    match_started = false
    bot_attack_timers.clear()
    mobile_controls.visible = false
    if won:
        gems += ROUND_REWARD
        _save_gems()
        status_label.text = "فزت! حصلت على 100 جوهرة 💎"
    else:
        status_label.text = "انتهت المباراة"
    _refresh_hud()
    var menu := get_node_or_null("CanvasLayer/Menu")
    if menu:
        menu.visible = true
    start_button.text = "العب مرة أخرى"

func _refresh_hud() -> void:
    if gem_label:
        gem_label.text = "الجواهر: %d 💎" % gems
    if hud:
        hud.text = "المتبقون: %d / 50    الصحة: %d%%" % [bots.size() + (1 if player and is_instance_valid(player) else 0), player_health]

func _save_gems() -> void:
    var file := FileAccess.open("user://player_data.save", FileAccess.WRITE)
    if file:
        file.store_32(gems)

func _load_gems() -> void:
    if FileAccess.file_exists("user://player_data.save"):
        var file := FileAccess.open("user://player_data.save", FileAccess.READ)
        if file:
            gems = file.get_32()
