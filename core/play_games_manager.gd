extends Node
## Reusable Google Play Games Services facade (Leaderboard + Cloud Save).
## Runs in desktop mock mode when no native Android GPGS plugin is installed.

signal status_message(msg: String)

var mock_mode: bool = true
var signed_in: bool = false
var _player_tag: String = "Local Courier"


func _ready() -> void:
	mock_mode = not (OS.has_feature("android") and Engine.has_singleton("GodotPlayGamesServices"))
	if not mock_mode:
		sign_in_silent()
	else:
		signed_in = true


func sign_in_silent() -> void:
	if mock_mode:
		signed_in = true
		status_message.emit("Play Games (Mock): Signed in as %s." % _player_tag)
		return
	var plugin: Object = Engine.get_singleton("GodotPlayGamesServices")
	if plugin != null and plugin.has_method("signIn"):
		plugin.call("signIn")


func submit_score(mode: GameConfig.ChallengeMode, score: int) -> void:
	if score <= 0:
		return
	var board_id: String = _get_leaderboard_id(mode)
	if mock_mode:
		status_message.emit("Leaderboard (Mock): Submitted %d to %s." % [score, board_id])
		return
	var plugin: Object = Engine.get_singleton("GodotPlayGamesServices")
	if plugin != null and plugin.has_method("submitLeaderBoardScore"):
		plugin.call("submitLeaderBoardScore", board_id, score)


func show_leaderboard(mode: GameConfig.ChallengeMode = GameConfig.ChallengeMode.NONE) -> void:
	var board_id: String = _get_leaderboard_id(mode)
	if mock_mode:
		var best: int = SaveManager.get_best_score(mode) if SaveManager != null else 0
		status_message.emit("Leaderboard (Mock): Your Best is %d pts (%s)." % [best, board_id])
		return
	var plugin: Object = Engine.get_singleton("GodotPlayGamesServices")
	if plugin != null and plugin.has_method("showLeaderBoard"):
		plugin.call("showLeaderBoard", board_id)


func sync_cloud_save() -> void:
	if mock_mode:
		status_message.emit("Cloud Save (Mock): Local save is backed up.")
		return
	var plugin: Object = Engine.get_singleton("GodotPlayGamesServices")
	if plugin != null and plugin.has_method("saveSnapshot"):
		plugin.call("saveSnapshot", "echo_courier_save")


func _get_leaderboard_id(mode: GameConfig.ChallengeMode) -> String:
	match mode:
		GameConfig.ChallengeMode.ECHO_STORM:
			return "echo_storm_best"
		GameConfig.ChallengeMode.ONE_HIT_BLITZ:
			return "one_hit_blitz_best"
		GameConfig.ChallengeMode.NO_DASH_RUSH:
			return "no_dash_rush_best"
		_:
			return "standard_best"
