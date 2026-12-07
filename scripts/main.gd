extends Node3D

const SPEED := 5.2
const MOUSE_SENS := 0.0025
var player: CharacterBody3D
var camera: Camera3D
var enemy: Node3D
var enemy_active := false
var enemy_speed := 2.5
var look_delta := Vector2.ZERO
var move_axis := Vector2.ZERO
var joystick_touch := -1
var inventory: Dictionary = {}
var current_hint := ""
var interact_target: Node3D
var game_over := false
var ending_done := false
var status_label: Label
var prompt_label: Label
var joystick: Control
var interact_button: Button
var jump_button: Button
var end_panel: Panel
var world_items: Array[Node3D] = []
var vase_dropped := false
var ball_cut := false
var door_out_open := false
var ending_choice := ""

func _ready() -> void:
    _build_world()
    _build_player()
    _build_enemy()
    _build_ui()
    _message("Егор считает до 15... Беги и найди ключи!")
    await get_tree().create_timer(15.0).timeout
    if not game_over:
        enemy_active = true
        _message("Егор закончил считать! Он начал искать тебя!")

func _build_world() -> void:
    _add_box("Школьный пол", Vector3(0,-0.25,0), Vector3(42,0.5,46), Color(0.27,0.29,0.31))
    _add_box("Потолок", Vector3(0,4.2,0), Vector3(42,0.3,46), Color(0.72,0.72,0.68))
    _add_box("Левая стена", Vector3(-21,2,0), Vector3(0.4,4,46), Color(0.55,0.57,0.59))
    _add_box("Правая стена", Vector3(21,2,0), Vector3(0.4,4,46), Color(0.55,0.57,0.59))
    _add_box("Задняя стена", Vector3(0,2,-23), Vector3(42,4,0.4), Color(0.55,0.57,0.59))
    _add_box("Передняя стена", Vector3(0,2,23), Vector3(42,4,0.4), Color(0.55,0.57,0.59))
    # Start classroom, corridor, gym and school yard are distinct zones.
    _add_box("Перегородка класса", Vector3(7,2,-13), Vector3(0.35,4,20), Color(0.48,0.5,0.52))
    _add_box("Стена спортзала", Vector3(-8,2,8), Vector3(18,4,0.35), Color(0.48,0.5,0.52))
    _add_box("Выход во двор", Vector3(0,2,22.7), Vector3(5,4,0.3), Color(0.25,0.32,0.38))
    _add_box("Двор", Vector3(0,-0.55,31), Vector3(42,0.4,18), Color(0.22,0.28,0.22))
    _add_box("Небо над двором", Vector3(0,18,31), Vector3(80,0.2,80), Color(0.25,0.34,0.43))
    _add_box("Учительский стол", Vector3(-5,0.65,-7), Vector3(3.2,1.3,1.3), Color(0.34,0.2,0.12))
    _add_box("Спортивная площадка", Vector3(-8,-0.05,13), Vector3(14,0.2,8), Color(0.16,0.24,0.31))
    _add_sphere("Ваза", Vector3(3,0.75,-8), 0.42, Color(0.2,0.55,0.72))
    _add_item("Баскетбольный мяч", Vector3(-9,0.55,12), "basketball", Color(0.85,0.31,0.08))
    _add_box("Вертолёт-площадка", Vector3(-10,0.05,29), Vector3(7,0.2,5), Color(0.25,0.27,0.28))
    _add_box("Снегоуборщик-площадка", Vector3(10,0.05,29), Vector3(7,0.2,5), Color(0.28,0.3,0.22))
    _add_item("Ключ от класса", Vector3(1,0.5,-4), "key_class", Color(1,0.82,0.12))
    _add_item("Ключ из вазы", Vector3(3,0.65,-8), "key_vase", Color(1,0.82,0.12))
    _add_item("Ножницы", Vector3(-5,1.45,-7), "scissors", Color(0.72,0.78,0.82))
    _add_item("Ключ спортзала", Vector3(-8,0.55,5), "key_gym", Color(1,0.82,0.12))
    _add_item("Лопасти вертолёта", Vector3(-12,0.6,28), "heli_blades", Color(0.7,0.72,0.75))
    _add_item("Ключ вертолёта", Vector3(-8,0.5,30), "heli_key", Color(1,0.82,0.12))
    _add_item("Колёса снегоуборщика", Vector3(8,0.5,28), "snow_wheels", Color(0.16,0.16,0.17))
    _add_item("Двигатель", Vector3(12,0.6,28), "snow_engine", Color(0.48,0.5,0.52))
    _add_item("Ключ снегоуборщика", Vector3(10,0.5,32), "snow_key", Color(1,0.82,0.12))
    _add_item("Ключ выхода", Vector3(0,0.5,18), "exit_key", Color(1,0.82,0.12))

