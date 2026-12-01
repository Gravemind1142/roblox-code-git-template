--!strict
-- Builds the hello-world greetings. Shared by the server and client Hello systems, and kept
-- free of engine state so it can be unit tested directly (tests/unit/Greeting.spec.luau).
local Greeting = {}

export type Side = "server" | "client"

-- The line each side prints when it starts.
function Greeting.hello(side: Side): string
	return `Hello world from the {side}!`
end

-- The line a side prints for a player, e.g. "Hello, builderman!". Blank names fall back to
-- "stranger".
function Greeting.forPlayer(name: string): string
	local trimmed = string.match(name, "^%s*(.-)%s*$") or ""
	if trimmed == "" then
		trimmed = "stranger"
	end
	return `Hello, {trimmed}!`
end

return Greeting
