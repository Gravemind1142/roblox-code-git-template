--!strict
-- Shared helpers for the `lute <command>` scripts in .lute/. Lives in _lib/ so Lute doesn't
-- list it as a command.

local cli = require("@batteries/cli")
local fs = require("@std/fs")
local io = require("@std/io")
local json = require("@std/json")
local pathlib = require("@std/path")
local process = require("@std/process")
local system = require("@std/system")

local task = {}

-- The repository root: the nearest ancestor of the working directory with a .lute folder,
-- found the same way Lute finds these scripts. Commands run from here wherever invoked.
task.root = (function(): string
	local dir = pathlib.format(process.cwd())
	while true do
		local candidate = pathlib.format(pathlib.join(dir, ".lute"))
		if fs.exists(candidate) and fs.type(candidate) == "dir" then
			return dir
		end
		local parent = pathlib.dirname(dir)
		if parent == dir or parent == "" then
			error("couldn't find the repository root (no .lute folder above the working directory)", 0)
		end
		dir = parent
	end
end)()

-- Studio runs on Windows and macOS only, so local test runs need one of those.
task.hasStudio = system.win32 or system.macos

-- The lute running this script, so commands use the pinned version.
task.lute = pathlib.format(process.execPath())

-- Settings from .env (see .env.example). A variable already set in the environment wins.
-- Child processes get them too, so there's no need to load .env into the shell.
task.env = (function(): { [string]: string }
	local loaded: { [string]: string } = {}
	local path = pathlib.format(pathlib.join(task.root, ".env"))
	if fs.exists(path) then
		for line in string.gmatch(fs.readFileToString(path) .. "\n", "(.-)\r?\n") do
			local name, value = string.match(line, "^%s*([%a_][%w_]*)=(.*)$")
			if name and value then
				local current = process.env[name]
				loaded[name] = if current ~= nil and current ~= "" then current else value
			end
		end
	end
	return loaded
end)()

-- A setting from the environment or .env, or nil if it's unset or empty.
function task.setting(name: string): string?
	local value = process.env[name]
	if value == nil or value == "" then
		value = task.env[name]
	end
	return if value ~= nil and value ~= "" then value else nil
end

-- Exits with a clear message unless every named setting is set.
function task.requireSettings(names: { string }, why: string)
	local missing = {}
	for _, name in names do
		if task.setting(name) == nil then
			table.insert(missing, name)
		end
	end
	if #missing > 0 then
		io.ewrite(`error: {why} needs {table.concat(missing, ", ")}: set them in .env (see .env.example)\n`)
		process.exit(2)
	end
end

-- Where deploys go (docs/guides/choosing-stages.md): DEPLOY_TO, "prod" (the default, for
-- Code → Prod and Dev → Prod) or "stable" (once there's a Stable place). Exits with a clear
-- message on anything else.
function task.deployTo(): "stable" | "prod"
	local value = task.setting("DEPLOY_TO") or "prod"
	if value == "stable" or value == "prod" then
		return value
	end
	io.ewrite(`error: DEPLOY_TO must be 'stable' or 'prod', not '{value}'\n`)
	process.exit(2)
	error("unreachable")
end

-- Prints a line in order with the commands' output (print can come out after it).
function task.say(message: string)
	io.write(message .. "\n")
end

-- The script's arguments, without the script name.
function task.args(...: string): { string }
	local args = { ... }
	table.remove(args, 1)
	return args
end

export type Parser = cli.Parser

-- A parser for a command's arguments, from Lute's cli battery. Declare the arguments with
-- `parser:add(...)`, then call task.parse.
function task.parser(): Parser
	return cli.parser()
end

-- Exits with an argument error and the command's usage.
function task.reject(name: string, parser: Parser, message: string): never
	io.ewrite(`error: {message}\n{parser:usage(name)} (--help for the options)\n`)
	process.exit(2)
	error("unreachable")
end

-- Parses the script's arguments (pass `...`) with `parser`, for the command `name` (e.g.
-- "lute deploy"). Adds --help (-h), which prints the usage and options. A mistake, or an
-- argument the parser doesn't take, prints the error and the usage, and exits.
function task.parse(name: string, parser: Parser, ...: string): Parser
	parser:add("help", "flag", { aliases = { "h" }, help = "Show this help" })
	local ok, err = pcall(parser.parse, parser, task.args(...))
	if not ok then
		-- The battery reports mistakes with assert, so drop the "<file>:<line>: " it adds.
		task.reject(name, parser, (string.gsub(tostring(err), "^.-:%d+: ", "")))
	end
	if parser:has("help") then
		io.write(`{parser:usage(name)}\n\n{parser:help()}\n`)
		process.exit(0)
	end
	local extra = parser:forwarded() or {}
	if #extra > 0 then
		task.reject(name, parser, `Unexpected argument: {extra[1]}`)
	end
	return parser
end

-- Exits with a usage message.
function task.usage(text: string): never
	io.ewrite(`usage: {text}\n`)
	process.exit(2)
	error("unreachable")
end

-- Runs a command with inherited stdio from the repo root, with .env's settings in its
-- environment. Returns whether it succeeded.
function task.run(command: { string }): boolean
	local shown = table.clone(command)
	if shown[1] == task.lute then
		shown[1] = "lute"
	end
	io.write(`> {table.concat(shown, " ")}\n`)
	local ok, result = pcall(function()
		return process.run(command, { cwd = task.root, stdio = "inherit", env = task.env })
	end)
	if not ok then
		io.ewrite(`error: couldn't run '{command[1]}' (is it installed? try 'foreman install'): {result}\n`)
		return false
	end
	return result.ok
end

-- Runs a command and exits with failure if it fails.
function task.must(command: { string })
	if not task.run(command) then
		process.exit(1)
	end
end

-- Runs a command quietly and returns its trimmed stdout, or nil if it failed.
function task.output(command: { string }): string?
	local ok, result = pcall(function()
		return process.run(command, { cwd = task.root, env = task.env })
	end)
	if not ok or not result.ok then
		return nil
	end
	return (string.gsub(result.stdout, "%s+$", ""))
end

-- A path under the repo root.
function task.path(relative: string): string
	return pathlib.format(pathlib.join(task.root, relative))
end

-- Reads a JSON file under the repo root, or exits with a clear message.
function task.readJson(relative: string): any
	local path = task.path(relative)
	if not fs.exists(path) then
		io.ewrite(`error: {relative} doesn't exist\n`)
		process.exit(1)
	end
	local ok, value = pcall(json.deserialize, fs.readFileToString(path))
	if not ok then
		io.ewrite(`error: {relative} isn't valid JSON: {value}\n`)
		process.exit(1)
	end
	return value
end

-- Every .luau file under `dir` (relative to the root), as root-relative paths, sorted.
function task.luauFiles(dir: string): { string }
	local files = {}
	for file in fs.walk(task.path(dir), { recursive = true }) do
		local relative = (string.gsub(pathlib.format(pathlib.relative(task.root, file)), "\\", "/"))
		if string.sub(relative, -5) == ".luau" then
			table.insert(files, relative)
		end
	end
	table.sort(files)
	return files
end

-- Splits "<universeId>/<placeId>" into its two IDs, or exits with a clear message.
function task.place(name: string): (string, string)
	local value = task.setting(name) or ""
	local universe, place = string.match(value, "^(%d+)/(%d+)$")
	if not universe or not place then
		io.ewrite(`error: {name} must be <universeId>/<placeId>, not '{value}'\n`)
		process.exit(2)
	end
	return universe :: string, place :: string
end

return task
