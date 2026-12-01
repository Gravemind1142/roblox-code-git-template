--!strict
-- lute tests [--cloud] [--filter <text>]: build the tests and run them with studio-run.
--
-- Locally they run in a hidden Studio (Windows or macOS). With --cloud they run as a Luau
-- Execution task on the Test place, which also runs tests/server; that needs TEST_PLACE and
-- TEST_KEY (.env).
local fs = require("@std/fs")
local task = require("./_lib/task")

local parser = task.parser()
parser:add("cloud", "flag", { help = "Run on the Test place (needs TEST_PLACE and TEST_KEY)" })
parser:add("filter", "option", { help = "Run only the specs whose name contains this text" })
task.parse("lute tests", parser, ...)
local cloud, filter = parser:has("cloud"), parser:get("filter")

if not cloud and not task.hasStudio then
	task.usage("lute tests --cloud (local runs need Roblox Studio, on Windows or macOS)")
end

fs.createDirectory(task.path("build"), { makeParents = true })
task.must({ "rojo", "build", "test.project.json", "-o", "build/test.rbxm" })

local command = { "studio-run", "run", "tests/run.luau", "--input", "build=build/test.rbxm" }
if cloud then
	task.requireSettings({ "TEST_PLACE", "TEST_KEY" }, "lute tests --cloud")
	local universe, place = task.place("TEST_PLACE")
	for _, arg in { "--cloud", "--api-key-env", "TEST_KEY", "--universe-id", universe, "--place-id", place } do
		table.insert(command, arg)
	end
	table.insert(command, "--timeout")
	table.insert(command, "300")
end
if filter then
	table.insert(command, "--arg")
	table.insert(command, `filter={filter}`)
end
task.must(command)
