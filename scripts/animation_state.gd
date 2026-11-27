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
##
## v8 repairs (Phase 5+7):
## - jump vs fall were conflated: the old code requested "fall" for ALL
##   airborne frames, so "jump" was unreachable and landings snapped
##   straight to idle/walk. Now vertical velocity (or air time when the
##   caller does not pass it) picks jump vs fall, and landings longer
##   than 0.3 s in the air go through "land" first.
## - Action states (punch/kick/hit/...) were overwritten on the very
##   next frame by update_locomotion. They now lock locomotion for
##   their duration; "death" locks until an explicit get_up.
## - Speed bands now match the real player speeds (walk 5.0, crouch
##   2.25, sprint 9.0 m/s): idle <0.4, walk <5.5, run 5.5..8, sprint >=8.
## - A transition table records (but never blocks) implausible moves,
##   so a bad transition is visible in diagnostics instead of silent.
## - "attack" is accepted as an alias of "punch" (the generic attack);
##   "get-up" is accepted as "get_up". State count stays 27.

const BLEND_TIME := 0.18
const LAND_TIME := 0.28 # seconds the "land" state holds after a real fall
const TURN_YAW_RATE := 1.5 # rad/s: standing turn counts as "turn" above this
const STATES: Array[String] = [
	"idle", "walk", "run", "sprint", "jump", "fall", "land", "crouch",
	"turn", "punch", "kick", "block", "dodge", "hit", "knockback",
	"death", "get_up", "sit", "stand", "pickup", "talk", "shop",
	"drive", "enter_vehicle", "exit_vehicle", "climb", "swim",
]
# "attack" is not a 28th state: it is the generic name for punch/kick.
const ALIASES: Dictionary = {"attack": "punch", "get-up": "get_up"}
# Speed bands (m/s) matched to Player: WALK_SPEED 5.0, crouch 2.25,
# SPRINT_SPEED 9.0. Run exists only as the accel band 5.5..8.
const SPEED_IDLE := 0.4
const SPEED_WALK_MAX := 5.5
const SPEED_RUN_MAX := 8.0
# Typical speed of each locomotion state (for sync checks / NPCs).
const EXPECTED_SPEEDS: Dictionary = {
	"idle": 0.0, "walk": 5.0, "run": 7.0, "sprint": 9.0,
	"crouch": 2.25, "swim": 3.0, "drive": 12.0,
}
# How long a transient action state locks out locomotion (seconds).
# -1.0 = holds until an explicit request (sit, death, drive, swim).
const ACTION_DURATIONS: Dictionary = {
	"punch": 0.45, "kick": 0.55, "block": 0.5, "dodge": 0.45,
	"hit": 0.35, "knockback": 0.6, "get_up": 0.9,
	"enter_vehicle": 0.6, "exit_vehicle": 0.6,
	"pickup": 0.5, "death": -1.0, "sit": -1.0,
}
# Plausible transitions (diagnostic only — request() warns, never blocks,
# so a bad call cannot freeze gameplay). "any" covers locomotion churn.
const TRANSITIONS: Dictionary = {
	"idle": ["walk", "run", "sprint", "jump", "crouch", "turn", "punch", "kick", "block", "dodge", "sit", "pickup", "talk", "shop", "enter_vehicle", "climb", "swim", "drive", "death", "hit"],
	"walk": ["idle", "run", "sprint", "jump", "crouch", "turn", "punch", "kick", "block", "dodge", "pickup", "talk", "enter_vehicle", "climb", "swim", "drive", "death", "hit"],
	"run": ["idle", "walk", "sprint", "jump", "crouch", "dodge", "punch", "death", "hit", "swim", "drive"],
	"sprint": ["idle", "walk", "run", "jump", "dodge", "death", "hit", "swim", "drive"],
	"jump": ["fall", "land", "death", "hit"],
	"fall": ["land", "death", "hit"],
	"land": ["idle", "walk", "run", "crouch", "death", "hit"],
	"crouch": ["idle", "walk", "stand", "death", "hit"],
	"turn": ["idle", "walk", "death", "hit"],
	"punch": ["idle", "walk", "punch", "kick", "block", "dodge", "hit", "death"],
	"kick": ["idle", "walk", "punch", "kick", "hit", "death"],
	"block": ["idle", "walk", "punch", "hit", "death"],
	"dodge": ["idle", "walk", "run", "hit", "death"],
	"hit": ["idle", "walk", "hit", "knockback", "death"],
	"knockback": ["idle", "hit", "death", "get_up"],
	"death": ["get_up"],
	"get_up": ["idle", "stand", "punch", "kick"],
	"sit": ["stand", "idle", "death", "hit"],
	"stand": ["idle", "walk", "sit", "death", "hit"],
	"pickup": ["idle", "walk", "stand"],
	"talk": ["idle", "stand", "walk"],
	"shop": ["idle", "stand", "walk"],
	"drive": ["exit_vehicle", "idle", "death", "hit"],
	"enter_vehicle": ["drive", "idle"],
	"exit_vehicle": ["idle", "walk"],
	"climb": ["idle", "walk", "stand", "fall"],
	"swim": ["idle", "walk", "stand", "death"],
}

