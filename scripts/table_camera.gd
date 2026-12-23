extends RefCounted

var game

func _init(owner_game):
	game = owner_game

const MENU_FOCUS = Vector3(5,4,-0.5)

# One reversible camera path. Keep the menu orbit angle while playing.
const TRAVEL_TIME = 0.90
var travel := 0.0
var travelling := false
const MAX_TURN_RATE = PI/3.0
const RAMP = 0.20
var travel_duration := TRAVEL_TIME
var start_angle := 0.0
var showing_menu := true
var orbit := 0.0
var table_focus := Vector3.ZERO
var table_offset := Vector3.ZERO

func update_menu_camera() -> void:
	game.camera.position = MENU_FOCUS + Vector3(8*cos(orbit),6,8*sin(orbit))
	game.camera.look_at(MENU_FOCUS)

func position_camera() -> void:
	if travel == 0.0:
		update_menu_camera()
		return
	var finish_angle = atan2(table_offset.z,table_offset.x)
	var turn = finish_angle-start_angle
	var long_arc = smoothstep(0.3,1.25,absf(turn))
	# On long arcs ease into a steady angular speed instead of peaking halfway.
	var ramp_time = minf(travel,1.0-travel)
	var angle_t = (travel-0.5*RAMP)/(1.0-RAMP)
	if ramp_time < RAMP:
		var eased = ramp_time*ramp_time/(2.0*RAMP*(1.0-RAMP))
		angle_t = eased if travel < 0.5 else 1.0-eased
	var t = smoothstep(0.0,1.0,travel)
	var azimuth = start_angle + turn*lerpf(t,angle_t,long_arc)
	# Pull back first. Move the focus in camera-relative coordinates so the
	# candle drifts to its final screen position without sweeping side to side.
	var pan = smoothstep(0.32*long_arc,1.0,travel)
	var shift = (table_focus-MENU_FOCUS).rotated(Vector3.UP,(finish_angle-azimuth)*long_arc)
	var focus = MENU_FOCUS + shift*pan
	t = lerpf(t,1.0-pow(1.0-t,2.0),long_arc)
	var radius = lerpf(8.0,Vector2(table_offset.x,table_offset.z).length(),t)
	var height = lerpf(6.0,table_offset.y,t) + 1.2*sin(PI*t)
	game.camera.position = focus + Vector3(radius*cos(azimuth),height,radius*sin(azimuth))
	game.camera.look_at(focus)

func update_travel(delta: float) -> void:
	var target = 0.0 if game.state == game.State.MENU else 1.0
	travel = move_toward(travel,target,delta/travel_duration)
	travelling = travel != target
	if showing_menu != (travel < 0.5):
		game.refresh()
	else:
		position_camera()
	# Exchange the controls only while both screens are fully transparent.
	game.ui.modulate.a = smoothstep(0.10,0.90,absf(travel*2.0-1.0))
	if game.fading_pieces:
		if travel <= 0.55:
			game.clear_exit_pieces()
		else:
			game.art.set_piece_opacity(game.ui.modulate.a)
	if not travelling:
		game.ui.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
		game.ui.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED

func begin_travel() -> void:
	if game.transition.active: game.finish_graphics_transition()
	if game.classic: return
	if not travelling:
		var table_angle = atan2(table_offset.z,table_offset.x)
		var turn = angle_difference(orbit,table_angle)
		start_angle = table_angle-turn
		var peak = lerpf(1.5,1.0/(1.0-RAMP),smoothstep(0.3,1.25,absf(turn)))
		travel_duration = maxf(TRAVEL_TIME,absf(turn)*peak/MAX_TURN_RATE)
	travelling = true
	game.ui.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	game.ui.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED

func layout_table(view: Vector2) -> void:
	var aspect = view.x/view.y
	table_focus = Vector3(0,0,4)
	table_offset = Vector3(18,12,8)-table_focus
	# Keep room on the right for the wax rim through 4:3 and tablet widths.
	if aspect >= 1.5: return

	# Look slightly farther down the table, keeping the same vertical FOV.
	var target = Vector3(-2.5,1,3)
	var back = Vector3(1,1.05,0).normalized()
	# Allow for perspective at the nearest top corner of the dice enclosure.
	var near_depth = (Vector3(3,6,3)-target).dot(back)
	var distance = near_depth + 7.15/(aspect*tan(deg_to_rad(game.camera.fov*0.5)))
	# Blend through near-square sizes so resizing never snaps the view.
	var wide = smoothstep(1.0,1.5,aspect)
	var eye = (target+back*distance).lerp(table_focus+table_offset,wide)
	table_focus = target.lerp(table_focus,wide)
	table_offset = eye-table_focus
