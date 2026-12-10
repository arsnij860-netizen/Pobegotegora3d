extends Node3D

const SPEED := 5.2
const SPRINT_SPEED := 8.6
const MOUSE_SENS := 0.0025
var player: CharacterBody3D
var camera: Camera3D
var enemy: CharacterBody3D
var enemy_patrol_points: Array[Vector3] = []
var enemy_patrol_index := 0
var enemy_hunt_enabled := false
var enemy_avoid_direction := Vector3.ZERO
var enemy_avoid_timer := 0.0
var enemy_navigation := AStar3D.new()
var enemy_path: PackedVector3Array = []
var enemy_path_index := 0
var enemy_path_timer := 0.0
var enemy_path_goal := Vector3.ZERO
var enemy_path_goal_valid := false
var enemy_search_timer := 0.0
var enemy_search_step := 0
var enemy_stuck_timer := 0.0
var enemy_previous_position := Vector3.ZERO
var enemy_recovery_cooldown := 0.0
var gym_key_item: Node3D
var enemy_active := false
var enemy_speed := 4.2
var game_started := false
var look_sensitivity := MOUSE_SENS
var sprinting := false
var crouching := false
var stamina := 100.0
var is_hidden := false
var player_capsule: CollisionShape3D
var enemy_last_seen := Vector3.ZERO
var enemy_alerted := false
var yard_door_barrier: StaticBody3D
var boards_barrier: StaticBody3D
var class_door_barrier: StaticBody3D
var gym_door_barrier: StaticBody3D
var storeroom_door_barrier: StaticBody3D
var menu_layer: CanvasLayer
var sprint_button: Button
var roof_unlocked := false
var look_delta := Vector2.ZERO
var move_axis := Vector2.ZERO
var joystick_touch := -1
var look_touch := -1
var joystick_knob: ColorRect
var inventory: Dictionary = {}
var inventory_slots: Array[String] = ["", "", "", "", ""]
var inventory_buttons: Array[Button] = []
var selected_slot := 0
var drop_button: Button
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
var interaction_message := ""
var interaction_message_timer := 0.0
var mission_step := 0
var locker_unlocked := false
var code_dialog: AcceptDialog
var code_input: LineEdit
var computer_solved := false
var storeroom_open := false
var power_on := false
var phone_charged := false
var phone_called := false
var switches_activated := 0
var secrets_found := 0
var found_secret_ids: Array[String] = []
var game_start_ticks := 0
var mission_names := [
    "Найди ключ на столе в стартовом классе",
    "Открой дверь класса и возьми ножницы со стола учителя",
    "Спустись в спортзал и разрежь баскетбольный мяч",
    "Забери ключ из мяча и открой подсобку спортзала",
    "Возьми лом и убери доски у запасного выхода",
    "Во дворе собери вертолёт или снегоуборщик"
]

func _ready() -> void:
    _build_world()
    _build_player()
    _build_enemy()
    _build_enemy_navigation()
    _build_ui()
    _show_main_menu()

func _build_world() -> void:
    # Новая двухэтажная схема: центральный коридор, помещения по обеим сторонам,
    # отдельный спортблок и лестничный холл. Геометрия создаётся один раз.
    var floor_tile := Color(0.69,0.68,0.63)
    var wall_color := Color(0.76,0.75,0.69)
    _add_box("Пол первого этажа",Vector3(0,-0.25,0),Vector3(42,0.5,46),floor_tile)
    # Второй этаж разбит на четыре плиты: в центре оставлен проём лестницы.
    _add_box("Пол второго этажа — север",Vector3(0,4.2,-11.5),Vector3(42,0.3,23),Color(0.83,0.81,0.75))
    _add_box("Пол второго этажа — юг",Vector3(0,4.2,15.0),Vector3(42,0.3,16),Color(0.83,0.81,0.75))
    _add_box("Пол второго этажа — запад у лестницы",Vector3(-12,4.2,3.5),Vector3(18,0.3,7),Color(0.83,0.81,0.75))
    _add_box("Пол второго этажа — восток у лестницы",Vector3(12,4.2,3.5),Vector3(18,0.3,7),Color(0.83,0.81,0.75))
    _add_box("Крыша школы",Vector3(0,8.45,0),Vector3(42,0.3,46),Color(0.34,0.38,0.40))
    # Наружные стены обоих этажей. Главный и запасной выходы оставлены настоящими проёмами.
    for floor_y in [0.0,4.2]:
        var cy: float = floor_y + 2.0
        _add_box("Наружная стена — запад",Vector3(-20.8,cy,0),Vector3(0.4,4.0,46),wall_color)
        _add_box("Наружная стена — восток",Vector3(20.8,cy,0),Vector3(0.4,4.0,46),wall_color)
        if floor_y == 0.0:
            _wall_z_segments("Фасад — главный вход",cy,22.8,-20.8,20.8,0.0,4.4,wall_color)
            _add_box("Задний фасад",Vector3(0,cy,-22.8),Vector3(41.6,4.0,0.4),wall_color)
        else:
            _add_box("Фасад второго этажа",Vector3(0,cy,22.8),Vector3(41.6,4.0,0.4),wall_color)
            _add_box("Задняя стена второго этажа",Vector3(0,cy,-22.8),Vector3(41.6,4.0,0.4),wall_color)
    # Центральный коридор. Стеновые участки строятся отдельно от дверных проёмов.
    _wall_x_segments("Коридор первого этажа — запад", -3.4,2.0,-22.6,22.6,[-15.0,-1.0,14.0],2.2,wall_color)
    _wall_x_segments("Коридор первого этажа — восток", 3.4,2.0,-22.6,22.6,[-15.0,-5.0,14.0],2.2,wall_color)
    _wall_x_segments("Коридор второго этажа — запад", -3.4,6.2,-22.6,22.6,[-15.0,12.0],2.5,wall_color)
    _wall_x_segments("Коридор второго этажа — восток", 3.4,6.2,-22.6,22.6,[-15.0,12.0],2.5,wall_color)
    # Перегородки между кабинетами. Двери обращены к внутренней стороне каждого крыла.
    for floor_y in [0.0,4.2]:
        var cy: float = floor_y + 2.0
        _wall_z_segments("Западное крыло — северная перегородка",cy,-9.0,-20.6,-3.55,-5.0,1.9,wall_color)
        _wall_z_segments("Западное крыло — южная перегородка",cy,8.0,-20.6,-3.55,-8.0,2.1,wall_color)
        _wall_z_segments("Восточное крыло — северная перегородка",cy,-9.0,3.55,20.6,5.0,1.9,wall_color)
        _wall_z_segments("Восточное крыло — южная перегородка",cy,8.0,3.55,20.6,5.0,2.1,wall_color)
    # Спортзал отделён от коридора настоящей стеной с дверным проёмом.
    _wall_z_segments("Спортзал — северная стена",2.0,8.0,-20.6,-3.55,-8.0,2.1,wall_color)
    # Подсобка примыкает к спортзалу с западной стороны. Дверь открывается в спортзал.
    _wall_z_piece("Подсобка спортзала — задняя стена",2.0,18.3,-20.55,-12.0,wall_color)
    _wall_z_piece("Подсобка спортзала — боковая стена",2.0,8.8,-20.55,-12.0,wall_color)
    _wall_x_segments("Подсобка спортзала — дверная стена",-12.0,2.0,8.8,18.3,[13.4],1.9,wall_color)
    _detail_box("Пол подсобки — резиновое покрытие",Vector3(-16.25,0.018,13.55),Vector3(8.35,0.025,9.15),Color(0.39,0.42,0.40))
    _solid_detail_box("Подсобка — металлический стеллаж",Vector3(-18.7,1.25,10.8),Vector3(0.65,2.5,3.8),Color(0.30,0.36,0.38),0.35)
    _solid_detail_box("Подсобка — шкаф инвентаря",Vector3(-14.3,1.1,16.9),Vector3(2.6,2.2,0.65),Color(0.38,0.28,0.19))
    _solid_detail_box("Подсобка — коробки",Vector3(-17.2,0.42,16.2),Vector3(1.0,0.8,0.9),Color(0.55,0.39,0.24))
    _solid_detail_box("Подсобка — баскетбольные мячи",Vector3(-15.0,0.48,10.4),Vector3(0.9,0.9,0.9),Color(0.77,0.31,0.08))
    storeroom_door_barrier = _add_box("Дверь подсобки спортзала",Vector3(-12.0,1.5,13.4),Vector3(0.18,3.0,1.9),Color(0.34,0.23,0.15))
    # Спортзал — отдельное помещение с широким дверным проёмом.
    gym_door_barrier = null # Спортзал открыт: игрок может сразу войти после выхода из класса.
    class_door_barrier = _add_box("Запертая дверь стартового класса",Vector3(3.8,6.2,-15.0),Vector3(0.18,3.5,2.5),Color(0.30,0.20,0.13))
    _detail_box("Окошко двери класса",Vector3(3.68,6.75,-15.0),Vector3(0.035,0.9,1.05),Color(0.22,0.39,0.49),0.08)
    _detail_box("Ручка двери класса",Vector3(3.58,6.15,-16.0),Vector3(0.07,0.16,0.12),Color(0.78,0.66,0.38),0.4)
    yard_door_barrier = _add_box("Запертая дверь во двор",Vector3(0,2.0,22.72),Vector3(4.4,3.7,0.16),Color(0.25,0.32,0.38))
    boards_barrier = _add_box("Старый проход без досок",Vector3(0,1.0,19.5),Vector3(0.1,0.1,0.1),Color(0.38,0.22,0.12))
    # Реальная лестница с непрерывной наклонной коллизией и видимыми ступенями.
    var stair_body := StaticBody3D.new()
    stair_body.name = "Лестница — несущий наклонный марш"
    stair_body.position = Vector3(0,2.05,3.5)
    stair_body.rotation.x = 0.54
    var stair_mesh := MeshInstance3D.new()
    var stair_box := BoxMesh.new()
    stair_box.size = Vector3(3.35,0.28,8.4)
    stair_mesh.mesh = stair_box
    stair_mesh.material_override = _make_material(Color(0.56,0.52,0.45),0.9)
    stair_body.add_child(stair_mesh)
    var stair_collision := CollisionShape3D.new()
    var stair_shape := BoxShape3D.new()
    stair_shape.size = Vector3(3.35,0.28,8.4)
    stair_collision.shape = stair_shape
    stair_body.add_child(stair_collision)
    add_child(stair_body)
    for i in range(15):
        var step_z := 6.55-float(i)*0.43
        var step_y := 0.20+float(i)*0.28
        _detail_box("Ступень лестницы",Vector3(0,step_y,step_z),Vector3(3.25,0.055,0.20),Color(0.73,0.69,0.61),0.025)
    for side in [-1.0,1.0]:
        _solid_detail_box("Лестница — ограждение",Vector3(side*1.82,2.15,3.5),Vector3(0.10,3.9,8.2),Color(0.22,0.28,0.29),0.18)
        _solid_detail_box("Лестница — поручень",Vector3(side*1.82,3.0,3.5),Vector3(0.16,0.14,8.2),Color(0.42,0.29,0.18),0.2)
    # Оформление стен: панели, обои и плинтусы добавляются только на целые участки,
    # поэтому отделка физически не заходит на дверные проёмы.
    _build_clean_wall_details()
    _build_restroom_details()
    _build_gym_details()
    for row in range(3):
        for col in range(2):
            _build_school_desk("Кабинет 21 — парта",13.0+float(col)*4.0,-20.0+float(row)*2.65,4.35)
    # Окна и рамы на внешних фасадах.
    for z in [-17.0,-9.0,-1.0,7.0,15.0]:
        _detail_box("Окно первого этажа — стекло",Vector3(-20.57,2.45,z),Vector3(0.035,1.75,3.5),Color(0.25,0.46,0.58),0.04)
        _detail_box("Окно первого этажа — рама",Vector3(-20.48,2.45,z),Vector3(0.07,1.92,3.68),Color(0.88,0.89,0.85),0.04)
        _detail_box("Окно второго этажа — стекло",Vector3(20.57,6.65,z),Vector3(0.035,1.75,3.5),Color(0.25,0.46,0.58),0.04)
        _detail_box("Окно второго этажа — рама",Vector3(20.48,6.65,z),Vector3(0.07,1.92,3.68),Color(0.88,0.89,0.85),0.04)
    # Светильники, вывески и классные доски.
    for floor_y in [0.0,4.2]:
        for z in [-18.0,-10.0,-2.0,10.0,18.0]:
            _detail_box("Потолочный светильник",Vector3(0,floor_y+3.82,z),Vector3(2.2,0.06,0.72),Color(0.95,0.95,0.88),0.04)
    _detail_box("Табличка — кабинет 21",Vector3(3.58,7.2,-18.0),Vector3(0.05,0.42,1.4),Color(0.72,0.59,0.34),0.04)
    _detail_box("Доска — кабинет 21",Vector3(10.0,6.8,-21.95),Vector3(5.2,1.4,0.08),Color(0.06,0.17,0.15),0.05)
    _detail_box("Доска — компьютерный кабинет",Vector3(15.0,6.8,8.05),Vector3(5.0,1.35,0.08),Color(0.06,0.17,0.15),0.05)
    _detail_box("Доска — кабинет труда",Vector3(-15.0,2.7,-7.95),Vector3(5.0,1.3,0.08),Color(0.06,0.17,0.15),0.05)
    _detail_box("Табличка — столовая",Vector3(3.58,2.8,-5.0),Vector3(0.05,0.42,1.5),Color(0.72,0.59,0.34),0.04)
    # Уличная территория и все существующие квестовые объекты.
    _add_box("Двор",Vector3(0,-0.55,31),Vector3(42,0.4,18),Color(0.22,0.28,0.22))
    _build_vase_model(Vector3(16,4.35,-18))
    _add_item("Баскетбольный мяч",Vector3(-9,0.55,12),"basketball",Color(0.85,0.31,0.08))
    _add_item("Ключ от класса",Vector3(10,4.92,-18),"key_class",Color(1,0.82,0.12))
    _add_item("Ключ из вазы",Vector3(16,4.95,-18),"key_vase",Color(1,0.82,0.12))
    _add_item("Ножницы",Vector3(15,5.08,16),"scissors",Color(0.72,0.78,0.82))
    _add_item("Ключ спортзала",Vector3(-9,0.55,12),"key_gym",Color(1,0.82,0.12))
    gym_key_item = world_items.back()
    gym_key_item.visible = false
    gym_key_item.set_meta("taken",true)
    _add_item("Лопасти вертолёта",Vector3(-12,5.6,28),"heli_blades",Color(0.7,0.72,0.75))
    _add_item("Ключ вертолёта",Vector3(-8,5.5,30),"heli_key",Color(1,0.82,0.12))
    _add_item("Колёса снегоуборщика",Vector3(8,0.5,28),"snow_wheels",Color(0.16,0.16,0.17))
    _add_item("Двигатель",Vector3(12,0.6,28),"snow_engine",Color(0.48,0.5,0.52))
    _add_item("Ключ снегоуборщика",Vector3(10,0.5,32),"snow_key",Color(1,0.82,0.12))
    _add_item("Лом из шкафчика",Vector3(-17,0.65,-1),"crowbar",Color(0.48,0.52,0.56))
    _add_item("Доски на проходе",Vector3(0,1.3,18.4),"boards",Color(0.48,0.29,0.16))
    _add_item("Ключ в кустах",Vector3(13.2,0.45,32.2),"key_bush",Color(1,0.82,0.12))
    _add_item("Ключ на крыше",Vector3(-9,5.5,31.5),"key_roof",Color(1,0.82,0.12))
    _add_item("Ключ комнаты",Vector3(-16.2,0.55,14.8),"exit_key",Color(1,0.82,0.12))
    _build_car_model(Vector3(-5.0,0.0,37.0))
    _build_roof_access()
    _build_bushes()
    _build_snowy_street()
    _build_campaign_map()
    _configure_campaign_items()


func _wall_x_segments(n: String,x: float,center_y: float,z_min: float,z_max: float,gaps: Array,gap_width: float,c: Color) -> void:
    var cursor := z_min
    for gap in gaps:
        var g := float(gap)
        var start := g-gap_width*0.5
        if start > cursor+0.08:
            _wall_x_piece(n,x,center_y,cursor,start,c)
        _door_frame_x(x,center_y,g,gap_width)
        cursor = g+gap_width*0.5
    if z_max > cursor+0.08:
        _wall_x_piece(n,x,center_y,cursor,z_max,c)


func _wall_x_piece(n: String,x: float,center_y: float,z_start: float,z_end: float,c: Color) -> void:
    var length := z_end-z_start
    if length <= 0.08:
        return
    _add_box(n,Vector3(x,center_y,(z_start+z_end)*0.5),Vector3(0.28,4.0,length),c)
    for side in [-1.0,1.0]:
        var face_x: float = x+side*0.151
        _detail_box("Обои — "+n,Vector3(face_x,center_y+0.88,(z_start+z_end)*0.5),Vector3(0.025,2.18,maxf(0.05,length-0.04)),Color(0.88,0.85,0.77))
        _detail_box("Нижняя панель — "+n,Vector3(face_x,center_y-1.18,(z_start+z_end)*0.5),Vector3(0.035,1.45,maxf(0.05,length-0.04)),Color(0.31,0.45,0.45))
        _detail_box("Плинтус — "+n,Vector3(face_x,center_y-1.88,(z_start+z_end)*0.5),Vector3(0.05,0.16,maxf(0.05,length-0.04)),Color(0.22,0.29,0.30))
        _detail_box("Молдинг — "+n,Vector3(face_x,center_y-0.42,(z_start+z_end)*0.5),Vector3(0.05,0.08,maxf(0.05,length-0.04)),Color(0.72,0.61,0.42))


func _door_frame_x(x: float,center_y: float,z: float,width: float) -> void:
    var trim := Color(0.25,0.29,0.29)
    for dz in [-width*0.5,width*0.5]:
        _detail_box("Дверная коробка — стойка",Vector3(x,center_y,z+dz),Vector3(0.36,3.55,0.14),trim,0.025)
    _detail_box("Дверная коробка — верх",Vector3(x,center_y+1.78,z),Vector3(0.36,0.14,width+0.14),Color(0.55,0.39,0.23),0.025)


func _wall_z_segments(n: String,center_y: float,z: float,x_min: float,x_max: float,gap_x: float,gap_width: float,c: Color) -> void:
    var start := gap_x-gap_width*0.5
    var finish := gap_x+gap_width*0.5
    if start > x_min+0.08:
        _wall_z_piece(n,center_y,z,x_min,start,c)
    if finish < x_max-0.08:
        _wall_z_piece(n,center_y,z,finish,x_max,c)
    _door_frame_z(z,center_y,gap_x,gap_width)


func _wall_z_piece(n: String,center_y: float,z: float,x_start: float,x_end: float,c: Color) -> void:
    var length := x_end-x_start
    if length <= 0.08:
        return
    _add_box(n,Vector3((x_start+x_end)*0.5,center_y,z),Vector3(length,4.0,0.28),c)
    for side in [-1.0,1.0]:
        var face_z: float = z+side*0.151
        _detail_box("Обои — "+n,Vector3((x_start+x_end)*0.5,center_y+0.88,face_z),Vector3(maxf(0.05,length-0.04),2.18,0.025),Color(0.88,0.85,0.77))
        _detail_box("Нижняя панель — "+n,Vector3((x_start+x_end)*0.5,center_y-1.18,face_z),Vector3(maxf(0.05,length-0.04),1.45,0.035),Color(0.31,0.45,0.45))
        _detail_box("Плинтус — "+n,Vector3((x_start+x_end)*0.5,center_y-1.88,face_z),Vector3(maxf(0.05,length-0.04),0.16,0.05),Color(0.22,0.29,0.30))


