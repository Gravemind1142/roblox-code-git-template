--!strict
-- lute deploy [--commit <sha>] [--force]: deploy the managed code from main to the stage
-- DEPLOY_TO names ("prod", the default, or "stable"), which publishes it
-- (docs/guides/choosing-stages.md). It says what it's about to publish and asks first;
-- --force skips the question, which deploy.yml passes (with CI=true, it refuses without it).
--
--   With DEV_PLACE: copy Dev's latest saved version to the target and patch it
--     (place-stage promote deploy/deploy.toml).
--   Without it, code only: patch the target's own latest version (place-stage exec --save),
--     so only the managed containers change.
--
-- Writes build/deploy-report.json (place-stage's report) and, on success, build/deploy.json:
-- the record of what was deployed, which Release Prod checks.
--
-- Needs <STAGE>_PLACE and <STAGE>_KEY for the target (.env). Locally those are scratch places:
-- the real keys belong to CI. Only refs/heads/main ships: without --commit it builds the
-- checked-out branch, which must be main; with --commit it builds that commit, which must be
-- on origin/main.
local fs = require("@std/fs")
local io = require("@std/io")
local json = require("@std/json")
local process = require("@std/process")
local task = require("./_lib/task")

-- The same as in deploy/deploy.toml, for code-only deploys.
local ALLOWED_REF = "refs/heads/main"
local PATCH_TIMEOUT = "240"

local function fail(message: string): never
	io.ewrite(`error: {message}\n`)
	process.exit(1)
	error("unreachable")
end

local parser = task.parser()
parser:add("commit", "option", { help = "A commit on origin/main to deploy (default: the checked-out main)" })
parser:add("force", "flag", { help = "Deploy without asking for confirmation (for CI)" })
task.parse("lute deploy", parser, ...)
local commit = parser:get("commit")

local stage = task.deployTo()
local placeName, keyName = `{string.upper(stage)}_PLACE`, `{string.upper(stage)}_KEY`
local stageTitle = if stage == "prod" then "Prod" else "Stable"
task.requireSettings({ placeName, keyName }, `lute deploy (DEPLOY_TO={stage})`)
local universe, placeId = task.place(placeName)
local target = `{universe}/{placeId}`
local dev = task.setting("DEV_PLACE")
if dev then
	task.place("DEV_PLACE")
end

-- 1. Build and verify the managed code, and bundle the patch.
local build = { "rbxm-publish", "build", "--out", "build" }
if commit then
	local full = task.output({ "git", "rev-parse", "--verify", commit .. "^{commit}" })
	if not full then
		fail(`'{commit}' isn't a commit`)
	end
	if not task.run({ "git", "merge-base", "--is-ancestor", full :: string, "refs/remotes/origin/main" }) then
		fail(`{full} isn't on origin/main (try git fetch); only main ships`)
	end
	for _, arg in { "--commit", full :: string, "--ref", ALLOWED_REF } do
		table.insert(build, arg)
	end
end

fs.createDirectory(task.path("build"), { makeParents = true })
for _, stale in { "build/deploy.json", "build/deploy-report.json" } do
	if fs.exists(task.path(stale)) then
		fs.remove(task.path(stale))
	end
end
task.must(build)
task.must({ "rbxm-publish", "verify", "--dir", "build", "--allowed-ref", ALLOWED_REF })
task.must({
	"darklua",
	"process",
	"deploy/patch.luau",
	"build/patch.luau",
	"--config",
	"deploy/.darklua.json",
})

-- 2. Say what's about to happen, and ask before publishing (unless --force).
local built = task.readJson("build/build.json")
local subject = task.output({ "git", "log", "-1", "--format=%s", built.commit })
	or "(commit message unavailable)"
local audience = if stage == "prod" then "players, on new servers" else "playtesters on Stable"
local lines = {
	"",
	`This publishes {stageTitle} ({target}), live for {audience}.`,
	"",
	`  Code:     {string.sub(built.commit, 1, 12)} {subject}`,
	`            from {built.ref}`,
}
if dev then
	table.insert(lines, `  Content:  Dev ({dev}), its latest saved version, replaces {stageTitle}'s`)
else
	table.insert(lines, `  Content:  unchanged: only the code in {stageTitle}'s latest version is replaced`)
end
table.insert(lines, `  Key:      {keyName}`)
table.insert(lines, "")
if dev then
	table.insert(lines, "Run Update All on packages in Dev and Save it first: the deploy copies Dev's latest")
	table.insert(lines, "saved version.")
	table.insert(lines, "")
end
task.say(table.concat(lines, "\n"))

if not parser:has("force") then
	if process.env.CI == "true" then
		fail("running in CI with no one to confirm: pass --force to deploy without asking")
	end
	local ok, answer = pcall(io.input, `Deploy to {stageTitle}? [y/N] `)
	answer = if ok then string.lower(string.match(answer, "^%s*(.-)%s*$") :: string) else ""
	if answer ~= "y" and answer ~= "yes" then
		task.say("deploy: cancelled, nothing was published")
		process.exit(1)
	end
end

-- 3. Deploy: publishes the target.
local from: string? = nil
if dev then
	task.say(`deploy: Dev {dev} -> {stageTitle} {target} (publishes {stageTitle})`)
	task.env.TARGET_PLACE = target
	task.must({
		"place-stage",
		"promote",
		"deploy/deploy.toml",
		"--api-key-env",
		keyName,
		"--report",
		"build/deploy-report.json",
	})
	from = task.readJson("build/deploy-report.json").from.place
else
	task.say(`deploy: code only -> {stageTitle} {target} (no DEV_PLACE; publishes {stageTitle})`)
	-- exec --save needs the version it patches, which must be the latest: read it with a
	-- snapshot, then delete the file (it's the whole game).
	local snapshot = "build/target.rbxl"
	task.must({
		"place-stage",
		"snapshot",
		`{target}@latest`,
		"--out",
		snapshot,
		"--api-key-env",
		keyName,
		"--report",
		"build/target-snapshot.json",
	})
	local latest = task.readJson("build/target-snapshot.json").steps[1].version
	for _, file in { snapshot, snapshot .. ".json" } do
		if fs.exists(task.path(file)) then
			fs.remove(task.path(file))
		end
	end
	task.must({
		"place-stage",
		"exec",
		`{target}@{latest}`,
		"--script",
		"build/patch.luau",
		"--input",
		"managed=build/managed.rbxm",
		"--input",
		"manifest=build/build.json",
		"--arg",
		`allowedRefs={ALLOWED_REF}`,
		"--save",
		"--timeout",
		PATCH_TIMEOUT,
		"--api-key-env",
		keyName,
		"--report",
		"build/deploy-report.json",
	})
end

-- 4. Record what was deployed.
local report = task.readJson("build/deploy-report.json")
local manifest = built
local version: number? = nil
local summary: string? = nil
for _, step in report.steps do
	if step.script then
		version = step.version
		summary = step.script.summary
	end
end
if report.ok ~= true or type(version) ~= "number" then
	fail("build/deploy-report.json doesn't record a published version")
end

local record = {
	stage = stage,
	place = target,
	version = version,
	published = true,
	mode = if dev then "dev" else "code-only",
	from = from,
	commit = manifest.commit,
	ref = manifest.ref,
	patch = summary,
}
fs.writeStringToFile(task.path("build/deploy.json"), json.serialize(record :: any, true) .. "\n")
task.say(`deploy: published {stageTitle} version {version} ({stage}-v{version}); wrote build/deploy.json`)
