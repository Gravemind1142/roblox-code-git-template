--!strict
-- lute release-prod [<stable version>]: what release-prod.yml does: copy a Stable version to
-- Prod and publish it as is (place-stage promote deploy/prod.toml --from-version). Writes
-- build/prod-report.json. Only when deploys go to Stable (DEPLOY_TO=stable): otherwise
-- `lute deploy` publishes Prod itself.
--
-- Without a version, it releases the Stable version in build/deploy.json (from `lute deploy`),
-- after the same checks as the workflow: a published Stable deploy of STABLE_PLACE. Needs
-- STABLE_PLACE, PROD_PLACE and PROD_KEY (.env). Locally those are scratch places: the real
-- Prod key is held by CI only.
local io = require("@std/io")
local process = require("@std/process")
local task = require("./_lib/task")

local function fail(message: string): never
	io.ewrite(`error: {message}\n`)
	process.exit(1)
	error("unreachable")
end

local parser = task.parser()
parser:add(
	"version",
	"positional",
	{ help = "The Stable version to release (default: the one in build/deploy.json)" }
)
task.parse("lute release-prod", parser, ...)
local version = parser:get("version")
if version and not string.match(version, "^%d+$") then
	task.reject("lute release-prod", parser, `version must be a number, not '{version}'`)
end
if task.deployTo() ~= "stable" then
	fail(
		"deploys go straight to Prod (DEPLOY_TO isn't stable), so there's no Stable to release from: use lute deploy"
	)
end
task.requireSettings({ "STABLE_PLACE", "PROD_PLACE", "PROD_KEY" }, "lute release-prod")
task.place("STABLE_PLACE")
task.place("PROD_PLACE")

if not version then
	local record = task.readJson("build/deploy.json")
	if record.stage ~= "stable" or record.published ~= true then
		fail("build/deploy.json isn't a published Stable deploy")
	end
	if record.place ~= task.setting("STABLE_PLACE") then
		fail(`build/deploy.json deployed {record.place}, not STABLE_PLACE`)
	end
	version = tostring(record.version)
end

task.say(`release-prod: Stable version {version} -> {task.setting("PROD_PLACE")} (publishes Prod)`)
task.must({
	"place-stage",
	"promote",
	"deploy/prod.toml",
	"--from-version",
	version :: string,
	"--api-key-env",
	"PROD_KEY",
	"--report",
	"build/prod-report.json",
})
