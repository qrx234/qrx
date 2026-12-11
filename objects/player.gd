extends CharacterBody3D

@export_subgroup("Properties")
@export var movement_speed = 5
@export_range(0, 100) var number_of_jumps: int = 2
@export var jump_strength = 8

@export_subgroup("Weapons")
@export var weapons: Array[Weapon] = []

var weapon: Weapon
var weapon_anim: AnimationPlayer = null
var weapon_index := 0

var mouse_sensitivity = 700
var gamepad_sensitivity := 0.075

var mouse_captured := true

# 移动端触控支持
var mobile_active := false
var mobile_controls: Node = null

var movement_velocity: Vector3
var rotation_target: Vector3

var input_mouse: Vector2

var health: int = 100
var gravity := 0.0

var previously_floored := false

var jumps_remaining: int

var container_offset = Vector3(0.0, 0.02, 0.0)

# 视图动画：切枪 / 检视 / 挥刀 都累加在这里，不再直接改 container.position
var view_anim_pos := Vector3.ZERO
var view_anim_rot := Vector3.ZERO
var sway := Vector3.ZERO
var switching := false
var inspecting := false
var gyro_enabled := false
var gyro_scale := 0.0

var tween: Tween

# 瓦洛兰特式弹道：前几发精准，持续射击逐渐扩散，停火后恢复
var shot_streak: int = 0
var recoil_spread: float = 0.0
var last_shot_time: float = -99.0

signal health_updated

@onready var camera = $Head/Camera
@onready var raycast = $Head/Camera/RayCast
@onready var muzzle = $Head/Camera/SubViewportContainer/SubViewport/CameraItem/Muzzle
@onready var container = $Head/Camera/SubViewportContainer/SubViewport/CameraItem/Container
@onready var sound_footsteps = $SoundFootsteps
@onready var blaster_cooldown = $Cooldown

@export var crosshair: TextureRect

# Functions

