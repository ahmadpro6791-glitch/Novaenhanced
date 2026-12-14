# NovaUI API reference (v1.1.0)

All element constructors take one options table. Where an element has a main text, passing a plain string is shorthand (`Section:AddLabel("hi")`, `Section:AddButton("Run")`).

Every `Add...` method exists on both **Tab** and **Section** objects.

## Library

| Member | Description |
| --- | --- |
| `Library.Version` | Version string. |
| `Library.Themes` | Table of built-in themes: `Dark`, `Midnight`, `Rose`, `Light`. You can add your own entries. |
| `Library.Windows` | List of live windows. |
| `Library:CreateWindow(opts)` | Creates a window. See below. |
| `Library:DestroyAll()` | Destroys every window created by this copy of the library. |

### CreateWindow options

| Option | Type | Default | Meaning |
| --- | --- | --- | --- |
| `Title` | string | `"NovaUI"` | Window title. Also the key used to replace a previous window of the same title when a script is re-executed. |
| `Subtitle` | string | `""` | Small text next to the title. |
| `Theme` | string or table | `"Dark"` | Theme name or a color table (missing keys fall back to Dark). |
| `Size` | UDim2 | 580x400, clamped to the viewport | Window size. |
| `ToggleKey` | Enum.KeyCode or `false` | `RightShift` | Key that shows or hides the window. `false` disables it. |
| `ConfigFolder` | string | `"NovaUI/<Title>"` | Folder used by config save/load. |
| `MobileButton` | boolean | true on touch devices | Floating show/hide button. |
| `Icon` | string or number | none | Image shown before the title. |
| `CloseCallback` | function | none | Called once when the window is destroyed. |
| `IntroEnabled`, `IntroText`, `IntroIcon` | boolean, string, string | off | 1.4 second intro overlay. |

### Theme keys

`Background`, `Surface`, `Element`, `ElementHover`, `Accent`, `Text`, `SubText`, `Stroke`, `Success`, `Warning`, `Danger` (all `Color3`).

## Window

| Member | Description |
| --- | --- |
| `Window:AddTab(opts)` | `opts.Name`, optional `opts.Icon` (asset id number or image string). A string is treated as the name. The first tab is selected automatically. Returns a Tab. |
| `Window:SelectTab(tabOrName)` | Switches tab. |
| `Window:Notify(opts)` | `Title` (or `Name`), `Content`, `Image`, `Duration` (or `Time`, default 4), `Type` = `"Info"`, `"Success"`, `"Warning"` or `"Error"`. A string is treated as `Content`. |
| `Window:SetTheme(nameOrTable)` | Applies a theme live. Returns `false` if the name is unknown. |
| `Window:SetVisible(bool)`, `Window:Toggle()` | Show or hide. |
| `Window:SetToggleKey(keyCode)` | Changes the toggle key. |
| `Window:SetTitle(title, subtitle?)` | Updates the header text. |
| `Window:SaveConfig(name)` | Returns `true`, or `false, reason`. |
| `Window:LoadConfig(name)` | Returns `true, restoredCount`, or `false, reason`. Callbacks fire for changed values. |
| `Window:ListConfigs()` | Names of saved configs (needs `listfiles`). |
| `Window:Destroy()` | Removes the GUI and disconnects every connection. |
| `Window.Flags` | Table of current values by flag. |
| `Window.Elements` | Table of elements by flag. |

## Tab and Section

| Member | Description |
| --- | --- |
| `Tab:AddSection(opts)` | `opts.Title`, `opts.Collapsed`. A string is treated as the title. Returns a Section. |
| `Section:SetCollapsed(bool)`, `Section:SetTitle(text)`, `Section:Destroy()` | Section controls. |
| `AddLabel`, `AddParagraph`, `AddDivider`, `AddButton`, `AddToggle`, `AddSlider`, `AddDropdown`, `AddInput`, `AddKeybind`, `AddColorPicker` | Elements, below. |

## Common element options and methods

Options shared by all value elements:

| Option | Meaning |
| --- | --- |
| `Title` | Row title. Also used by the window search box. |
| `Description` | Optional wrapped text under the title. |
| `Flag` | Name under which the value is stored in `Window.Flags` and in config files. Elements without a flag are not saved. |
| `Throttle` | Seconds. Coalesces rapid changes: the first fires at once, the latest value is delivered when the interval ends. Useful for sliders and color pickers. |
| `Callback` | Called with the new value when the user (or a non-silent `Set`) changes it. Not called when the element is created. |

