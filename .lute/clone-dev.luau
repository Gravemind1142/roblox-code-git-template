--!strict
-- lute clone-dev [--open] [--force]: get a local copy of Dev to test your code in, before it
-- reaches main (docs/guides/getting-started.md). It downloads Dev's latest saved version to
-- build/dev.rbxl, unless the copy there is already that version. --open then opens the copy in
-- Studio; connect Rojo (`rojo serve`) to put your code in it.
--
-- If you saved changes to the copy, it's never replaced without --force.
--
-- Needs DEV_PLACE and DEV_KEY (.env). It only reads Dev.
local crypto = require("@lute/crypto")
local fs = require("@std/fs")
local io = require("@std/io")
local json = require("@std/json")
local net = require("@std/net")
local process = require("@std/process")
local system = require("@std/system")
local task = require("./_lib/task")

local COPY = "build/dev.rbxl"
-- Written by place-stage next to the copy: which version it is, and its SHA-256.
local SIDECAR = COPY .. ".json"

local function fail(message: string): never
	io.ewrite(`error: {message}\n`)
	process.exit(1)
	error("unreachable")
end

local parser = task.parser()
parser:add("open", "flag", { help = "Open the copy in Studio (Windows or macOS)" })
parser:add("force", "flag", { help = "Download again, discarding any changes saved to the copy" })
task.parse("lute clone-dev", parser, ...)
local open, force = parser:has("open"), parser:has("force")

if open and not task.hasStudio then
	task.usage("lute clone-dev (--open needs Roblox Studio, on Windows or macOS)")
end
task.requireSettings({ "DEV_PLACE", "DEV_KEY" }, "lute clone-dev")
local universe, placeId = task.place("DEV_PLACE")

-- Dev's latest saved version, without downloading it: Roblox names it in a header.
local function latestVersion(): number
	local ok, response = pcall(function()
		return net.request(`https://apis.roblox.com/asset-delivery-api/v1/assetId/{placeId}`, {
			headers = { ["x-api-key"] = task.setting("DEV_KEY") :: string },
		})
	end)
	if not ok then
		return fail(`couldn't reach Roblox to check Dev's version: {response}`)
	end
	if response.status == 401 or response.status == 403 then
		return fail(
			`DEV_KEY can't download Dev (HTTP {response.status}): it needs the legacy-asset:manage scope, `
				.. "and its owner needs access to Dev"
		)
	end
	if response.status ~= 200 then
		return fail(`couldn't check Dev's version: HTTP {response.status}`)
	end
	for name, value in response.headers do
		local version = if string.lower(name) == "roblox-assetversionnumber" then tonumber(value) else nil
		if version then
			return version
		end
	end
	return fail("couldn't check Dev's version: Roblox's response doesn't name it")
end

local function sha256(contents: string): string
	local digest = crypto.digest(crypto.hash.sha256, contents)
	local hex = {}
	for i = 0, buffer.len(digest) - 1 do
		table.insert(hex, string.format("%02x", buffer.readu8(digest, i)))
	end
	return table.concat(hex)
end

type Copy = {
	-- The version of Dev it was downloaded from, or nil if that isn't known.
	version: number?,
	-- Whether it was saved since then.
	changed: boolean,
}

local function readCopy(): Copy?
	if not fs.exists(task.path(COPY)) then
		return nil
	end
	local unknownCopy: Copy = { version = nil, changed = true }
	if not fs.exists(task.path(SIDECAR)) then
		return unknownCopy
	end
	local ok, value = pcall(json.deserialize, fs.readFileToString(task.path(SIDECAR)))
	local sidecar: unknown = value
	if not ok or typeof(sidecar) ~= "table" then
		return unknownCopy
	end
	local fields = sidecar :: { [string]: unknown }
	local version = fields.version
	return {
		-- A copy of another place (DEV_PLACE changed) isn't any version of this one.
		version = if typeof(version) == "number" and fields.place == placeId then version else nil,
		changed = fields.sha256 ~= sha256(fs.readFileToString(task.path(COPY))),
	}
end

local latest = latestVersion()
local copy = readCopy()
local current = copy ~= nil and copy.version ~= nil and copy.version >= latest

if copy and current and not force then
	local note = if copy.changed then ", with changes you saved (--force for a fresh copy)" else ""
	task.say(`clone-dev: {COPY} is up to date: Dev version {copy.version}{note}`)
elseif copy and copy.changed and not force then
	local from = if copy.version then `from Dev version {copy.version}` else "not a known version of this Dev"
	fail(
		`{COPY} is out of date ({from}; the latest is {latest}), but has changes that a new copy `
			.. "would replace. Move it to keep them, or pass --force to discard them"
	)
else
	fs.createDirectory(task.path("build"), { makeParents = true })
	task.must({
		"place-stage",
		"snapshot",
		`{universe}/{placeId}@latest`,
		"--out",
		COPY,
		"--api-key-env",
		"DEV_KEY",
	})
end

if open then
	-- Not task.run: Studio would inherit .env's keys. On Windows, through Explorer, which exits 1
	-- even when it works; `cmd /c start` exits 0 here without starting Studio.
	local path = task.path(COPY)
	local command = if system.win32 then { "explorer.exe", path } else { "open", path }
	local ok, result = pcall(function()
		return process.run(command, { stdio = "none" })
	end)
	if not ok or not (result.ok or system.win32) then
		fail(`couldn't open {COPY} in Studio: open it yourself, from {path}`)
	end
	task.say(`clone-dev: opening {COPY} in Studio`)
end
task.say("clone-dev: to put your code in the copy, run rojo serve, then Connect from the Rojo plugin")
