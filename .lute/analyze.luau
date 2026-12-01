--!strict
-- lute analyze: lint and type check everything: selene, luau-lsp for the Roblox code, and
-- lute check for these scripts. Downloads luau-lsp's Roblox type definitions into build/ the
-- first time, at the pinned luau-lsp version.
local fs = require("@std/fs")
local task = require("./_lib/task")

task.parse("lute analyze", task.parser(), ...)

task.must({ "selene", "src", "tests", "deploy", ".lute" })

local lute = { task.lute, "check" }
for _, file in task.luauFiles(".lute") do
	table.insert(lute, file)
end
task.must(lute)

local definitions = "build/globalTypes.d.luau"
if not fs.exists(task.path(definitions)) then
	local version = task.output({ "luau-lsp", "--version" })
	if not version then
		error("couldn't run luau-lsp (try 'foreman install')", 0)
	end
	fs.createDirectory(task.path("build"), { makeParents = true })
	task.must({
		"curl",
		"-fsSL",
		"-o",
		definitions,
		`https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/{version}/scripts/globalTypes.d.luau`,
	})
end
task.must({ "rojo", "sourcemap", "analysis.project.json", "-o", "sourcemap.json" })
task.must({
	"luau-lsp",
	"analyze",
	`--definitions=@roblox={definitions}`,
	"--sourcemap=sourcemap.json",
	"--ignore=**/.lpm/**",
	"src",
	"tests",
	"deploy",
})
