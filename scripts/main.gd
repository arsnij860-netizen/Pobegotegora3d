extends Node3D

const SPEED := 5.0
const LOOK_SENS := 0.0025
var player: CharacterBody3D
var camera: Camera3D
var enemy: Node3D
var keys := 0
var parts := 0
var escaped := false
var yaw := 0.0
var pitch := 0.0
var touch_move := Vector2.ZERO
var status_label: Label
var message_label: Label
var mobile_pad: Control
var count_down := 15.0
var started := false

func _ready() -> void:
    _build_world()
    _build_ui()
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
    message_label.text = "Егор считает до 15! Найди ключи и выберись из школы."

func _build_world() -> void:
    var env := WorldEnvironment.new()
    var e := Environment.new()
    e.background_mode = Environment.BG_SKY
    e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    e.ambient_light_color = Color(0.7, 0.78, 0.9)
    e.ambient_light_energy = 0.8
    env.environment = e
    add_child(env)
    _box("Пол", Vector3(0, -0.2, 0), Vector3(24, 0.4, 38), Color(0.35,0.36,0.38))
    _box("Стена слева", Vector3(-12, 2, 0), Vector3(0.4,4,38), Color(0.75,0.72,0.65))
    _box("Стена справа", Vector3(12, 2, 0), Vector3(0.4,4,38), Color(0.75,0.72,0.65))
    _box("Стена сзади", Vector3(0,2,19), Vector3(24,4,0.4), Color(0.7,0.68,0.62))
    _box("Стена впереди", Vector3(0,2,-19), Vector3(24,4,0.4), Color(0.7,0.68,0.62))
    for z in range(-15, 17, 5):
        _box("Шкаф", Vector3(-10.8,1.2,z), Vector3(1.4,2.4,2.5), Color(0.35,0.22,0.12))
        _box("Шкаф", Vector3(10.8,1.2,z+2), Vector3(1.4,2.4,2.5), Color(0.35,0.22,0.12))
    for i in range(5):
        _box("Парта", Vector3(-5 + (i%2)*10,0.8,-12 + i*4), Vector3(2.4,0.25,1.2), Color(0.48,0.29,0.16))
    player = CharacterBody3D.new()
    player.position = Vector3(0,1,12)
    add_child(player)
    var col := CollisionShape3D.new()
    var capsule := CapsuleShape3D.new()
    capsule.radius = 0.35
    capsule.height = 1.8
    col.shape = capsule
    player.add_child(col)
    camera = Camera3D.new()
    camera.position = Vector3(0,0.65,0)
    camera.current = true
    player.add_child(camera)
    enemy = _make_person(Color(0.75,0.18,0.12), Vector3(0,0,-12))
    for p in [Vector3(-8,0.5,4), Vector3(8,0.5,-5), Vector3(0,0.5,-16)]:
        _pickup(p, Color(1,0.82,0.1), "key")
    for p in [Vector3(-8,0.5,-10), Vector3(8,0.5,10), Vector3(0,0.5,0)]:
        _pickup(p, Color(0.2,0.8,1), "part")
    _box("Выходная дверь", Vector3(0,1.5,-18.5), Vector3(3,3,0.3), Color(0.2,0.35,0.2))

func _box(n: String, pos: Vector3, size: Vector3, color: Color) -> void:
    var body := StaticBody3D.new()
    body.name = n
    body.position = pos
    var mesh := MeshInstance3D.new()
    var box := BoxMesh.new()
    box.size = size
    mesh.mesh = box
    var mat := StandardMaterial3D.new()
    mat.albedo_color = color
    mesh.material_override = mat
    body.add_child(mesh)
    var shape := CollisionShape3D.new()
    var bs := BoxShape3D.new()
    bs.size = size
    shape.shape = bs
    body.add_child(shape)
    add_child(body)

