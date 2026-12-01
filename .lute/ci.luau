--!strict
-- lute ci [--cloud]: what pr.yml checks, in order, stopping at the first failure. The tests
-- run locally in Studio, or with --cloud on the Test place (which also runs tests/server).
local process = require("@std/process")
local task = require("./_lib/task")

local parser = task.parser()
parser:add("cloud", "flag", { help = "Run the tests on the Test place instead of a local Studio" })
task.parse("lute ci", parser, ...)
local cloud = parser:has("cloud")

task.must({ "stylua", "--check", "src", "tests", "deploy", ".lute" })
task.must({ task.lute, "analyze" })
task.must({ task.lute, "build" })
if cloud then
	task.must({ task.lute, "tests", "--cloud" })
elseif task.hasStudio then
	task.must({ task.lute, "tests" })
else
	task.say("ci: no Studio here, so the tests didn't run: use lute ci --cloud")
	process.exit(1)
end
task.say("ci: all checks passed")
