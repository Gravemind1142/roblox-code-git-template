--!strict
-- Our patch script for deploys (docs/architecture.md §7.2, §7.4). place-stage runs it in one
-- Luau Execution task on the copy of Dev it just uploaded to the target stage (or, for a
-- code-only deploy, on the target's own latest version), and saves (which publishes) only if it
-- returns ok = true. It follows place-stage's script contract: it returns a function that
-- takes a context and returns a result.
--
-- Bundle it with rbxm-apply into one source before use:
--   darklua process deploy/patch.luau build/patch.luau --config deploy/.darklua.json
--
-- Inputs: `managed` (managed.rbxm) and `manifest` (build.json), from `rbxm-publish build`.
-- Args:   `allowedRefs`, a comma-separated list of refs this deploy may ship.
--
-- Steps, each checking its own result:
--   1. Refuse a build whose ref isn't allowed.
--   2. Apply it with rbxm-apply: replaces the managed containers whole (never Content),
--      writes the sync marker, checks itself and rolls itself back on failure.
--   3. Remove every PackageLink, so the target ships package copies as Dev has them.
--   4. Check the place: no PackageLinks left, and BuildInfo reports the applied commit.
local Apply = require("@rbxmApply")

-- Where rbxm-publish writes the BuildInfo module: rbxm-publish.json's buildInfoModule.
local BUILD_INFO_PATH = { "ReplicatedStorage", "Shared", "BuildInfo" }

type Context = {
	inputs: { [string]: buffer },
	args: { [string]: string },
	log: (message: string) -> (),
}

type Result = {
	ok: boolean,
	summary: string?,
	record: { [string]: any }?,
	rolledBack: boolean?,
}

-- Raised by our own checks, after the place has changed.
local CheckFailed = {}

-- Set once Apply has changed the place: from then on a failure leaves it changed (place-stage
-- doesn't save it, so the target is untouched).
local changed = false

local function input(ctx: Context, name: string): buffer
	local value = ctx.inputs[name]
	if typeof(value) ~= "buffer" then
		error(`missing input '{name}'`, 0)
	end
	return value
end

local function allowedRefs(ctx: Context): { string }
	local refs = {}
	for _, ref in string.split(ctx.args.allowedRefs or "", ",") do
		ref = string.match(ref, "^%s*(.-)%s*$") :: string
		if ref ~= "" then
			table.insert(refs, ref)
		end
	end
	if #refs == 0 then
		error("missing arg 'allowedRefs': the refs this deploy may ship", 0)
	end
	return refs
end

local function stripPackageLinks(): number
	local count = 0
	for _, descendant in game:GetDescendants() do
		if descendant:IsA("PackageLink") then
			descendant:Destroy()
			count += 1
		end
	end
	return count
end

local function countPackageLinks(): number
	local count = 0
	for _, descendant in game:GetDescendants() do
		if descendant:IsA("PackageLink") then
			count += 1
		end
	end
	return count
end

local function buildInfoCommit(): string?
	local node: Instance? = game:GetService(BUILD_INFO_PATH[1] :: any)
	for i = 2, #BUILD_INFO_PATH do
		node = node and node:FindFirstChild(BUILD_INFO_PATH[i])
	end
	if not (node and node:IsA("ModuleScript")) then
		return nil
	end
	local ok, info = pcall(require, node)
	if ok and typeof(info) == "table" and typeof(info.commit) == "string" then
		return info.commit
	end
	return nil
end

local function check(condition: boolean, message: string)
	if not condition then
		error({ [CheckFailed] = message })
	end
end

local function run(ctx: Context): Result
	local manifest = Apply.Manifest.decode(buffer.tostring(input(ctx, "manifest")))
	local rbxm = input(ctx, "managed")

	local refs = allowedRefs(ctx)
	if not table.find(refs, manifest.ref) then
		error(`refusing a build of '{manifest.ref}': allowed refs are {table.concat(refs, ", ")}`, 0)
	end

	ctx.log(`patch: applying {manifest.commit} ({manifest.ref}) with rbxm-apply {Apply.VERSION}`)
	local result = Apply.apply(game, rbxm, manifest, {})
	changed = true

	local stripped = stripPackageLinks()
	ctx.log(`patch: removed {stripped} PackageLinks`)

	local remaining = countPackageLinks()
	check(remaining == 0, `{remaining} PackageLinks are left after stripping`)
	local commit = buildInfoCommit()
	check(
		commit == manifest.commit,
		`BuildInfo reports {commit or "nothing"}, expected {manifest.commit} ({table.concat(
			BUILD_INFO_PATH,
			"."
		)})`
	)

	return {
		ok = true,
		summary = `applied {manifest.commit} ({#manifest.containers} containers), removed {stripped} PackageLinks`,
		record = {
			apply = Apply.record(manifest, result),
			packageLinksRemoved = stripped,
		},
	}
end

return function(ctx: Context): Result
	local ok, outcome = pcall(run, ctx)
	if ok then
		return outcome
	end

	if typeof(outcome) == "table" and outcome[CheckFailed] then
		local message = `check failed: {outcome[CheckFailed]}`
		ctx.log(`patch: {message}`)
		return { ok = false, summary = message, rolledBack = false }
	end

	local message = tostring(outcome)
	ctx.log(`patch: {message}`)
	-- Before Apply changes anything its errors leave the place as it was; inside, it rolls
	-- back by hand, and says so unless that failed too. After it, the place stays changed.
	return { ok = false, summary = message, rolledBack = not changed and Apply.rolledBack(message) }
end
