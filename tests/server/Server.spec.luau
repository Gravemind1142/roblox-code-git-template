--!strict
-- Specs in tests/server need a server DataModel, so tests/run.luau only runs them with
-- `studio-run --cloud` (a Luau Execution task). Locally Studio runs in edit mode.
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local TestRunner = require(ServerStorage.Tests.TestRunner)

return function(t: TestRunner.Api)
	t.describe("the cloud host", function()
		t.it("runs on a server, not in edit mode", function()
			t.expect(RunService:IsServer()).toBe(true)
			t.expect(RunService:IsEdit()).toBe(false)
		end)
	end)
end
