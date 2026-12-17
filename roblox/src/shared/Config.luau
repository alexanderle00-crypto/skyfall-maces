--!strict
-- Tunable gameplay values. Replicated to clients, so nothing secret lives here,
-- and the server never trusts a client-reported value from this file.

return table.freeze({
	-- World
	GRAVITY = 120,
	ARENA_RADIUS = 60,
	ARENA_Y = 100, -- height of the island's top surface
	KILL_Y = 40, -- fall below this and you are out
	PILLAR_RING = 34,
	PILLAR_RADIUS = 5,
	PILLAR_HEIGHT = 14,
	PAD_RADIUS = 5,
	PAD_LAUNCH = 105,
	PAD_RING = 22,

	-- Movement
	WALK_SPEED = 20,
	BLOCK_WALK_SPEED = 8,
	JUMP_POWER = 50,

	-- Swing
	SWING_COOLDOWN = 0.45,
	SWING_WINDUP = 0.13,
	SWING_RANGE = 8,
	SWING_ARC = math.rad(85),
	SWING_DAMAGE = 9,
	SWING_CRIT = 13,
	SWING_KNOCKBACK = 45,
	SWING_LIFT = 25,

	-- Slam: the longer the drop, the harder the hit
	SLAM_MIN_HEIGHT = 7,
	SLAM_DIVE_SPEED = 110,
	SLAM_BASE = 6,
	SLAM_PER_STUD = 1.6,
	SLAM_MAX = 85,
	SLAM_RADIUS = 11,
	SLAM_RADIUS_BONUS = 6,
	SLAM_TIMEOUT = 3,

	-- Enchantments
	WIND_BURST_UP = 75,
	BREACH_THROUGH_DAMAGE = 6,

	-- Abilities
	UPDRAFT_SPEED = 90,
	UPDRAFT_COOLDOWN = 5,
	DASH_SPEED = 75,
	DASH_COOLDOWN = 1.4,
	DASH_IFRAMES = 0.32,

	-- Shield
	BLOCK_ARC = math.rad(80),
	SHIELD_BREAK = 4,
	SHIELD_BREAK_BREACH = 6,

	-- Rules
	KILL_CREDIT_TIME = 8,
	BOT_FILL = 2, -- bots keep the arena at this many fighters until enough people join
	RESPAWN_TIME = 3,

	-- VR: how fast (studs per second) a hand must move down to count as a swing
	VR_SWING_SPEED = 14,

	FINISHERS = table.freeze({ "Shatter", "Lightning", "Firework", "Ghost" }),
})
