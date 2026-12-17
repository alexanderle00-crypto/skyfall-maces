--!strict
-- TestEZ-style spec for the slam maths. Run with any TestEZ runner (see README).

return function()
	local SlamMath = require(script.Parent.SlamMath)
	local Config = require(script.Parent.Parent.Config)

	describe("damage", function()
		it("grows with the drop", function()
			expect(SlamMath.damage(30, 0, 11) > SlamMath.damage(10, 0, 11)).to.equal(true)
		end)
		it("never exceeds the cap", function()
			expect(SlamMath.damage(10000, 0, 11)).to.equal(Config.SLAM_MAX)
		end)
		it("falls off with distance", function()
			expect(SlamMath.damage(20, 11, 11) < SlamMath.damage(20, 0, 11)).to.equal(true)
		end)
		it("treats NaN and infinity as no drop", function()
			expect(SlamMath.damage(0 / 0, 0, 11)).to.equal(Config.SLAM_BASE)
			expect(SlamMath.damage(math.huge, 0, 11)).to.equal(Config.SLAM_BASE)
		end)
		it("deals nothing with a zero radius", function()
			expect(SlamMath.damage(20, 0, 0)).to.equal(0)
		end)
	end)

	describe("radius", function()
		it("widens with the drop up to a limit", function()
			expect(SlamMath.radius(0)).to.equal(Config.SLAM_RADIUS)
			expect(SlamMath.radius(1000)).to.equal(Config.SLAM_RADIUS + Config.SLAM_RADIUS_BONUS)
		end)
	end)
end
