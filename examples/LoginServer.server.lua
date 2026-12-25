-- Script. Put in ServerScriptService. Only needed for ValUI.Login.
-- Never commit real codes to a public repo. Set them in Studio only.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CODES = {
	["CHANGE-ME"] = true,
}
local COOLDOWN = 1 -- seconds between tries

local remote = Instance.new("RemoteFunction")
remote.Name = "LoginCheck"
remote.Parent = ReplicatedStorage

local lastTry = {}

-- Always return a boolean, then a string to show the player
remote.OnServerInvoke = function(player, code)
	local now = os.clock()
	if lastTry[player] and now - lastTry[player] < COOLDOWN then
		return false, "Slow down and try again"
	end
	lastTry[player] = now

	if type(code) ~= "string" or not CODES[code] then
		return false, "That code did not work"
	end

	player:SetAttribute("LoggedIn", true)
	return true, "Welcome, " .. player.DisplayName
end

Players.PlayerRemoving:Connect(function(player)
	lastTry[player] = nil
end)
