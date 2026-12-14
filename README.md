# NovaUI

A single-file UI library for Roblox executor scripts, written in Luau.

Windows, sidebar tabs, collapsible sections, labels, paragraphs, buttons, toggles, sliders, dropdowns (single, multi, searchable), text inputs, keybinds, color pickers, notifications, four built-in themes that switch live, a per-tab search box, and config save/load.

> Status: the library has been run against a stub of the Roblox API to check its logic (construction of every element, setters, theming, config round trip, keybind dispatch, cleanup). It has **not** been run inside Roblox. Layout, fonts and touch behavior still need a visual check in your executor. See "Known limits" below.

## Orion-compatible

Scripts written for the Orion library (`MakeWindow`, `MakeTab`, `AddToggle`, `Init`, and so on) run on NovaUI by changing the load line. See [docs/ORION.md](docs/ORION.md) and `orion_example.lua`.

## Performance notes

- Hidden tabs are not rendered, and `SetTheme` animates only the window frame and the visible tab; other tabs are assigned directly.
- Slider, color and window drags connect to global input only while a drag is active.
- `Throttle = seconds` on any value element coalesces rapid callbacks: the first change fires immediately and the latest value is delivered when the interval ends.
- Config writes from the Orion layer are debounced, and at most 5 notifications are kept on screen.
- None of this has been measured in Roblox; treat it as design, not benchmark results.

## Quick start

```lua
local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/YOUR_USER/NovaUI/main/NovaUI.lua"))()

local Window = Library:CreateWindow({ Title = "My Script", Subtitle = "v1.0", Theme = "Dark" })
local Tab = Window:AddTab({ Name = "Main" })
local Section = Tab:AddSection("Features")

Section:AddToggle({
    Title = "Enabled",
    Flag = "enabled",
    Callback = function(on) print("enabled", on) end,
})

Section:AddSlider({ Title = "Speed", Flag = "speed", Min = 0, Max = 100, Default = 25 })

print(Window.Flags.speed)   -- current values are always in Window.Flags
```

`example.lua` uses every element. Full reference: [docs/API.md](docs/API.md).

## Hosting on GitHub

1. Create a repository (for example `NovaUI`) and upload `NovaUI.lua`, `example.lua`, `README.md` and the `docs` folder.
2. Open `NovaUI.lua` on GitHub and press **Raw**. That URL is your load link.
3. For scripts you share, pin the link to a tag or commit so a later edit cannot break or change your users' scripts:
   `https://raw.githubusercontent.com/YOUR_USER/NovaUI/v1.0.0/NovaUI.lua`
4. Add a `LICENSE` file of your choice. Without one, others have no stated right to reuse the code.

## Features

| Area | What you get |
| --- | --- |
| Layout | Draggable window, sidebar tabs with optional icons, collapsible sections, auto-sizing rows with descriptions |
| Elements | Label, Paragraph, Divider, Button, Toggle, Slider, Dropdown, Input, Keybind, ColorPicker |
| State | `Window.Flags` holds every value by flag name; each element has `Get`, `Set`, `OnChanged`, `SetTitle`, `SetDescription`, `SetVisible`, `Destroy` |
| Theming | `Dark`, `Midnight`, `Rose`, `Light`, or your own color table; `Window:SetTheme` tweens every themed object |
| Config | `SaveConfig`, `LoadConfig`, `ListConfigs` through the executor's file functions |
| Input | One keyboard handler per window; slider and color drags only listen to global input while a drag is active |
| Cleanup | Every global connection is released by `Window:Destroy()`; re-executing a script replaces its previous window of the same title |
| Mobile | Floating toggle button on touch devices, window size clamped to the viewport |

## Executor functions used (all optional)

| Function | Used for | Without it |
| --- | --- | --- |
| `gethui` | Parent for the GUI | Falls back to CoreGui, then PlayerGui |
| `protectgui` or `syn.protect_gui` | Hiding the GUI from game scripts | GUI is not protected |
| `getgenv` | Replacing a previous window of the same title | Falls back to `_G` |
| `writefile`, `readfile`, `isfile`, `isfolder`, `makefolder` | Config save/load | `SaveConfig` and `LoadConfig` return `false` and a message |
| `listfiles` | `ListConfigs` | Returns an empty list |

## Known limits

- Not verified inside Roblox. The stub test cannot catch wrong property names, rendering, font metrics or touch input behavior.
- The dropdown list expands inline inside the page (so scrolling frames cannot clip it); it does not float above other elements.
- Searching filters rows in the active tab by their title; sections are not hidden when all their rows are filtered out.
- The window does not resize and is not clamped to the screen while dragging.
- Color picker and slider callbacks fire on every drag step; throttle inside your callback if it is expensive.
- `ScreenGui.IgnoreGuiInset` is `false` so pointer positions line up with `AbsolutePosition`. If your executor's GUI parent changes that, drags on the color square will be offset vertically.
