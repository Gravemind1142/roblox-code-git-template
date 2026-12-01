--!strict
-- Client hello world. A Script with RunContext Client (Rojo's emitLegacyScripts = false), so it
-- runs from ReplicatedStorage and stays inside a managed container.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Greeting = require(ReplicatedStorage.Shared.Greeting)

print(Greeting.hello("client"))
print(Greeting.forPlayer(Players.LocalPlayer.DisplayName))
