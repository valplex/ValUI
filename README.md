# Val UI

A Roblox UI library. Windows, tabs, rows, toasts and a login screen.

Docs: https://valplex.github.io/ValUI/

## Install

1. In Studio, open File > Experience Settings > Security. Turn on Allow HTTP Requests.
2. Paste this in the command bar and press Enter:

```lua
loadstring(game:GetService("HttpService"):GetAsync("https://raw.githubusercontent.com/valplex/ValUI/main/install.lua", true))()
```

This adds `ValUI` to ReplicatedStorage. Run it again any time to update.

Place not published yet? Run this in the command bar for step 1 instead:

```lua
game:GetService("HttpService").HttpEnabled = true
```

Use this one in the command bar. Roblox blocks `loadstring` in normal LocalScripts.

### Load it directly

For Studio plugins that can run `loadstring`. Nothing gets installed.

```lua
local ValUI = loadstring(game:GetService("HttpService"):GetAsync("https://raw.githubusercontent.com/valplex/ValUI/main/src/ValUI.lua", true))()

local window = ValUI.Window({
	title = "Preview",
	tabs = { { name = "Home" } },
	parent = game:GetService("CoreGui"),
})
```

Outside a playtest there is no player, so set `parent` yourself. Give `ValUI.Toast` a parent too, as its fourth argument. Players do not have your plugins, so use the installed module in your real game.

### Other ways

Download [`dist/ValUI.rbxmx`](dist/ValUI.rbxmx). In Studio, right click ReplicatedStorage, choose Insert from File and pick it.

With Rojo, add the repo as a submodule. Then map `vendor/ValUI/src/ValUI.lua` to `ReplicatedStorage.ValUI`.

```sh
git submodule add https://github.com/valplex/ValUI.git vendor/ValUI
```

## Use

In a LocalScript:

```lua
local ValUI = require(game:GetService("ReplicatedStorage"):WaitForChild("ValUI"))

local window = ValUI.Window({
	title = "My Menu",
	tabs = { { name = "Home" } },
})

window:SetTabCallback("Home", function(content)
	ValUI.Row(content, {
		name = "Say hello",
		sub = "Shows a toast",
		btn = "Go",
		action = function(setStatus)
			setStatus("Done", ValUI.Colors.Green)
			ValUI.Toast("Hello")
		end,
	})
end)
```

## Files

| Path | What it is |
| --- | --- |
| `src/ValUI.lua` | The library |
| `install.lua` | What the loadstring runs |
| `dist/ValUI.rbxmx` | Same library, ready to insert in Studio |
| `docs/index.html` | The docs site |
| `examples/` | Demo menu |

Try the demo with `rojo build demo.project.json --output demo.rbxlx`.
