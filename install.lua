-- Val UI installer. Run it from the Studio command bar, not in a game script.
-- Adds ReplicatedStorage.ValUI, or updates the one already there.
local URL = "https://raw.githubusercontent.com/valplex/ValUI/main/src/ValUI.lua"

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

if RunService:IsRunning() then
	error("[ValUI] Stop the playtest first, then run this again", 0)
end

local source = HttpService:GetAsync(URL, true)
if not source:find("return ValUI%s*$") then
	error("[ValUI] The download looks broken. Nothing was changed", 0)
end

local module = ReplicatedStorage:FindFirstChild("ValUI")
if module and not module:IsA("ModuleScript") then
	error("[ValUI] ReplicatedStorage.ValUI exists but is not a ModuleScript", 0)
end

local updating = module ~= nil
module = module or Instance.new("ModuleScript")
module.Name = "ValUI"
module.Source = source
module.Parent = ReplicatedStorage

local version = source:match('ValUI%.Version = "([^"]+)"') or "unknown version"
print("[ValUI] " .. (updating and "Updated to " or "Installed ") .. version)