func _make_person(color: Color, pos: Vector3) -> Node3D:
    var n := Node3D.new()
    n.position = pos
    var mesh := MeshInstance3D.new()
    var capsule := CapsuleMesh.new()
    capsule.radius = 0.42
    capsule.height = 1.8
    mesh.mesh = capsule
    var mat := StandardMaterial3D.new()
    mat.albedo_color = color
    mesh.material_override = mat
    n.add_child(mesh)
    add_child(n)
    return n

func _pickup(pos: Vector3, color: Color, kind: String) -> void:
    var a := Area3D.new()
    a.position = pos
    a.set_meta("kind", kind)
    var mesh := MeshInstance3D.new()
    var sphere := SphereMesh.new()
    sphere.radius = 0.35
    mesh.mesh = sphere
    var mat := StandardMaterial3D.new()
    mat.albedo_color = color
    mat.emission_enabled = true
    mat.emission = color * 0.35
    mesh.material_override = mat
    a.add_child(mesh)
    var cs := CollisionShape3D.new()
    var sh := SphereShape3D.new()
    sh.radius = 1.0
    cs.shape = sh
    a.add_child(cs)
    a.body_entered.connect(func(body):
        if body == player and a.visible:
            if kind == "key":
                keys += 1
            else:
                parts += 1
            a.visible = false
            _update_status()
            message_label.text = "Предмет найден!"
    )
    add_child(a)

func _build_ui() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    layer.add_child(root)
    status_label = Label.new()
    status_label.position = Vector2(20,20)
    status_label.add_theme_font_size_override("font_size",24)
    root.add_child(status_label)
    message_label = Label.new()
    message_label.position = Vector2(20,58)
    message_label.add_theme_font_size_override("font_size",20)
    root.add_child(message_label)
    var hint := Label.new()
    hint.text = "WASD — движение • мышь — обзор • E — действие"
    hint.anchor_left = 0.5
    hint.anchor_top = 1.0
    hint.anchor_right = 0.5
    hint.anchor_bottom = 1.0
    hint.position = Vector2(-210,-45)
    hint.add_theme_font_size_override("font_size",18)
    root.add_child(hint)
    _update_status()

func _update_status() -> void:
    status_label.text = "Ключи: %d/3   Детали: %d/3" % [keys,parts]

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        yaw -= event.relative.x * LOOK_SENS
        pitch = clamp(pitch - event.relative.y * LOOK_SENS, -1.2, 1.2)
        player.rotation.y = yaw
        camera.rotation.x = pitch
    if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    if event is InputEventScreenDrag:
        yaw -= event.relative.x * LOOK_SENS
        pitch = clamp(pitch - event.relative.y * LOOK_SENS, -1.2, 1.2)
        player.rotation.y = yaw
        camera.rotation.x = pitch

func _physics_process(delta: float) -> void:
    if escaped:
        return
    var dir := Vector3.ZERO
    dir.x = Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left")
    dir.z = Input.get_action_strength("ui_down") - Input.get_action_strength("ui_up")
    if dir == Vector3.ZERO:
        var v := Input.get_vector("move_left","move_right","move_forward","move_back")
        dir = Vector3(v.x,0,v.y)
    dir = player.global_transform.basis * dir
    dir.y = 0
    if dir.length() > 0:
        dir = dir.normalized()
    player.velocity.x = dir.x * SPEED
    player.velocity.z = dir.z * SPEED
    player.velocity.y -= 20.0 * delta
    player.move_and_slide()
    if enemy and enemy.position.distance_to(player.position) > 2.2:
        enemy.position = enemy.position.move_toward(player.position, delta * 1.4)
    if enemy and enemy.position.distance_to(player.position) < 1.1:
        message_label.text = "Егор догнал тебя! Попробуй ещё раз."
        player.position = Vector3(0,1,12)
        enemy.position = Vector3(0,0,-12)
    if player.position.z < -17.5:
        if keys >= 3:
            escaped = true
            message_label.text = "Ты выбрался из школы! Теперь найди детали для транспорта."
        else:
            message_label.text = "Дверь заперта. Нужно найти 3 ключа."

func _process(_delta: float) -> void:
    if escaped and parts >= 3:
        message_label.text = "Все детали собраны! Концовка: транспорт готов к запуску."
