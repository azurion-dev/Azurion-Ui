# Azurion UI — Simple Documentation :D
 
Azurion UI is the **Orion Library, modified by Azurion**. It is a UI library for Roblox scripts. Docs version: **1.1** (matches `source.lua`).
 
Every section below ends with a **complete example** you can copy and run. Examples assume you already did the setup from sections 1 to 4 (`Azurion`, `Window`, `Tab`).
 
---
 
## 1. Loading
 
`latest` always loads the newest release. To pin a version, use `download/1.0.0/source.lua` instead.
 
### Complete example
```lua
local Azurion = loadstring(game:HttpGet(
    "https://github.com/azurion-dev/Azurion-Ui/releases/latest/download/source.lua"
))()
 
print("Azurion UI version:", Azurion.Version)
```
 
---
 
## 2. Creating the window
 
`MakeWindow` options (all optional):
 
| Option | Default | What it does |
|---|---|---|
| `Name` | `"Azurion UI"` | Window title |
| `ToggleKey` | `LeftAlt` | Key that opens/closes the UI (`Enum.KeyCode` or its name, e.g. `"RightShift"`) |
| `IntroEnabled` | `true` | Opening animation |
| `IntroText` / `IntroIcon` / `IntroTime` | `"Azurion UI"` / `"gem"` / `1.6` | Intro text, icon and duration |
| `Size` | `Vector2.new(615, 344)` | Starting size |
| `MinSize` / `MaxSize` | `430x250` / screen size | Resize limits |
| `Resizable` | `true` | Resize handle in the bottom-right corner |
| `Draggable` | `true` | Lets you move the window |
| `FloatingButton` | `true` | Floating button (see section 3) |
| `ConfirmClose` | `true` | Asks for confirmation before closing with X |
| `Notifications` | `true` | Turns notifications on/off |
| `SettingsMenu` | `true` | Settings menu on the top bar |
| `ShowIcon` / `Icon` | `false` / `"layout-dashboard"` | Icon next to the title |
| `SearchPlaceholder` | `"Search tabs..."` | Placeholder of the tab search bar |
| `Subtitle` / `HidePremium` | `"@username"` / `false` | Text under your name in the corner |
| `SaveConfig` / `ConfigFolder` | `false` / window name | Save configs to files |
| `CloseCallback` | — | Function called when the window is closed |
 
### Complete example
```lua
local Window = Azurion:MakeWindow({
    Name = "My Hub",
    ToggleKey = Enum.KeyCode.LeftAlt,
    IntroEnabled = true,
    IntroText = "My Hub",
    IntroIcon = "gem",
    IntroTime = 1.6,
    Size = Vector2.new(615, 344),
    MinSize = Vector2.new(430, 250),
    MaxSize = Vector2.new(900, 600),
    Resizable = true,
    Draggable = true,
    ConfirmClose = true,
    Notifications = true,
    SettingsMenu = true,
    ShowIcon = true,
    Icon = "layout-dashboard",
    SearchPlaceholder = "Search tabs...",
    Subtitle = "v1.0",
    SaveConfig = true,
    ConfigFolder = "MyHub",
    FloatingButton = true,
    CloseCallback = function()
        print("Window closed")
    end,
})
```
 
---
 
## 3. Floating button and top bar
 
The floating button appears when you minimize the UI. You can drag it (PC and mobile) and click it to reopen the window.
 
Top bar buttons:
 
- **Minimize:** hides the UI and shows the floating button.
- **Compact:** switches between the full window and a small bar.
- **Close (X):** asks for confirmation (if `ConfirmClose = true`).
- **Toggle key (LeftAlt):** opens and closes the UI at any time.
 
### Complete example
```lua
local Window = Azurion:MakeWindow({
    Name = "My Hub",
    ToggleKey = "RightShift",          -- name or Enum.KeyCode
    ConfirmClose = true,
    FloatingButton = {
        Enabled = true,
        Icon = "home",                 -- Lucide name, id, rbxassetid:// or rbxthumb://
        Size = 46,
        Position = UDim2.new(0, 40, 0.5, 0),
    },
})
 
-- Change it later from code
Window:SetFloatingButton(true)
Window:SetFloatingButtonIcon("rbxthumb://type=AvatarHeadShot&id=1&w=150&h=150")
Window:SetFloatingButtonSize(56)
Window:SetFloatingButtonPosition(UDim2.new(1, -80, 0.5, 0))
Window:SetToggleKey("LeftAlt")
Window:SetConfirmClose(false)
```
 
