--!strict
-- A placeholder test runner. Replace it with a real framework
-- (docs/guides/writing-tests.md, "Choose a test framework").
local TestRunner = {}

type Hook = () -> ()

type Block = {
	name: string,
	parent: Block?,
	beforeEach: { Hook },
	afterEach: { Hook },
	children: { Block | Test },
}

type Test = {
	name: string,
	parent: Block,
	fn: () -> (),
	skip: boolean,
}

export type Matchers = {
	toBe: (expected: any) -> (),
	toEqual: (expected: any) -> (),
	toBeNil: () -> (),
	toBeTruthy: () -> (),
	toContain: (item: any) -> (),
	toThrow: (message: string?) -> (),
}

export type Expectation = Matchers & { never: Matchers }

export type Api = {
	describe: (name: string, body: () -> ()) -> (),
	it: (name: string, fn: () -> ()) -> (),
	skip: (name: string, fn: () -> ()) -> (),
	beforeEach: (hook: Hook) -> (),
	afterEach: (hook: Hook) -> (),
	expect: (actual: any) -> Expectation,
}

export type Failure = { name: string, message: string }

export type Results = {
	passed: number,
	failed: number,
	skipped: number,
	failures: { Failure },
	success: boolean,
}

export type Options = {
	-- Only run tests whose full name contains this text (plain match).
	filter: string?,
	-- Called with each line of the report; defaults to print.
	log: ((line: string) -> ())?,
}

local OWN_SOURCE = debug.info(1, "s")

-- "<spec>:<line>: " for the nearest caller outside this module: the spec's `expect(...)` line.
-- Walked rather than a fixed error level, because the optimizer may inline the matchers.
local function specLocation(): string
	for level = 2, 20 do
		local source, line = debug.info(level, "sl")
		if source == nil then
			break
		elseif source ~= OWN_SOURCE and source ~= "[C]" and line and line > 0 then
			return `{source}:{line}: `
		end
	end
	return ""
end

local function show(value: any, depth: number?): string
	if type(value) == "string" then
		return string.format("%q", value)
	elseif type(value) ~= "table" then
		return tostring(value)
	end
	local level = depth or 0
	if level >= 2 then
		return "{...}"
	end
	local keys = {}
	for key in value do
		table.insert(keys, key)
	end
	table.sort(keys, function(a, b)
		return tostring(a) < tostring(b)
	end)
	local parts = {}
	for i, key in keys do
		if i > 10 then
			table.insert(parts, "...")
			break
		end
		local shown = if type(key) == "string" then key else `[{show(key, level + 1)}]`
		table.insert(parts, `{shown} = {show(value[key], level + 1)}`)
	end
	return "{ " .. table.concat(parts, ", ") .. " }"
end

local function deepEqual(a: any, b: any): boolean
	if a == b then
		return true
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	for key, value in a do
		if not deepEqual(value, b[key]) then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

local function contains(container: any, item: any): boolean
	if type(container) == "string" then
		return string.find(container, tostring(item), 1, true) ~= nil
	end
	if type(container) == "table" then
		for _, value in container do
			if deepEqual(value, item) then
				return true
			end
		end
	end
	return false
end

local function matchers(actual: any, negate: boolean): Matchers
	local function check(pass: boolean, description: string)
		if pass == negate then
			local prefix = if negate then "expected not " else "expected "
			error(specLocation() .. prefix .. description, 0)
		end
	end

	return {
		toBe = function(expected)
			check(actual == expected, `{show(actual)} to be {show(expected)}`)
		end,
		toEqual = function(expected)
			check(deepEqual(actual, expected), `{show(actual)} to deeply equal {show(expected)}`)
		end,
		toBeNil = function()
			check(actual == nil, `{show(actual)} to be nil`)
		end,
		toBeTruthy = function()
			check(not not actual, `{show(actual)} to be truthy`)
		end,
		toContain = function(item)
			check(contains(actual, item), `{show(actual)} to contain {show(item)}`)
		end,
		toThrow = function(message)
			assert(type(actual) == "function", "expect(...).toThrow needs a function")
			local ok, err = pcall(actual)
			local pass = not ok and (message == nil or string.find(tostring(err), message, 1, true) ~= nil)
			local what = if message
				then `function to throw an error containing {show(message)}`
				else "function to throw"
			check(pass, if ok then what else `{what}, got {show(tostring(err))}`)
		end,
	}
end

local function expect(actual: any): Expectation
	local expectation = matchers(actual, false) :: any
	expectation.never = matchers(actual, true)
	return expectation
end