var state: String = "idle"
var previous_state: String = "idle"
var blend: float = 1.0 # 1 = fully in `state`
var _blend_timer: float = 0.0
var state_time: float = 0.0
var transitions: int = 0
# v8 diagnostics.
var illegal_transitions: int = 0
var last_illegal: String = ""
var _lock_timer: float = 0.0 # >0: locomotion may not override the action
var _land_timer: float = 0.0
var _was_grounded: bool = true
var _air_time: float = 0.0


## Advance blend / lock / land timers. Called by update_locomotion()
## and play_action(); call it directly if you drive the machine by
## hand (e.g. an NPC that only calls request()).
func tick(delta: float) -> void:
	_blend_timer += delta
	blend = clampf(_blend_timer / BLEND_TIME, 0.0, 1.0)
	state_time += delta
	if _lock_timer > 0.0:
		_lock_timer -= delta
	if _land_timer > 0.0:
		_land_timer -= delta


func is_action_locked() -> bool:
	return _lock_timer > 0.0 or state == "death" or state == "sit"


func request(new_state: String) -> bool:
	var resolved := String(ALIASES.get(new_state, new_state))
	if not STATES.has(resolved):
		push_warning("AnimationStateMachine: unknown state " + new_state)
		return false
	if resolved == state:
		return false
	# Death is terminal until get_up: nothing else may override it.
	if state == "death" and resolved != "get_up":
		return false
	# While an action is locked, locomotion requests are refused
	# (update_locomotion checks this too); action requests override.
	if _lock_timer > 0.0 and is_locomotion_state(resolved) and not ACTION_DURATIONS.has(resolved):
		return false
	var allowed: Array = TRANSITIONS.get(state, [])
	if not allowed.is_empty() and resolved not in allowed and resolved != previous_state:
		illegal_transitions += 1
		last_illegal = "%s -> %s" % [state, resolved]
		push_warning("AnimationStateMachine: implausible transition " + last_illegal)
	previous_state = state
	state = resolved
	_blend_timer = 0.0
	blend = 0.0
	state_time = 0.0
	transitions += 1
	# (Re)arm the action lock for transient / held action states.
	if ACTION_DURATIONS.has(resolved):
		var dur := float(ACTION_DURATIONS[resolved])
		_lock_timer = dur if dur > 0.0 else 9999.0
	else:
		_lock_timer = 0.0
	return true


static func is_locomotion_state(s: String) -> bool:
	return s in ["idle", "walk", "run", "sprint", "crouch", "swim", "drive", "jump", "fall", "land", "turn"]


