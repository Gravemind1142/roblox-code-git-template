--!strict
-- Runs the bundled patch script in a hidden local Studio with studio-run, the way place-stage
-- runs it in a task, but never saves and needs no key. Use it to try a change to
-- deploy/patch.luau before the deploy job runs it, against an empty place or a snapshot of
-- Dev (place-stage snapshot ... --out build/dev.rbxl):
--
--   rbxm-publish build --out build/publish
--   darklua process deploy/patch.luau build/patch.luau --config deploy/.darklua.json
--   studio-run run deploy/local-patch.luau --place build/dev.rbxl \
--       --input patch=build/patch.luau \
--       --input managed=build/publish/managed.rbxm --input manifest=build/publish/build.json \
--       --arg allowedRefs=refs/heads/main
--
-- Prints the script's result and returns its `ok` as studio-run's exit code. Differences from
-- a task: Studio's edit mode rather than a server, and no --!native, so SHA-256 is slower.
local HttpService = game:GetService("HttpService")

local ctx = ...

local source = ctx.inputs.patch
assert(source, "pass the bundled patch: --input patch=build/patch.luau")

-- place-stage hands the script every other input and every arg.
local inputs = table.clone(ctx.inputs)
inputs.patch = nil

local chunk, compileError = loadstring(buffer.tostring(source), "=patch.luau")
assert(chunk, compileError)
local main = chunk()
assert(type(main) == "function", "the patch script must return a function")

local result = main({
	inputs = inputs,
	args = table.clone(ctx.args),
	log = function(message: string)
		print(message)
	end,
})

assert(
	type(result) == "table" and type(result.ok) == "boolean",
	"the patch script must return a table with a boolean 'ok'"
)
print(HttpService:JSONEncode(result))
return result.ok