func _add_box(n: String, p: Vector3, s: Vector3, c: Color) -> StaticBody3D:
    var body := StaticBody3D.new()
    body.name = n
    body.position = p
    var mesh := MeshInstance3D.new()
    var box := BoxMesh.new()
    box.size = s
    mesh.mesh = box
    var mat := StandardMaterial3D.new()
    mat.albedo_color = c
    mesh.material_override = mat
    body.add_child(mesh)
    var shape := CollisionShape3D.new()
    var bshape := BoxShape3D.new()
    bshape.size = s
    shape.shape = bshape
    body.add_child(shape)
    add_child(body)
    return body

func _add_sphere(n: String, p: Vector3, r: float, c: Color) -> MeshInstance3D:
    var m := MeshInstance3D.new()
    m.name = n
    m.position = p
    var mesh := SphereMesh.new()
    mesh.radius = r
    mesh.height = r * 2.0
    m.mesh = mesh
    var mat := StandardMaterial3D.new()
    mat.albedo_color = c
    m.material_override = mat
    add_child(m)
    return m

func _add_item(n: String, p: Vector3, item_id: String, c: Color) -> void:
    var item := Area3D.new()
    item.name = n
    item.position = p
    item.set_meta("item_id", item_id)
    var mesh := MeshInstance3D.new()
    var sm := SphereMesh.new()
    sm.radius = 0.24
    sm.height = 0.48
    mesh.mesh = sm
    var mat := StandardMaterial3D.new()
    mat.albedo_color = c
    mat.emission_enabled = true
    mat.emission = c * 0.22
    mesh.material_override = mat
    item.add_child(mesh)
    var col := CollisionShape3D.new()
    var sh := SphereShape3D.new()
    sh.radius = 0.75
    col.shape = sh
    item.add_child(col)
    add_child(item)
    world_items.append(item)

func _build_player() -> void:
    player = CharacterBody3D.new()
    player.name = "Player"
    player.position = Vector3(0,0.1,0)
    var capsule := CollisionShape3D.new()
    var cs := CapsuleShape3D.new()
    cs.radius = 0.38
    cs.height = 1.8
    capsule.shape = cs
    capsule.position.y = 0.9
    player.add_child(capsule)
    camera = Camera3D.new()
    camera.position.y = 1.58
    camera.current = true
    player.add_child(camera)
    add_child(player)
    var light := DirectionalLight3D.new()
    light.rotation_degrees = Vector3(-48,-25,0)
    light.light_energy = 1.0
    add_child(light)
    var env := WorldEnvironment.new()
    var environment := Environment.new()
    environment.background_mode = Environment.BG_SKY
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.48,0.5,0.55)
    environment.ambient_light_energy = 0.65
    env.environment = environment
    add_child(env)

func _build_enemy() -> void:
    enemy = Node3D.new()
    enemy.name = "Егор"
    enemy.position = Vector3(14,0.0,-17)
    var body := MeshInstance3D.new()
    var capsule := CapsuleMesh.new()
    capsule.radius = 0.48
    capsule.height = 1.9
    body.mesh = capsule
    body.position.y = 0.95
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color(0.55,0.12,0.1)
    body.material_override = mat
    enemy.add_child(body)
    var head := MeshInstance3D.new()
    var hm := SphereMesh.new()
    hm.radius = 0.32
    hm.height = 0.64
    head.mesh = hm
    head.position.y = 2.05
    head.material_override = mat
    enemy.add_child(head)
    add_child(enemy)

