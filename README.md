# Val UI

A Roblox UI library. Tabs, toggles, sliders, text inputs, keybinds, color pickers and saved settings.

Docs: https://valplex.github.io/ValUI/

## Loadstring

```lua
local ValUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/valplex/ValUI/main/src/ValUI.lua"))()
```

Run it during a playtest, in a Studio plugin that supports `loadstring` and `HttpGet`. Plain LocalScripts block it.

## Put it in your game

Players do not have your plugins. Your real game needs the module inside it.

1. Download [`dist/ValUI.rbxmx`](dist/ValUI.rbxmx).
2. In Studio, right click ReplicatedStorage.
3. Choose Insert from File and pick it.

Then load it in any LocalScript:

```lua
local ValUI = require(game:GetService("ReplicatedStorage"):WaitForChild("ValUI"))
```

## Use

Load it either way above, then:

```lua
local window = ValUI.Window({
	title = "My Menu",
	tabs = { { name = "Home" }, { name = "Settings" } },
	config = { name = "default" },
})

local home = window:Tab("Home")
local settings = window:Tab("Settings")

local music = ValUI.Toggle(home, {
	name = "Music",
	default = true,
	flag = "music",
	callback = function(on) print("Music", on) end,
})
ValUI.Slider(home, { name = "Volume", min = 0, max = 100, default = 50, suffix = "%", flag = "volume" })
ValUI.Input(home, { name = "Nickname", placeholder = "Type a name", flag = "nickname" })
ValUI.ColorPicker(home, { name = "Trail color", default = ValUI.Colors.Cyan, flag = "trailColor" })
ValUI.Keybind(home, { name = "Wave", default = Enum.KeyCode.G, callback = function() ValUI.Toast("Wave") end })

ValUI.Keybind(settings, { name = "Menu key", menuKey = true, flag = "menuKey" })
ValUI.Row(settings, { name = "Unload menu", btn = "Unload", action = function() window:Unload() end })

music:Set(false)
print(music:Get())
```

Settings last until the player leaves. The docs show how to keep them with a DataStore.

## Coming from 1.0

Tab callbacks now run once, not on every switch. Add `rebuild = true` to a tab to get the old way back.

## Files

| Path | What it is |
| --- | --- |
| `src/ValUI.lua` | The library |
| `dist/ValUI.rbxmx` | Same library, ready to insert in Studio |
| `docs/index.html` | The docs site |
| `examples/` | Demo menu |

Try the demo with `rojo build demo.project.json --output demo.rbxlx`.
