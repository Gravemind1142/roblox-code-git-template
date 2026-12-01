--!strict
-- lute patch-dryrun [--place <file>]: try the Stable patch script locally, in a hidden Studio,
-- without saving or any key (deploy/local-patch.luau). It builds the managed containers and
-- the bundle first, and allows the ref the build was made from, so it works on any branch.
-- --place runs it against a place file, e.g. a copy of Dev from `place-stage snapshot`.
local fs = require("@std/fs")
local json = require("@std/json")
local task = require("./_lib/task")

local parser = task.parser()
parser:add("place", "option", { help = "A place file to patch (default: an empty place)" })
task.parse("lute patch-dryrun", parser, ...)
local place = parser:get("place")
if not task.hasStudio then
	task.usage("lute patch-dryrun (needs Roblox Studio, on Windows or macOS)")
end

fs.createDirectory(task.path("build"), { makeParents = true })
task.must({ "rbxm-publish", "build", "--out", "build" })
task.must({
	"darklua",
	"process",
	"deploy/patch.luau",
	"build/patch.luau",
	"--config",
	"deploy/.darklua.json",
})
local manifest = json.deserialize(fs.readFileToString(task.path("build/build.json"))) :: any

local command = {
	"studio-run",
	"run",
	"deploy/local-patch.luau",
	"--input",
	"patch=build/patch.luau",
	"--input",
	"managed=build/managed.rbxm",
	"--input",
	"manifest=build/build.json",
	"--arg",
	`allowedRefs={manifest.ref}`,
}
if place then
	table.insert(command, "--place")
	table.insert(command, place)
end
task.must(command)