func _build_ui() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    status_label = Label.new()
    status_label.position = Vector2(18,18)
    status_label.add_theme_font_size_override("font_size",22)
    status_label.add_theme_color_override("font_color",Color.WHITE)
    layer.add_child(status_label)
    prompt_label = Label.new()
    prompt_label.anchor_left = 0.25
    prompt_label.anchor_right = 0.75
    prompt_label.anchor_top = 0.82
    prompt_label.anchor_bottom = 0.9
    prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    prompt_label.add_theme_font_size_override("font_size",20)
    prompt_label.add_theme_color_override("font_color",Color.WHITE)
    layer.add_child(prompt_label)
    joystick = Control.new()
    joystick.position = Vector2(24,480)
    joystick.size = Vector2(170,170)
    joystick.mouse_filter = Control.MOUSE_FILTER_STOP
    joystick.gui_input.connect(_on_joystick_input)
    layer.add_child(joystick)
    var circle := ColorRect.new()
    circle.position = Vector2(15,15)
    circle.size = Vector2(140,140)
    circle.color = Color(0.1,0.1,0.12,0.35)
    circle.mouse_filter = Control.MOUSE_FILTER_IGNORE
    joystick.add_child(circle)
    interact_button = Button.new()
    interact_button.text = "ВЗЯТЬ / ДЕЙСТВИЕ"
    interact_button.anchor_left = 1
    interact_button.anchor_right = 1
    interact_button.offset_left = -210
    interact_button.offset_right = -20
    interact_button.offset_top = -155
    interact_button.offset_bottom = -95
    interact_button.pressed.connect(_interact)
    layer.add_child(interact_button)
    jump_button = Button.new()
    jump_button.text = "ПРЫЖОК"
    jump_button.anchor_left = 1
    jump_button.anchor_right = 1
    jump_button.offset_left = -150
    jump_button.offset_right = -20
    jump_button.offset_top = -85
    jump_button.offset_bottom = -25
    jump_button.pressed.connect(_jump)
    layer.add_child(jump_button)
    end_panel = Panel.new()
    end_panel.visible = false
    end_panel.anchor_left = 0.25
    end_panel.anchor_right = 0.75
    end_panel.anchor_top = 0.3
    end_panel.anchor_bottom = 0.7
    layer.add_child(end_panel)
    var end_label := Label.new()
    end_label.text = "ПОБЕГ УДАЛСЯ!"
    end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    end_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    end_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    end_panel.add_child(end_label)

func _on_joystick_input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        if event.pressed:
            joystick_touch = event.index
            _set_joystick(event.position)
        elif event.index == joystick_touch:
            joystick_touch = -1
            move_axis = Vector2.ZERO
    elif event is InputEventScreenDrag and event.index == joystick_touch:
        _set_joystick(event.position)

func _set_joystick(pos: Vector2) -> void:
    var center := joystick.size * 0.5
    move_axis = (pos-center) / 65.0
    if move_axis.length() > 1.0:
        move_axis = move_axis.normalized()

func _input(event: InputEvent) -> void:
    if event is InputEventScreenDrag and event.position.x > get_viewport().size.x * 0.38:
        look_delta += event.relative
    elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
        look_delta += event.relative
    elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _process(_delta: float) -> void:
    if game_over:
        return
    _update_target()
    prompt_label.text = current_hint
    _update_status()

func _physics_process(delta: float) -> void:
    if game_over:
        return
    camera.rotation.x = clamp(camera.rotation.x - look_delta.y * MOUSE_SENS, -1.35, 1.35)
    player.rotation.y -= look_delta.x * MOUSE_SENS
    look_delta = Vector2.ZERO
    var axis := move_axis
    if Input.is_key_pressed(KEY_W): axis.y -= 1
    if Input.is_key_pressed(KEY_S): axis.y += 1
    if Input.is_key_pressed(KEY_A): axis.x -= 1
    if Input.is_key_pressed(KEY_D): axis.x += 1
    axis = axis.limit_length(1.0)
    var direction := (player.transform.basis * Vector3(axis.x,0,axis.y)).normalized()
    player.velocity.x = direction.x * SPEED
    player.velocity.z = direction.z * SPEED
    if not player.is_on_floor():
        player.velocity.y -= 20.0 * delta
    elif Input.is_key_pressed(KEY_SPACE):
        player.velocity.y = 6.0
    player.move_and_slide()
    if enemy_active and is_instance_valid(enemy):
        var to_player: Vector3 = player.global_position - enemy.global_position
        to_player.y = 0
        if to_player.length() > 0.1:
            enemy.look_at(Vector3(player.global_position.x, enemy.global_position.y, player.global_position.z))
            enemy.global_position += to_player.normalized() * enemy_speed * delta
        if enemy.global_position.distance_to(player.global_position) < 1.35:
            _caught()

func _jump() -> void:
    if player.is_on_floor():
        player.velocity.y = 6.0

