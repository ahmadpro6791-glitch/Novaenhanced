-- The Orion documentation flow, running on NovaUI. Replace the URL with your own raw link.
local OrionLib = loadstring(game:HttpGet("https://raw.githubusercontent.com/YOUR_USER/NovaUI/main/NovaUI.lua"))()

local Window = OrionLib:MakeWindow({ Name = "Title of the library", HidePremium = false, SaveConfig = true, ConfigFolder = "OrionTest" })

local Tab = Window:MakeTab({ Name = "Tab 1", Icon = "rbxassetid://4483345998", PremiumOnly = false })
local Section = Tab:AddSection({ Name = "Section" })

OrionLib:MakeNotification({ Name = "Title!", Content = "Notification content... what will it say??", Image = "rbxassetid://4483345998", Time = 5 })

Tab:AddButton({ Name = "Button!", Callback = function() print("button pressed") end })

Tab:AddToggle({ Name = "This is a toggle!", Default = false, Save = true, Flag = "toggle", Callback = function(Value) print(Value) end })

Tab:AddColorpicker({ Name = "Colorpicker", Default = Color3.fromRGB(255, 0, 0), Save = true, Flag = "color", Callback = function(Value) print(Value) end })

local CoolSlider = Tab:AddSlider({
    Name = "Slider", Min = 0, Max = 20, Default = 5, Color = Color3.fromRGB(255, 255, 255),
    Increment = 1, ValueName = "bananas", Save = true, Flag = "slider",
    Callback = function(Value) print(Value) end,
})
CoolSlider:Set(2)

local CoolLabel = Tab:AddLabel("Label")
CoolLabel:Set("Label New!")

local CoolParagraph = Tab:AddParagraph("Paragraph", "Paragraph Content")
CoolParagraph:Set("Paragraph New!", "New Paragraph Content!")

Tab:AddTextbox({ Name = "Textbox", Default = "default box input", TextDisappear = true, Callback = function(Value) print(Value) end })

Tab:AddBind({ Name = "Bind", Default = Enum.KeyCode.E, Hold = false, Save = true, Flag = "bind", Callback = function() print("bind pressed") end })

local Dropdown = Tab:AddDropdown({ Name = "Dropdown", Default = "1", Options = { "1", "2" }, Save = true, Flag = "dropdown", Callback = function(Value) print(Value) end })
Dropdown:Refresh({ "x", "y", "z" }, true) -- true replaces the existing options
Dropdown:Set("x")

print(OrionLib.Flags["toggle"].Value)

OrionLib:Init() -- required at the end
