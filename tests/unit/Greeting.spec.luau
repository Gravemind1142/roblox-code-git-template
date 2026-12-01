--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Greeting = require(ReplicatedStorage.Shared.Greeting)
local TestRunner = require(ServerStorage.Tests.TestRunner)

return function(t: TestRunner.Api)
	local describe, it, expect = t.describe, t.it, t.expect

	describe("Greeting.hello", function()
		it("greets the world from the server", function()
			expect(Greeting.hello("server")).toBe("Hello world from the server!")
		end)

		it("greets the world from the client", function()
			expect(Greeting.hello("client")).toBe("Hello world from the client!")
		end)
	end)

	describe("Greeting.forPlayer", function()
		it("greets a player by name", function()
			expect(Greeting.forPlayer("builderman")).toBe("Hello, builderman!")
		end)

		it("trims whitespace around the name", function()
			expect(Greeting.forPlayer("  builderman ")).toBe("Hello, builderman!")
		end)

		it("falls back to 'stranger' for a blank name", function()
			expect(Greeting.forPlayer("")).toBe("Hello, stranger!")
			expect(Greeting.forPlayer("   ")).toBe("Hello, stranger!")
		end)
	end)
end
