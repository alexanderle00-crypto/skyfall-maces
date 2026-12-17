--!strict
-- Pure slam maths, shared so the client's "Slam ready" banner matches what the server deals.

local Config = require(script.Parent.Parent.Config)

local SlamMath = {}

local function finite(x: number): number
	if x ~= x or x == math.huge or x == -math.huge then
		return 0
	end
	return x
end

-- Damage for a slam that fell `fall` studs and lands `dist` studs from the target.
function SlamMath.damage(fall: number, dist: number, radius: number): number
	fall = math.max(0, finite(fall))
	dist = math.max(0, finite(dist))
	if radius <= 0 then
		return 0
	end
	local falloff = 1 - 0.45 * math.clamp(dist / radius, 0, 1)
	local raw = (Config.SLAM_BASE + fall * Config.SLAM_PER_STUD) * falloff
	return math.min(Config.SLAM_MAX, math.floor(raw + 0.5))
end

-- How wide the shockwave reaches for a given drop.
function SlamMath.radius(fall: number): number
	fall = math.max(0, finite(fall))
	return Config.SLAM_RADIUS + Config.SLAM_RADIUS_BONUS * math.min(1, fall / 40)
end

-- Horizontal knockback speed for a given drop.
function SlamMath.knockback(fall: number): number
	fall = math.max(0, finite(fall))
	return math.min(110, 40 + fall * 1.5)
end

return SlamMath
