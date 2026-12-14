# Orion compatibility

`NovaUI.lua` also exposes the Orion API, so a script written for Orion runs by changing only the load line:

```lua
local OrionLib = loadstring(game:HttpGet("https://raw.githubusercontent.com/YOUR_USER/NovaUI/main/NovaUI.lua"))()
```

`orion_example.lua` is the Orion documentation's flow written against NovaUI.

## Supported calls

| Orion | Behavior in NovaUI |
| --- | --- |
| `OrionLib:MakeWindow{ Name, SaveConfig, ConfigFolder, IntroEnabled, IntroText, IntroIcon, Icon, CloseCallback, HidePremium }` | Creates a window. `IntroEnabled` defaults to true like Orion (a 1.4 second intro). `HidePremium` is accepted and ignored. `Window.Nova` is the underlying NovaUI window. |
| `Window:MakeTab{ Name, Icon, PremiumOnly }` | Creates a tab. `PremiumOnly` is accepted and ignored. |
| `Tab:AddSection{ Name }` | Section. Sections cannot be nested. |
| `AddButton{ Name, Callback }` | Button. `Button:Set(text)` renames it. |
| `AddToggle{ Name, Default, Color, Flag, Save, Callback }` | Toggle. `Color` is the on-state color. |
| `AddSlider{ Name, Min, Max, Default, Color, Increment, ValueName, Flag, Save, Callback }` | Slider. `ValueName` is shown after the number. |
| `AddLabel(text)`, `Label:Set(text)` | Label. |
| `AddParagraph(title, content)`, `Paragraph:Set(title, content)` | Paragraph. |
| `AddTextbox{ Name, Default, TextDisappear, Callback }` | Input. Callback fires when focus is lost. Without `TextDisappear` it only fires when the text changed. |
| `AddBind{ Name, Default, Hold, Flag, Save, Callback }` | Keybind. With `Hold`, the callback gets `true` on key down and `false` on key up. `Bind:Set(keyCode)`. |
| `AddDropdown{ Name, Default, Options, Flag, Save, Callback }` | Dropdown. `Dropdown:Set(option)`. `Dropdown:Refresh(options, true)` replaces the list, `Refresh(options)` adds to it. |
| `AddColorpicker{ Name, Default, Flag, Save, Callback }` | Color picker. `Colorpicker:Set(color3)`. |
| `OrionLib:MakeNotification{ Name, Content, Image, Time }` | Notification on the most recently created window. |
| `OrionLib.Flags[flag].Value`, `OrionLib.Flags[flag]:Set(v)` | Works for toggle, slider, dropdown, bind and colorpicker. |
| `OrionLib:Init()` | Loads the saved config for windows created with `SaveConfig = true`. Call it last. |
| `OrionLib:Destroy()` | Destroys all windows. |

## Configs

As in Orion, an element is saved only when it has both `Flag` and `Save = true`, and only when the window was created with `SaveConfig = true`. The file is `<ConfigFolder>/<game.GameId>.json`. Changes are written after a 0.5 second debounce instead of on every drag step.

## Differences from Orion

- No Premium handling and no user avatar card in the sidebar.
- Windows have a minimize button and a `RightShift` toggle key; Orion's own toggle behavior is not copied.
- Visuals are NovaUI's, not Orion's.
- Mix freely: `Window.Nova:AddTab{...}` gives you a native NovaUI tab with extra elements (Input with `Live`, `Throttle`, themes, search) in the same window.

## What this was built from

The Orion documentation page could only be read through a third-party mirror that dropped most code lines. The option names, the flags and config rules, and calls such as `MakeWindow`, `MakeTab`, `AddSection`, `AddToggle`, `AddSlider`, `AddParagraph`, `Set` and `Flags[...].Value` come from that text. `MakeNotification`, `AddColorpicker`, `AddBind`, `AddTextbox`, `Init`, `Destroy` and the `Refresh(options, delete)` semantics come from my recollection of Orion, so check them against the real documentation.
