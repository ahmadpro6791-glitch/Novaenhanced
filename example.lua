-- NovaUI example: every element type.
-- Replace the URL with your own raw GitHub link, ideally pinned to a tag or commit.
local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/YOUR_USER/NovaUI/main/NovaUI.lua"))()

local Window = Library:CreateWindow({
    Title = "NovaUI",
    Subtitle = "demo",
    Theme = "Dark",              -- Dark, Midnight, Rose, Light, or your own table
    ToggleKey = Enum.KeyCode.RightShift,
    ConfigFolder = "NovaUI/Demo",
})

----------------------------------------------------------------------------
local Main = Window:AddTab({ Name = "Main" })

local Combat = Main:AddSection({ Title = "Controls" })

Combat:AddLabel("Plain label")
Combat:AddParagraph({
    Title = "Paragraph",
    Content = "Longer wrapped text that explains something to the user. It grows with its content.",
})

Combat:AddToggle({
    Title = "Enabled",
    Description = "Master switch for the feature",
    Flag = "enabled",
    Default = false,
    Callback = function(value)
        print("Enabled:", value)
    end,
})

Combat:AddSlider({
    Title = "Speed",
    Flag = "speed",
    Min = 0, Max = 100, Step = 1, Default = 25, Suffix = "%",
    Callback = function(value)
        print("Speed:", value)
    end,
})

Combat:AddSlider({
    Title = "Smoothing",
    Flag = "smoothing",
    Min = 0, Max = 1, Step = 0.05, Default = 0.5,
})

Combat:AddDropdown({
    Title = "Mode",
    Flag = "mode",
    Options = { "Easy", "Normal", "Hard" },
    Default = "Normal",
    Callback = function(value)
        print("Mode:", value)
    end,
})

local multi = Combat:AddDropdown({
    Title = "Targets",
    Flag = "targets",
    Multi = true,
    Options = { "Players", "NPCs", "Items", "Chests", "Vehicles", "Doors", "Traps", "Signs", "Exits" },
    Default = { "Players" },
    Callback = function(list)
        print("Targets:", table.concat(list, ", "))
    end,
})

Combat:AddDivider()

Combat:AddInput({
    Title = "Name",
    Flag = "name",
    Placeholder = "type here",
    Callback = function(text)
        print("Name:", text)
    end,
})

Combat:AddInput({
    Title = "Amount",
    Flag = "amount",
    Numeric = true,
    Default = "10",
})

Combat:AddKeybind({
    Title = "Action key",
    Flag = "actionKey",
    Default = Enum.KeyCode.E,
    Mode = "Press",              -- "Press" or "Hold"
    Callback = function()
        print("Action key pressed")
    end,
})

Combat:AddKeybind({
    Title = "Hold key",
    Flag = "holdKey",
    Default = Enum.KeyCode.Q,
    Mode = "Hold",
    Callback = function(isDown)
        print("Hold key:", isDown)
    end,
})

Combat:AddColorPicker({
    Title = "Accent color",
    Flag = "color",
    Default = Color3.fromRGB(99, 102, 241),
    Callback = function(color)
        print("Color:", color)
    end,
})

local Actions = Main:AddSection({ Title = "Actions", Collapsed = false })

Actions:AddButton({
    Title = "Notify",
    Description = "Shows a notification",
    Callback = function()
        Window:Notify({ Title = "Hello", Content = "This is a notification.", Type = "Success", Duration = 4 })
    end,
})

Actions:AddButton({
    Title = "Refresh targets list",
    Callback = function()
        multi:Refresh({ "Players", "NPCs", "Bosses" })
    end,
})

----------------------------------------------------------------------------
local Settings = Window:AddTab({ Name = "Settings" })

local Theme = Settings:AddSection({ Title = "Appearance" })
Theme:AddDropdown({
    Title = "Theme",
    Options = { "Dark", "Midnight", "Rose", "Light" },
    Default = "Dark",
    Callback = function(name)
        Window:SetTheme(name)
    end,
})

local Config = Settings:AddSection({ Title = "Config" })
local configName = "default"
Config:AddInput({
    Title = "Config name",
    Default = configName,
    Callback = function(text)
        configName = text
    end,
})
Config:AddButton({
    Title = "Save config",
    Callback = function()
        local ok, err = Window:SaveConfig(configName)
        Window:Notify({ Title = "Config", Content = ok and "Saved." or tostring(err), Type = ok and "Success" or "Error" })
    end,
})
Config:AddButton({
    Title = "Load config",
    Callback = function()
        local ok, info = Window:LoadConfig(configName)
        Window:Notify({
            Title = "Config",
            Content = ok and ("Restored " .. tostring(info) .. " values.") or tostring(info),
            Type = ok and "Success" or "Error",
        })
    end,
})
Config:AddButton({
    Title = "Unload UI",
    Callback = function()
        Window:Destroy()
    end,
})

Window:Notify({ Title = "NovaUI", Content = "Loaded. Press RightShift to hide or show.", Duration = 4 })