func _door_frame_z(z: float,center_y: float,x: float,width: float) -> void:
    var trim := Color(0.25,0.29,0.29)
    for dx in [-width*0.5,width*0.5]:
        _detail_box("Дверная коробка — стойка",Vector3(x+dx,center_y,z),Vector3(0.14,3.55,0.36),trim,0.025)
    _detail_box("Дверная коробка — верх",Vector3(x,center_y+1.78,z),Vector3(width+0.14,0.14,0.36),Color(0.55,0.39,0.23),0.025)


func _build_restroom_details() -> void:
    # Первый этаж: отдельный санитарный блок, отделённый от медкабинета.
    _wall_x_segments("Туалет — перегородка к медкабинету",11.5,2.0,-22.4,-9.2,[-15.0],1.8,Color(0.76,0.75,0.69))
    var partition_color := Color(0.80,0.82,0.80)
    var ceramic := Color(0.86,0.87,0.83)
    for i in range(3):
        var stall_z: float = -20.0+float(i)*3.2
        _solid_detail_box("Туалет — боковая перегородка",Vector3(8.8,1.05,stall_z),Vector3(2.8,2.1,0.10),partition_color,0.025)
        _solid_detail_box("Туалет — дверца кабинки",Vector3(7.5,0.95,stall_z+1.35),Vector3(0.10,1.9,1.0),Color(0.70,0.74,0.72),0.025)
        _solid_detail_box("Туалет — бачок",Vector3(5.3,0.85,stall_z),Vector3(0.48,0.72,0.34),ceramic,0.08)
        _solid_detail_box("Туалет — основание",Vector3(5.3,0.22,stall_z+0.42),Vector3(0.52,0.34,0.72),ceramic,0.12)
    for z in [-19.0,-15.5,-12.0]:
        _solid_detail_box("Туалет — раковина",Vector3(10.3,0.88,z),Vector3(0.72,0.18,0.62),ceramic,0.08)
        _detail_box("Туалет — зеркало",Vector3(10.72,2.05,z),Vector3(0.035,1.15,0.72),Color(0.38,0.55,0.61),0.03)
    _detail_box("Туалет — указатель",Vector3(3.58,2.85,-15.0),Vector3(0.05,0.38,1.0),Color(0.22,0.43,0.36),0.03)


func _build_gym_details() -> void:
    # Спортзал: разметка площадки, щит, кольцо, скамья и стойка для инвентаря.
    var court_line := Color(0.92,0.88,0.72)
    for x in [-11.2,-4.0]:
        _detail_box("Спортзал — боковая линия",Vector3(x,0.025,15.5),Vector3(0.055,0.025,13.2),court_line)
    for z in [8.9,22.1]:
        _detail_box("Спортзал — лицевая линия",Vector3(-7.6,0.025,z),Vector3(7.2,0.025,0.055),court_line)
    _detail_box("Спортзал — центральная линия",Vector3(-7.6,0.026,15.5),Vector3(7.2,0.025,0.055),court_line)
    _detail_box("Спортзал — центральный круг",Vector3(-7.6,0.03,15.5),Vector3(2.2,0.025,2.2),Color(0.25,0.42,0.48))
    _detail_box("Спортзал — щит баскетбольной корзины",Vector3(-4.15,3.15,15.5),Vector3(0.12,1.05,1.75),Color(0.88,0.9,0.86))
    _detail_box("Спортзал — разметка щита",Vector3(-4.075,3.12,15.5),Vector3(0.025,0.48,0.72),Color(0.78,0.24,0.12))
    _detail_box("Спортзал — баскетбольное кольцо",Vector3(-3.85,2.72,15.5),Vector3(0.62,0.06,0.62),Color(0.85,0.3,0.08),0.35)
    _detail_box("Спортзал — стойка корзины",Vector3(-4.35,2.65,15.5),Vector3(0.12,1.1,0.12),Color(0.2,0.22,0.23),0.4)
    _solid_detail_box("Спортзал — скамья",Vector3(-6.0,0.48,20.8),Vector3(3.2,0.9,0.55),Color(0.42,0.28,0.18))
    _solid_detail_box("Спортзал — стойка для мячей",Vector3(-10.8,1.0,20.2),Vector3(0.55,1.8,1.8),Color(0.22,0.29,0.31),0.35)
    _detail_box("Табличка СПОРТЗАЛ",Vector3(-8.0,3.35,8.0),Vector3(2.0,0.45,0.06),Color(0.18,0.35,0.39))

func _build_clean_wall_details() -> void:
    # Smooth, continuous floor and ceiling edges; the corridor remains uncluttered.
    for floor_y in [0.0,4.2]:
        for z in [-18.0,-10.0,-2.0,10.0,18.0]:
            _detail_box("Потолочная панель — свет",Vector3(-12.0,floor_y+3.9,z),Vector3(2.2,0.05,0.72),Color(0.95,0.95,0.89),0.03)
            _detail_box("Потолочная панель — свет",Vector3(12.0,floor_y+3.9,z),Vector3(2.2,0.05,0.72),Color(0.95,0.95,0.89),0.03)
func _configure_campaign_items() -> void:
    if is_instance_valid(boards_barrier):
        boards_barrier.queue_free()
    for child in get_children():
        if child.name in ["Вертолёт-площадка","Снегоуборщик-площадка","Корпус вертолёта","Кабина вертолёта","Хвост вертолёта","Ротор","Корпус снегоуборщика","Кабина снегоуборщика"]:
            child.queue_free()
    # Оставляем только предметы, которые действительно нужны для побега.
    for item in world_items:
        if not is_instance_valid(item):
            continue
        var item_id := str(item.get_meta("item_id",""))
        if item_id in ["key_vase","key_cabinet","locker_control","battery","screwdriver","phone","charger","switch_a","switch_b","switch_c","bus_stop","dead_end","key_bush","key_roof","exit_key","computer_terminal"]:
            item.visible = false
            item.set_meta("taken",true)
        elif item_id == "key_class":
            item.position = Vector3(8.5,4.95,-19.0)
            item.visible = true
            item.set_meta("taken",false)
        elif item_id == "scissors":
            item.position = Vector3(10.0,5.05,-18.5)
            item.visible = true
            item.set_meta("taken",false)
        elif item_id == "basketball":
            item.position = Vector3(-9.0,0.55,12.0)
            item.visible = true
            item.set_meta("taken",false)
        elif item_id == "key_gym":
            item.position = Vector3(-9.0,0.55,12.0)
            item.visible = false
            item.set_meta("taken",true)
            gym_key_item = item
        elif item_id == "crowbar":
            item.position = Vector3(-17.0,0.72,14.7)
            item.visible = false
            item.set_meta("taken",true)
        elif item_id == "boards":
            item.position = Vector3(0.0,1.25,18.4)
            item.visible = true
            item.set_meta("taken",false)
        elif item_id == "heli_blades":
            item.position = Vector3(-12.0,5.6,28.0)
            item.visible = true
            item.set_meta("taken",false)
        elif item_id == "heli_key":
            item.position = Vector3(-8.0,5.5,30.0)
            item.visible = true
            item.set_meta("taken",false)
        elif item_id == "snow_wheels":
            item.position = Vector3(8.0,0.5,28.0)
            item.visible = true
            item.set_meta("taken",false)
        elif item_id == "snow_engine":
            item.position = Vector3(12.0,0.6,28.0)
            item.visible = true
            item.set_meta("taken",false)
        elif item_id == "snow_key":
            item.position = Vector3(10.0,0.5,32.0)
            item.visible = true
            item.set_meta("taken",false)
    _add_item("Дверь подсобки спортзала",Vector3(-11.45,0.75,13.4),"storeroom_door",Color(0.42,0.25,0.13))
    _add_item("Запустить вертолёт",Vector3(-10.0,5.5,33.0),"heli_exit",Color(0.2,0.65,0.8))
    _add_item("Запустить снегоуборщик",Vector3(10.0,0.6,34.0),"snow_exit",Color(0.25,0.55,0.32))
    # Физические доски действительно перекрывают запасной выход.
    boards_barrier = _add_box("Перекрывающие выход доски",Vector3(0.0,1.3,19.5),Vector3(4.0,2.6,0.22),Color(0.42,0.25,0.13))
    var secret_positions := [Vector3(7.5,4.55,-19.0),Vector3(-17.0,4.65,-4.0),Vector3(15.0,4.65,14.0),Vector3(-15.0,0.55,15.0),Vector3(17.0,0.55,-5.0),Vector3(42.0,0.55,86.0),Vector3(62.0,0.55,70.0),Vector3(-15.0,4.55,11.0),Vector3(12.0,0.55,-4.0),Vector3(16.0,4.55,-18.0),Vector3(44.0,0.55,86.0),Vector3(59.0,0.55,70.0)]
    secret_positions.shuffle()
    for i in range(7):
        _add_item("Секрет %d" % (i+1),secret_positions[i],"secret_%d" % (i+1),Color(0.92,0.62,0.2))

func _build_campaign_map() -> void:
    var wood := Color(0.42,0.27,0.17)
    var green := Color(0.28,0.42,0.39)
    _solid_detail_box("Столовая — раздаточная стойка",Vector3(16.0,0.82,-5.2),Vector3(5.2,0.16,1.0),wood)
    for i in range(5):
        _solid_detail_box("Столовая — стол",Vector3(13.0+float(i%2)*5.0,0.78,-1.0+float(i/2)*2.1),Vector3(2.4,0.14,1.1),wood)
        _solid_detail_box("Столовая — скамья",Vector3(13.0+float(i%2)*5.0,0.42,0.0+float(i/2)*2.1),Vector3(2.0,0.12,0.35),green)
    _solid_detail_box("Кабинет труда — верстак",Vector3(-15.0,0.82,-0.5),Vector3(4.0,0.16,1.2),wood)
    _solid_detail_box("Кабинет труда — инструментальный шкаф",Vector3(-18.5,1.2,2.0),Vector3(0.8,2.4,1.2),green)
    _solid_detail_box("Раздевалка — шкафчики",Vector3(-17.5,1.2,-15.5),Vector3(5.0,2.4,0.55),Color(0.28,0.39,0.43))
    _solid_detail_box("Медкабинет — кушетка",Vector3(16.0,0.55,-15.0),Vector3(2.2,0.22,0.9),Color(0.82,0.84,0.82))
    _solid_detail_box("Медкабинет — шкаф",Vector3(19.0,1.2,-17.0),Vector3(0.65,2.4,1.0),Color(0.86,0.87,0.82))
    _solid_detail_box("Библиотека — книжный стеллаж",Vector3(-18.0,5.55,7.0),Vector3(0.55,2.4,6.5),wood)
    _solid_detail_box("Библиотека — стол для чтения",Vector3(-15.0,4.95,12.0),Vector3(3.2,0.16,1.4),wood)
    for i in range(4):
        _detail_box("Корешки книг",Vector3(-17.68,5.1+float(i)*0.45,5.0),Vector3(0.08,0.34,4.8),[Color(0.46,0.18,0.12),Color(0.18,0.31,0.42),Color(0.44,0.39,0.2),Color(0.22,0.37,0.29)][i])
    _solid_detail_box("Учительская — большой стол",Vector3(15.0,4.95,12.0),Vector3(4.5,0.16,1.5),wood)
    _solid_detail_box("Кабинет №21 — стол учителя",Vector3(10.0,4.75,-18.5),Vector3(2.4,0.16,1.0),wood)
    _solid_detail_box("Кабинет №21 — тумба стола",Vector3(10.0,4.4,-18.5),Vector3(0.75,0.72,0.85),Color(0.30,0.19,0.12))
    _solid_detail_box("Компьютерный кабинет — стол",Vector3(15.0,4.9,10.0),Vector3(5.0,0.16,1.1),wood)
    for x in [13.5,16.5]:
        _solid_detail_box("Компьютерный кабинет — системный блок",Vector3(x,4.55,10.0),Vector3(0.38,0.65,0.48),Color(0.16,0.18,0.2))
        _detail_box("Компьютерный кабинет — монитор",Vector3(x,5.45,9.8),Vector3(0.9,0.7,0.12),Color(0.12,0.2,0.25))
    _solid_detail_box("Учительская — стол с ящиками",Vector3(15.0,4.85,16.0),Vector3(2.8,0.16,1.0),wood)
    _solid_detail_box("Музыкальный класс — пианино",Vector3(15.0,4.9,4.0),Vector3(3.2,1.0,0.9),Color(0.12,0.13,0.15),0.2)
    _solid_detail_box("Музыкальный класс — шкаф нот",Vector3(19.0,5.5,7.0),Vector3(0.65,2.3,1.4),wood)
    _solid_detail_box("Гараж — левая стена",Vector3(33.0,2.5,84.0),Vector3(0.3,5.0,9.0),Color(0.42,0.45,0.47))
    _solid_detail_box("Гараж — правая стена",Vector3(45.0,2.5,84.0),Vector3(0.3,5.0,9.0),Color(0.42,0.45,0.47))
    _solid_detail_box("Гараж — задняя стена",Vector3(39.0,2.5,88.5),Vector3(12.0,5.0,0.3),Color(0.42,0.45,0.47))
    _solid_detail_box("Гараж — крыша",Vector3(39.0,5.1,84.0),Vector3(12.4,0.2,9.4),Color(0.2,0.23,0.26))
    _detail_box("Гараж — номер",Vector3(39.0,3.8,79.32),Vector3(1.8,0.5,0.05),Color(0.92,0.88,0.74))
    _solid_detail_box("Гараж — верстак",Vector3(42.0,0.8,85.0),Vector3(3.0,0.16,0.8),wood)
    _solid_detail_box("Гараж — электрический щит",Vector3(43.0,1.7,80.0),Vector3(0.75,1.1,0.18),Color(0.2,0.25,0.28))
    _solid_detail_box("Автобусная остановка — навес",Vector3(61.0,2.7,66.0),Vector3(6.5,0.18,2.8),Color(0.18,0.27,0.31),0.25)
    for x in [58.0,64.0]:
        _solid_detail_box("Автобусная остановка — стойка",Vector3(x,1.35,66.0),Vector3(0.12,2.7,0.12),Color(0.18,0.22,0.24),0.4)
    _solid_detail_box("Автобусная остановка — скамейка",Vector3(61.0,0.65,66.8),Vector3(3.2,0.14,0.55),wood)
    _solid_detail_box("Автобус — кузов",Vector3(72.0,1.35,66.0),Vector3(10.0,2.4,3.0),Color(0.72,0.76,0.72),0.15)
    _solid_detail_box("Автобус — крыша",Vector3(72.0,2.65,66.0),Vector3(9.8,0.18,2.9),Color(0.72,0.76,0.72),0.15)
    for x in [68.5,71.0,73.5,76.0]:
        _detail_box("Автобус — окно",Vector3(x,2.0,64.45),Vector3(1.9,1.0,0.05),Color(0.16,0.30,0.38),0.15)
    for x in [68.5,75.5]:
        var bus_wheel := _detail_cylinder("Автобус — колесо",Vector3(x,0.55,64.4),0.48,0.24,Color(0.04,0.05,0.06),0.1,20)
        bus_wheel.rotation.x = PI*0.5
    _detail_box("Подсобка — дверь",Vector3(0.0,1.55,17.0),Vector3(2.0,3.1,0.08),Color(0.34,0.21,0.12))
    _solid_detail_box("Тупик — стена",Vector3(-61.0,2.2,91.0),Vector3(10.0,4.4,0.35),Color(0.78,0.76,0.69))
    for x in [35.0,52.0,70.0]:
        _solid_detail_box("Уличный фонарь у остановки",Vector3(x,4.0,58.0),Vector3(0.14,8.0,0.14),Color(0.22,0.25,0.27),0.5)
        _detail_box("Фонарь — тёплый свет",Vector3(x+0.45,7.8,58.0),Vector3(0.85,0.16,0.3),Color(0.95,0.78,0.48),0.3)


func _build_reworked_school_map() -> void:
    # Reworked school circulation: clear central routes, visible classroom entries,
    # durable wall finishes, daylight, notice boards and practical school furniture.
    var cream := Color(0.88,0.85,0.77)
    var lower := Color(0.34,0.47,0.47)
    var wood := Color(0.46,0.29,0.17)
    var dark_wood := Color(0.25,0.17,0.12)
    var metal := Color(0.25,0.29,0.31)
    var board := Color(0.055,0.16,0.15)
    var glass := Color(0.26,0.47,0.59)
    # Continuous visual route markings on both floors; keep the centre free of props.
    for floor_y in [0.02,4.37]:
        _detail_box("Коридор — центральная полоса",Vector3(0,floor_y,0),Vector3(5.8,0.025,42.0),Color(0.77,0.74,0.67),0.02)
        for z in range(-20,21,4):
            _detail_box("Коридор — поперечный шов плитки",Vector3(0,floor_y+0.016,float(z)),Vector3(5.8,0.012,0.025),Color(0.48,0.48,0.44))
        for z in [-18.0,-10.0,-2.0,6.0,14.0]:
            _detail_box("Потолочный светильник коридора",Vector3(0,floor_y+3.82,z),Vector3(2.4,0.055,0.72),Color(0.94,0.95,0.89),0.04)
        for side in [-1.0,1.0]:
            _detail_box("Коридор — нижняя стеновая панель",Vector3(side*3.62,floor_y+0.82,0),Vector3(0.035,1.42,41.0),lower)
            _detail_box("Коридор — верхняя отделка",Vector3(side*3.60,floor_y+1.58,0),Vector3(0.07,0.09,41.0),Color(0.72,0.61,0.43))
            for z in [-16.0,-4.0,8.0,18.0]:
                _detail_box("Коридор — информационный стенд",Vector3(side*3.54,floor_y+2.35,z),Vector3(0.08,1.35,2.4),wood,0.04)
                _detail_box("Коридор — листы объявлений",Vector3(side*3.48,floor_y+2.36,z),Vector3(0.025,1.12,2.12),Color(0.88,0.86,0.78))
    # Two real classroom interiors on the second floor, with a proper teacher zone.
    _build_school_classroom("Кабинет 203",Vector3(-15.0,4.35,10.0),board,wood,dark_wood,glass)
    _build_school_classroom("Кабинет 204",Vector3(15.0,4.35,10.0),board,wood,dark_wood,glass)
    # Upgrade the existing first-floor physics room with lab benches and storage.
    _solid_detail_box("Физика — шкаф для оборудования",Vector3(14.6,1.25,1.2),Vector3(1.0,2.5,0.72),dark_wood,0.12)
    _solid_detail_box("Физика — лабораторный стол",Vector3(7.5,0.92,4.7),Vector3(5.2,0.16,1.05),wood,0.08)
    for dx in [-2.2,2.2]:
        _solid_detail_box("Физика — ножка лабораторного стола",Vector3(7.5+dx,0.45,4.7),Vector3(0.1,0.9,0.1),metal,0.25)
    _detail_box("Физика — настенный плакат",Vector3(15.72,2.6,-2.0),Vector3(0.04,1.5,2.0),Color(0.78,0.83,0.76))
    _detail_box("Физика — схема на плакате",Vector3(15.68,2.6,-2.0),Vector3(0.025,1.18,1.65),Color(0.92,0.91,0.82))
    # Gym receives real sports-hall details without blocking the playing area.
    _solid_detail_box("Спортзал — скамья у стены",Vector3(-15.0,0.58,16.3),Vector3(5.2,0.16,0.55),wood)
    for x in [-17.2,-12.8]:
        _solid_detail_box("Спортзал — ножка скамьи",Vector3(x,0.29,16.3),Vector3(0.12,0.56,0.12),metal,0.25)
    _detail_box("Спортзал — табло",Vector3(-8.0,3.55,7.72),Vector3(2.0,0.8,0.12),Color(0.08,0.12,0.14))
    _detail_box("Спортзал — экран табло",Vector3(-8.0,3.56,7.64),Vector3(1.65,0.48,0.035),Color(0.22,0.38,0.31))
    # Main entrance and staircase wayfinding.
    _detail_box("Указатель — 1 этаж",Vector3(3.35,2.8,5.7),Vector3(0.06,0.48,1.8),Color(0.12,0.25,0.29))
    _detail_box("Указатель — 2 этаж",Vector3(-3.35,6.75,5.7),Vector3(0.06,0.48,1.8),Color(0.12,0.25,0.29))
    # Drinking fountain, radiator covers and wall clock add everyday school detail.
    _solid_detail_box("Коридор — питьевой фонтанчик",Vector3(-3.18,0.72,-6.0),Vector3(0.34,0.72,0.72),Color(0.55,0.61,0.62),0.28)
    _solid_detail_box("Коридор — радиатор",Vector3(-20.0,0.72,-7.0),Vector3(0.42,0.72,3.4),Color(0.76,0.77,0.73),0.18)
    _detail_box("Коридор — настенные часы",Vector3(3.48,3.15,-19.0),Vector3(0.06,0.72,0.72),Color(0.93,0.91,0.82),0.35)


