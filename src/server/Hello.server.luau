--!strict
-- Server hello world: greets the server log, then each player who joins.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Greeting = require(ReplicatedStorage.Shared.Greeting)

print(Greeting.hello("server"))

local function greet(player: Player)
	print(Greeting.forPlayer(player.DisplayName))
end

Players.PlayerAdded:Connect(greet)
for _, player in Players:GetPlayers() do
	greet(player)
end
