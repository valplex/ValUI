# Val UI

A Roblox UI library. Windows, tabs, rows, toasts and a login screen.

Docs: https://valplex.github.io/ValUI/

## Install

Download [`dist/ValUI.rbxmx`](dist/ValUI.rbxmx). In Studio, right click ReplicatedStorage, choose Insert from File and pick it.

Using Rojo:

```sh
git submodule add https://github.com/valplex/ValUI.git vendor/ValUI
```

Then map `vendor/ValUI/src/ValUI.lua` to `ReplicatedStorage.ValUI` in your project file.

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
| `dist/ValUI.rbxmx` | Same library, ready to insert in Studio |
| `docs/index.html` | The docs site |
| `examples/` | Demo menu and login server script |

Try the demo with `rojo build demo.project.json --output demo.rbxlx`.