func _build_school_classroom(room_name: String, center: Vector3, board_color: Color, wood_color: Color, cabinet_color: Color, glass_color: Color) -> void:
    var floor_y: float = center.y
    # Board and teacher's desk at the front of the room.
    _solid_detail_box(room_name+" — классная доска",Vector3(center.x,floor_y+2.65,center.z-7.55),Vector3(5.2,1.45,0.12),board_color,0.04)
    _solid_detail_box(room_name+" — рамка доски",Vector3(center.x,floor_y+2.65,center.z-7.64),Vector3(5.38,1.62,0.08),Color(0.48,0.34,0.20),0.04)
    _solid_detail_box(room_name+" — стол учителя",Vector3(center.x,floor_y+0.82,center.z-5.45),Vector3(2.6,0.16,1.05),wood_color,0.06)
    for dx in [-1.12,1.12]:
        for dz in [-0.38,0.38]:
            _solid_detail_box(room_name+" — ножка учительского стола",Vector3(center.x+dx,floor_y+0.42,center.z-5.45+dz),Vector3(0.09,0.82,0.09),cabinet_color,0.2)
    # Eight desks in two columns, leaving a broad aisle to the door.
    for row in range(4):
        for col in range(2):
            var desk_x: float = center.x-2.0+float(col)*4.0
            var desk_z: float = center.z-3.1+float(row)*2.65
            _build_school_desk(room_name+" — парта",desk_x,desk_z,floor_y)
    # Storage cabinet and open shelves at the rear corner.
    _solid_detail_box(room_name+" — шкаф",Vector3(center.x+4.25,floor_y+1.15,center.z+6.4),Vector3(0.85,2.3,1.25),cabinet_color,0.08)
    for shelf in range(3):
        _detail_box(room_name+" — полка шкафа",Vector3(center.x+3.78,floor_y+0.55+float(shelf)*0.62,center.z+6.4),Vector3(0.06,0.07,1.12),wood_color)
    # Exterior windows with deep sills and simple radiators.
    var outer_x: float = center.x+5.25 if center.x > 0.0 else center.x-5.25
    _detail_box(room_name+" — окно",Vector3(outer_x,floor_y+2.45,center.z+2.0),Vector3(0.05,1.75,3.2),glass_color)
    for dz in [-1.62,0.0,1.62]:
        _detail_box(room_name+" — оконная рама",Vector3(outer_x+(-0.06 if center.x > 0.0 else 0.06),floor_y+2.45,center.z+2.0+dz),Vector3(0.12,1.9,0.10),Color(0.87,0.88,0.84))
    _solid_detail_box(room_name+" — радиатор",Vector3(outer_x+(-0.42 if center.x > 0.0 else 0.42),floor_y+0.62,center.z+2.0),Vector3(0.28,0.62,2.8),Color(0.76,0.77,0.73),0.12)
    # Classroom identification plate by the corridor doorway.
    _detail_box(room_name+" — табличка",Vector3(center.x-5.05,floor_y+2.75,center.z),Vector3(0.06,0.48,1.5),Color(0.70,0.58,0.35),0.04)
    _detail_box(room_name+" — потолочный светильник",Vector3(center.x,floor_y+3.78,center.z+1.0),Vector3(2.0,0.055,0.72),Color(0.94,0.95,0.9),0.04)


func _build_snowy_street() -> void:
    # Snow-covered school surroundings and a quiet village street based on the photo references.
    var snow := Color(0.82,0.87,0.91)
    var packed_snow := Color(0.65,0.71,0.76)
    var asphalt := Color(0.19,0.23,0.27)
    var curb := Color(0.48,0.52,0.55)
    var brick := Color(0.72,0.66,0.55)
    var pale_brick := Color(0.82,0.79,0.71)
    var dark_roof := Color(0.18,0.23,0.27)
    var fence := Color(0.12,0.22,0.25)
    # Continuous snowy ground joins the existing school yard to the street.
    _add_box("Снег — территория улицы",Vector3(0,-0.72,68),Vector3(150,0.35,100),snow)
    _add_box("Утрамбованный снег — двор",Vector3(0,-0.48,48),Vector3(48,0.12,20),packed_snow)
    # Wide asphalt road running along the front of the school.
    _add_box("Зимняя асфальтовая дорога",Vector3(0,-0.48,66),Vector3(145,0.16,13),asphalt)
    _add_box("Снежная обочина ближняя",Vector3(0,-0.34,58.8),Vector3(145,0.22,1.4),snow)
    _add_box("Снежная обочина дальняя",Vector3(0,-0.34,73.2),Vector3(145,0.22,1.4),snow)
    _add_box("Тротуар у школы",Vector3(0,-0.22,54.8),Vector3(78,0.28,4.8),packed_snow)
    _add_box("Тротуар у домов",Vector3(0,-0.22,76.8),Vector3(110,0.28,4.8),packed_snow)
    # Snowy tire tracks and faint road markings.
    for x in range(-65,66,13):
        _detail_box("Снежная полоса на дороге",Vector3(float(x),-0.385,66),Vector3(5.2,0.012,0.10),Color(0.42,0.47,0.51))
    for z in [60.2,71.8]:
        _detail_box("Край дороги под снегом",Vector3(0,-0.37,z),Vector3(145,0.025,0.18),Color(0.72,0.77,0.81))
    # School perimeter fence with a broad vehicle/pedestrian opening.
    for x in range(-37,39,2):
        if abs(x) > 3:
            _solid_detail_box("Секционная металлическая ограда школы",Vector3(float(x),0.72,51.8),Vector3(1.82,1.45,0.07),fence,0.55)
            _solid_detail_box("Стойка ограды школы",Vector3(float(x)-0.9,0.72,51.8),Vector3(0.10,1.65,0.10),fence,0.6)
    _solid_detail_box("Ворота школы — левая створка",Vector3(-5.4,0.78,51.8),Vector3(2.8,1.55,0.10),fence,0.6)
    _solid_detail_box("Ворота школы — правая створка",Vector3(5.4,0.78,51.8),Vector3(2.8,1.55,0.10),fence,0.6)
    # Low-rise brick buildings and small houses on the opposite side.
    _street_building("Кирпичное здание напротив",Vector3(-27,0,88),Vector3(25,9,13),brick,dark_roof)
    _street_building("Длинный учебный корпус",Vector3(5,0,91),Vector3(34,8,12),pale_brick,Color(0.12,0.29,0.31))
    _street_building("Небольшой дом",Vector3(64,0,98),Vector3(15,7,13),Color(0.76,0.82,0.84),Color(0.12,0.18,0.25))
    _street_building("Дом с зелёным фасадом",Vector3(-49,0,88),Vector3(15,7,13),Color(0.31,0.55,0.39),Color(0.18,0.25,0.24))
    # Snow-covered roofs and banks along the building fronts.
    for x in [-27,5,64,-49]:
        _add_box("Снег на крыше здания",Vector3(x,9.25,88),Vector3(16,0.22,10),snow)
    # Windows, entrance doors, fence segments and bare winter trees.
    for x in [-36,-29,-22,-15,-5,2,9,16,35,42,-55,-48]:
        _detail_box("Окно здания напротив",Vector3(float(x),3.7,81.35),Vector3(2.6,2.1,0.08),Color(0.25,0.43,0.54),0.12)
        _detail_box("Рама окна здания",Vector3(float(x),3.7,81.28),Vector3(0.10,2.2,0.08),Color(0.84,0.86,0.84),0.2)
        _detail_box("Перемычка окна здания",Vector3(float(x),3.7,81.27),Vector3(2.7,0.10,0.08),Color(0.84,0.86,0.84),0.2)
    for x in [-56,-43,-8,24,51]:
        _solid_detail_box("Забор домов",Vector3(float(x),0.75,79.0),Vector3(8.0,1.5,0.12),Color(0.28,0.37,0.39),0.3)
    for x in [-61,-45,-31,30,48,62]:
        _street_tree(float(x),79.0)
    # Street lamps and concrete utility poles with overhead wires.
    for x in [-58,-29,0,29,58]:
        _solid_detail_box("Опора уличного фонаря",Vector3(float(x),4.0,57.0),Vector3(0.16,8.0,0.16),Color(0.27,0.30,0.32),0.55)
        _detail_box("Светильник улицы",Vector3(float(x)+0.55,7.8,57.0),Vector3(1.15,0.18,0.38),Color(0.94,0.86,0.66),0.25)
    for x in [-48,-16,16,48]:
        _solid_detail_box("Бетонный столб электросети",Vector3(float(x),5.5,75.0),Vector3(0.28,11.0,0.28),Color(0.57,0.60,0.61),0.18)
        _solid_detail_box("Поперечина электростолба",Vector3(float(x),10.7,75.0),Vector3(2.2,0.14,0.18),Color(0.30,0.33,0.35),0.5)
    for x in [-48,-16,16]:
        _street_wire(Vector3(float(x),10.8,75.0),Vector3(float(x+32),10.8,75.0))
        _street_wire(Vector3(float(x),9.9,75.0),Vector3(float(x+32),9.9,75.0))
    # Parked cars along the snowy curb; their bodies and wheels are visible from the street.
    _street_parked_car(Vector3(-48,0,62),Color(0.78,0.81,0.82))
    _street_parked_car(Vector3(-23,0,62),Color(0.20,0.23,0.27))
    _street_parked_car(Vector3(22,0,62),Color(0.10,0.14,0.19))
    _street_parked_car(Vector3(48,0,62),Color(0.48,0.56,0.62))
    # Snow drifts and roadside shrubs soften the edges of the scene.
    for x in [-65,-57,-39,38,57,67]:
        _detail_box("Сугроб у тротуара",Vector3(float(x),0.12,75.2),Vector3(3.5,0.45,1.3),snow)
    # The street is a visible continuation of the escape route beyond the school gate.

func _street_building(n: String, origin: Vector3, size: Vector3, wall: Color, roof: Color) -> void:
    _solid_detail_box(n,origin+Vector3(0,size.y*0.5,0),size,wall)
    _solid_detail_box(n+" — крыша",origin+Vector3(0,size.y+0.12,0),Vector3(size.x+0.8,0.24,size.z+0.8),roof,0.15)
    _detail_box(n+" — цоколь",origin+Vector3(0,0.65,-size.z*0.5-0.06),Vector3(size.x,0.55,0.12),Color(0.43,0.44,0.42))
    _detail_box(n+" — входная дверь",origin+Vector3(0,1.5,-size.z*0.5-0.08),Vector3(1.35,3.0,0.10),Color(0.24,0.19,0.16),0.12)

func _street_tree(x: float, z: float) -> void:
    _solid_detail_box("Ствол зимнего дерева",Vector3(x,2.2,z),Vector3(0.35,4.4,0.35),Color(0.31,0.25,0.20))
    for i in range(5):
        var branch := _detail_box("Ветка зимнего дерева",Vector3(x,3.0+float(i)*0.45,z),Vector3(0.12,2.0-float(i)*0.22,0.12),Color(0.32,0.29,0.25))
        branch.rotation.z = 0.55 if i % 2 == 0 else -0.55
    _detail_box("Снег у дерева",Vector3(x,0.08,z),Vector3(2.0,0.22,1.5),Color(0.88,0.91,0.94))

func _street_wire(a: Vector3, b: Vector3) -> void:
    var midpoint := (a+b)*0.5
    var delta := b-a
    var wire := _detail_cylinder("Провод над улицей",midpoint,0.025,delta.length(),Color(0.08,0.10,0.12),0.45,8)
    wire.look_at(b,Vector3.UP)
    wire.rotate_object_local(Vector3.RIGHT,PI*0.5)

func _street_parked_car(origin: Vector3, paint: Color) -> void:
    _solid_detail_box("Припаркованный автомобиль — кузов",origin+Vector3(0,0.95,0),Vector3(4.5,1.0,2.0),paint,0.28)
    _solid_detail_box("Припаркованный автомобиль — крыша",origin+Vector3(0.25,1.75,0),Vector3(2.25,0.72,1.75),paint,0.28)
    _detail_box("Стекло автомобиля",origin+Vector3(0.25,1.78,-0.91),Vector3(1.9,0.55,0.035),Color(0.10,0.20,0.26),0.2)
    _detail_box("Лобовое стекло автомобиля",origin+Vector3(-0.88,1.77,0),Vector3(0.06,0.55,1.5),Color(0.10,0.20,0.26),0.2)
    for dx in [-1.4,1.4]:
        for side in [-1.0,1.0]:
            var tyre := _detail_torus("Шина припаркованного авто",origin+Vector3(dx,0.62,side*0.98),0.22,0.36,Color(0.025,0.03,0.035))
            tyre.rotation.y = PI*0.5
    _detail_box("Снежная шапка на автомобиле",origin+Vector3(0.1,2.14,0),Vector3(2.8,0.07,1.8),Color(0.88,0.91,0.94))

func _build_school_expansion() -> void:
    # A complete second storey sits on the existing reinforced ceiling slab.
    var wall := Color(0.78,0.76,0.69)
    var teal := Color(0.27,0.43,0.45)
    var trim := Color(0.72,0.62,0.43)
    _add_box("2 этаж — левая наружная стена", Vector3(-20.8,6.2,0), Vector3(0.4,4.0,46), wall)
    _add_box("2 этаж — правая наружная стена", Vector3(20.8,6.2,0), Vector3(0.4,4.0,46), wall)
    _add_box("2 этаж — задняя наружная стена", Vector3(0,6.2,-22.8), Vector3(42,4.0,0.4), wall)
    _add_box("2 этаж — передняя наружная стена", Vector3(0,6.2,22.8), Vector3(42,4.0,0.4), wall)
    _add_box("Крыша школы", Vector3(0,8.35,0), Vector3(42,0.35,46), Color(0.36,0.39,0.4))
    # Enclosed classrooms flank a continuous central corridor.
    for wall_x in [-3.8,3.8]:
        var cursor := -22.6
        for gap_center in [-15.0,12.0]:
            var gap_start: float = float(gap_center)-1.25
            var segment_length: float = gap_start-cursor
            if segment_length > 0.1:
                _add_box("Стена класса — сплошной участок",Vector3(wall_x,6.2,cursor+segment_length*0.5),Vector3(0.25,4.0,segment_length),wall)
            cursor = gap_center+1.25
        var tail_length: float = 22.6-cursor
        if tail_length > 0.1:
            _add_box("Стена класса — южный участок",Vector3(wall_x,6.2,cursor+tail_length*0.5),Vector3(0.25,4.0,tail_length),wall)
    # Rear walls close the rooms while leaving the central corridor open.
    _add_box("Задняя стена класса 201",Vector3(-12.2,6.2,-8.4),Vector3(16.0,4.0,0.25),wall)
    _add_box("Задняя стена класса 202",Vector3(12.2,6.2,-8.4),Vector3(16.0,4.0,0.25),wall)
    class_door_barrier = _add_box("Запертая дверь стартового класса",Vector3(3.8,6.2,-15.0),Vector3(0.22,3.55,2.5),Color(0.34,0.20,0.12))
    _detail_box("Окошко двери класса",Vector3(3.66,6.75,-15.0),Vector3(0.04,0.9,1.05),Color(0.22,0.39,0.49),0.15)
    _detail_box("Ручка двери класса",Vector3(3.62,6.15,-16.0),Vector3(0.08,0.16,0.12),Color(0.78,0.66,0.38),0.7)
    # Leave the stair landing open between the upper corridor and the south wing.
    _add_box("Перегородка второго этажа слева", Vector3(-13,6.2,1.8), Vector3(15,4,0.25), wall)
    _add_box("Перегородка второго этажа справа", Vector3(13,6.2,1.8), Vector3(15,4,0.25), wall)
    # Leave a wide central opening for the stairs and the corridor connection.
    # Closed classroom partitions with real doorway openings.
    for wall_x in [-10.0,10.0]:
        _add_box("Кабинет — стена севернее двери",Vector3(wall_x,6.2,5.4),Vector3(0.25,4,6.8),wall)
        _add_box("Кабинет — стена южнее двери",Vector3(wall_x,6.2,14.6),Vector3(0.25,4,6.8),wall)
    _add_box("Туалет — перегородка", Vector3(15.5,6.2,16), Vector3(10,4,0.25), wall)
    # Staircase shifted so the upper landing opens into the central corridor.
    var ramp := StaticBody3D.new()
    ramp.name = "Лестница между этажами"
    ramp.position = Vector3(2.0,2.2,3.8)
    ramp.rotation.z = -0.45
    var ramp_mesh := MeshInstance3D.new()
    var ramp_box := BoxMesh.new()
    ramp_box.size = Vector3(10.2,0.42,3.6)
    ramp_mesh.mesh = ramp_box
    ramp_mesh.material_override = _make_material(Color(0.48,0.43,0.36),0.92)
    ramp.add_child(ramp_mesh)
    var ramp_collision := CollisionShape3D.new()
    var ramp_shape := BoxShape3D.new()
    ramp_shape.size = Vector3(10.2,0.42,3.6)
    ramp_collision.shape = ramp_shape
    ramp.add_child(ramp_collision)
    add_child(ramp)
    for i in range(15):
        var x := 6.5 - float(i)*0.62
        var y := 0.25 + float(i)*0.29
        _solid_detail_box("Ступень лестницы",Vector3(x,y,3.8),Vector3(0.62,0.16,3.4),Color(0.57,0.49,0.39))
    _add_box("Площадка лестницы — верх, коридор",Vector3(-2.8,4.3,3.8),Vector3(2.2,0.3,4.2),Color(0.58,0.53,0.45))
    _add_box("Площадка лестницы — низ, холл",Vector3(6.8,0.0,3.8),Vector3(2.2,0.3,4.2),Color(0.58,0.53,0.45))
    # Classroom 201: desks, chairs, blackboard and teacher's desk.
    _detail_box("Доска — класс 201", Vector3(-11.5,6.0,-8.55), Vector3(6.0,1.7,0.12), Color(0.08,0.18,0.17),0.1)
    _solid_detail_box("Стол учителя — 201",Vector3(-11.5,4.95,-10.0),Vector3(3.0,0.18,1.2),Color(0.43,0.28,0.16))
    for row in range(3):
        for col in range(3):
            var x := -16.0 + float(col)*4.0
            var z := -18.0 + float(row)*2.8
            _build_school_desk("Парта — класс 201",x,z,4.35)
    # Spawn classroom 202 with rows of school desks and a teacher's board.
    _detail_box("Доска — класс 202", Vector3(11.5,6.0,-8.55), Vector3(6.0,1.7,0.12), Color(0.08,0.18,0.17),0.1)
    _solid_detail_box("Стол учителя — 202",Vector3(11.5,4.95,-10.0),Vector3(3.0,0.18,1.2),Color(0.43,0.28,0.16))
    for row in range(3):
        for col in range(3):
            var x := 8.0 + float(col)*4.0
            var z := -18.0 + float(row)*2.8
            _build_school_desk("Парта — класс 202",x,z,4.35)
    # Signs, lockers, windows and lights make the floor read as a real school.
    for i in range(7):
        var x := -17.0 + float(i)*5.0
        _solid_detail_box("Шкафчики второго этажа",Vector3(x,5.55,0.65),Vector3(1.45,2.2,0.55),Color(0.24,0.35,0.39))
        _detail_box("Дверца шкафчика второго этажа", Vector3(x,5.55,0.34), Vector3(1.3,2.0,0.05), Color(0.34,0.45,0.48))
    _detail_box("Табличка 201", Vector3(-3.62,6.6,-14), Vector3(0.05,0.55,1.3), trim)
    _detail_box("Табличка 202", Vector3(3.62,6.6,-14), Vector3(0.05,0.55,1.3), trim)
    _detail_box("Табличка 203", Vector3(-9.8,6.6,2.8), Vector3(1.4,0.55,0.05), trim)
    _detail_box("Табличка 204", Vector3(9.8,6.6,2.8), Vector3(1.4,0.55,0.05), trim)
    for x in [-17.0,-9.0,9.0,17.0]:
        _detail_box("Окно второго этажа", Vector3(x,6.5,-22.55), Vector3(3.0,1.8,0.05), Color(0.23,0.42,0.55))
    # First floor gets a corridor, side classrooms and a visible gym entrance.
    _add_box("Кабинет первого этажа — левая перегородка", Vector3(-16.0,2.0,-1.0), Vector3(0.25,4,13), wall)
    _add_box("Кабинет первого этажа — правая перегородка", Vector3(16.0,2.0,-1.0), Vector3(0.25,4,13), wall)
    _add_box("Стена кабинетов 1 этажа — участок 1",Vector3(0.75,2.0,-7.0),Vector3(1.5,4,0.25),wall)
    _add_box("Стена кабинетов 1 этажа — участок 2",Vector3(5.5,2.0,-7.0),Vector3(1.5,4,0.25),wall)
    _add_box("Стена кабинетов 1 этажа — участок 3",Vector3(10.5,2.0,-7.0),Vector3(3.0,4,0.25),wall)
    _add_box("Стена кабинетов 1 этажа — участок 4",Vector3(15.25,2.0,-7.0),Vector3(1.5,4,0.25),wall)
    _add_box("Кабинет физики — перегородка", Vector3(8.0,2.0,7.0), Vector3(16,4,0.25), wall)
    _detail_box("Доска — кабинет физики", Vector3(8.0,3.0,-6.78), Vector3(5.0,1.5,0.12), Color(0.08,0.18,0.17))
    for row in range(2):
        for col in range(3):
            var x := 5.0 + float(col)*4.0
            var z := -3.0 + float(row)*3.0
            _build_school_desk("Парта — кабинет физики",x,z,0.0)