func _ready():
	# 触屏设备不锁鼠标，避免吞掉触摸事件；键鼠设备保持原行为
	if OS.has_feature("mobile"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		mouse_captured = false
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	weapon = weapons[weapon_index] # Weapon must never be nil
	initiate_change_weapon(weapon_index)

	# 启动爆破模式（HUD + 爆能器 + 回合管理）
	add_to_group("player")
	BombMode.begin(self)

# 由触控层调用，进入移动端模式
func set_mobile(active: bool, controls: Node) -> void:
	mobile_active = active
	mobile_controls = controls
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	mouse_captured = false

# 由触控层右半屏拖拽调用，直接转视角
func mobile_look(dx: float, dy: float, sens: float) -> void:
	rotation_target += Vector3(-dy, -dx, 0) * sens
	rotation_target.x = clamp(rotation_target.x, deg_to_rad(-90), deg_to_rad(90))
	camera.rotation.x = rotation_target.x
	rotation.y = rotation_target.y

# 陀螺仪输入：dx 为绕竖直轴，dy 为俯仰（弧度）
func mobile_gyro(dx: float, dy: float) -> void:
	rotation_target.y -= dx
	rotation_target.x = clamp(rotation_target.x - dy, deg_to_rad(-89), deg_to_rad(89))
	camera.rotation.x = rotation_target.x
	rotation.y = rotation_target.y

func _process(delta):
	# 停火 0.12s 后开始恢复弹道散布
	if Time.get_ticks_msec() / 1000.0 - last_shot_time > 0.12:
		recoil_spread = maxf(0.0, recoil_spread - delta * 1.8)
		shot_streak = maxi(0, shot_streak - int(delta * 12.0))

	# Handle functions
	handle_controls(delta)
	handle_gravity(delta)
	
	# Movement
	
	var applied_velocity: Vector3
	
	movement_velocity = transform.basis * movement_velocity # Move forward
	
	applied_velocity = velocity.lerp(movement_velocity, delta * 10)
	applied_velocity.y = - gravity
	
	velocity = applied_velocity
	move_and_slide()
	
	# 视角武器：基础位置 + 走路摆动 + 切枪/检视动画偏移
	sway = sway.lerp(-(basis.inverse() * applied_velocity / 30.0), delta * 10.0)
	container.position = container_offset + sway + view_anim_pos
	container.rotation_degrees = view_anim_rot
	
	# Movement sound
	
	sound_footsteps.stream_paused = true
	
	if is_on_floor():
		if abs(velocity.x) > 1 or abs(velocity.z) > 1:
			sound_footsteps.stream_paused = false
	
	# Landing after jump or falling
	
	camera.position.y = lerp(camera.position.y, 0.0, delta * 5)
	
	if is_on_floor() and gravity > 1 and !previously_floored: # Landed
		Audio.play("sounds/land.ogg")
		camera.position.y = -0.1
	
	previously_floored = is_on_floor()
	
	# Falling/respawning
	
	if position.y < -10:
		get_tree().reload_current_scene()

# Mouse movement

func _input(event):
	if event is InputEventMouseMotion and mouse_captured:
		input_mouse = event.relative / mouse_sensitivity
		handle_rotation(event.relative.x, event.relative.y, false)

func handle_controls(delta):
	# Mouse capture（移动端跳过）
	if not mobile_active:
		if Input.is_action_just_pressed("mouse_capture"):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			mouse_captured = true

		if Input.is_action_just_pressed("mouse_capture_exit"):
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			mouse_captured = false
			input_mouse = Vector2.ZERO

	# Movement：移动端用虚拟摇杆，键鼠用手柄/键盘
	var input: Vector2
	if mobile_active and mobile_controls != null and mobile_controls.has_method("get_move_vector"):
		input = mobile_controls.get_move_vector()
	else:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	movement_velocity = Vector3(input.x, 0, input.y).normalized() * movement_speed
	
	# Handle Controller Rotation
	var rotation_input := Input.get_vector("camera_right", "camera_left", "camera_down", "camera_up")
	if rotation_input:
		handle_rotation(rotation_input.x, rotation_input.y, true, delta)
	
	# Shooting
	
	action_shoot()
	
	# Jumping
	
	if Input.is_action_just_pressed("jump"):
		if jumps_remaining:
			action_jump()
		
	# Weapon switching
	
	action_weapon_toggle()

# Camera rotation

func handle_rotation(xRot: float, yRot: float, isController: bool, delta: float = 0.0):
	if isController:
		rotation_target -= Vector3(-yRot, -xRot, 0).limit_length(1.0) * gamepad_sensitivity
		rotation_target.x = clamp(rotation_target.x, deg_to_rad(-90), deg_to_rad(90))
		camera.rotation.x = lerp_angle(camera.rotation.x, rotation_target.x, delta * 25)
		rotation.y = lerp_angle(rotation.y, rotation_target.y, delta * 25)
	else:
		rotation_target += (Vector3(-yRot, -xRot, 0) / mouse_sensitivity)
		rotation_target.x = clamp(rotation_target.x, deg_to_rad(-90), deg_to_rad(90))
		camera.rotation.x = rotation_target.x;
		rotation.y = rotation_target.y;
	
# Handle gravity

func handle_gravity(delta):
	gravity += 20 * delta

	if gravity < 0 and is_on_ceiling():
		gravity = 0
	
	if gravity > 0 and is_on_floor():
		jumps_remaining = number_of_jumps
		gravity = 0

# Jumping

func action_jump():
	Audio.play("sounds/jump_a.ogg, sounds/jump_b.ogg, sounds/jump_c.ogg")
	gravity = - jump_strength
	jumps_remaining -= 1

# Shooting

func action_shoot():
	if inspecting or switching:
		return
	if Input.is_action_pressed("shoot"):
		if !blaster_cooldown.is_stopped(): return # Cooldown for shooting
		
		Audio.play(weapon.sound_shoot)
		
		if weapon.is_melee:
			if weapon_anim == null or not weapon_anim.has_animation("Shoot"):
				swing_melee()
		elif weapon_anim != null and weapon_anim.has_animation("Shoot"):
			weapon_anim.play("Shoot")
		else:
			# Set muzzle flash position, play animation
			muzzle.play("default")
			
			muzzle.rotation_degrees.z = randf_range(-45, 45)
			muzzle.scale = Vector3.ONE * randf_range(0.40, 0.75)
			muzzle.position = container.position - weapon.muzzle_position
		
		blaster_cooldown.start(weapon.cooldown)
		
		# 瓦洛兰弹道：前 4 发几乎无扩散，之后随连发数递增
		shot_streak += 1
		last_shot_time = Time.get_ticks_msec() / 1000.0
		var streak_factor: float = clampf(float(shot_streak - 4) / 12.0, 0.0, 1.0)
		recoil_spread = maxf(recoil_spread, weapon.spread * streak_factor * 9.0)
		var effective_spread: float = weapon.spread * 0.15 + recoil_spread

		# Shoot the weapon, amount based on shot count
		
		for n in weapon.shot_count:
			raycast.target_position.x = randf_range(-effective_spread, effective_spread)
			raycast.target_position.y = randf_range(-effective_spread, effective_spread)
			
			raycast.force_raycast_update()
			
			if !raycast.is_colliding(): continue # Don't create impact when raycast didn't hit
			
			var collider = raycast.get_collider()
			
			# Hitting an enemy
			
			if collider.has_method("damage"):
				collider.damage(weapon.damage)
			
			# Creating an impact animation
			
			var impact = preload("res://objects/impact.tscn")
			var impact_instance = impact.instantiate()
			
			impact_instance.play("shot")
			
			get_tree().root.add_child(impact_instance)
			
			impact_instance.position = raycast.get_collision_point() + (raycast.get_collision_normal() / 10)
			impact_instance.look_at(camera.global_transform.origin, Vector3.UP, true)
			
		var knockback = random_vec2(weapon.min_knockback, weapon.max_knockback)
		# print('knockback', knockback)
		container.position.z += 0.25 # Knockback of weapon visual
		camera.rotation.x += knockback.x # Knockback of camera
		rotation.y += knockback.y
		rotation_target.x += knockback.x
		rotation_target.y += knockback.y
		movement_velocity += Vector3(0, 0, weapon.knockback) # Knockback

# Toggle between available weapons (listed in 'weapons')

func action_weapon_toggle():
	if Input.is_action_just_pressed("weapon_toggle"):
		next_weapon()

func next_weapon():
	if inspecting or switching:
		return
	Audio.play("sounds/weapon_change.ogg")
	initiate_change_weapon(wrap(weapon_index + 1, 0, weapons.size()))

# 切枪：CS 式两段动作 —— 向右下甩枪收起 → 换模型 → 抬起回正
func initiate_change_weapon(index):
	weapon_index = index
	switching = true
	inspecting = false

	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(self, "view_anim_pos", Vector3(0.10, -0.34, -0.06), 0.16) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(self, "view_anim_rot", Vector3(-26, 0, 24), 0.16) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(change_weapon)
	t.chain()
	t.tween_property(self, "view_anim_pos", Vector3.ZERO, 0.34) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel()
	t.tween_property(self, "view_anim_rot", Vector3.ZERO, 0.34) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.chain().tween_callback(func(): switching = false)

# 检视武器：抬枪 → 绕枪身转一圈 → 落回
func inspect_weapon():
	if inspecting or switching:
		return
	inspecting = true
	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(self, "view_anim_pos", Vector3(-0.14, 0.10, 0.12), 0.32) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "view_anim_rot", Vector3(4, -28, -14), 0.32) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.chain()
	t.tween_property(self, "view_anim_rot", Vector3(-2, 332, -8), 1.45) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.parallel()
	t.tween_property(self, "view_anim_pos", Vector3(-0.16, 0.14, 0.16), 1.45) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.chain()
	t.tween_property(self, "view_anim_rot", Vector3.ZERO, 0.42) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.parallel()
	t.tween_property(self, "view_anim_pos", Vector3.ZERO, 0.42) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.chain().tween_callback(func(): inspecting = false)