---
 
## 4. Tabs and sections
 
- `Icon` accepts a **Lucide** name (e.g. `"home"`, `"settings"`, `"eye"`), a numeric id, or a Roblox link.
- The search bar at the top of the tab list filters tabs by name.
- You can add elements directly to a tab (`Tab:AddButton`) or inside a section (`Section:AddButton`).
- Tab functions: `:SetName()`, `:SetIcon()`, `:SetVisible()`, `:Select()`, `:Destroy()`.
- Section functions: `:SetName()`, `:SetVisible()`, `:Destroy()`.
 
### Complete example
```lua
local Tab = Window:MakeTab({ Name = "Main", Icon = "home" })
local Visuals = Window:MakeTab({ Name = "Visuals", Icon = "eye" })
local Locked = Window:MakeTab({ Name = "VIP", Icon = "lock", Locked = true })
 
local Player = Tab:AddSection({ Name = "Player" })
Player:AddButton({ Name = "Inside a section", Callback = function() end })
 
Tab:AddButton({ Name = "Directly in the tab", Callback = function() end })
 
-- Editing later
Tab:SetName("Home")
Tab:SetIcon("settings")
Visuals:SetVisible(false)     -- hides the tab (and removes it from search)
Player:SetName("Local player")
Window:SelectTab("Home")      -- opens a tab by name
Tab:Select()                  -- or directly from the tab object
```
 
---
 
## 5. Elements
 
All elements share these functions:
 
```lua
element:SetName("New name")
element:SetCallback(function() end)
element:SetVisible(false)
element:Destroy()
```
 
### 5.1 Label and Paragraph
 
```lua
-- Complete example
local Label = Tab:AddLabel("Simple text")
Label:Set("Changed text")
 
local Para = Tab:AddParagraph("About", "This is a longer text that wraps onto several lines.")
Para:Set("New long content")
Para:SetTitle("New title")
```
 
### 5.2 Divider
 
```lua
-- Complete example
Tab:AddLabel("Above")
local Line = Tab:AddDivider()
Tab:AddLabel("Below")
Line:SetVisible(false)
```
 
### 5.3 Button
 
Extra functions: `:Set(text)`, `:SetIcon(icon)`, `:Click()`.
 
```lua
-- Complete example
local Btn = Tab:AddButton({
    Name = "Click me",
    Description = "Hey!",
    Icon = "mouse-pointer-click",       -- optional, any Lucide name
    Callback = function()
        print("clicked")
    end,
})
 
Btn:Set("Clicked!")                      -- changes the text
Btn:SetIcon("check")                     -- changes the icon
Btn:SetCallback(function() print("new action") end)
Btn:Click()                              -- fires the callback from code
```
 
### 5.4 Toggle
 
Options: `Name`, `Default`, `Color`, `Flag`, `Save`, `Callback`.
Extra functions: `:Set(bool)`, `:Toggle()`, `:SetColor(color)`.
 
```lua
-- Complete example
local Toggle = Tab:AddToggle({
    Name = "Infinite jump",
    Description = "Wow",
    Default = false,
    Color = Color3.fromRGB(9, 99, 195),
    Flag = "infjump",
    Save = true,
    Callback = function(value)
        print("Infinite jump:", value)
    end,
})
 
Toggle:Set(true)                         -- turns it on (runs the callback)
Toggle:Toggle()                          -- flips it
Toggle:SetColor(Color3.fromRGB(255, 80, 80))
print(Toggle.Value)
```
 
### 5.5 Slider
 
Options: `Name`, `Min`, `Max`, `Default`, `Increment`, `ValueName`, `Color`, `Flag`, `Save`, `Callback`.
Extra functions: `:Set(value)`, `:SetRange(min, max)`.
 
```lua
-- Complete example
local Slider = Tab:AddSlider({
    Name = "Walk speed",
    Description = "",
    Min = 16,
    Max = 200,
    Default = 16,
    Increment = 1,
    ValueName = "studs/s",
    Color = Color3.fromRGB(9, 149, 98),
    Flag = "speed",
    Save = true,
    Callback = function(value)
        local char = game.Players.LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then hum.WalkSpeed = value end
    end,
})
 
Slider:Set(100)
Slider:SetRange(0, 500)
print(Slider.Value)
```
 
