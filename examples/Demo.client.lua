-- LocalScript. Put in StarterPlayer > StarterPlayerScripts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ValUI = require(ReplicatedStorage:WaitForChild("ValUI"))

local USE_LOGIN = false -- true needs LoginServer in ServerScriptService

local function openMenu()
	local window = ValUI.Window({
		title = "Val UI",
		subtitle = "Demo",
		tabs = {
			{ name = "Home" },
			{ name = "Settings" },
		},
	})

	window:SetTabCallback("Home", function(content)
		ValUI.Header(content, "Actions", 1)
		ValUI.Row(content, {
			name = "Say hello",
			sub = "Shows a toast",
			btn = "Go",
			action = function(setStatus)
				setStatus("Done", ValUI.Colors.Green)
				ValUI.Toast("Hello from Val UI")
			end,
		}, 2)
	end)

	-- Kept outside the callback, so it survives tab switches
	local musicOn = true
	window:SetTabCallback("Settings", function(content)
		ValUI.Row(content, {
			name = "Music",
			sub = "Background tracks",
			status = musicOn and "On" or "Off",
			color = musicOn and ValUI.Colors.Green or ValUI.Colors.Red,
			btn = "Toggle",
			action = function(setStatus)
				musicOn = not musicOn
				setStatus(musicOn and "On" or "Off", musicOn and ValUI.Colors.Green or ValUI.Colors.Red)
			end,
		})
	end)
end

if USE_LOGIN then
	ValUI.Login({ title = "Welcome", onSuccess = openMenu })
else
	openMenu()
end