Methods shared by all elements except Divider: `Get()`, `OnChanged(fn)` (returns a function that removes the listener), `SetTitle(text)`, `SetDescription(text)`, `SetVisible(bool)`, `Destroy()`.

Value elements also have `Set(value, silent?)`. Pass `true` as the second argument to skip callbacks.

## Elements

### Label
`AddLabel("text")` or `AddLabel({ Text = "..." })`. Method: `Set(text)`.

### Paragraph
`AddParagraph({ Title = "...", Content = "..." })`. The title may be empty. Method: `Set(title, content)`.

### Divider
`AddDivider()`. A one pixel line. Method: `Destroy()`.

### Button
Options: `Title`, `Description`, `Callback`. Methods: `Fire()`, `SetCallback(fn)`. The callback receives no arguments.

### Toggle
Options: `Default` (boolean). `Color` overrides the on-state color. Value: boolean. Methods: `Set`, `Toggle()`.

### Slider
| Option | Default | Meaning |
| --- | --- | --- |
| `Min`, `Max` | 0, 100 | Range. `Max` must be greater than `Min`. |
| `Step` (or `Increment`) | 1 | Snap size. Decimals follow the step (`0.05` gives two decimals). |
| `Default` | `Min` | Start value. |
| `Suffix` | `""` | Text after the number, for example `"%"`. |
| `Color` | theme accent | Fill color. |

Value: number. The number box accepts typed values.

### Dropdown
| Option | Default | Meaning |
| --- | --- | --- |
| `Options` (or `Values`) | `{}` | List of strings. |
| `Default` | none | String, or a list of strings when `Multi` is true. |
| `Multi` | false | Multi-select. Value is a list in option order. |
| `Search` | true if more than 8 options | Search box inside the list. |
| `MaxHeight` | 150 | Maximum list height in pixels. |
| `AllowDeselect` | false | Single mode only: clicking the selected option clears it. |
| `Placeholder` | `"None"` | Text shown when nothing is selected. |

`el.Options` holds the current list. Methods: `Set(value, silent?)`, `AddOptions(list)` (appends missing options), `Refresh(newOptions)` (selections that no longer exist are dropped; does not fire the callback), `Open()`, `Close()`. Single mode value is a string or `nil`.

### Input
| Option | Default | Meaning |
| --- | --- | --- |
| `Default` | `""` | Start text. |
| `Placeholder` | `""` | Placeholder text. |
| `Numeric` | false | Keeps only digits, `.` and `-`. The value is still a string; use `tonumber`. |
| `Live` | false | Fire the callback on every change instead of on focus lost. |
| `Width` | 150 | Box width in pixels. |
| `TextDisappear` | false | Fire the callback on focus lost, then clear the box. |

### Keybind
| Option | Default | Meaning |
| --- | --- | --- |
| `Default` | none | `Enum.KeyCode` or its name as a string. |
| `Mode` | `"Press"` | `"Press"` calls `Callback()` on key down. `"Hold"` calls `Callback(true)` on key down and `Callback(false)` on key up. |
| `Callback` | none | The action. **This is the activation callback, not the change callback.** |
| `ChangedCallback` | none | Called with the new `Enum.KeyCode` (or `nil`) when the user rebinds. |

Click the key button, then press a key to rebind; Escape clears the binding. Activation is ignored while a text box has focus. The flag value is the `Enum.KeyCode`; configs store its name.

### ColorPicker
Options: `Default` (`Color3` or a hex string). Value: `Color3`. `Set` accepts a `Color3`, a hex string like `"#FF8800"`, or a table `{ r, g, b }` with 0 to 1 channels. Click the swatch to open the picker; the hex box accepts `#RRGGBB`.

## Config file format

`SaveConfig` writes `<ConfigFolder>/<name>.json`: an object mapping each flag to its value. Dropdown none-selected is stored as `""`, keybinds as the key name, color pickers as `{ "r": 0..1, "g": 0..1, "b": 0..1 }`. Names are sanitized to letters, digits, space, `-` and `_`.

## Theming your own elements

Pass a table to `CreateWindow` or `SetTheme`. Only the keys you give are overridden:

```lua
Window:SetTheme({ Accent = Color3.fromRGB(255, 120, 0) })
```

`Window.Theme` holds the active colors if you want to read them.