### 5.6 Dropdown
 
Options: `Name`, `Options`, `Default`, `Flag`, `Save`, `Callback`.
Extra functions: `:Set(value)`, `:Get()`, `:Refresh(list, deleteOld)`.
 
```lua
-- Complete example
local Dropdown = Tab:AddDropdown({
    Name = "Mode",
    Description = "really",
    Options = { "Normal", "Fast", "Turbo" },
    Default = "Normal",
    Flag = "mode",
    Save = true,
    Callback = function(value)
        print("Mode:", value)
    end,
})
 
Dropdown:Set("Fast")
print(Dropdown:Get())
Dropdown:Refresh({ "A", "B", "C" }, true)   -- true = remove the old options first
```
 
### 5.7 Bind (keyboard shortcut)
 
Options: `Name`, `Default`, `Hold`, `Flag`, `Save`, `Callback`.
Extra function: `:Set(key)`. With `Hold = true` the callback gets `true` when pressed and `false` when released.
 
```lua
-- Complete example
Tab:AddBind({
    Name = "Fly key",
    Description = "",
    Default = Enum.KeyCode.E,
    Hold = false,
    Flag = "flykey",
    Save = true,
    Callback = function()
        print("pressed")
    end,
})
 
local HoldBind = Tab:AddBind({
    Name = "Sprint (hold)",
    Description = "",
    Default = Enum.KeyCode.Q,
    Hold = true,
    Callback = function(isHolding)
        print("Holding:", isHolding)
    end,
})
HoldBind:Set(Enum.KeyCode.F)
```
 
### 5.8 Textbox
 
Options: `Name`, `Default`, `Placeholder`, `TextDisappear`, `Flag`, `Save`, `Callback`.
Extra functions: `:Set(text)`, `:Get()`, `:SetPlaceholder(text)`. The callback runs when you press Enter or click away.
 
```lua
-- Complete example
local Box = Tab:AddTextbox({
    Name = "Player name",
    Description = "",
    Default = "",
    Placeholder = "Type here...",
    TextDisappear = false,             -- true = clears the box after submit
    Flag = "target",
    Save = true,
    Callback = function(text)
        print("Typed:", text)
    end,
})
 
Box:Set("Roblox")
Box:SetPlaceholder("Another hint")
print(Box:Get())
```
 
### 5.9 Colorpicker
 
Options: `Name`, `Default`, `Flag`, `Save`, `Callback`. Extra function: `:Set(color)`.
 
```lua
-- Complete example
local Picker = Tab:AddColorpicker({
    Name = "ESP color",
    Description = "",
    Default = Color3.fromRGB(0, 170, 255),
    Flag = "espcolor",
    Save = true,
    Callback = function(color)
        print("Color:", color)
    end,
})
 
Picker:Set(Color3.fromRGB(255, 0, 0))
```
 
---
 
## 6. Editing elements after creating them
 
Every element returns an object. Keep it in a variable and change it any time.
 
### Complete example
```lua
local Status = Tab:AddLabel("Status: waiting")
local Start = Tab:AddButton({ Name = "Start", Icon = "play" })
 
local running = false
Start:SetCallback(function()
    running = not running
    Status:Set(running and "Status: running" or "Status: stopped")
    Start:Set(running and "Stop" or "Start")
    Start:SetIcon(running and "square" or "play")
end)
 
-- Hide a whole group when a toggle is off
local Advanced = Tab:AddSection({ Name = "Advanced" })
Tab:AddToggle({
    Name = "Show advanced",
    Default = true,
    Callback = function(v) Advanced:SetVisible(v) end,
})
```
 
---
 
## 7. Notifications and Dialog
 
Notification options: `Name`, `Content`, `Type` (`Success`, `Error`, `Warning`, `Info`), `Time` (seconds), `Image` (any icon).
 
Dialog options: `Title`, `Content`, `Buttons`. Each button has `Name`, `Style` (`"Danger"` or `"Primary"`, optional) and `Callback`.
 