func _build_first_floor_reference() -> void:
    # First-floor entrance and coatroom, based on the user's school photos.
    var cream := Color(0.88,0.84,0.75)
    var wood := Color(0.56,0.34,0.19)
    var wood_light := Color(0.68,0.45,0.27)
    var dark_metal := Color(0.12,0.14,0.15)
    var steel := Color(0.48,0.51,0.52)
    var glass := Color(0.43,0.63,0.72)
    # Reception counter on the right side of the entrance corridor.
    _solid_detail_box("Приёмная — деревянная стойка",Vector3(14.8,0.72,7.8),Vector3(5.2,1.44,1.05),wood)
    _solid_detail_box("Приёмная — столешница",Vector3(14.8,1.48,7.8),Vector3(5.35,0.12,1.12),wood_light)
    _solid_detail_box("Приёмная — боковая панель",Vector3(12.18,0.72,7.8),Vector3(0.12,1.35,0.98),wood_light)
    _detail_box("Табличка ПРИЁМНАЯ",Vector3(14.8,2.7,7.1),Vector3(1.7,0.48,0.06),Color(0.72,0.62,0.36))
    # Coatroom: two rows of freestanding wooden rails with metal supports.
    for row in range(2):
        var z := -1.5 + float(row)*3.0
        for x in [-12.0,-7.0,-2.0]:
            _solid_detail_box("Гардероб — верхняя деревянная рейка",Vector3(x,2.55,z),Vector3(4.0,0.18,0.42),wood_light)
            _solid_detail_box("Гардероб — нижняя деревянная рейка",Vector3(x,1.0,z),Vector3(4.0,0.16,0.42),wood_light)
            for dx in [-1.7,1.7]:
                _solid_detail_box("Гардероб — металлическая стойка",Vector3(x+dx,1.78,z),Vector3(0.12,3.35,0.12),dark_metal)
            for hook in range(7):
                var hx: float = x-1.5+float(hook)*0.5
                _detail_box("Крючок гардероба",Vector3(hx,2.36,z-0.25),Vector3(0.06,0.22,0.12),steel,0.65)
                _detail_box("Крючок — загиб",Vector3(hx,2.25,z-0.31),Vector3(0.06,0.08,0.2),steel,0.65)
        # Wooden cubbies for shoes and school bags along the wall.
    for i in range(8):
        var x := -19.0 + float(i)*1.0
        _solid_detail_box("Гардероб — нижняя ячейка",Vector3(x,0.55,5.6),Vector3(0.92,1.05,0.82),wood)
        _solid_detail_box("Гардероб — полка",Vector3(x,1.12,5.15),Vector3(0.94,0.08,0.9),wood_light)
    # Benches for changing shoes.
    for x in [-17.0,-11.0]:
        _solid_detail_box("Гардероб — лавка сиденье",Vector3(x,0.62,8.0),Vector3(3.2,0.16,0.65),wood)
        for dx in [-1.35,1.35]:
            _solid_detail_box("Гардероб — ножка лавки",Vector3(x+dx,0.3,8.0),Vector3(0.12,0.58,0.12),dark_metal,0.45)
    # Reception and corridor doors with dark frames and handles.
    for i in range(3):
        var x := 3.0+float(i)*5.0
        _solid_detail_box("Дверь кабинета — первый этаж",Vector3(x,1.45,-7.0),Vector3(1.65,2.9,0.14),Color(0.25,0.16,0.13))
        _detail_box("Дверная ручка — первый этаж",Vector3(x+0.58,1.42,-7.1),Vector3(0.08,0.2,0.06),steel,0.7)
    # Large windows, white frames and orange vertical blinds.
    for z in [-17.0,-9.0,-1.0,7.0,15.0]:
        _detail_box("Окно первого этажа — стекло",Vector3(-20.55,2.45,z),Vector3(0.05,1.9,4.0),glass)
        for dz in [-2.0,0.0,2.0]:
            _detail_box("Оконная рама первого этажа",Vector3(-20.42,2.45,z+dz),Vector3(0.12,2.05,0.1),Color(0.88,0.89,0.86))
        _detail_box("Подоконник первого этажа",Vector3(-20.2,1.42,z),Vector3(0.55,0.12,4.15),Color(0.82,0.81,0.75))
        for blind in range(9):
            var bz: float = z-1.8+float(blind)*0.45
            _detail_box("Вертикальная жалюзи",Vector3(-20.28,3.55,bz),Vector3(0.035,0.75,0.22),Color(0.83,0.39,0.31))
    # Ceiling light panels like the fluorescent fixtures in the reference.
    for x in [-15.0,-5.0,5.0,15.0]:
        for z in [-16.0,-6.0,4.0,14.0]:
            _detail_box("Потолочная световая панель",Vector3(x,4.0,z),Vector3(2.2,0.06,0.85),Color(0.91,0.94,0.9),0.05)
    # A long corridor sign and a wall notice board.
    _detail_box("Информационный стенд первого этажа",Vector3(-20.35,2.65,-13.0),Vector3(0.08,1.5,2.1),Color(0.38,0.28,0.19))
    _detail_box("Лист объявлений",Vector3(-20.29,2.68,-13.0),Vector3(0.035,1.3,1.85),Color(0.88,0.86,0.78))
    _detail_box("Табличка КАБИНЕТЫ",Vector3(0.0,2.85,-21.0),Vector3(2.0,0.42,0.06),Color(0.72,0.62,0.36))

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
    mat.roughness = 0.82
    mat.metallic = 0.02
    mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
    mesh.material_override = mat
    mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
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
    var mat := _make_material(c, 0.34, 0.22)
    mat.emission_enabled = true
    mat.emission = c * 0.12
    if item_id.begins_with("key") or item_id.ends_with("_key"):
        var shaft := MeshInstance3D.new()
        var shaft_mesh := BoxMesh.new()
        shaft_mesh.size = Vector3(0.12,0.42,0.08)
        shaft.mesh = shaft_mesh
        shaft.position.y = -0.06
        shaft.material_override = mat
        item.add_child(shaft)
        var bow := MeshInstance3D.new()
        var bow_mesh := SphereMesh.new()
        bow_mesh.radius = 0.16
        bow_mesh.height = 0.1
        bow.mesh = bow_mesh
        bow.position = Vector3(0,0.2,0)
        bow.scale = Vector3(1.0,0.62,0.55)
        bow.material_override = mat
        item.add_child(bow)
        for tooth in range(2):
            var bit := MeshInstance3D.new()
            var bit_mesh := BoxMesh.new()
            bit_mesh.size = Vector3(0.16,0.06,0.08)
            bit.mesh = bit_mesh
            bit.position = Vector3(0.11,-0.18+float(tooth)*0.1,0)
            bit.material_override = mat
            item.add_child(bit)
    elif item_id == "basketball":
        var ball_mesh := MeshInstance3D.new()
        var sphere := SphereMesh.new()
        sphere.radius = 0.36
        sphere.height = 0.72
        ball_mesh.mesh = sphere
        ball_mesh.material_override = _make_material(Color(0.82,0.25,0.055),0.72)
        item.add_child(ball_mesh)
        for stripe_rot in [0.0,1.5708]:
            var stripe := MeshInstance3D.new()
            var stripe_mesh := TorusMesh.new()
            stripe_mesh.inner_radius = 0.342
            stripe_mesh.outer_radius = 0.355
            stripe.mesh = stripe_mesh
            stripe.rotation.x = stripe_rot
            stripe.material_override = _make_material(Color(0.08,0.07,0.06),0.8)
            item.add_child(stripe)
    elif item_id == "scissors":
        for angle in [-0.55,0.55]:
            var blade := MeshInstance3D.new()
            var blade_mesh := BoxMesh.new()
            blade_mesh.size = Vector3(0.07,0.48,0.035)
            blade.mesh = blade_mesh
            blade.rotation.z = angle
            blade.material_override = _make_material(Color(0.72,0.78,0.82),0.24,0.72)
            item.add_child(blade)
        var handle := MeshInstance3D.new()
        var handle_mesh := TorusMesh.new()
        handle_mesh.inner_radius = 0.08
        handle_mesh.outer_radius = 0.12
        handle.mesh = handle_mesh
        handle.position.y = -0.22
        handle.material_override = _make_material(Color(0.12,0.22,0.62),0.4)
        item.add_child(handle)
    elif item_id == "snow_wheels":
        var wheel := MeshInstance3D.new()
        var wheel_mesh := CylinderMesh.new()
        wheel_mesh.top_radius = 0.3
        wheel_mesh.bottom_radius = 0.3
        wheel_mesh.height = 0.18
        wheel.mesh = wheel_mesh
        wheel.rotation.z = 1.5708
        wheel.material_override = _make_material(Color(0.08,0.08,0.09),0.95)
        item.add_child(wheel)
    elif item_id == "heli_blades":
        var blade := MeshInstance3D.new()
        var blade_mesh := BoxMesh.new()
        blade_mesh.size = Vector3(1.15,0.06,0.14)
        blade.mesh = blade_mesh
        blade.material_override = _make_material(Color(0.16,0.17,0.18),0.38,0.6)
        item.add_child(blade)
        var blade2 := MeshInstance3D.new()
        blade2.mesh = blade_mesh
        blade2.rotation.y = 1.5708
        blade2.material_override = blade.material_override
        item.add_child(blade2)
    else:
        var mesh := MeshInstance3D.new()
        var sm := SphereMesh.new()
        sm.radius = 0.24
        sm.height = 0.48
        mesh.mesh = sm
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
    player.collision_layer = 1
    player.collision_mask = 3
    player.position = Vector3(6.2,4.48,-20.5)
    var capsule := CollisionShape3D.new()
    player_capsule = capsule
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
    var env := WorldEnvironment.new()
    var environment := Environment.new()
    environment.background_mode = Environment.BG_COLOR
    environment.background_color = Color(0.10, 0.11, 0.12)
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.52,0.55,0.62)
    environment.ambient_light_energy = 0.72
    environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    environment.tonemap_exposure = 1.05
    environment.tonemap_white = 5.0
    environment.ssao_enabled = false
    environment.ssil_enabled = false
    environment.glow_enabled = false
    environment.fog_enabled = true
    environment.fog_light_color = Color(0.68,0.76,0.8)
    environment.fog_density = 0.004
    env.environment = environment
    add_child(env)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-52,-32,0)
    sun.light_energy = 1.15
    sun.shadow_enabled = true
    sun.directional_shadow_max_distance = 55.0
    add_child(sun)
    for lamp_pos in [Vector3(-12,3.7,-8),Vector3(0,3.7,-8),Vector3(12,3.7,-8),Vector3(-12,3.7,5),Vector3(4,3.7,5)]:
        var lamp := OmniLight3D.new()
        lamp.position = lamp_pos
        lamp.light_color = Color(1.0,0.88,0.69)
        lamp.light_energy = 0.8
        lamp.omni_range = 9.0
        lamp.shadow_enabled = false
        add_child(lamp)

func _build_enemy() -> void:
    enemy = CharacterBody3D.new()
    enemy.name = "Егор"
    enemy.collision_layer = 1
    enemy.collision_mask = 1
    enemy.position = Vector3(19.2,4.45,-20.5)
    var enemy_collision := CollisionShape3D.new()
    var enemy_shape := CapsuleShape3D.new()
    enemy_shape.radius = 0.30
    enemy_shape.height = 1.82
    enemy_collision.shape = enemy_shape
    enemy_collision.position.y = 0.91
    enemy.add_child(enemy_collision)
    var shirt := _make_material(Color(0.18,0.24,0.32), 0.92)
    var trousers := _make_material(Color(0.12,0.14,0.17), 0.95)
    var skin := _make_material(Color(0.72,0.48,0.34), 0.88)
    _add_capsule_part(enemy, Vector3(0,1.18,0), 0.43, 0.82, shirt)
    _add_capsule_part(enemy, Vector3(-0.49,1.15,0), 0.13, 0.78, shirt)
    _add_capsule_part(enemy, Vector3(0.49,1.15,0), 0.13, 0.78, shirt)
    _add_capsule_part(enemy, Vector3(-0.2,0.43,0), 0.16, 0.78, trousers)
    _add_capsule_part(enemy, Vector3(0.2,0.43,0), 0.16, 0.78, trousers)
    _add_sphere_child(enemy, Vector3(0,2.0,0), 0.3, skin)
    # Hair cap, ears, eyes and nose give the pursuer a recognizable face.
    _add_sphere_child(enemy, Vector3(0,2.19,0.015), 0.29, _make_material(Color(0.16,0.105,0.065), 0.96))
    _add_sphere_child(enemy, Vector3(-0.3,2.0,0), 0.085, skin)
    _add_sphere_child(enemy, Vector3(0.3,2.0,0), 0.085, skin)
    var eye_white := _make_material(Color(0.94,0.92,0.85), 0.38)
    var eye_dark := _make_material(Color(0.045,0.035,0.03), 0.22)
    _add_sphere_child(enemy, Vector3(-0.115,2.045,-0.255), 0.052, eye_white)
    _add_sphere_child(enemy, Vector3(0.115,2.045,-0.255), 0.052, eye_white)
    _add_sphere_child(enemy, Vector3(-0.115,2.045,-0.298), 0.025, eye_dark)
    _add_sphere_child(enemy, Vector3(0.115,2.045,-0.298), 0.025, eye_dark)
    _add_sphere_child(enemy, Vector3(0,1.97,-0.29), 0.06, skin)
    _add_sphere_child(enemy, Vector3(0,1.88,-0.275), 0.07, _make_material(Color(0.28,0.075,0.065), 0.7))
    _add_capsule_part(enemy, Vector3(-0.2,0.12,-0.06), 0.17, 0.28, _make_material(Color(0.07,0.075,0.08), 0.94))
    _add_capsule_part(enemy, Vector3(0.2,0.12,-0.06), 0.17, 0.28, _make_material(Color(0.07,0.075,0.08), 0.94))
    add_child(enemy)
    enemy.floor_snap_length = 0.55
    enemy.floor_max_angle = deg_to_rad(48.0)
    enemy_patrol_points = [
        Vector3(19.2,4.45,-20.5),Vector3(5.2,4.45,-20.5),
        Vector3(5.2,4.45,-15.0),Vector3(0.0,4.45,-15.0),
        Vector3(0.0,4.45,-5.0),Vector3(0.0,4.45,0.0),
        Vector3(-2.5,4.45,3.8),Vector3(2.0,2.4,3.8),
        Vector3(6.5,0.45,3.8),Vector3(6.5,0.45,10.5),
        Vector3(12.0,0.45,10.5),Vector3(12.0,0.45,17.0),
        Vector3(6.5,0.45,17.0),Vector3(6.5,0.45,10.5),
        Vector3(6.5,0.45,3.8),Vector3(2.0,2.4,3.8),
        Vector3(-2.5,4.45,3.8),Vector3(0.0,4.45,0.0)
    ]

func _build_enemy_navigation() -> void:
    enemy_navigation.clear()
    var points := {
        0: Vector3(0,0.48,-18), 1: Vector3(0,0.48,-10), 2: Vector3(0,0.48,-2),
        3: Vector3(0,0.48,8), 4: Vector3(0,0.48,18), 5: Vector3(0,0.48,22),
        6: Vector3(0,0.48,31),
        7: Vector3(0,0.95,6.0), 8: Vector3(0,2.0,4.3),
        9: Vector3(0,3.2,2.0), 10: Vector3(0,4.48,0.0),
        11: Vector3(0,4.48,-8), 12: Vector3(0,4.48,-18),
        13: Vector3(0,4.48,10), 14: Vector3(0,4.48,18),
        15: Vector3(4.6,4.48,-15), 16: Vector3(10,4.48,-18),
        17: Vector3(4.6,4.48,12), 18: Vector3(15,4.48,10),
        19: Vector3(-4.6,0.48,-1), 20: Vector3(-15,0.48,-0.5),
        21: Vector3(4.6,0.48,-5), 22: Vector3(15,0.48,-5),
        23: Vector3(-4.6,0.48,14), 24: Vector3(-10,0.48,14),
        25: Vector3(4.6,0.48,14), 26: Vector3(15,0.48,14),
        27: Vector3(-8.5,0.48,12.5), 28: Vector3(-11.0,0.48,13.4),
        29: Vector3(-15.0,0.48,13.4), 30: Vector3(-18.0,0.48,10.5),
        31: Vector3(-18.0,0.48,16.5),
        32: Vector3(19.2,4.48,-20.5)
    }
    for id in points.keys():
        enemy_navigation.add_point(int(id),points[id])
    var edges := [
        [0,1],[1,2],[2,3],[3,4],[4,5],[5,6],
        [3,7],[7,8],[8,9],[9,10],[10,11],[11,12],[10,13],[13,14],
        [12,15],[15,16],[13,17],[17,18],
        [2,19],[19,20],[1,21],[21,22],
        [4,23],[23,24],[4,25],[25,26],
        [23,24],[24,27],[27,28],[28,29],[29,30],[29,31],
        [16,32],[15,32]
    ]
    for edge in edges:
        enemy_navigation.connect_points(int(edge[0]),int(edge[1]),true)
    enemy_patrol_points = [
        points[16],points[12],points[11],points[10],points[13],
        points[18],points[17],points[13],points[10],points[9],
        points[8],points[7],points[3],points[23],points[24],
        points[27],points[28],points[29],points[30],points[31],
        points[29],points[28],points[27],points[24],points[23],
        points[3],points[2],points[19],points[20],
        points[19],points[2],points[1],points[21],points[22]
    ]
    enemy_patrol_index = 0
    enemy_path.clear()
    enemy_path_timer = 0.0
    enemy_path_goal_valid = false


