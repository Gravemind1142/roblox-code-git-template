--!strict
-- The one test entry script, for both studio-run hosts (docs/architecture.md §6):
--
--   rojo build test.project.json -o build/test.rbxm
--   studio-run run tests/run.luau --input build=build/test.rbxm [--arg filter=<text>]
--   studio-run run tests/run.luau --cloud --input build=build/test.rbxm --api-key-env TEST_KEY \
--       --universe-id <id> --place-id <id>          (settings: .env.example)
--
-- Loads the build into the place, runs the specs and returns whether they all passed, which
-- studio-run turns into its exit code. Only this file knows which runner is used: when you
-- replace the placeholder tests/TestRunner.luau with a real framework, change the end of this
-- script (docs/guides/writing-tests.md).
local ServerStorage = game:GetService("ServerStorage")
local SerializationService = game:GetService("SerializationService")

local ctx = ...

assert(ctx.inputs.build, "pass the test build: --input build=build/test.rbxm")

-- The build's root holds one folder per service (test.project.json); move their children in.
local roots = SerializationService:DeserializeInstancesAsync(ctx.inputs.build)
assert(#roots == 1, "expected test.project.json's single root")
local build = roots[1]

-- Both hosts keep scripts from starting on their own (edit mode never runs them), so specs
-- require and start what they test, the same way on either host.
for _, descendant in build:GetDescendants() do
	if descendant:IsA("BaseScript") then
		descendant.Enabled = false
	end
end

for _, folder in build:GetChildren() do
	local service = game:GetService(folder.Name :: any)
	for _, child in folder:GetChildren() do
		local existing = service:FindFirstChild(child.Name)
		if existing then
			existing:Destroy()
		end
		child.Parent = service
	end
end

-- Everything below was parented just above, so look it up directly: a missing folder means
-- test.project.json is wrong, and should fail the run now rather than wait for a timeout.
local function child(parent: Instance, name: string): Instance
	local found = parent:FindFirstChild(name)
	assert(found, `the test build has no {parent:GetFullName()}.{name}: check test.project.json`)
	return found
end

local Tests = child(ServerStorage, "Tests")
local TestRunner = require(ServerStorage.Tests.TestRunner)

local specs = TestRunner.findSpecs(child(Tests, "unit"))
-- tests/server needs server-only APIs, which Studio's edit mode doesn't have.
if ctx.host == "local" then
	print("Skipping tests/server: it only runs with --cloud")
else
	for _, spec in TestRunner.findSpecs(child(Tests, "server")) do
		table.insert(specs, spec)
	end
end

local results = TestRunner.run(specs, { filter = ctx.args.filter })
return results.success