### Complete example
```lua
Window:Notify({
    Name = "Done",
    Content = "Everything was saved.",
    Type = "Success",
    Time = 4,
})
 
Window:Notify({
    Name = "Custom icon",
    Content = "Any Lucide icon works here.",
    Image = "rocket",
    Time = 5,
})
 
Window:Dialog({
    Title = "Delete everything?",
    Content = "This cannot be undone.",
    Buttons = {
        { Name = "Cancel" },
        { Name = "Keep", Style = "Primary", Callback = function() print("kept") end },
        { Name = "Delete", Style = "Danger", Callback = function() print("deleted") end },
    },
})
 
-- Same functions are available without a window object
Azurion:MakeNotification({ Name = "Hi", Content = "From Azurion", Type = "Info" })
Azurion:Dialog({ Title = "Hi", Content = "Simple dialog" })
```
 
---
 
## 8. Window functions
 
### Complete example
```lua
Window:Show()
Window:Hide()
Window:Toggle()
print(Window:IsVisible())
 
Window:Minimize()                          -- hides and shows the floating button
Window:Compact()                           -- full window <-> small bar
print(Window:IsCompact())
 
Window:SetSize(Vector2.new(700, 400))
print(Window:GetSize())
Window:SetMinSize(Vector2.new(450, 260))
Window:SetMaxSize(Vector2.new(1000, 700))
Window:SetResizable(true)
 
Window:SetPosition(UDim2.new(0.5, -300, 0.5, -200))
Window:SetTitle("New title")
Window:SetToggleKey("RightShift")
Window:SetNotifications(true)
Window:SetConfirmClose(false)
 
Window:SelectTab("Main")
Window:Close()                             -- same as pressing X (asks to confirm)
Window:Destroy()                           -- removes the whole UI
```
 
---
 
## 9. Themes
 
Three themes are built in: `Default`, `Ocean` and `Light`. Any color you leave out of a new theme uses the `Default` value.
 
### Complete example
```lua
Azurion:SetTheme("Ocean")
 
Azurion:AddTheme("Rose", {
    Main = Color3.fromRGB(35, 20, 30),
    Second = Color3.fromRGB(48, 28, 40),
    Stroke = Color3.fromRGB(90, 50, 70),
    Divider = Color3.fromRGB(90, 50, 70),
    Text = Color3.fromRGB(255, 235, 245),
    TextDark = Color3.fromRGB(190, 150, 170),
})
Azurion:SetTheme("Rose")
 
-- Let the user pick
Tab:AddDropdown({
    Name = "Theme",
    Options = { "Default", "Ocean", "Light", "Rose" },
    Default = "Rose",
    Callback = function(name) Azurion:SetTheme(name) end,
})
```
 
---
 
## 10. Saving configs
 
For an element to be saved it needs a `Flag` (a unique name) and `Save = true`. Saving needs an executor with `writefile` and `readfile`.
 
Config Manager options: `Mode` (`"Auto"` or `"Manual"`), `Name`, `Folder`, `Default` (Auto mode), `AutoLoad` (Manual mode: `true` loads the last config, `false` never, `nil` lets the user choose).
 
**Always call `Azurion:Init()` at the end of your script** to load saved configs.
 
### Complete example
```lua
local Window = Azurion:MakeWindow({
    Name = "My Hub",
    SaveConfig = true,
    ConfigFolder = "MyHub",
})
local Main = Window:MakeTab({ Name = "Main", Icon = "home" })
local Cfg = Window:MakeTab({ Name = "Config", Icon = "settings" })
 
Main:AddToggle({ Name = "Auto farm", Flag = "autofarm", Save = true, Callback = function(v) end })
Main:AddSlider({ Name = "Delay", Min = 0, Max = 10, Default = 1, Flag = "delay", Save = true, Callback = function(v) end })
 
-- Option A: one toggle that saves/restores everything automatically
Cfg:AddConfigManager({ Mode = "Auto", Name = "Save all functions", Default = false })
 
-- Option B: named configs (save, load, delete)
Cfg:AddConfigManager({ Mode = "Manual", AutoLoad = nil })
 
-- From code
Azurion:SaveConfig("mine")
Azurion:LoadConfig("mine")
 
Azurion:Init()   -- keep this as the LAST line
```
 
---
 
## 11. Cursor
 