func _nearest_enemy_nav_point(position: Vector3) -> int:
    var best_id := -1
    var best_distance := INF
    var fallback_id := -1
    var fallback_distance := INF
    for id in enemy_navigation.get_point_ids():
        var point := enemy_navigation.get_point_position(id)
        var distance := point.distance_squared_to(position)
        if distance < fallback_distance:
            fallback_distance = distance
            fallback_id = int(id)
        var ray_from := position + Vector3(0,0.95,0)
        var ray_to := point + Vector3(0,0.95,0)
        var query := PhysicsRayQueryParameters3D.create(ray_from,ray_to)
        query.collision_mask = 1
        query.exclude = [enemy.get_rid(),player.get_rid()]
        if get_world_3d().direct_space_state.intersect_ray(query).is_empty() and distance < best_distance:
            best_distance = distance
            best_id = int(id)
    return best_id if best_id >= 0 else fallback_id


func _refresh_enemy_path(target_position: Vector3) -> void:
    enemy_path_goal = target_position
    enemy_path_goal_valid = true
    var start_id := _nearest_enemy_nav_point(enemy.global_position)
    var end_id := _nearest_enemy_nav_point(target_position)
    enemy_path.clear()
    enemy_path_index = 0
    if start_id < 0 or end_id < 0:
        enemy_path_goal_valid = false
        return
    var ids := enemy_navigation.get_id_path(start_id,end_id)
    if ids.is_empty():
        enemy_path_goal_valid = false
        return
    for id in ids:
        enemy_path.append(enemy_navigation.get_point_position(id))
    if not enemy_path.is_empty() and enemy.global_position.distance_to(enemy_path[0]) < 0.9:
        enemy_path_index = 1
    # Последний короткий участок к цели разрешён только при прямой видимости.
    var last_point := enemy_path[enemy_path.size()-1]
    var ray_from := last_point + Vector3(0,0.95,0)
    var ray_to := target_position + Vector3(0,0.95,0)
    var query := PhysicsRayQueryParameters3D.create(ray_from,ray_to)
    query.collision_mask = 1
    query.exclude = [enemy.get_rid(),player.get_rid()]
    if get_world_3d().direct_space_state.intersect_ray(query).is_empty():
        enemy_path.append(target_position)


func _build_ui() -> void:
    var layer := CanvasLayer.new()
    layer.layer = 5
    add_child(layer)

    status_label = Label.new()
    status_label.position = Vector2(22, 18)
    status_label.add_theme_font_size_override("font_size", 18)
    status_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.84))
    status_label.add_theme_color_override("font_shadow_color", Color(0.02, 0.04, 0.06, 0.9))
    status_label.add_theme_constant_override("shadow_offset_x", 2)
    status_label.add_theme_constant_override("shadow_offset_y", 2)
    layer.add_child(status_label)

    prompt_label = Label.new()
    prompt_label.anchor_left = 0.28
    prompt_label.anchor_right = 0.72
    prompt_label.anchor_top = 0.78
    prompt_label.anchor_bottom = 0.9
    prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    prompt_label.add_theme_font_size_override("font_size", 20)
    prompt_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.82))
    prompt_label.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.04, 0.95))
    prompt_label.add_theme_constant_override("shadow_offset_x", 2)
    prompt_label.add_theme_constant_override("shadow_offset_y", 2)
    layer.add_child(prompt_label)

    # Left virtual joystick with a movable thumb.
    joystick = Control.new()
    joystick.anchor_left = 0.025
    joystick.anchor_top = 1.0
    joystick.anchor_bottom = 1.0
    joystick.offset_left = 0
    joystick.offset_right = 174
    joystick.offset_top = -190
    joystick.offset_bottom = -16
    joystick.mouse_filter = Control.MOUSE_FILTER_STOP
    joystick.gui_input.connect(_on_joystick_input)
    layer.add_child(joystick)

    var circle := ColorRect.new()
    circle.position = Vector2(7, 7)
    circle.size = Vector2(160, 160)
    circle.color = Color(0.025, 0.045, 0.06, 0.48)
    circle.mouse_filter = Control.MOUSE_FILTER_IGNORE
    circle.add_theme_stylebox_override("panel", _ui_style(Color(0.025, 0.045, 0.06, 0.48), Color(0.82, 0.82, 0.74, 0.65), 80))
    joystick.add_child(circle)

    joystick_knob = ColorRect.new()
    joystick_knob.position = Vector2(57, 57)
    joystick_knob.size = Vector2(60, 60)
    joystick_knob.color = Color(0.82, 0.84, 0.78, 0.82)
    joystick_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
    joystick_knob.add_theme_stylebox_override("panel", _ui_style(Color(0.82, 0.84, 0.78, 0.82), Color(1, 1, 1, 0.9), 40))
    joystick.add_child(joystick_knob)

    # Three quick slots, similar to a compact adventure-game inventory.
    var inventory_panel := Panel.new()
    inventory_panel.anchor_left = 0.5
    inventory_panel.anchor_right = 0.5
    inventory_panel.anchor_top = 1.0
    inventory_panel.anchor_bottom = 1.0
    inventory_panel.offset_left = -220
    inventory_panel.offset_right = 220
    inventory_panel.offset_top = -104
    inventory_panel.offset_bottom = -16
    inventory_panel.add_theme_stylebox_override("panel", _ui_style(Color(0.025, 0.045, 0.06, 0.78), Color(0.76, 0.72, 0.6, 0.9), 12))
    layer.add_child(inventory_panel)

    var slots_row := HBoxContainer.new()
    slots_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    slots_row.add_theme_constant_override("separation", 8)
    slots_row.alignment = BoxContainer.ALIGNMENT_CENTER
    inventory_panel.add_child(slots_row)

    for i in range(5):
        var slot := Button.new()
        slot.custom_minimum_size = Vector2(76, 76)
        slot.text = str(i + 1) + "\nПУСТО"
        slot.add_theme_font_size_override("font_size", 14)
        slot.add_theme_color_override("font_color", Color(0.96, 0.94, 0.86))
        slot.add_theme_stylebox_override("normal", _ui_style(Color(0.14, 0.18, 0.2, 0.94), Color(0.58, 0.62, 0.6, 0.9), 8))
        slot.add_theme_stylebox_override("hover", _ui_style(Color(0.22, 0.29, 0.3, 0.98), Color(0.9, 0.8, 0.53, 1), 8))
        slot.add_theme_stylebox_override("pressed", _ui_style(Color(0.34, 0.3, 0.2, 0.98), Color(1.0, 0.82, 0.38, 1), 8))
        slot.focus_mode = Control.FOCUS_NONE
        slot.pressed.connect(_select_inventory_slot.bind(i))
        slots_row.add_child(slot)
        inventory_buttons.append(slot)

    sprint_button = Button.new()
    sprint_button.text = "СПРИНТ"
    sprint_button.anchor_left = 1
    sprint_button.anchor_right = 1
    sprint_button.anchor_top = 1
    sprint_button.anchor_bottom = 1
    sprint_button.offset_left = -174
    sprint_button.offset_right = -20
    sprint_button.offset_top = -250
    sprint_button.offset_bottom = -188
    sprint_button.add_theme_font_size_override("font_size", 17)
    sprint_button.add_theme_stylebox_override("normal", _ui_style(Color(0.38,0.25,0.08,0.92), Color(0.96,0.78,0.38), 14))
    sprint_button.add_theme_stylebox_override("pressed", _ui_style(Color(0.62,0.38,0.08,1), Color(1,0.92,0.66), 14))
    sprint_button.focus_mode = Control.FOCUS_NONE
    sprint_button.button_down.connect(func(): sprinting = true)
    sprint_button.button_up.connect(func(): sprinting = false)
    layer.add_child(sprint_button)

    interact_button = Button.new()
    interact_button.text = "ДЕЙСТВИЕ"
    interact_button.anchor_left = 1
    interact_button.anchor_right = 1
    interact_button.anchor_top = 1
    interact_button.anchor_bottom = 1
    interact_button.offset_left = -174
    interact_button.offset_right = -20
    interact_button.offset_top = -178
    interact_button.offset_bottom = -116
    interact_button.add_theme_font_size_override("font_size", 17)
    interact_button.add_theme_stylebox_override("normal", _ui_style(Color(0.12, 0.28, 0.23, 0.92), Color(0.75, 0.88, 0.72), 14))
    interact_button.add_theme_stylebox_override("pressed", _ui_style(Color(0.2, 0.42, 0.31, 1), Color(1, 1, 1), 14))
    interact_button.focus_mode = Control.FOCUS_NONE
    interact_button.pressed.connect(_interact)
    layer.add_child(interact_button)

    jump_button = Button.new()
    jump_button.text = "ПРЫЖОК"
    jump_button.anchor_left = 1
    jump_button.anchor_right = 1
    jump_button.anchor_top = 1
    jump_button.anchor_bottom = 1
    jump_button.offset_left = -174
    jump_button.offset_right = -20
    jump_button.offset_top = -104
    jump_button.offset_bottom = -42
    jump_button.add_theme_font_size_override("font_size", 17)
    jump_button.add_theme_stylebox_override("normal", _ui_style(Color(0.16, 0.24, 0.38, 0.92), Color(0.72, 0.82, 0.98), 14))
    jump_button.add_theme_stylebox_override("pressed", _ui_style(Color(0.22, 0.36, 0.56, 1), Color(1, 1, 1), 14))
    jump_button.focus_mode = Control.FOCUS_NONE
    jump_button.pressed.connect(_jump)
    layer.add_child(jump_button)
    var crouch_button := Button.new()
    crouch_button.text = "ПРИСЕСТЬ"
    crouch_button.anchor_left = 1
    crouch_button.anchor_right = 1
    crouch_button.anchor_top = 1
    crouch_button.anchor_bottom = 1
    crouch_button.offset_left = -340
    crouch_button.offset_right = -190
    crouch_button.offset_top = -104
    crouch_button.offset_bottom = -42
    crouch_button.add_theme_font_size_override("font_size",15)
    crouch_button.pressed.connect(_toggle_crouch)
    layer.add_child(crouch_button)

    drop_button = Button.new()
    drop_button.text = "ВЫБРОСИТЬ"
    drop_button.anchor_left = 1
    drop_button.anchor_right = 1
    drop_button.anchor_top = 1
    drop_button.anchor_bottom = 1
    drop_button.offset_left = -174
    drop_button.offset_right = -20
    drop_button.offset_top = -36
    drop_button.offset_bottom = -4
    drop_button.add_theme_font_size_override("font_size", 13)
    drop_button.add_theme_stylebox_override("normal", _ui_style(Color(0.32, 0.15, 0.12, 0.9), Color(0.9, 0.65, 0.55), 10))
    drop_button.focus_mode = Control.FOCUS_NONE
    drop_button.pressed.connect(_drop_selected_item)
    layer.add_child(drop_button)

    end_panel = Panel.new()
    end_panel.visible = false
    end_panel.anchor_left = 0.2
    end_panel.anchor_right = 0.8
    end_panel.anchor_top = 0.28
    end_panel.anchor_bottom = 0.72
    end_panel.add_theme_stylebox_override("panel", _ui_style(Color(0.035, 0.055, 0.065, 0.96), Color(0.88, 0.76, 0.48), 16))
    layer.add_child(end_panel)
    var end_label := Label.new()
    end_label.text = "ПОБЕГ УДАЛСЯ!"
    end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    end_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    end_label.add_theme_font_size_override("font_size", 24)
    end_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.78))
    end_label.anchor_left = 0.06
    end_label.anchor_right = 0.94
    end_label.anchor_top = 0.04
    end_label.anchor_bottom = 0.68
    end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    end_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    end_panel.add_child(end_label)

    var retry_button := Button.new()
    retry_button.name = "RetryButton"
    retry_button.text = "ПОПРОБОВАТЬ СНОВА"
    retry_button.anchor_left = 0.16
    retry_button.anchor_right = 0.84
    retry_button.anchor_top = 0.74
    retry_button.anchor_bottom = 0.94
    retry_button.add_theme_font_size_override("font_size", 20)
    retry_button.focus_mode = Control.FOCUS_NONE
    retry_button.pressed.connect(_restart_game)
    end_panel.add_child(retry_button)
    _refresh_inventory_ui()

func _ui_style(bg: Color, border_color: Color, radius: int) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = bg
    style.border_color = border_color
    style.set_border_width_all(2)
    style.set_corner_radius_all(radius)
    style.content_margin_left = 6
    style.content_margin_right = 6
    style.content_margin_top = 4
    style.content_margin_bottom = 4
    return style

func _select_inventory_slot(index: int) -> void:
    selected_slot = clampi(index, 0, 4)
    _refresh_inventory_ui()

func _refresh_inventory_ui() -> void:
    if inventory_buttons.is_empty():
        return
    var names := {
        "key_class": "Ключ класса",
        "key_vase": "Ключ вазы",
        "scissors": "Ножницы",
        "key_gym": "Ключ зала",
        "exit_key": "Ключ выхода",
        "heli_blades": "Лопасти",
        "heli_key": "Ключ вертолёта",
        "snow_wheels": "Колёса",
        "snow_engine": "Двигатель",
        "snow_key": "Ключ машины",
        "crowbar": "Лом",
        "key_bush": "Ключ кустов",
        "key_roof": "Ключ крыши",
        "key_cabinet": "Ключ спортзала",
        "battery": "Батарейка",
        "screwdriver": "Отвёртка",
        "phone": "Телефон",
        "charger": "Зарядка",
        "switch_a": "Выключатель 1",
        "switch_b": "Выключатель 2",
        "switch_c": "Выключатель 3"
    }
    for i in range(5):
        var item_id := inventory_slots[i]
        var caption := str(i + 1) + "\nПУСТО"
        if item_id != "":
            caption = str(i + 1) + "\n" + str(names.get(item_id, item_id))
        inventory_buttons[i].text = caption
        inventory_buttons[i].modulate = Color(1.0, 0.88, 0.58) if i == selected_slot else Color.WHITE

func _drop_selected_item() -> void:
    var item_id := inventory_slots[selected_slot]
    if item_id == "":
        return
    inventory.erase(item_id)
    inventory_slots[selected_slot] = ""
    for item in world_items:
        if is_instance_valid(item) and item.get_meta("item_id", "") == item_id:
            item.global_position = player.global_position + (-player.global_transform.basis.z * 1.3) + Vector3(0, 0.2, 0)
            item.visible = true
            item.set_meta("taken", false)
            break
    _refresh_inventory_ui()
    _message("Предмет выброшен.")

func _on_joystick_input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        if event.pressed:
            joystick_touch = event.index
            _set_joystick(event.position)
        elif event.index == joystick_touch:
            joystick_touch = -1
            move_axis = Vector2.ZERO
            if is_instance_valid(joystick_knob):
                joystick_knob.position = joystick.size * 0.5 - joystick_knob.size * 0.5
    elif event is InputEventScreenDrag and event.index == joystick_touch:
        _set_joystick(event.position)

func _set_joystick(pos: Vector2) -> void:
    var center := joystick.size * 0.5
    var offset := pos - center
    move_axis = offset / 62.0
    if move_axis.length() > 1.0:
        move_axis = move_axis.normalized()
    if is_instance_valid(joystick_knob):
        joystick_knob.position = center - joystick_knob.size * 0.5 + move_axis * 34.0

func _input(event: InputEvent) -> void:
    var viewport_size := get_viewport().get_visible_rect().size
    if event is InputEventScreenTouch:
        if event.pressed and game_started and event.position.x > viewport_size.x * 0.18 and event.position.y < viewport_size.y - 190:
            _try_interact_from_screen(event.position)
        if event.pressed and event.position.x > viewport_size.x * 0.42 and event.position.y < viewport_size.y - 190:
            look_touch = event.index
        elif not event.pressed and event.index == look_touch:
            look_touch = -1
    elif event is InputEventScreenDrag and event.index == look_touch:
        look_delta += event.relative
    elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
        look_delta += event.relative
    elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _process(delta: float) -> void:
    if not game_started or game_over:
        return
    _update_target()
    if interaction_message_timer > 0.0:
        interaction_message_timer = maxf(0.0, interaction_message_timer - delta)
        prompt_label.text = interaction_message
    elif enemy_active and enemy_alerted and not _enemy_can_see_player():
        prompt_label.text = "Егор: «Где же ты? Если найду — тебе конец!»"
    else:
        prompt_label.text = current_hint
    _update_status()