local function fullName(node: Block | Test): string
	local parts = { node.name }
	local parent = node.parent
	while parent and parent.parent do -- the root block has no name
		table.insert(parts, 1, parent.name)
		parent = parent.parent
	end
	return table.concat(parts, " > ")
end

local function newBlock(name: string, parent: Block?): Block
	return { name = name, parent = parent, beforeEach = {}, afterEach = {}, children = {} }
end

-- Collects every spec's describe/it calls into one tree, without running any test.
local function collect(specs: { ModuleScript }): (Block, { Failure })
	local root = newBlock("", nil)
	local current = root
	local loadFailures = {}

	local api: Api = {
		describe = function(name, body)
			local block = newBlock(name, current)
			table.insert(current.children, block)
			local outer = current
			current = block
			body()
			current = outer
		end,
		it = function(name, fn)
			table.insert(current.children, { name = name, parent = current, fn = fn, skip = false })
		end,
		skip = function(name, fn)
			table.insert(current.children, { name = name, parent = current, fn = fn, skip = true })
		end,
		beforeEach = function(hook)
			table.insert(current.beforeEach, hook)
		end,
		afterEach = function(hook)
			table.insert(current.afterEach, hook)
		end,
		expect = expect,
	}

	for _, spec in specs do
		local specBlock = newBlock(spec.Name, root)
		table.insert(root.children, specBlock)
		current = specBlock
		local ok, err = pcall(function()
			local define = (require :: any)(spec)
			assert(type(define) == "function", "a spec must return a function taking the test API")
			define(api)
		end)
		current = root
		if not ok then
			table.insert(loadFailures, { name = spec:GetFullName(), message = tostring(err) })
		end
	end

	return root, loadFailures
end

local function hooks(block: Block, which: "beforeEach" | "afterEach"): { Hook }
	local chain = {}
	local node: Block? = block
	while node do
		local list = node[which]
		if which == "beforeEach" then
			-- Outer blocks' setup runs first.
			for i = #list, 1, -1 do
				table.insert(chain, 1, list[i])
			end
		else
			-- Inner blocks' teardown runs first.
			for _, hook in list do
				table.insert(chain, hook)
			end
		end
		node = node.parent
	end
	return chain
end

local function runTest(test: Test): (boolean, string?)
	local ok, err = pcall(function()
		for _, hook in hooks(test.parent, "beforeEach") do
			hook()
		end
		test.fn()
	end)
	-- Teardown runs even when setup or the test failed, so instances get cleaned up.
	local teardownOk, teardownErr = pcall(function()
		for _, hook in hooks(test.parent, "afterEach") do
			hook()
		end
	end)
	if not ok then
		return false, tostring(err)
	elseif not teardownOk then
		return false, "afterEach: " .. tostring(teardownErr)
	end
	return true, nil
end

-- Runs the given spec modules and reports each test. Never errors because a test failed:
-- read `success` on the result.
function TestRunner.run(specs: { ModuleScript }, options: Options?): Results
	local filter = options and options.filter
	local log: (line: string) -> () = print
	if options and options.log then
		log = options.log
	end

	local root, failures = collect(specs)
	local results: Results = { passed = 0, failed = 0, skipped = 0, failures = failures, success = false }
	for _, failure in failures do
		log(`FAIL {failure.name} (loading)\n    {failure.message}`)
	end

	local function visit(node: Block | Test)
		if (node :: any).fn then
			local test = node :: Test
			local name = fullName(test)
			if filter and not string.find(name, filter, 1, true) then
				return
			end
			if test.skip then
				results.skipped += 1
				log(`SKIP {name}`)
				return
			end
			local ok, message = runTest(test)
			if ok then
				results.passed += 1
				log(`PASS {name}`)
			else
				results.failed += 1
				table.insert(results.failures, { name = name, message = message :: string })
				log(`FAIL {name}\n    {message}`)
			end
		else
			for _, child in (node :: Block).children do
				visit(child)
			end
		end
	end
	visit(root)

	results.success = #results.failures == 0
	log(
		`{results.passed} passed, {#results.failures} failed, {results.skipped} skipped`
			.. (if results.success then "" else " - FAILED")
	)
	return results
end

-- Spec ModuleScripts under `root`, sorted by full name so runs are deterministic.
function TestRunner.findSpecs(root: Instance): { ModuleScript }
	local specs = {}
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("ModuleScript") and string.sub(descendant.Name, -5) == ".spec" then
			table.insert(specs, descendant)
		end
	end
	table.sort(specs, function(a, b)
		return a:GetFullName() < b:GetFullName()
	end)
	return specs
end

return TestRunner
