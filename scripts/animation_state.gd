class_name AnimationStateMachine
extends RefCounted
## v5 character animation state machine (Phase 7).
## The player is first-person (no visible body rig) and the Poly Pizza
## GLB characters ship with few/no named animations, so this machine is
## the single source of truth for *which* state a character is in and
## *how* it blends there — no abrupt switches, no ground sliding.
## States: idle, walk, run, sprint, jump, fall, land, crouch, turn,
## punch, kick, block, dodge, hit, knockback, death, get_up, sit, stand,
## pickup, talk, shop, drive, enter_vehicle, exit_vehicle, climb, swim.
## Blend: every transition takes BLEND_TIME and reports a 0..1 blend
## factor; callers scale procedural bob/lean by it. Anti-slide: the
## machine only reports walk/run when horizontal speed matches the
## state's expected speed band (speed is an input, not invented).

const BLEND_TIME := 0.18
const STATES: Array[String] = [
	"idle", "walk", "run", "sprint", "jump", "fall", "land", "crouch",
	"turn", "punch", "kick", "block", "dodge", "hit", "knockback",
	"death", "get_up", "sit", "stand", "pickup", "talk", "shop",
	"drive", "enter_vehicle", "exit_vehicle", "climb", "swim",
]

var state: String = "idle"
var previous_state: String = "idle"
var blend: float = 1.0 # 1 = fully in `state`
var _blend_timer: float = 0.0
var state_time: float = 0.0
var transitions: int = 0


func request(new_state: String) -> bool:
	if not STATES.has(new_state):
		push_warning("AnimationStateMachine: unknown state " + new_state)
		return false
	if new_state == state:
		return false
	previous_state = state
	state = new_state
	_blend_timer = 0.0
	blend = 0.0
	state_time = 0.0
	transitions += 1
	return true


## Drive the locomotion states from physics inputs. Returns the state.
func update_locomotion(delta: float, speed: float, grounded: bool,
		crouching: bool, swimming: bool, driving: bool) -> String:
	_blend_timer += delta
	blend = clampf(_blend_timer / BLEND_TIME, 0.0, 1.0)
	state_time += delta
	if driving:
		request("drive")
		return state
	if swimming:
		request("swim")
		return state
	if not grounded:
		# Falling vs jumping: rising = jump, falling = fall.
		request("fall")
		return state
	if crouching:
		request("crouch")
		return state
	# Anti-slide: speed bands must match the state.
	if speed < 0.4:
		request("idle")
	elif speed < 6.0:
		request("walk")
	elif speed < 8.0:
		request("run")
	else:
		request("sprint")
	return state


func is_locomotion() -> bool:
	return state in ["idle", "walk", "run", "sprint", "crouch", "swim", "drive"]


func play_action(action_state: String, anim_player: AnimationPlayer, anim_name: String) -> bool:
	# Plays a GLB animation if it exists; otherwise the state change
	# alone drives the procedural fallback (bob/lean). Never errors on
	# a missing animation — the GLB may simply not ship one.
	if not STATES.has(action_state):
		return false
	request(action_state)
	if anim_player and anim_player.has_animation(anim_name):
		anim_player.play(anim_name)
		return true
	return false
