# Val UI

A Roblox UI library. Windows, tabs, rows, toasts and a login screen.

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
| `dist/ValUI.rbxmx` | Same library, ready to insert in Studio |
| `docs/index.html` | The docs site |
| `examples/` | Demo menu |

Try the demo with `rojo build demo.project.json --output demo.rbxlx`.