## Drive the locomotion states from physics inputs. Returns the state.
## vertical_velocity is optional (callers that do not track it pass
## nothing): without it, air time decides jump vs fall.
func update_locomotion(delta: float, speed: float, grounded: bool,
		crouching: bool, swimming: bool, driving: bool,
		vertical_velocity: float = 0.0) -> String:
	tick(delta)
	# Death holds until get_up; a locked action / landing plays out.
	if state == "death":
		return state
	if _lock_timer > 0.0:
		return state
	if _land_timer > 0.0 and grounded:
		return state # "land" already requested below; hold it
	if driving:
		request("drive")
		return state
	if swimming:
		request("swim")
		return state
	if not grounded:
		_air_time += delta
		# Rising = jump, falling = fall. Without a velocity reading,
		# the first 0.18 s airborne is the jump, then it is a fall.
		if vertical_velocity > 0.8:
			request("jump")
		elif vertical_velocity < -0.8 or _air_time > 0.35:
			request("fall")
		elif _air_time < 0.18:
			request("jump")
		elif state != "jump" and state != "fall":
			request("jump")
		_was_grounded = false
		return state
	# Just landed: a real fall goes through "land", a hop does not.
	if not _was_grounded:
		if _air_time > 0.3:
			request("land")
			_land_timer = LAND_TIME
			_air_time = 0.0
			_was_grounded = true
			return state
		_air_time = 0.0
	_was_grounded = true
	if crouching:
		request("crouch")
		return state
	# Anti-slide: speed bands must match the state (Player walk 5.0,
	# crouch 2.25, sprint 9.0 m/s).
	if speed < SPEED_IDLE:
		request("idle")
	elif speed < SPEED_WALK_MAX:
		request("walk")
	elif speed < SPEED_RUN_MAX:
		request("run")
	else:
		request("sprint")
	return state


## Standing turn: call when the character rotates in place (NPCs).
## Only fires when slow + grounded + turning fast; otherwise releases
## back to idle through update_locomotion.
func update_turn(delta: float, yaw_rate: float, speed: float, grounded: bool) -> String:
	tick(delta)
	if state == "death" or _lock_timer > 0.0:
		return state
	if grounded and speed < SPEED_IDLE and absf(yaw_rate) > TURN_YAW_RATE:
		request("turn")
		return state
	return state


## Expected speed of a locomotion state (m/s), for sync checks.
static func expected_speed(s: String) -> float:
	return float(EXPECTED_SPEEDS.get(s, 0.0))


## Does this speed plausibly belong to this state? (Anti-slide check.)
static func speed_matches_state(speed: float, s: String, tolerance: float = 1.6) -> bool:
	if s not in EXPECTED_SPEEDS:
		return true # non-locomotion states carry no speed claim
	return absf(speed - float(EXPECTED_SPEEDS[s])) <= tolerance


func is_locomotion() -> bool:
	return state in ["idle", "walk", "run", "sprint", "crouch", "swim", "drive"]


func play_action(action_state: String, anim_player: AnimationPlayer, anim_name: String) -> bool:
	# Plays a GLB animation if it exists; otherwise the state change
	# alone drives the procedural fallback (bob/lean). Never errors on
	# a missing animation — the GLB may simply not ship one.
	var resolved := String(ALIASES.get(action_state, action_state))
	if not STATES.has(resolved):
		return false
	request(resolved)
	if anim_player and anim_player.has_animation(anim_name):
		anim_player.play(anim_name)
		return true
	return false


## v8: self-checks for the self-test. Returns {"ok": bool, "failures": Array}.
func self_check() -> Dictionary:
	var failures: Array[String] = []
	if STATES.size() != 27:
		failures.append("state count != 27 (got %d)" % STATES.size())
	for s in ["idle", "walk", "run", "sprint", "jump", "fall", "land", "crouch", "turn", "punch", "hit", "death", "get_up"]:
		if s not in STATES:
			failures.append("missing required state " + s)
	if String(ALIASES.get("attack", "")) != "punch":
		failures.append("attack alias does not resolve to punch")
	if BLEND_TIME <= 0.0:
		failures.append("blend time <= 0")
	if not (float(EXPECTED_SPEEDS["walk"]) < float(EXPECTED_SPEEDS["run"]) and float(EXPECTED_SPEEDS["run"]) < float(EXPECTED_SPEEDS["sprint"])):
		failures.append("expected speeds not ordered walk < run < sprint")
	if not speed_matches_state(5.0, "walk"):
		failures.append("walk speed 5.0 does not match walk state")
	if speed_matches_state(9.0, "walk"):
		failures.append("sprint speed 9.0 wrongly matches walk state")
	return {"ok": failures.is_empty(), "failures": failures}


## v8: static validation that needs no instance (preset-style check).
static func validate() -> Dictionary:
	var m := AnimationStateMachine.new()
	return m.self_check()
