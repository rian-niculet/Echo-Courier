class_name GameConfig
extends RefCounted
## Centralized gameplay, progression, and monetization tuning constants.

enum PowerUpType {
	EMP_FREEZE,
	SPEED_OVERDRIVE,
	COIN_MAGNET,
}

enum ChallengeMode {
	NONE,
	ECHO_STORM,
	ONE_HIT_BLITZ,
	NO_DASH_RUSH,
}

# Round & Timer
const INITIAL_TIME: float = 25.0
const MAX_TIME_CAP: float = 48.0
const DELIVERY_BONUS_TIME: float = 3.2
const ECHO_HIT_PENALTY_TIME: float = 2.5
const WALL_HIT_PENALTY_TIME: float = 1.5
const REVIVE_BONUS_TIME: float = 10.0
const COMBO_WINDOW: float = 8.0
const MAX_COMBO: int = 8

# Scoring & Coins
const BASE_DELIVERY_SCORE: int = 100
const BASE_DELIVERY_COINS: int = 4
const NEAR_MISS_SCORE: int = 60
const NEAR_MISS_COINS: int = 3
const COIN_ORB_VALUE: int = 2

# Street Geometry (X bounds)
const ROAD_HALF_WIDTH: float = 4.6
const PLAYABLE_HALF_X: float = 6.6
const LANE_X_ONCOMING_OUTER: float = -3.4
const LANE_X_ONCOMING_INNER: float = -1.3
const LANE_X_SAME_INNER: float = 1.3
const LANE_X_SAME_OUTER: float = 3.4

# Cyclist Movement & Dash
const CYCLIST_FORWARD_SPEED: float = 11.5
const CYCLIST_LATERAL_SPEED: float = 9.8
const CYCLIST_CARRY_SPEED_MULT: float = 0.97
const CYCLIST_DASH_FORWARD_MULT: float = 1.65
const CYCLIST_DASH_LATERAL_MULT: float = 1.55
# Progressive run speed (Subway-Surfers-style ramp; no manual W/S throttle)
const RUN_START_SPEED_MULT: float = 0.80
const RUN_BASE_SPEED_MULT: float = 1.0
const RUN_MAX_SPEED_MULT: float = 1.45
const RUN_LAUNCH_RAMP_TIME: float = 3.5
const RUN_SPEED_PER_DELIVERY: float = 0.035
const RUN_SPEED_PER_SECOND: float = 0.0035
const RUN_SPEED_TIER_STEP: float = 0.10
const PLAYER_DASH_DURATION: float = 0.22
const PLAYER_DASH_COOLDOWN: float = 1.15
const PLAYER_HIT_INVULN_TIME: float = 1.15
const WALL_HIT_INVULN_TIME: float = 0.75

# Traffic Cars
const CAR_ONCOMING_SPEED: float = 8.5
const CAR_SAME_DIR_SPEED: float = 5.2
const CAR_SPAWN_INTERVAL: float = 1.35

# Echoes
const ECHO_SAMPLE_INTERVAL: float = 0.05
const MAX_ACTIVE_ECHOES: int = 5
const ECHO_TELEGRAPH_TIME: float = 0.7
const ECHO_NEAR_MISS_COOLDOWN: float = 1.35

# Power-ups
const POWERUP_SPAWN_INTERVAL: float = 6.5
const POWERUP_EMP_DURATION: float = 3.5
const POWERUP_OVERDRIVE_DURATION: float = 5.5
const POWERUP_MAGNET_DURATION: float = 6.5
const MAGNET_PULL_RADIUS: float = 6.5

# Monetization & Compliance Caps
const INTERSTITIAL_EVERY_N_RUNS: int = 3
const INTERSTITIAL_COOLDOWN_SEC: float = 60.0
const MAX_UPGRADE_LEVEL: int = 6

# Physics Layers (matching project.godot [layer_names])
const LAYER_WORLD: int = 1 << 0
const LAYER_PLAYER: int = 1 << 1
const LAYER_ECHO_HIT: int = 1 << 2
const LAYER_ECHO_NEAR_MISS: int = 1 << 3
const LAYER_PICKUPS: int = 1 << 4