func _physics_process(delta: float) -> void:
    if not game_started or game_over:
        return
    camera.rotation.x = clamp(camera.rotation.x - look_delta.y * look_sensitivity, -1.35, 1.35)
    player.rotation.y -= look_delta.x * look_sensitivity
    look_delta = Vector2.ZERO
    var axis := move_axis
    if Input.is_key_pressed(KEY_W): axis.y -= 1
    if Input.is_key_pressed(KEY_S): axis.y += 1
    if Input.is_key_pressed(KEY_A): axis.x -= 1
    if Input.is_key_pressed(KEY_D): axis.x += 1
    axis = axis.limit_length(1.0)
    var direction := (player.transform.basis * Vector3(axis.x,0,axis.y)).normalized()
    var wants_sprint := sprinting or Input.is_key_pressed(KEY_SHIFT)
    if wants_sprint and axis.length() > 0.1 and stamina > 0.0 and not crouching:
        stamina = maxf(0.0,stamina-delta*27.0)
    else:
        stamina = minf(100.0,stamina+delta*17.0)
    var current_speed := SPRINT_SPEED if wants_sprint and stamina > 0.0 and not crouching else SPEED
    if crouching:
        current_speed *= 0.48
    player.velocity.x = direction.x * current_speed
    player.velocity.z = direction.z * current_speed
    if not player.is_on_floor():
        player.velocity.y -= 20.0 * delta
    elif Input.is_key_pressed(KEY_SPACE):
        player.velocity.y = 6.0
    player.move_and_slide()

    if enemy_active and is_instance_valid(enemy):
        var can_see := enemy_hunt_enabled and _enemy_can_see_player()
        if can_see:
            enemy_last_seen = player.global_position
            enemy_alerted = true
            enemy_search_timer = 14.0
            enemy_search_step = 0

        var target_position: Vector3
        var move_speed := 2.45
        if enemy_alerted and enemy_hunt_enabled:
            move_speed = maxf(enemy_speed,5.6)
            if can_see:
                target_position = player.global_position
                enemy_last_seen = target_position
            else:
                # После потери игрока Егор проверяет несколько точек вокруг места,
                # где видел его в последний раз, затем возвращается к патрулю.
                enemy_search_timer = maxf(0.0,enemy_search_timer-delta)
                var search_offsets := [
                    Vector3(2.4,0.0,0.0),Vector3(0.0,0.0,2.4),
                    Vector3(-2.4,0.0,0.0),Vector3(0.0,0.0,-2.4),
                    Vector3(1.6,0.0,1.6),Vector3(-1.6,0.0,-1.6)
                ]
                target_position = enemy_last_seen + search_offsets[enemy_search_step % search_offsets.size()]
                if enemy.global_position.distance_to(target_position) < 0.95:
                    enemy_search_step += 1
                if enemy_search_timer <= 0.0:
                    enemy_alerted = false
                    enemy_path.clear()
                    enemy_path_timer = 0.0
        else:
            if enemy_patrol_points.is_empty():
                return
            target_position = enemy_patrol_points[enemy_patrol_index]
            move_speed = 2.45
            if enemy.global_position.distance_to(target_position) < 1.35:
                enemy_patrol_index = (enemy_patrol_index+1) % enemy_patrol_points.size()
                target_position = enemy_patrol_points[enemy_patrol_index]
                enemy_path.clear()
                enemy_path_index = 0
                enemy_path_timer = 0.0
                enemy_path_goal_valid = false

        enemy_path_timer -= delta
        var goal_changed := not enemy_path_goal_valid or enemy_path_goal.distance_to(target_position) > (1.35 if enemy_alerted else 0.45)
        if enemy_path_timer <= 0.0 and (goal_changed or enemy_path.is_empty()):
            _refresh_enemy_path(target_position)
            enemy_path_timer = 0.85 if enemy_alerted else 1.15

        while enemy_path_index < enemy_path.size() and enemy.global_position.distance_to(enemy_path[enemy_path_index]) < 0.8:
            enemy_path_index += 1

        # Не идёт напрямик сквозь стену к цели: двигается только по рассчитанным узлам.
        var next_position := enemy.global_position
        if enemy_path_index < enemy_path.size():
            next_position = enemy_path[enemy_path_index]
        elif can_see:
            next_position = player.global_position
        var flat_target := Vector3(next_position.x-enemy.global_position.x,0.0,next_position.z-enemy.global_position.z)
        if flat_target.length() > 0.22:
            var move_direction := flat_target.normalized()
            if not _enemy_direction_clear(move_direction,0.72):
                var left := Vector3(-move_direction.z,0.0,move_direction.x)
                var right := -left
                if _enemy_direction_clear(left,0.95):
                    move_direction = (move_direction*0.25+left*0.75).normalized()
                elif _enemy_direction_clear(right,0.95):
                    move_direction = (move_direction*0.25+right*0.75).normalized()
                else:
                    enemy.velocity.x = 0.0
                    enemy.velocity.z = 0.0
                    enemy_path_timer = 0.0
            enemy.look_at(Vector3(enemy.global_position.x+move_direction.x,enemy.global_position.y,enemy.global_position.z+move_direction.z))
            enemy.velocity.x = move_direction.x*move_speed
            enemy.velocity.z = move_direction.z*move_speed
            var height_delta := next_position.y-enemy.global_position.y
            if absf(height_delta) > 0.28 and enemy.is_on_floor():
                enemy.velocity.y = clampf(height_delta*2.0,-2.8,2.8)
        else:
            enemy.velocity.x = move_toward(enemy.velocity.x,0.0,12.0*delta)
            enemy.velocity.z = move_toward(enemy.velocity.z,0.0,12.0*delta)

        if not enemy.is_on_floor():
            enemy.velocity.y -= 20.0*delta
        elif enemy.velocity.y < 0.0:
            enemy.velocity.y = 0.0
        enemy.move_and_slide()

        # Детектор застревания: если скорость задана, но Егор почти не сместился,
        # он сбрасывает маршрут, делает безопасный шаг назад и ищет путь заново.
        enemy_recovery_cooldown = maxf(0.0,enemy_recovery_cooldown-delta)
        var moved_distance := enemy.global_position.distance_to(enemy_previous_position)
        if moved_distance < 0.055 and Vector2(enemy.velocity.x,enemy.velocity.z).length() > 0.8:
            enemy_stuck_timer += delta
        else:
            enemy_stuck_timer = maxf(0.0,enemy_stuck_timer-delta*2.0)
        enemy_previous_position = enemy.global_position
        if enemy_stuck_timer > 0.9 and enemy_recovery_cooldown <= 0.0:
            enemy_stuck_timer = 0.0
            enemy_recovery_cooldown = 1.0
            enemy_path.clear()
            enemy_path_index = 0
            enemy_path_timer = 0.0
            enemy_path_goal_valid = false
            var escape_dirs := [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]
            var escaped := false
            for escape_dir in escape_dirs:
                if _enemy_direction_clear(escape_dir,1.35):
                    enemy.velocity.x = escape_dir.x*2.2
                    enemy.velocity.z = escape_dir.z*2.2
                    enemy.move_and_slide()
                    escaped = true
                    break
            if not escaped:
                var safe_id := _nearest_enemy_nav_point(enemy.global_position)
                if safe_id >= 0:
                    var safe_position := enemy_navigation.get_point_position(safe_id)
                    if enemy.global_position.distance_to(safe_position) > 1.8:
                        enemy.global_position = safe_position + Vector3(0,0.15,0)
            _refresh_enemy_path(target_position)

        if enemy_hunt_enabled and enemy.global_position.distance_to(player.global_position) < 1.35:
            _caught()


func _enemy_direction_clear(direction: Vector3,distance: float) -> bool:
    if direction.length_squared() < 0.001:
        return false
    var ray_start := enemy.global_position + Vector3(0,1.0,0)
    var ray_end := ray_start + direction.normalized()*distance
    var query := PhysicsRayQueryParameters3D.create(ray_start,ray_end)
    query.collision_mask = 1
    query.exclude = [enemy.get_rid(),player.get_rid()]
    return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func _toggle_crouch() -> void:
    crouching = not crouching
    if is_instance_valid(player_capsule):
        var capsule_shape := player_capsule.shape as CapsuleShape3D
        capsule_shape.height = 1.25 if crouching else 1.8
        player_capsule.position.y = 0.63 if crouching else 0.9
    camera.position.y = 1.08 if crouching else 1.58
    _message("Ты присел." if crouching else "Ты встал.")

func _jump() -> void:
    if player.is_on_floor():
        player.velocity.y = 6.0

func _enemy_can_see_player() -> bool:
    if is_hidden:
        return false
    var from := enemy.global_position + Vector3(0,1.8,0)
    var to := player.global_position + Vector3(0,1.35,0)
    var vision_range := 13.0 if crouching else 32.0
    if from.distance_to(to) > vision_range:
        return false
    var query := PhysicsRayQueryParameters3D.create(from, to)
    query.collision_mask = 1
    query.exclude = [player.get_rid(),enemy.get_rid()]
    return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func _show_main_menu() -> void:
    menu_layer = CanvasLayer.new()
    menu_layer.layer = 20
    add_child(menu_layer)
    var bg := ColorRect.new()
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    bg.color = Color(0.035,0.055,0.07,0.98)
    menu_layer.add_child(bg)
    var title := Label.new()
    title.text = "ПОБЕГ ОТ ЕГОРА 3D"
    title.anchor_left = 0.08
    title.anchor_right = 0.92
    title.anchor_top = 0.10
    title.anchor_bottom = 0.25
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 40)
    title.add_theme_color_override("font_color", Color(0.96,0.85,0.62))
    menu_layer.add_child(title)
    var subtitle := Label.new()
    subtitle.text = "ЗИМНЯЯ ШКОЛА • СТЕЛС • ГОЛОВОЛОМКИ"
    subtitle.anchor_left = 0.1
    subtitle.anchor_right = 0.9
    subtitle.anchor_top = 0.24
    subtitle.anchor_bottom = 0.32
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle.add_theme_font_size_override("font_size", 16)
    subtitle.add_theme_color_override("font_color", Color(0.72,0.79,0.82))
    menu_layer.add_child(subtitle)
    var play := Button.new()
    play.text = "ИГРАТЬ"
    play.anchor_left = 0.3
    play.anchor_right = 0.7
    play.anchor_top = 0.38
    play.anchor_bottom = 0.49
    play.add_theme_font_size_override("font_size", 25)
    play.pressed.connect(_show_mode_menu)
    menu_layer.add_child(play)
    var continue_button := Button.new()
    continue_button.text = "ПРОДОЛЖИТЬ — НЕТ СОХРАНЕНИЯ"
    continue_button.disabled = not FileAccess.file_exists("user://checkpoint.cfg")
    continue_button.pressed.connect(_continue_game)
    continue_button.anchor_left = 0.3
    continue_button.anchor_right = 0.7
    continue_button.anchor_top = 0.51
    continue_button.anchor_bottom = 0.60
    continue_button.add_theme_font_size_override("font_size", 16)
    menu_layer.add_child(continue_button)
    var settings := Button.new()
    settings.text = "НАСТРОЙКИ"
    settings.anchor_left = 0.3
    settings.anchor_right = 0.7
    settings.anchor_top = 0.62
    settings.anchor_bottom = 0.71
    settings.pressed.connect(_show_settings)
    menu_layer.add_child(settings)
    var authors := Button.new()
    authors.text = "АВТОРЫ"
    authors.anchor_left = 0.3
    authors.anchor_right = 0.7
    authors.anchor_top = 0.73
    authors.anchor_bottom = 0.82
    authors.pressed.connect(_show_authors)
    menu_layer.add_child(authors)
    var quit_button := Button.new()
    quit_button.text = "ВЫХОД"
    quit_button.anchor_left = 0.3
    quit_button.anchor_right = 0.7
    quit_button.anchor_top = 0.84
    quit_button.anchor_bottom = 0.93
    quit_button.pressed.connect(func(): get_tree().quit())
    menu_layer.add_child(quit_button)


func _show_settings() -> void:
    var dialog := AcceptDialog.new()
    dialog.title = "НАСТРОЙКИ"
    dialog.dialog_text = ""
    dialog.ok_button_text = "ГОТОВО"
    var layout := VBoxContainer.new()
    layout.custom_minimum_size = Vector2(420,220)
    dialog.add_child(layout)
    var sensitivity_label := Label.new()
    sensitivity_label.text = "Чувствительность камеры"
    layout.add_child(sensitivity_label)
    var sensitivity := HSlider.new()
    sensitivity.min_value = 0.001
    sensitivity.max_value = 0.008
    sensitivity.step = 0.0005
    sensitivity.value = look_sensitivity
    sensitivity.value_changed.connect(func(value: float): look_sensitivity = value)
    layout.add_child(sensitivity)
    var quality_label := Label.new()
    quality_label.text = "Качество графики"
    layout.add_child(quality_label)
    var quality := OptionButton.new()
    quality.add_item("Низкое")
    quality.add_item("Среднее")
    quality.add_item("Высокое")
    quality.select(1)
    quality.item_selected.connect(_apply_graphics_quality)
    layout.add_child(quality)
    var volume_label := Label.new()
    volume_label.text = "Общая громкость"
    layout.add_child(volume_label)
    var volume := HSlider.new()
    volume.min_value = 0.0
    volume.max_value = 1.0
    volume.step = 0.05
    volume.value = 0.8
    volume.value_changed.connect(func(value: float):
        var bus_index := AudioServer.get_bus_index("Master")
        if bus_index >= 0:
            AudioServer.set_bus_volume_db(bus_index,linear_to_db(maxf(value,0.001)))
    )
    layout.add_child(volume)
    add_child(dialog)
    dialog.popup_centered(Vector2i(520,360))


func _apply_graphics_quality(level: int) -> void:
    get_viewport().msaa_3d = Viewport.MSAA_DISABLED if level == 0 else (Viewport.MSAA_2X if level == 1 else Viewport.MSAA_4X)
    var world_env := get_node_or_null("WorldEnvironment") as WorldEnvironment
    if world_env and world_env.environment:
        world_env.environment.fog_enabled = level > 0
    for node in get_children():
        if node is DirectionalLight3D:
            node.shadow_enabled = level >= 2


func _show_authors() -> void:
    var dialog := AcceptDialog.new()
    dialog.title = "АВТОРЫ"
    dialog.dialog_text = "ПОБЕГ ОТ ЕГОРА 3D\\nИдея и сценарий: автор проекта\\nРазработка: игровой прототип"
    dialog.ok_button_text = "ЗАКРЫТЬ"
    add_child(dialog)
    dialog.popup_centered(Vector2i(500,220))


func _show_mode_menu() -> void:
    for child in menu_layer.get_children():
        child.queue_free()
    await get_tree().process_frame
    var bg := ColorRect.new()
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    bg.color = Color(0.035,0.055,0.07,0.98)
    menu_layer.add_child(bg)
    var title := Label.new()
    title.text = "ВЫБЕРИ РЕЖИМ"
    title.anchor_left = 0.1
    title.anchor_right = 0.9
    title.anchor_top = 0.2
    title.anchor_bottom = 0.38
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 34)
    menu_layer.add_child(title)
    var offline := Button.new()
    offline.text = "ОФЛАЙН"
    offline.anchor_left = 0.3
    offline.anchor_right = 0.7
    offline.anchor_top = 0.46
    offline.anchor_bottom = 0.62
    offline.add_theme_font_size_override("font_size", 26)
    offline.pressed.connect(_start_offline)
    menu_layer.add_child(offline)
    var network := Button.new()
    network.text = "СЕТЕВАЯ ИГРА — НЕДОСТУПНА"
    network.disabled = true
    network.anchor_left = 0.3
    network.anchor_right = 0.7
    network.anchor_top = 0.66
    network.anchor_bottom = 0.8
    menu_layer.add_child(network)

func _start_offline() -> void:
    DirAccess.remove_absolute(ProjectSettings.globalize_path("user://checkpoint.cfg"))
    mission_step = 0
    inventory.clear()
    inventory_slots = ["", "", "", "", ""]
    secrets_found = 0
    found_secret_ids.clear()
    menu_layer.queue_free()
    game_started = true
    enemy_active = true
    enemy_hunt_enabled = false
    game_start_ticks = Time.get_ticks_msec()
    _message("Егор: «О, пришёл! Сегодня будет интересный урок. Домой ты не уйдёшь!»")
    await get_tree().create_timer(2.5).timeout
    if not game_started or game_over:
        return
    _message("Егор отворачивается и считает до 15. Найди ключ в ящике учительского стола!")
    await get_tree().create_timer(15.0).timeout
    if game_started and not game_over:
        enemy_hunt_enabled = true
        enemy_alerted = false
        _message("Егор закончил считать. Он начал обходить школу!")

func _try_interact_from_screen(screen_position: Vector2) -> void:
    if camera == null or player == null or game_over:
        return
    var ray_origin := camera.project_ray_origin(screen_position)
    var ray_end := ray_origin + camera.project_ray_normal(screen_position) * 5.0
    var query := PhysicsRayQueryParameters3D.create(ray_origin,ray_end)
    query.collide_with_areas = true
    query.collide_with_bodies = false
    var hit := get_world_3d().direct_space_state.intersect_ray(query)
    if hit.is_empty():
        return
    var hit_node = hit.get("collider")
    if hit_node is Node3D and hit_node.has_meta("item_id"):
        if player.global_position.distance_to(hit_node.global_position) <= 4.5:
            interact_target = hit_node
            _interact()


func _update_target() -> void:
    interact_target = null
    current_hint = mission_names[clampi(mission_step,0,mission_names.size()-1)] + " | Джойстик — движение, свайп — обзор."
    var best := 4.5
    for item in world_items:
        if not is_instance_valid(item) or item.get_meta("taken", false):
            continue
        var dist := player.global_position.distance_to(item.global_position)
        var to_item := (item.global_position - camera.global_position).normalized()
        var facing := camera.global_transform.basis.z.dot(-to_item)
        if dist < best and facing > 0.35:
            best = dist
            interact_target = item
            current_hint = "Действие: " + item.name
    if player.global_position.distance_to(Vector3(0,0,22)) < 3.2 and inventory.has("exit_key"):
        current_hint = "Выход открыт. Найди детали одной из машин."

func _player_can_reach_item(item: Node3D) -> bool:
    var query := PhysicsRayQueryParameters3D.create(camera.global_position, item.global_position)
    query.exclude = [player.get_rid()]
    return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func _interact() -> void:
    if game_over or not game_started:
        return
    if interact_target == null:
        return
    var id: String = str(interact_target.get_meta("item_id",""))
    if id.begins_with("secret_"):
        interact_target.visible = false
        interact_target.set_meta("taken",true)
        if not found_secret_ids.has(id):
            found_secret_ids.append(id)
        secrets_found = mini(found_secret_ids.size(),7)
        _message("Секрет найден! Всего: %d/7" % secrets_found)
        return
    match id:
        "key_class":
            _pickup(interact_target,id)
            _consume_inventory_item("key_class")
            if is_instance_valid(class_door_barrier):
                class_door_barrier.queue_free()
            mission_step = 1
            _message("Дверь класса открыта. Теперь возьми ножницы со стола учителя.")
        "scissors":
            if mission_step < 1:
                _message("Сначала найди ключ на столе и открой дверь класса.")
                return
            _pickup(interact_target,id)
            mission_step = 2
            _message("Ножницы у тебя. Спускайся на первый этаж и иди в спортзал — там лежит баскетбольный мяч.")
        "basketball":
            if not inventory.has("scissors"):
                _message("Сначала возьми ножницы со стола учителя.")
                return
            ball_cut = true
            _consume_inventory_item("scissors")
            interact_target.visible = false
            interact_target.set_meta("taken",true)
            if is_instance_valid(gym_key_item):
                gym_key_item.visible = true
                gym_key_item.set_meta("taken",false)
            mission_step = 2
            _message("В мяче оказался ключ от подсобки спортзала. Забери его.")
        "key_gym":
            _pickup(interact_target,id)
            mission_step = 3
            _message("Ключ найден. Открой им дверь маленькой подсобки рядом со спортзалом.")
        "storeroom_door":
            if not inventory.has("key_gym"):
                _message("Подсобка заперта. Ключ лежал внутри баскетбольного мяча.")
                return
            _consume_inventory_item("key_gym")
            storeroom_open = true
            if is_instance_valid(storeroom_door_barrier):
                storeroom_door_barrier.queue_free()
            interact_target.visible = false
            interact_target.set_meta("taken",true)
            _set_campaign_item_visible("crowbar",true)
            mission_step = 3
            _message("Подсобка открыта. Забери лом у стеллажа.")
        "crowbar":
            _pickup(interact_target,id)
            mission_step = 4
            _message("Лом найден. Иди к запасному выходу и убери доски.")
        "boards":
            if not inventory.has("crowbar"):
                _message("Доски крепко прибиты. Нужен лом из подсобки спортзала.")
                return
            _consume_inventory_item("crowbar")
            interact_target.visible = false
            interact_target.set_meta("taken",true)
            if is_instance_valid(boards_barrier):
                boards_barrier.queue_free()
            if is_instance_valid(yard_door_barrier):
                yard_door_barrier.queue_free()
            door_out_open = true
            mission_step = 5
            _message("Доски убраны, запасной выход открыт! Во дворе выбери один из двух способов побега.")
        "heli_blades","heli_key","snow_wheels","snow_engine","snow_key":
            _pickup(interact_target,id)
            _message("Деталь добавлена. Осмотри транспорт и собери всё необходимое для запуска.")
        "heli_exit":
            if not inventory.has("heli_blades") or not inventory.has("heli_key"):
                _message("Для вертолёта нужны лопасти и ключ. Они находятся на крыше.")
                return
            _finish("helicopter")
        "snow_exit":
            if not inventory.has("snow_wheels") or not inventory.has("snow_engine") or not inventory.has("snow_key"):
                _message("Для снегоуборщика нужны колёса, двигатель и ключ. Все детали лежат во дворе.")
                return
            _finish("snowblower")
        "hiding_spot":
            is_hidden = not is_hidden
            player.visible = not is_hidden
            _message("Ты спрятался в шкафчике. Нажми ДЕЙСТВИЕ, чтобы выйти." if is_hidden else "Ты вышел из укрытия.")
        _:
            _message("С этим предметом сейчас ничего делать не нужно.")
    _update_status()

func _consume_inventory_item(item_id: String) -> void:
    inventory.erase(item_id)
    for i in range(inventory_slots.size()):
        if inventory_slots[i] == item_id:
            inventory_slots[i] = ""
    _refresh_inventory_ui()


