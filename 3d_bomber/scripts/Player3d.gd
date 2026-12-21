extends CharacterBody3D

# Declare member variables here. Examples:
var slave_pos : Vector3 = Vector3()
var slave_dir : Vector3 = Vector3()
var slave_motion : Vector3 = Vector3()

@export var stunned = false

var current_anim = ""
var prev_bombing = false
var bomb_index = 0

var gravity : Vector3 = Vector3.DOWN * 12.0
var speed : float = 4.0

@rpc("authority", "unreliable_ordered")
func sync_motion(pos: Vector3, rot: Vector3, motion: Vector3):
	slave_pos = pos
	slave_dir = rot
	slave_motion = motion


# Use sync because it will be called everywhere
@rpc("authority", "call_local", "reliable") func setup_bomb(bomb_name: String, pos: Vector3):
	var bomb = preload("res://scenes/bomb3d.tscn").instantiate()
	bomb.set_name(bomb_name) # Ensure unique name for the bomb
	bomb.set_position(pos)
	bomb.from_player = get_multiplayer_authority()
	# No need to set network mode to bomb, will be owned by master by default
	get_node("../..").add_child(bomb)


# Called when the node enters the scene tree for the first time.
func _ready():
	slave_pos = self.get_position()
	pass # Replace with function body.

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta):
	var sink = velocity.y # we want to stor eonly the downward velocity for this game ( you would not normaly do this
	# This removes any latteral movements we dont want 
	velocity = Vector3( 0.0, sink , 0.0 )
	if is_on_floor():
		velocity += gravity * 0.1 * delta
	else:
		velocity += gravity * delta
	
	if (is_multiplayer_authority()):
		# get teh imput here  
		
		var bombing = Input.is_action_pressed("set_bomb")
		if (stunned):
			bombing = false
			velocity = Vector3()
			
		else:
			if (Input.is_action_pressed("move_left")):
				velocity += Vector3.LEFT * speed
				self.set_rotation( Vector3( 0 , -.5*PI , 0 ) )
			if (Input.is_action_pressed("move_right")):
				velocity += Vector3.RIGHT * speed
				self.set_rotation( Vector3( 0 , .5*PI , 0 ))
			if (Input.is_action_pressed("move_up")):
				velocity += Vector3.FORWARD * speed
				self.set_rotation( Vector3( 0 , PI , 0 ) )
			if (Input.is_action_pressed("move_down")):
				velocity += Vector3.BACK * speed
				self.set_rotation( Vector3( 0 ,2*PI , 0 ) )
			
			
		if (bombing and not prev_bombing):
			var bomb_name = str(name, "_", bomb_index)
			bomb_index += 1
			setup_bomb.rpc(bomb_name, position)

		prev_bombing = bombing
		
		sync_motion.rpc(position, rotation, velocity)
	else:
		self.set_position(slave_pos)
		self.set_rotation(slave_dir)
		velocity = slave_motion

	var new_anim = "standing"
	if (velocity.z < 0):
		new_anim = "walk_up"
	elif (velocity.z > 0):
		new_anim = "walk_down"
	elif (velocity.x < 0):
		new_anim = "walk_left"
	elif (velocity.x > 0):
		new_anim = "walk_right"

	if (stunned):
		new_anim = "stunned"
	
	# possibly add the animations for the directions  
	if (new_anim != current_anim):
		current_anim = new_anim 
		if ( current_anim == "stunned" ): # or ( current_anim == "standing" ):
			get_node("AnimationPlayer").play(current_anim)
		else:
			get_node("AnimationPlayer").stop()
		print(current_anim)
		
	set_up_direction(Vector3.UP)
	move_and_slide()
	if (not is_multiplayer_authority() ):
		slave_pos = self.get_position() # To avoid jitter
#
	var pos = get_position()
	var cam = get_tree().get_root().get_camera_3d()
	var screenpos = cam.unproject_position(pos)
	get_node("PlayerName").set_position(Vector2(screenpos.x , screenpos.y ) )

func set_player_name(new_name):
	get_node("PlayerName/label").set_text(new_name)
	
@rpc("any_peer", "call_local", "reliable")
func exploded(by_who):
	if multiplayer.get_remote_sender_id() != 1 or stunned:
		return
	stunned = true
	print("stunned by: ", by_who)
