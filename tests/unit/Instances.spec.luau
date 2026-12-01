--!strict
-- Specs build the instances they need and clean them up (docs/architecture.md §6), so they
-- never depend on what is in a place. This one shows the pattern with a tagged part.
local CollectionService = game:GetService("CollectionService")
local ServerStorage = game:GetService("ServerStorage")

local TestRunner = require(ServerStorage.Tests.TestRunner)

return function(t: TestRunner.Api)
	local describe, it, expect = t.describe, t.it, t.expect
	local beforeEach, afterEach = t.beforeEach, t.afterEach

	describe("a tagged part built by the spec", function()
		local folder: Folder

		beforeEach(function()
			folder = Instance.new("Folder")
			folder.Name = "InstancesSpec"
			local part = Instance.new("Part")
			part.Name = "Greeter"
			part:SetAttribute("Message", "Hello world!")
			part:AddTag("Greeter")
			part.Parent = folder
			folder.Parent = workspace
		end)

		afterEach(function()
			folder:Destroy()
		end)

		it("is found by its tag, with its attributes", function()
			local tagged = CollectionService:GetTagged("Greeter")
			expect(#tagged).toBe(1)
			expect(tagged[1]:GetAttribute("Message")).toBe("Hello world!")
		end)

		it("is gone from the tag once destroyed", function()
			folder:Destroy()
			expect(#CollectionService:GetTagged("Greeter")).toBe(0)
		end)
	end)
end
