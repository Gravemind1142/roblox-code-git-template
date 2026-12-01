--!strict
-- lute build: build what CI builds: the place (build/place.rbxl), the managed containers
-- (build/managed.rbxm and build/build.json) and the bundled Stable patch (build/patch.luau),
-- checking the patch fits in one task source.
local fs = require("@std/fs")
local io = require("@std/io")
local process = require("@std/process")
local task = require("./_lib/task")

local TASK_SOURCE_LIMIT = 1000000 -- 1 MiB, less room for place-stage's prelude

task.parse("lute build", task.parser(), ...)

fs.createDirectory(task.path("build"), { makeParents = true })
task.must({ "rojo", "build", "default.project.json", "-o", "build/place.rbxl" })
task.must({ "rbxm-publish", "build", "--out", "build" })
task.must({
	"darklua",
	"process",
	"deploy/patch.luau",
	"build/patch.luau",
	"--config",
	"deploy/.darklua.json",
})

local size = #fs.readFileToString(task.path("build/patch.luau"))
if size > TASK_SOURCE_LIMIT then
	io.ewrite(`error: build/patch.luau is {size} bytes; a task source must stay under 1 MiB\n`)
	process.exit(1)
end
task.say(`build: build/patch.luau is {size} bytes`)