# 匕首挥砍
func swing_melee():
	var t := create_tween()
	t.set_parallel(true)
	t.tween_property(self, "view_anim_rot", Vector3(-16, 30, 44), 0.09) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "view_anim_pos", Vector3(0.14, -0.05, -0.12), 0.09) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.chain()
	t.tween_property(self, "view_anim_rot", Vector3.ZERO, 0.26) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.parallel()
	t.tween_property(self, "view_anim_pos", Vector3.ZERO, 0.26) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

# Switches the weapon model (off-screen)

func change_weapon():
	weapon = weapons[weapon_index]

	# Step 1. Remove previous weapon model(s) from container
	
	for n in container.get_children():
		container.remove_child(n)
	
	# Step 2. Place new weapon model in container
	
	var weapon_model = weapon.model.instantiate()
	container.add_child(weapon_model)
	
	weapon_model.position = weapon.position
	weapon_model.rotation_degrees = weapon.rotation
	weapon_model.scale = Vector3.ONE * weapon.model_scale
	
	# Step 3. Set model to only render on layer 2 (the weapon camera)
	
	for child in weapon_model.find_children("*", "MeshInstance3D"):
		child.layers = 2
		
	# 模型自带动画（Idle / Shoot / Unholster / Reload）
	weapon_anim = weapon_model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if weapon_anim != null:
		weapon_anim.animation_finished.connect(func(_n):
			if is_instance_valid(weapon_anim) and weapon_anim.has_animation("Idle"):
				weapon_anim.play("Idle"))
		if weapon_anim.has_animation("Unholster"):
			weapon_anim.play("Unholster")
		elif weapon_anim.has_animation("Idle"):
			weapon_anim.play("Idle")

	# Set weapon data
	
	raycast.target_position = Vector3(0, 0, -1) * weapon.max_distance
	crosshair.texture = weapon.crosshair

	# 通知爆破 HUD 当前武器名 + 已装备皮肤
	if Engine.has_singleton("BombMode"):
		var skin_cat := "幻影"
		if weapon.is_melee:
			skin_cat = "近战武器"
		var skin_file := ValoData.equipped_skin(skin_cat)
		BombMode.set_weapon(weapon.display_name, skin_file)

func damage(amount):
	health -= amount
	health_updated.emit(health) # Update health on HUD
	
	if health < 0:
		get_tree().reload_current_scene() # Reset when out of health

# Create a random knockback vector
static func random_vec2(_min: Vector2, _max: Vector2) -> Vector2:
	var _sign = -1 if randi() % 2 == 0 else 1
	return Vector2(randf_range(_min.x, _max.x), randf_range(_min.y, _max.y) * _sign)