func _activate_switch(switch_item: Node3D) -> void:
    if switch_item.get_meta("taken",false):
        _message("Этот выключатель уже включён.")
        return
    switch_item.set_meta("taken",true)
    switch_item.visible = false
    switches_activated += 1
    _message("Выключатели включены: %d/3" % switches_activated)
    if switches_activated >= 3:
        power_on = true
        if inventory.has("charger"):
            phone_charged = true
            _consume_inventory_item("charger")
        _message("Электричество восстановлено! Телефон можно зарядить.")


func _set_campaign_item_visible(item_id: String, is_visible: bool) -> void:
    for item in world_items:
        if is_instance_valid(item) and str(item.get_meta("item_id","")) == item_id:
            item.visible = is_visible
            item.set_meta("taken",not is_visible)


func _find_item(n: String) -> Node3D:
    for node in get_children():
        if node.name == n:
            return node
    return null

func _pickup(item: Node3D, id: String) -> void:
    if inventory.has(id):
        return
    var free_slot := -1
    for i in range(inventory_slots.size()):
        if inventory_slots[i] == "":
            free_slot = i
            break
    if free_slot == -1:
        _message("Все 5 слотов заняты! Выбери предмет и нажми «ВЫБРОСИТЬ».")
        return
    inventory[id] = true
    inventory_slots[free_slot] = id
    item.set_meta("taken",true)
    item.visible = false
    _refresh_inventory_ui()
    _message("Найдено: " + item.name)

func _update_status() -> void:
    var count := inventory.size()
    status_label.text = "ПОБЕГ ОТ ЕГОРА 3D\nЗадание %d/%d | Предметов: %d | Секреты: %d/7\nВыносливость: %d%%\n%s" % [mini(mission_step+1,mission_names.size()),mission_names.size(),count,secrets_found,int(stamina),mission_names[clampi(mission_step,0,mission_names.size()-1)]]

func _mark(id: String) -> String:
    return "✓" if inventory.has(id) else "—"

func _message(t: String) -> void:
    interaction_message = t
    interaction_message_timer = 3.0
    if is_instance_valid(prompt_label):
        prompt_label.text = t
    if game_started and is_instance_valid(player):
        _save_checkpoint()

func _save_checkpoint() -> void:
    var save := ConfigFile.new()
    save.set_value("game","mission_step",mission_step)
    save.set_value("game","inventory",inventory.keys())
    var taken_items: Array[String] = []
    for item in world_items:
        if is_instance_valid(item) and item.get_meta("taken",false):
            taken_items.append(str(item.get_meta("item_id","")))
    save.set_value("game","taken_items",taken_items)
    save.set_value("game","secrets",found_secret_ids)
    save.set_value("game","player_position",player.global_position)
    save.set_value("game","enemy_position",enemy.global_position)
    save.set_value("game","enemy_alerted",enemy_alerted)
    save.set_value("game","enemy_last_seen",enemy_last_seen)
    save.set_value("game","computer_solved",computer_solved)
    save.set_value("game","ball_cut",ball_cut)
    save.set_value("game","locker_unlocked",locker_unlocked)
    save.set_value("game","storeroom_open",storeroom_open)
    save.set_value("game","door_out_open",door_out_open)
    save.set_value("game","power_on",power_on)
    save.set_value("game","phone_charged",phone_charged)
    save.set_value("game","phone_called",phone_called)
    save.set_value("game","switches_activated",switches_activated)
    save.set_value("game","elapsed",int((Time.get_ticks_msec()-game_start_ticks)/1000))
    save.save("user://checkpoint.cfg")


func _continue_game() -> void:
    var save := ConfigFile.new()
    if save.load("user://checkpoint.cfg") != OK:
        _message("Сохранение не найдено.")
        return
    menu_layer.queue_free()
    mission_step = int(save.get_value("game","mission_step",0))
    inventory.clear()
    inventory_slots = ["", "", "", "", ""]
    var saved_items: Array = save.get_value("game","inventory",[])
    var saved_taken: Array = save.get_value("game","taken_items",[])
    for item_index in range(mini(saved_items.size(),inventory_slots.size())):
        var item_id := str(saved_items[item_index])
        inventory[item_id] = true
        inventory_slots[item_index] = item_id
    found_secret_ids.clear()
    for secret_id in save.get_value("game","secrets",[]):
        found_secret_ids.append(str(secret_id))
    secrets_found = found_secret_ids.size()
    for item in world_items:
        if not is_instance_valid(item):
            continue
        var item_id := str(item.get_meta("item_id",""))
        if inventory.has(item_id) or found_secret_ids.has(item_id) or saved_taken.has(item_id):
            item.visible = false
            item.set_meta("taken",true)
    computer_solved = bool(save.get_value("game","computer_solved",false))
    ball_cut = bool(save.get_value("game","ball_cut",false))
    locker_unlocked = bool(save.get_value("game","locker_unlocked",false))
    storeroom_open = bool(save.get_value("game","storeroom_open",false))
    door_out_open = bool(save.get_value("game","door_out_open",false))
    power_on = bool(save.get_value("game","power_on",false))
    phone_charged = bool(save.get_value("game","phone_charged",false))
    phone_called = bool(save.get_value("game","phone_called",false))
    switches_activated = int(save.get_value("game","switches_activated",0))
    if mission_step >= 1 and is_instance_valid(class_door_barrier):
        class_door_barrier.queue_free()
    if ball_cut:
        _set_campaign_item_visible("basketball",false)
        _set_campaign_item_visible("key_gym",not inventory.has("key_gym") and not storeroom_open)
    if storeroom_open:
        if is_instance_valid(storeroom_door_barrier):
            storeroom_door_barrier.queue_free()
        _set_campaign_item_visible("storeroom_door",false)
        _set_campaign_item_visible("crowbar",not inventory.has("crowbar") and not door_out_open)
    if door_out_open:
        if is_instance_valid(boards_barrier):
            boards_barrier.queue_free()
        if is_instance_valid(yard_door_barrier):
            yard_door_barrier.queue_free()
    player.global_position = save.get_value("game","player_position",player.global_position)
    enemy.global_position = save.get_value("game","enemy_position",enemy.global_position)
    enemy_alerted = bool(save.get_value("game","enemy_alerted",false))
    enemy_last_seen = save.get_value("game","enemy_last_seen",Vector3.ZERO)
    game_start_ticks = Time.get_ticks_msec()-int(save.get_value("game","elapsed",0))*1000
    game_started = true
    enemy_active = true
    enemy_hunt_enabled = true
    _refresh_inventory_ui()
    _update_status()
    _message("Продолжаем с последней контрольной точки.")


func _restart_game() -> void:
    get_tree().reload_current_scene()

func _caught() -> void:
    game_over = true
    enemy_active = false
    end_panel.visible = true
    var label := end_panel.get_child(0) as Label
    label.text = "ЕГОР: «ГДЕ ЖЕ ТЫ? АГА, НАШЁЛ!»\nЕГОР ПОЙМАЛ ТЕБЯ\nНажми перезапуск, чтобы попробовать снова."

func _finish(which: String) -> void:
    game_over = true
    ending_done = true
    ending_choice = which
    enemy_active = false
    end_panel.visible = true
    var label := end_panel.get_child(0) as Label
    var elapsed := int((Time.get_ticks_msec()-game_start_ticks)/1000)
    if which == "helicopter":
        label.text = "КОНЦОВКА: ВЕРТОЛЁТ\nТы закрепил лопасти и запустил вертолёт. Друзья помогли выбраться, и вы улетели от школы!\nВремя: %02d:%02d\nСекреты: %d/7" % [elapsed/60,elapsed%60,secrets_found]
    elif which == "snowblower":
        label.text = "КОНЦОВКА: СНЕЖНЫЙ МАРШРУТ\nТы собрал снегоуборщик. Друзья сели рядом, и вы пробились через снежную дорогу!\nВремя: %02d:%02d\nСекреты: %d/7" % [elapsed/60,elapsed%60,secrets_found]
    elif which == "bad":
        label.text = "КОНЦОВКА: ПОСЛЕДНИЙ УРОК\nЕгор преградил дорогу. Экран темнеет…\nТы снова за партой в кабинете №21.\nЕгор: «Ну что, начнём сначала?»"
    else:
        label.text = "Егор поймал тебя! Попробуй ещё раз."

func _make_material(color: Color, rough: float = 0.8, metal: float = 0.0) -> StandardMaterial3D:
    var mat := StandardMaterial3D.new()
    mat.albedo_color = color
    mat.roughness = rough
    mat.metallic = metal
    return mat

func _add_capsule_part(parent: Node3D, pos: Vector3, radius: float, height: float, mat: Material) -> void:
    var part := MeshInstance3D.new()
    var mesh := CapsuleMesh.new()
    mesh.radius = radius
    mesh.height = height
    part.mesh = mesh
    part.position = pos
    part.material_override = mat
    parent.add_child(part)

func _add_sphere_child(parent: Node3D, pos: Vector3, radius: float, mat: Material) -> void:
    var part := MeshInstance3D.new()
    var mesh := SphereMesh.new()
    mesh.radius = radius
    mesh.height = radius * 2.0
    part.mesh = mesh
    part.position = pos
    part.material_override = mat
    parent.add_child(part)

func _detail_box(n: String, p: Vector3, size: Vector3, color: Color, metal: float = 0.0) -> MeshInstance3D:
    var node := MeshInstance3D.new()
    node.name = n
    node.position = p
    var mesh := BoxMesh.new()
    mesh.size = size
    node.mesh = mesh
    node.material_override = _make_material(color, 0.78, metal)
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
    add_child(node)
    return node

func _solid_detail_box(n: String, p: Vector3, size: Vector3, color: Color, metal: float = 0.0) -> StaticBody3D:
    var body := StaticBody3D.new()
    body.name = n
    body.position = p
    var mesh_node := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
    mesh_node.mesh = mesh
    mesh_node.material_override = _make_material(color,0.78,metal)
    mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
    body.add_child(mesh_node)
    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = size
    collision.shape = shape
    body.add_child(collision)
    add_child(body)
    return body

func _add_collision_box(n: String, p: Vector3, size: Vector3) -> StaticBody3D:
    var body := StaticBody3D.new()
    body.name = n
    body.position = p
    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = size
    collision.shape = shape
    body.add_child(collision)
    add_child(body)
    return body

func _build_school_desk(n: String, x: float, z: float, floor_y: float) -> void:
    var top_color := Color(0.57,0.39,0.24)
    var frame_color := Color(0.24,0.28,0.29)
    var seat_color := Color(0.40,0.25,0.16)
    _desk_collision_box(n+" — столешница",Vector3(x,floor_y+0.86,z),Vector3(1.75,0.14,0.95),top_color)
    for dx in [-0.73,0.73]:
        for dz in [-0.34,0.34]:
            _desk_collision_box(n+" — ножка",Vector3(x+dx,floor_y+0.43,z+dz),Vector3(0.09,0.86,0.09),frame_color,0.55)
    _desk_collision_box(n+" — сиденье",Vector3(x,floor_y+0.48,z+1.05),Vector3(0.92,0.12,0.78),seat_color)
    _desk_collision_box(n+" — спинка",Vector3(x,floor_y+0.91,z+1.43),Vector3(0.92,0.78,0.12),seat_color)


func _desk_collision_box(n: String,p: Vector3,size: Vector3,color: Color,metal: float = 0.0) -> StaticBody3D:
    var body := _solid_detail_box(n,p,size,color,metal)
    # Столы остаются твёрдыми для игрока, но Егор не цепляется за ножки и края.
    body.collision_layer = 2
    return body

func _build_school_details() -> void:
    var wood := Color(0.42,0.25,0.14)
    var wood_top := Color(0.58,0.39,0.24)
    var steel := Color(0.28,0.31,0.34)
    var glass := _make_material(Color(0.22,0.42,0.55,0.58), 0.18, 0.18)
    glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    # First-floor desks use realistic proportions and solid collision.
    for row in range(3):
        for col in range(3):
            var x := -13.0 + float(col)*4.0
            var z := -15.0 + float(row)*4.0
            _build_school_desk("Парта 1 этажа",x,z,0.0)
    # Lockers in the hallway with doors, vents and handles.
    for i in range(7):
        var x := -17.0 + float(i) * 2.0
        _solid_detail_box("Школьный шкафчик",Vector3(x,1.25,-1.0),Vector3(1.65,2.5,0.72),Color(0.22,0.32,0.36),0.25)
        _detail_box("Дверца шкафчика", Vector3(x,1.25,-0.61), Vector3(1.48,2.32,0.06), Color(0.32,0.43,0.47), 0.2)
        _detail_box("Ручка шкафчика", Vector3(x+0.48,1.28,-0.54), Vector3(0.06,0.18,0.05), Color(0.76,0.72,0.58), 0.75)
        for vent in range(3):
            _detail_box("Вентиляция", Vector3(x,1.92+float(vent)*0.1,-0.535), Vector3(0.42,0.025,0.018), steel, 0.3)
    # Windows with frames along the outer walls.
    for i in range(5):
        var z := -16.0 + float(i) * 7.0
        _detail_box("Оконное стекло", Vector3(-20.72,2.55,z), Vector3(0.05,1.65,4.2), Color(0.22,0.39,0.52))
        _detail_box("Подоконник", Vector3(-20.42,1.68,z), Vector3(0.55,0.12,4.5), Color(0.78,0.78,0.72))
        for dz in [-2.15,2.15]:
            _detail_box("Оконная рама", Vector3(-20.38,2.55,z+dz), Vector3(0.12,1.85,0.12), Color(0.83,0.84,0.81))
        _detail_box("Перемычка окна", Vector3(-20.38,2.55,z), Vector3(0.12,0.09,4.3), Color(0.83,0.84,0.81))
    # Gym floor markings and basketball hoops.
    for x in [-14.0,-2.0]:
        _detail_box("Линия площадки", Vector3(x,0.065,13), Vector3(0.07,0.018,7.2), Color(0.92,0.86,0.68))
    _detail_box("Щит баскетбольный", Vector3(-8,3.15,8.0), Vector3(2.0,1.2,0.12), Color(0.82,0.85,0.83))
    _detail_box("Кольцо", Vector3(-8,2.62,7.55), Vector3(0.85,0.06,0.08), Color(0.88,0.25,0.08), 0.4)
    # Outdoor details: lamps, trees, benches and helicopter/snow machine silhouettes.
    for x in [-18.0,18.0]:
        _solid_detail_box("Столб фонаря",Vector3(x,2.8,31),Vector3(0.16,5.6,0.16),steel,0.65)
        _detail_box("Фонарь", Vector3(x,5.7,31), Vector3(0.8,0.16,0.42), Color(1.0,0.85,0.55))
    for x in [-17.0,17.0]:
        var trunk := _solid_detail_box("Ствол дерева",Vector3(x,1.1,38),Vector3(0.48,2.2,0.48),Color(0.28,0.18,0.1))
        var crown := MeshInstance3D.new()
        var crown_mesh := SphereMesh.new()
        crown_mesh.radius = 1.45
        crown_mesh.height = 2.9
        crown.mesh = crown_mesh
        crown.position = Vector3(x,3.0,38)
        crown.material_override = _make_material(Color(0.12,0.28,0.16), 1.0)
        add_child(crown)
    _solid_detail_box("Скамейка сиденье",Vector3(0,0.62,37),Vector3(3.0,0.16,0.65),wood)
    _solid_detail_box("Скамейка спинка",Vector3(0,1.05,37.28),Vector3(3.0,0.75,0.14),wood)
    # Vehicle bodywork and rotor assembly make the escape objectives readable.
    _solid_detail_box("Корпус вертолёта",Vector3(-10,6.0,29),Vector3(3.8,1.45,2.0),Color(0.22,0.34,0.25),0.22)
    _solid_detail_box("Кабина вертолёта",Vector3(-10,6.62,28.82),Vector3(1.55,0.72,1.65),Color(0.18,0.42,0.54),0.2)
    _solid_detail_box("Хвост вертолёта",Vector3(-7.3,6.15,29),Vector3(2.0,0.32,0.38),Color(0.22,0.34,0.25))
    _detail_box("Ротор", Vector3(-10,7.05,29), Vector3(6.2,0.08,0.24), Color(0.15,0.16,0.17), 0.4)
    _solid_detail_box("Корпус снегоуборщика",Vector3(10,0.85,29),Vector3(3.0,1.25,1.8),Color(0.72,0.34,0.08),0.18)
    _solid_detail_box("Кабина снегоуборщика",Vector3(10,1.55,28.7),Vector3(1.35,0.72,1.3),Color(0.2,0.34,0.42),0.2)
    # School signage and doors.
    _detail_box("Табличка КЛАСС", Vector3(6.72,2.8,-12), Vector3(0.08,0.55,2.3), Color(0.08,0.18,0.26))
    _detail_box("Дверь спортзала", Vector3(-8,1.5,8.22), Vector3(2.1,3.0,0.12), Color(0.38,0.24,0.14))
    _detail_box("Дверная ручка", Vector3(-7.2,1.55,8.1), Vector3(0.08,0.22,0.08), Color(0.82,0.72,0.48), 0.8)


func _detail_cylinder(n: String, p: Vector3, radius: float, height: float, color: Color, metal: float = 0.0, sides: int = 24) -> MeshInstance3D:
    var node := MeshInstance3D.new()
    node.name = n
    node.position = p
    var mesh := CylinderMesh.new()
    mesh.top_radius = radius
    mesh.bottom_radius = radius
    mesh.height = height
    mesh.radial_segments = sides
    node.mesh = mesh
    node.material_override = _make_material(color, 0.72, metal)
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
    add_child(node)
    return node

func _detail_torus(n: String, p: Vector3, inner: float, outer: float, color: Color, metal: float = 0.0) -> MeshInstance3D:
    var node := MeshInstance3D.new()
    node.name = n
    node.position = p
    var mesh := TorusMesh.new()
    mesh.inner_radius = inner
    mesh.outer_radius = outer
    mesh.rings = 24
    mesh.ring_segments = 12
    node.mesh = mesh
    node.material_override = _make_material(color, 0.48, metal)
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
    add_child(node)
    return node

func _build_vase_model(origin: Vector3) -> void:
    var ceramic := _make_material(Color(0.10,0.38,0.55), 0.2, 0.12)
    var glaze := _make_material(Color(0.28,0.67,0.79), 0.18, 0.08)
    var base := _detail_cylinder("Ваза — основание", origin + Vector3(0,0.08,0), 0.28, 0.16, Color(0.08,0.29,0.43))
    base.scale.x = 1.0
    var foot := _detail_cylinder("Ваза — ножка", origin + Vector3(0,0.2,0), 0.17, 0.16, ceramic.albedo_color)
    var body := MeshInstance3D.new()
    body.name = "Ваза — округлый корпус"
    body.position = origin + Vector3(0,0.57,0)
    var body_mesh := SphereMesh.new()
    body_mesh.radius = 0.43
    body_mesh.height = 0.92
    body.mesh = body_mesh
    body.scale = Vector3(0.9,1.0,0.9)
    body.material_override = ceramic
    body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
    add_child(body)
    _detail_cylinder("Ваза — горлышко", origin + Vector3(0,1.04,0), 0.19, 0.27, glaze.albedo_color)
    _detail_torus("Ваза — золотистый ободок", origin + Vector3(0,1.18,0), 0.16, 0.205, Color(0.78,0.61,0.27), 0.68)
    _detail_torus("Ваза — декоративная полоса", origin + Vector3(0,0.55,0), 0.37, 0.395, Color(0.72,0.56,0.25), 0.58)
    _detail_cylinder("Ваза — внутреннее отверстие", origin + Vector3(0,1.045,0), 0.145, 0.018, Color(0.025,0.045,0.06))
    _add_collision_box("Коллизия вазы",origin+Vector3(0,0.58,0),Vector3(0.72,1.16,0.72))