func _update_target() -> void:
    interact_target = null
    current_hint = "Найди ключ от класса. Подсказка: WASD / джойстик, свайп — обзор."
    var best := 2.6
    for item in world_items:
        if not is_instance_valid(item) or item.get_meta("taken", false):
            continue
        var dist := player.global_position.distance_to(item.global_position)
        if dist < best:
            best = dist
            interact_target = item
            current_hint = "Действие: " + item.name
    if player.global_position.distance_to(Vector3(0,0,22)) < 3.2 and inventory.has("exit_key"):
        current_hint = "Выход открыт. Найди детали одной из машин."

func _interact() -> void:
    if game_over:
        return
    if interact_target == null:
        if player.global_position.distance_to(Vector3(0,0,22)) < 3.2:
            if inventory.has("heli_blades") and inventory.has("heli_key"):
                _finish("helicopter")
            elif inventory.has("snow_wheels") and inventory.has("snow_engine") and inventory.has("snow_key"):
                _finish("snow")
            else:
                _message("Собери детали вертолёта или снегоуборщика!")
        return
    var id: String = interact_target.get_meta("item_id")
    if id == "key_vase":
        if not inventory.has("key_class"):
            _message("Сначала нужен ключ от класса!")
            return
        if not vase_dropped:
            vase_dropped = true
            enemy_active = true
            enemy_speed = 3.1
            _message("КЛИНЬ! Ключ упал и Егор услышал шум!")
        elif not inventory.has("key_vase"):
            _pickup(interact_target,id)
    elif id == "key_gym":
        if not inventory.has("key_vase"):
            _message("Дверь спортзала заперта. Нужен ключ из вазы.")
            return
        if not ball_cut:
            _message("В спортзале мяч. Найди ножницы в учительском столе!")
            return
        _pickup(interact_target,id)
    elif id == "exit_key":
        if not inventory.has("key_gym"):
            _message("Последний ключ ещё не найден.")
            return
        _pickup(interact_target,id)
        door_out_open = true
        _message("Дверь на улицу открыта!")
    elif id == "scissors":
        _pickup(interact_target,id)
    elif id == "heli_blades" or id == "heli_key" or id == "snow_wheels" or id == "snow_engine" or id == "snow_key":
        if not inventory.has("exit_key"):
            _message("Сначала выберись из школы!")
            return
        _pickup(interact_target,id)
    elif id == "key_class":
        _pickup(interact_target,id)
    else:
        _pickup(interact_target,id)
    if id == "scissors":
        var ball := _find_item("Баскетбольный мяч")
        if ball and player.global_position.distance_to(ball.global_position) < 2.8:
            ball_cut = true
            ball.visible = false
            _message("Ты разрезал мяч ножницами! Появился ключ спортзала.")

func _find_item(n: String) -> Node3D:
    for node in get_children():
        if node.name == n:
            return node
    return null

func _pickup(item: Node3D, id: String) -> void:
    inventory[id] = true
    item.set_meta("taken",true)
    item.visible = false
    _message("Найдено: " + item.name)

func _update_status() -> void:
    var count := inventory.size()
    status_label.text = "ПОБЕГ ОТ ЕГОРА 3D\nПредметов: %d\nКласс: %s | Ваза: %s | Спортзал: %s | Выход: %s" % [count, _mark("key_class"), _mark("key_vase"), _mark("key_gym"), _mark("exit_key")]

func _mark(id: String) -> String:
    return "✓" if inventory.has(id) else "—"

func _message(t: String) -> void:
    if status_label:
        status_label.text = t

func _caught() -> void:
    game_over = true
    enemy_active = false
    end_panel.visible = true
    var label := end_panel.get_child(0) as Label
    label.text = "ЕГОР: «ЧЁ, ПОПАЛСЯ, СВОЛОЧЬ!»\nТЕБЯ ПОЙМАЛИ\nНажми перезапуск, чтобы попробовать снова."

func _finish(which: String) -> void:
    game_over = true
    ending_done = true
    ending_choice = which
    enemy_active = false
    end_panel.visible = true
    var label := end_panel.get_child(0) as Label
    if which == "helicopter":
        label.text = "КОНЦОВКА: ВЕРТОЛЁТ\nДрузья забрались внутрь. Вы взлетаете, а Егор остаётся позади!"
    else:
        label.text = "КОНЦОВКА: СНЕГОУБОРЩИК\nДрузья запрыгнули в машину. Вы уезжаете в закат!"