While the mouse is over the UI, the cursor uses Roblox's own images:
 
- empty area: far arrow
- clickable thing: normal arrow
- draggable thing: `HoverCursor`
- while dragging: `ActivatedCursor`
 
### Complete example
```lua
Azurion:SetCursorSize(32)   -- size in pixels (try 24 to 48)
```
 
---
 
## 12. Icons (Lucide)
 
Anywhere you see `Icon = "..."` you can use:
 
- a Lucide name: `"home"`, `"settings"`, `"eye"`, `"bell"`, `"lock"`...
- a numeric id: `123456789`
- a link: `"rbxassetid://123"`, `"rbxthumb://..."`
 
Icon names: https://lucide.dev/icons
 
Icons are downloaded at runtime (needs `game:HttpGet`). If that fails, the UI still opens without icons and prints a warning in the console.
 
### Complete example
```lua
Window:MakeTab({ Name = "Lucide", Icon = "home" })
Window:MakeTab({ Name = "Asset id", Icon = 6031094678 })
Window:MakeTab({ Name = "Link", Icon = "rbxassetid://6031094678" })
 
Tab:AddButton({ Name = "With icon", Icon = "rocket", Callback = function() end })
Tab:AddButton({ Name = "No icon", Icon = false, Callback = function() end })
```
 
---
 
## 13. Full example
 
```lua
local Azurion = loadstring(game:HttpGet(
    "https://github.com/azurion-dev/Azurion-Ui/releases/latest/download/source.lua"
))()
 
local Window = Azurion:MakeWindow({
    Name = "Azurion Hub",
    ToggleKey = Enum.KeyCode.LeftAlt,
    SaveConfig = true,
    ConfigFolder = "AzurionHub",
})
 
local Main = Window:MakeTab({ Name = "Main", Icon = "home" })
local Cfg = Window:MakeTab({ Name = "Config", Icon = "settings" })
 
local Player = Main:AddSection({ Name = "Player" })
 
Player:AddSlider({
    Name = "Speed",
    Min = 16, Max = 200, Default = 16,
    Flag = "speed", Save = true,
    Callback = function(v)
        local char = game.Players.LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum then hum.WalkSpeed = v end
    end,
})
 
Player:AddToggle({
    Name = "Infinite jump",
    Flag = "infjump", Save = true,
    Callback = function(v) print("Infinite jump:", v) end,
})
 
Main:AddButton({
    Name = "Notify",
    Icon = "bell",
    Callback = function()
        Window:Notify({ Name = "Azurion", Content = "It worked!", Type = "Success", Time = 4 })
    end,
})
 
Cfg:AddDropdown({
    Name = "Theme",
    Options = { "Default", "Ocean", "Light" },
    Default = "Default",
    Callback = function(t) Azurion:SetTheme(t) end,
})
 
Cfg:AddConfigManager({ Mode = "Manual" })
 
Azurion:Init()
```
 
---
 
## 14. Common problems
 
### Complete example (debugging a load error)
```lua
local url = "https://github.com/azurion-dev/Azurion-Ui/releases/latest/download/source.lua"
local ok, src = pcall(game.HttpGet, game, url)
print("HttpGet ok:", ok, "| size:", ok and #src or src)
print("starts with:", ok and src:sub(1, 60))
 
local fn, err = loadstring(src)
print("loadstring:", fn, err)
```
 
| Problem | Likely cause |
|---|---|
| `attempt to call a nil value` on the `loadstring` line | The link is wrong (it returned `Not Found`, size 9). Check the tag and the `source.lua` file name in the release. |
| UI opens without icons | The icon `HttpGet` failed. Check the console warning. |
| Config does not save | Missing `Flag` and `Save = true`, or the executor has no `writefile`. |
| Config saves but does not load | You forgot to call `Azurion:Init()` at the end of the script. |
| Window disappeared | Press **LeftAlt** or tap the floating button. |
 
---
 
## 15. Credits
 
**Azurion UI is the Orion Library, modified by Azurion.**
 
The base library is the Orion Library (originally created by shlexware). All Azurion changes (floating button, resizing, touch dragging, Lucide icons, tab search, Dialog, Config Manager, themes and more) were made by Azurion. The original "UI Library Upgrade" notice and the external telemetry were removed.
 