func _build_car_model(origin: Vector3) -> void:
    var paint := _make_material(Color(0.12,0.28,0.62), 0.28, 0.42)
    var dark_glass := _make_material(Color(0.07,0.18,0.24), 0.16, 0.28)
    var rubber := _make_material(Color(0.025,0.028,0.032), 0.96)
    var chrome := _make_material(Color(0.62,0.66,0.7), 0.22, 0.82)
    # Low, compact school-staff car with separate body, bonnet and cabin.
    _add_collision_box("Коллизия автомобиля",origin+Vector3(0,1.0,0),Vector3(4.5,1.9,2.1))
    _detail_box("Автомобиль — днище", origin + Vector3(0,0.68,0), Vector3(4.1,0.42,1.85), Color(0.09,0.1,0.12), 0.35)
    _detail_box("Автомобиль — кузов", origin + Vector3(0,0.92,0), Vector3(4.25,0.58,1.95), Color(0.12,0.28,0.62), 0.42)
    _detail_box("Автомобиль — капот", origin + Vector3(-1.22,1.22,0), Vector3(1.48,0.22,1.88), Color(0.15,0.34,0.72), 0.38)
    _detail_box("Автомобиль — багажник", origin + Vector3(1.48,1.18,0), Vector3(1.0,0.2,1.82), Color(0.12,0.28,0.62), 0.42)
    _detail_box("Автомобиль — крыша", origin + Vector3(0.28,1.82,0), Vector3(1.95,0.18,1.62), Color(0.1,0.25,0.56), 0.4)
    # Windows and pillars.
    _detail_box("Автомобиль — лобовое стекло", origin + Vector3(-0.55,1.53,0), Vector3(0.08,0.62,1.55), Color(0.09,0.2,0.27), 0.24)
    _detail_box("Автомобиль — заднее стекло", origin + Vector3(1.12,1.52,0), Vector3(0.08,0.56,1.5), Color(0.09,0.2,0.27), 0.24)
    for side in [-0.81,0.81]:
        _detail_box("Автомобиль — боковое стекло", origin + Vector3(0.28,1.55,side), Vector3(1.32,0.48,0.035), Color(0.08,0.2,0.28), 0.22)
        _detail_box("Автомобиль — стойка", origin + Vector3(0.28,1.55,side*1.02), Vector3(0.08,0.58,0.09), Color(0.07,0.09,0.12), 0.3)
        _detail_box("Автомобиль — зеркало", origin + Vector3(-0.52,1.43,side*1.2), Vector3(0.28,0.14,0.22), Color(0.12,0.28,0.62), 0.3)
    # Four rubber tyres, alloy hubs and wheel arches.
    for x in [-1.35,1.35]:
        for side in [-1.0,1.0]:
            var wheel_pos := origin + Vector3(x,0.63,side*0.98)
            var tyre := _detail_torus("Автомобиль — шина", wheel_pos, 0.23, 0.39, Color(0.025,0.028,0.032))
            tyre.rotation.y = PI * 0.5
            var hub := _detail_cylinder("Автомобиль — диск", wheel_pos, 0.235, 0.12, Color(0.52,0.56,0.6), 0.8, 24)
            hub.rotation.z = PI * 0.5
            hub.position.z += side * 0.045
            var cap := _detail_cylinder("Автомобиль — ступица", wheel_pos + Vector3(0,0,side*0.12), 0.09, 0.035, Color(0.16,0.2,0.26), 0.75)
            cap.rotation.z = PI * 0.5
    # Front/rear bumpers, grille, lamps and door handles.
    _detail_box("Автомобиль — передний бампер", origin + Vector3(-2.16,0.72,0), Vector3(0.16,0.25,1.9), Color(0.18,0.2,0.22), 0.5)
    _detail_box("Автомобиль — задний бампер", origin + Vector3(2.16,0.72,0), Vector3(0.16,0.25,1.9), Color(0.18,0.2,0.22), 0.5)
    _detail_box("Автомобиль — решётка радиатора", origin + Vector3(-2.255,0.98,0), Vector3(0.025,0.25,0.72), Color(0.035,0.045,0.055), 0.35)
    for side in [-0.66,0.66]:
        _detail_box("Автомобиль — фара", origin + Vector3(-2.24,1.15,side), Vector3(0.06,0.22,0.43), Color(0.94,0.88,0.64), 0.15)
        _detail_box("Автомобиль — задний фонарь", origin + Vector3(2.17,1.12,side), Vector3(0.06,0.24,0.38), Color(0.72,0.08,0.045), 0.1)
        _detail_box("Автомобиль — ручка двери", origin + Vector3(0.35,1.18,side*1.01), Vector3(0.32,0.055,0.035), chrome.albedo_color, 0.75)
    _detail_box("Автомобиль — номерной знак", origin + Vector3(-2.25,0.76,0), Vector3(0.025,0.13,0.48), Color(0.86,0.88,0.84), 0.2)


func _build_roof_access() -> void:
    _add_box("Площадка на крыше", Vector3(-10,4.85,29), Vector3(11,0.35,9), Color(0.34,0.37,0.38))
    for i in range(1,17):
        var step := float(i)
        _add_box("Ступень на крышу", Vector3(-15.0 + step*0.38, step*0.29,29), Vector3(0.52,0.16,2.6), Color(0.32,0.34,0.36))

func _build_bushes() -> void:
    for p in [Vector3(12.1,0.55,31.7),Vector3(13.5,0.55,31.5),Vector3(14.4,0.55,32.5),Vector3(12.5,0.55,33.2)]:
        _add_collision_box("Коллизия куста",p,Vector3(1.25,1.1,1.25))
        var bush := MeshInstance3D.new()
        var mesh := SphereMesh.new()
        mesh.radius = 0.85
        mesh.height = 1.1
        bush.mesh = mesh
        bush.position = p
        bush.material_override = _make_material(Color(0.12,0.29,0.12),1.0)
        add_child(bush)

func _build_clean_school_finishes() -> void:
    # Consistent interior finish: cream wallpaper above teal lower panels.
    # These are visual overlays only, so they never create invisible blockers.
    var wallpaper := Color(0.88,0.85,0.77)
    var lower := Color(0.31,0.45,0.45)
    var trim := Color(0.72,0.61,0.42)
    var dark_trim := Color(0.22,0.30,0.31)
    # Main long corridor partitions on the upper floor.
    for x in [-3.665,3.665]:
        _detail_box("Обои коридора — второй этаж",Vector3(x,6.85,0),Vector3(0.025,2.55,43.0),wallpaper)
        _detail_box("Панель коридора — второй этаж",Vector3(x,5.12,0),Vector3(0.035,1.35,43.0),lower)
        _detail_box("Молдинг коридора — второй этаж",Vector3(x,5.82,0),Vector3(0.055,0.09,43.0),trim)
        _detail_box("Плинтус коридора — второй этаж",Vector3(x,4.52,0),Vector3(0.06,0.18,43.0),dark_trim)
    # Finish the visible classroom partition wall segments, leaving door gaps open.
    for x in [-3.665,3.665]:
        for z in [-19.8,-7.2,2.0,19.5]:
            _detail_box("Отделка стены кабинета",Vector3(x,6.85,z),Vector3(0.03,2.55,5.0),wallpaper)
            _detail_box("Нижняя панель стены кабинета",Vector3(x,5.12,z),Vector3(0.04,1.35,5.0),lower)
    # Clear visual door frames on the existing classroom openings.
    for door_z in [-15.0,12.0]:
        for x in [-3.8,3.8]:
            _detail_box("Дверная стойка",Vector3(x,6.0,door_z-1.28),Vector3(0.18,3.55,0.18),dark_trim)
            _detail_box("Дверная стойка",Vector3(x,6.0,door_z+1.28),Vector3(0.18,3.55,0.18),dark_trim)
            _detail_box("Дверная перемычка",Vector3(x,7.82,door_z),Vector3(0.18,0.18,2.72),trim)
    # Open door leaves sit against the wall, not across the walking path.
    var open_leaf := _detail_box("Открытая дверь кабинета",Vector3(-3.62,6.0,-13.75),Vector3(0.10,3.35,2.45),Color(0.34,0.21,0.13))
    open_leaf.rotation.y = 1.48
    var handle := _detail_box("Ручка открытой двери",Vector3(-3.50,6.0,-14.45),Vector3(0.07,0.18,0.08),Color(0.78,0.68,0.43),0.7)
    handle.rotation.y = 1.48
    # Ground-floor gym door is the only broad doorway into the sports hall.
    _detail_box("Рама двери спортзала — левая",Vector3(-9.2,1.5,8.0),Vector3(0.14,3.0,0.16),dark_trim)
    _detail_box("Рама двери спортзала — правая",Vector3(-6.8,1.5,8.0),Vector3(0.14,3.0,0.16),dark_trim)
    _detail_box("Перемычка двери спортзала",Vector3(-8.0,3.0,8.0),Vector3(2.5,0.14,0.16),trim)
    # Warm ceiling lights and clear floor edges help the player read the route.
    for floor_y in [0.02,4.37]:
        for z in [-18.0,-10.0,-2.0,6.0,14.0]:
            _detail_box("Потолочный светильник коридора",Vector3(0,floor_y+3.82,z),Vector3(2.2,0.06,0.72),Color(0.94,0.95,0.89),0.04)


func _build_wall_finishes() -> void:
    # Warm, light wallpaper above painted lower wall panels.
    var wallpaper := Color(0.88,0.84,0.73)
    var wallpaper_light := Color(0.94,0.91,0.82)
    var wainscot := Color(0.34,0.48,0.48)
    var trim := Color(0.78,0.68,0.49)
    var dark_trim := Color(0.25,0.34,0.35)
    # Large interior wall surfaces, placed just in front of the structural walls.
    _wall_finish_segment("Обои — левая стена", Vector3(-20.77,2.72,0), Vector3(0.035,2.5,45.2), wallpaper)
    _wall_finish_segment("Обои — правая стена", Vector3(20.77,2.72,0), Vector3(0.035,2.5,45.2), wallpaper)
    _wall_finish_segment("Обои — задняя стена", Vector3(0,2.72,-22.77), Vector3(41.2,2.5,0.035), wallpaper)
    _wall_finish_segment("Обои — передняя стена", Vector3(0,2.72,22.77), Vector3(41.2,2.5,0.035), wallpaper)
    _wall_finish_segment("Панели — левая стена", Vector3(-20.765,0.78,0), Vector3(0.045,1.48,45.2), wainscot)
    _wall_finish_segment("Панели — правая стена", Vector3(20.765,0.78,0), Vector3(0.045,1.48,45.2), wainscot)
    _wall_finish_segment("Панели — задняя стена", Vector3(0,0.78,-22.765), Vector3(41.2,1.48,0.045), wainscot)
    _wall_finish_segment("Панели — передняя стена", Vector3(0,0.78,22.765), Vector3(41.2,1.48,0.045), wainscot)
    # Wooden skirting and a thin dado rail divide the wallpaper from the panels.
    _wall_finish_segment("Плинтус слева", Vector3(-20.70,0.12,0), Vector3(0.12,0.22,45.2), dark_trim)
    _wall_finish_segment("Плинтус справа", Vector3(20.70,0.12,0), Vector3(0.12,0.22,45.2), dark_trim)
    _wall_finish_segment("Плинтус сзади", Vector3(0,0.12,-22.70), Vector3(41.2,0.22,0.12), dark_trim)
    _wall_finish_segment("Плинтус спереди", Vector3(0,0.12,22.70), Vector3(41.2,0.22,0.12), dark_trim)
    _wall_finish_segment("Молдинг слева", Vector3(-20.69,1.56,0), Vector3(0.13,0.09,45.2), trim)
    _wall_finish_segment("Молдинг справа", Vector3(20.69,1.56,0), Vector3(0.13,0.09,45.2), trim)
    _wall_finish_segment("Молдинг сзади", Vector3(0,1.56,-22.69), Vector3(41.2,0.09,0.13), trim)
    _wall_finish_segment("Молдинг спереди", Vector3(0,1.56,22.69), Vector3(41.2,0.09,0.13), trim)
    # Subtle vertical wallpaper seams and small repeated decorative motifs.
    for z in range(-20,21,3):
        _wall_finish_segment("Шов обоев", Vector3(-20.735,2.72,float(z)), Vector3(0.012,2.34,0.018), wallpaper_light)
        _wall_finish_segment("Шов обоев", Vector3(20.735,2.72,float(z)), Vector3(0.012,2.34,0.018), wallpaper_light)
    for x in range(-18,19,3):
        _wall_finish_segment("Шов обоев", Vector3(float(x),2.72,-22.735), Vector3(0.018,2.34,0.012), wallpaper_light)
        _wall_finish_segment("Шов обоев", Vector3(float(x),2.72,22.735), Vector3(0.018,2.34,0.012), wallpaper_light)
    # Soft cream tiles and dark grout lines in the school interior.
    for x in range(-19,20,2):
        _detail_box("Шов напольной плитки", Vector3(float(x),0.008,0), Vector3(0.018,0.012,44.0), Color(0.43,0.43,0.39))
    for z in range(-21,22,2):
        _detail_box("Шов напольной плитки", Vector3(0,0.009,float(z)), Vector3(40.0,0.012,0.018), Color(0.43,0.43,0.39))
    # Accent colour on the gym wall and classroom partition.
    _wall_finish_segment("Акцент спортзала — слева от двери",Vector3(-13.025,2.55,7.805),Vector3(7.95,2.8,0.025),Color(0.78,0.82,0.75))
    _wall_finish_segment("Акцент спортзала — справа от двери",Vector3(-2.975,2.55,7.805),Vector3(7.95,2.8,0.025),Color(0.78,0.82,0.75))
    _wall_finish_segment("Нижняя панель спортзала — слева",Vector3(-13.025,0.78,7.79),Vector3(7.95,1.45,0.03),Color(0.22,0.38,0.43))
    _wall_finish_segment("Нижняя панель спортзала — справа",Vector3(-2.975,0.78,7.79),Vector3(7.95,1.45,0.03),Color(0.22,0.38,0.43))
    _wall_finish_segment("Акцент перегородки — север",Vector3(6.81,2.65,-20.5),Vector3(0.025,2.65,5.0),Color(0.86,0.82,0.72))
    _wall_finish_segment("Акцент перегородки — юг",Vector3(6.81,2.65,-9.0),Vector3(0.025,2.65,12.0),Color(0.86,0.82,0.72))
    # Corridor colour band for visual separation.
    _wall_finish_segment("Полоса коридора", Vector3(20.735,2.25,0), Vector3(0.018,0.18,43.5), Color(0.78,0.63,0.38))

func _wall_finish_segment(n: String, p: Vector3, size: Vector3, color: Color) -> void:
    var node := _detail_box(n, p, size, color, 0.0)


func _build_reference_school_corridors() -> void:
    # Coatroom inspired by the uploaded photos: long wooden dividers,
    # open walking lane, repeated coat rails and warm daylight.
    var wood := Color(0.39,0.22,0.12)
    var wood_top := Color(0.53,0.31,0.17)
    var metal := Color(0.18,0.19,0.2)
    var tile := Color(0.72,0.69,0.62)
    var green := Color(0.55,0.69,0.52)
    # Long waist-high partitions with a clear entrance at each end.
    for z in [-13.0,-5.0,3.0,11.0]:
        _solid_detail_box("Гардероб — деревянная перегородка",Vector3(8.5,0.82,z),Vector3(0.22,1.64,7.6),wood)
        _solid_detail_box("Гардероб — широкая верхняя кромка",Vector3(8.5,1.68,z),Vector3(0.42,0.14,7.75),wood_top)
    # A long run of coat stands on the far side of the dividers.
    for row in range(2):
        var x := 11.5 + float(row)*4.0
        for z in [-16.0,-11.0,-6.0,-1.0,4.0,9.0,14.0]:
            _solid_detail_box("Гардероб — стойка для одежды",Vector3(x,1.75,z),Vector3(0.12,3.35,0.12),metal)
            _solid_detail_box("Гардероб — перекладина",Vector3(x,3.35,z),Vector3(3.35,0.12,0.16),wood_top)
            for hook in range(5):
                var hz: float = float(z)-1.35+float(hook)*0.68
                _detail_box("Гардероб — крючок",Vector3(x,3.18,hz),Vector3(0.08,0.28,0.08),Color(0.65,0.66,0.62),0.25)
                # Simple hanging winter coats, with varied muted school-cloakroom colours.
                var coat_colors := [Color(0.10,0.12,0.15),Color(0.23,0.25,0.28),Color(0.38,0.28,0.20),Color(0.48,0.39,0.32),Color(0.22,0.30,0.35)]
                var coat := MeshInstance3D.new()
                var coat_mesh := BoxMesh.new()
                coat_mesh.size = Vector3(0.62,1.22,0.22)
                coat.mesh = coat_mesh
                coat.position = Vector3(x+0.12,2.38,hz)
                coat.material_override = _make_material(coat_colors[hook],0.92)
                add_child(coat)
                var sleeve_l := MeshInstance3D.new()
                var sleeve_mesh_l := BoxMesh.new()
                sleeve_mesh_l.size = Vector3(0.22,0.82,0.2)
                sleeve_l.mesh = sleeve_mesh_l
                sleeve_l.position = Vector3(x+0.12,2.45,hz-0.34)
                sleeve_l.material_override = coat.material_override
                add_child(sleeve_l)
                var sleeve_r := MeshInstance3D.new()
                var sleeve_mesh_r := BoxMesh.new()
                sleeve_mesh_r.size = Vector3(0.22,0.82,0.2)
                sleeve_r.mesh = sleeve_mesh_r
                sleeve_r.position = Vector3(x+0.12,2.45,hz+0.34)
                sleeve_r.material_override = coat.material_override
                add_child(sleeve_r)
    # Tiled, bright corridor with a suspended-panel ceiling.
    for x in range(-18,20,2):
        _detail_box("Плитка гардероба",Vector3(float(x),0.012,0),Vector3(1.96,0.018,1.96),tile,0.02)
    for z in [-18.0,-10.0,-2.0,6.0,14.0]:
        _detail_box("Светлая потолочная панель гардероба",Vector3(4.0,3.96,z),Vector3(2.2,0.05,0.9),Color(0.93,0.94,0.91),0.02)
    # Stairwell finish: pale tiled steps, green textured-looking side walls,
    # dark handrails and a tall landing window.
    for side_x in [-4.3,8.2]:
        _solid_detail_box("Лестничная стена — зелёная",Vector3(side_x,2.35,3.8),Vector3(0.18,4.7,5.8),green)
        _solid_detail_box("Перила лестницы — стойка",Vector3(side_x+0.34,2.2,3.8),Vector3(0.10,3.9,0.10),metal)
        _solid_detail_box("Перила лестницы — поручень",Vector3(side_x+0.34,3.0,3.8),Vector3(0.12,0.12,5.6),wood_top)
    _detail_box("Большое окно лестничной площадки",Vector3(7.95,3.0,6.55),Vector3(0.04,3.0,3.2),Color(0.45,0.66,0.78))
    for z in [5.0,6.0,7.0,8.0]:
        _solid_detail_box("Решётка окна лестницы",Vector3(7.88,3.0,z),Vector3(0.08,2.9,0.045),Color(0.72,0.75,0.74))
    # Tile faces on the stair treads make the flight read like the real school staircase.
    for i in range(15):
        var sx := 6.5-float(i)*0.62
        var sy := 0.34+float(i)*0.29
        _detail_box("Керамическая накладка ступени",Vector3(sx,sy,2.05),Vector3(0.58,0.035,3.0),Color(0.78,0.75,0.68),0.025)
    _solid_detail_box("Лестничная площадка — ограждение",Vector3(5.9,1.0,6.0),Vector3(0.12,2.0,2.2),metal)
