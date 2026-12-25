extends RefCounted
## Counts the time played in one sitting, for the break reminder. GameState
## feeds it; the times are arguments, so a test can use a clock of its own.
##
## Play time comes from the monotonic clock only, so changing the phone's time
## does not move it. The wall clock is only used to measure time away, because
## the monotonic clock may stand still while a phone sleeps.

## Play time between two suggestions.
const REMIND_SEC := 1200.0
## Away this long (background or closed) starts a new sitting.
const AWAY_SEC := 300.0
## A longer gap between two ticks is not play.
const MAX_STEP_SEC := 2.0

## Seconds played in this sitting.
var played: float = 0.0
## `played` at which the next suggestion is due.
var next_due: float = REMIND_SEC

var _last_ms: int = -1
var _away: bool = false
var _paused: bool = false
var _left_ms: int = 0
var _left_unix: float = 0.0


func tick(now_ms: int) -> void:
	if _away or _paused:
		return
	if _last_ms >= 0:
		var gap: float = (now_ms - _last_ms) / 1000.0
		if gap >= AWAY_SEC:
			new_sitting()
		elif gap > 0.0 and gap <= MAX_STEP_SEC:
			played += gap
	_last_ms = now_ms


## The time from here to resume() is not play (cat mode). Going to the
## background and back works as usual meanwhile.
func pause(now_ms: int) -> void:
	tick(now_ms)
	_paused = true


func resume(now_ms: int) -> void:
	if not _paused:
		return
	_paused = false
	_last_ms = now_ms


## The app went to the background. Safe to call twice.
func leave(now_ms: int, unix: float) -> void:
	if _away:
		return
	tick(now_ms)
	_away = true
	_left_ms = now_ms
	_left_unix = unix


func come_back(now_ms: int, unix: float) -> void:
	if not _away:
		return
	_away = false
	if maxf((now_ms - _left_ms) / 1000.0, unix - _left_unix) >= AWAY_SEC:
		new_sitting()
	_last_ms = now_ms


## Go on with a sitting saved before the app was closed, if it was closed briefly.
func restore(saved_played: float, saved_due: float, saved_unix: float, now_unix: float) -> void:
	var away: float = now_unix - saved_unix
	if away < 0.0 or away >= AWAY_SEC:
		return
	played = clampf(saved_played, 0.0, 1.0e7)
	next_due = clampf(saved_due, REMIND_SEC, played + REMIND_SEC)


func new_sitting() -> void:
	played = 0.0
	next_due = REMIND_SEC


func is_due() -> bool:
	return played >= next_due


## The suggestion was shown: the next one is a full period away.
func shown() -> void:
	next_due = played + REMIND_SEC


func minutes() -> int:
	return int(played / 60.0)
