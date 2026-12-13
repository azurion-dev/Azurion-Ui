# Azurion UI — Simple Documentation :D
 
Azurion UI is the **Orion Library, modified by Azurion**. It is a UI library for Roblox scripts. Docs version: **1.1.0** (matches `source.lua`).
 
---
 
## 1. Loading
 
```lua
local Azurion = loadstring(game:HttpGet(
    "https://github.com/azurion-dev/Azurion-Ui/releases/latest/download/source.lua"
))()
```
 
`latest` always loads the newest release. To pin a version, use `download/1.0.0/source.lua` instead.
 
---
 
## 2. Creating the window
 
```lua
local Window = Azurion:MakeWindow({
    Name = "My Hub",
    ToggleKey = Enum.KeyCode.LeftAlt,
    SaveConfig = true,
    ConfigFolder = "MyHub",
})
```
 
`MakeWindow` options (all optional):
 
| Option | Default | What it does |
|---|---|---|
| `Name` | `"Azurion UI"` | Window title |
| `ToggleKey` | `LeftAlt` | Key that opens/closes the UI (accepts an `Enum.KeyCode` or its name, e.g. `"RightShift"`) |
| `IntroEnabled` | `true` | Opening animation |
| `IntroText` / `IntroIcon` / `IntroTime` | `"Azurion UI"` / `"gem"` / `1.6` | Intro text, icon and duration |
| `Size` | `Vector2.new(615, 344)` | Starting size |
| `MinSize` / `MaxSize` | `430x250` / screen size | Resize limits |
| `Resizable` | `true` | Resize handle in the bottom-right corner |
| `Draggable` | `true` | Lets you move the window |
| `FloatingButton` | `true` | Floating button (see below) |
| `ConfirmClose` | `true` | Asks for confirmation before closing with X |
| `Notifications` | `true` | Turns notifications on/off |
| `SettingsMenu` | `true` | Settings menu on the top bar |
| `ShowIcon` / `Icon` | `false` / `"layout-dashboard"` | Icon next to the title |
| `SearchPlaceholder` | `"Search tabs..."` | Placeholder of the tab search bar |
| `Subtitle` / `HidePremium` | `"@username"` / `false` | Text under your name in the corner |
| `SaveConfig` / `ConfigFolder` | `false` / window name | Save configs to files |
| `CloseCallback` | — | Function called when the window is closed |
 
### Floating button
 
It appears when you minimize the UI. You can drag it (PC and mobile) and click it to reopen the window.
 
```lua
FloatingButton = true                      -- default
FloatingButton = false                     -- disabled
FloatingButton = {
    Enabled = true,
    Icon = "home",          -- Lucide name, id, or rbxassetid:// / rbxthumb://
    Size = 46,
    Position = UDim2.new(0, 40, 0.5, 0),
}
```
 
---
 
## 3. Top bar buttons
 
- **Minimize:** hides the UI and shows the floating button.
- **Compact:** switches between the full window and a small bar.
- **Close (X):** asks for confirmation (if `ConfirmClose = true`).
- **Toggle key (LeftAlt):** opens and closes the UI at any time.
 
---
 
## 4. Tabs and sections
 
```lua
local Tab = Window:MakeTab({ Name = "Main", Icon = "home" })
local Section = Tab:AddSection({ Name = "Player" })
```
 
- `Icon` accepts a **Lucide** name (e.g. `"home"`, `"settings"`, `"eye"`), a numeric id, or a Roblox link.
- The search bar at the top of the tab list filters tabs by name.
- You can add elements directly to a tab (`Tab:AddButton`) or inside a section (`Section:AddButton`).
 
---
 
## 5. Elements
 
### Label and Paragraph
```lua
Tab:AddLabel("Simple text")
local P = Tab:AddParagraph("Title", "Long text here")
P:Set("New content")
P:SetTitle("New title")
```
 
### Divider
```lua
Tab:AddDivider()
```
 
### Button
```lua
Tab:AddButton({
    Name = "Click me",
    Icon = "mouse-pointer-click",   -- optional
    Callback = function() print("clicked") end,
})
```
 
### Toggle
```lua
Tab:AddToggle({
    Name = "Enable",
    Default = false,
    Flag = "enable", Save = true,
    Callback = function(value) print(value) end,
})
```
 
### Slider
```lua
Tab:AddSlider({
    Name = "Speed",
    Min = 16, Max = 200, Default = 16, Increment = 1,
    ValueName = "studs/s",
    Callback = function(value) print(value) end,
})
```
 
### Dropdown
```lua
Tab:AddDropdown({
    Name = "Mode",
    Options = { "Normal", "Fast" },
    Default = "Normal",
    Callback = function(value) print(value) end,
})
```
 
### Bind (keyboard shortcut)
```lua
Tab:AddBind({
    Name = "Shortcut",
    Default = Enum.KeyCode.E,
    Hold = false,
    Callback = function() print("pressed") end,
})
```
 
### Textbox
```lua
Tab:AddTextbox({
    Name = "Name",
    Default = "",
    Placeholder = "Type here...",
    Callback = function(text) print(text) end,
})
```
 
### Colorpicker
```lua
Tab:AddColorpicker({
    Name = "Color",
    Default = Color3.fromRGB(0, 170, 255),
    Callback = function(color) print(color) end,
})
```
 
---
 
## 6. Editing elements after creating them
 
Every element returns an object with these functions:
 
```lua
local B = Tab:AddButton({ Name = "Hi", Callback = function() end })
 
B:SetName("New name")
B:SetCallback(function() print("new") end)
B:SetVisible(false)     -- hide/show
B:Destroy()             -- remove
```
 
Extras by type:
 
| Element | Functions |
|---|---|
| Button | `:Set(text)`, `:SetIcon(icon)`, `:Click()` |
| Toggle | `:Set(bool)`, `:Toggle()`, `:SetColor(color)` |
| Slider | `:Set(value)`, `:SetRange(min, max)` |
| Dropdown | `:Set(value)`, `:Get()`, `:Refresh(list, true)` |
| Textbox | `:Set(text)`, `:Get()`, `:SetPlaceholder(text)` |
| Colorpicker | `:Set(color)` |
| Bind | `:Set(key)` |
| Label / Paragraph | `:Set(text)` |
 
Tabs and sections also have `:SetName()`, `:SetVisible()` and `:Destroy()`. Tabs additionally have `:SetIcon()` and `:Select()`.
 
---
 
## 7. Notifications and Dialog
 
### Notification
```lua
Window:Notify({
    Name = "Notice",
    Content = "It worked!",
    Type = "Success",     -- Success | Error | Warning | Info
    Time = 4,
})
```
 
### Dialog (confirmation box)
```lua
Window:Dialog({
    Title = "Are you sure?",
    Content = "This cannot be undone.",
    Buttons = {
        { Name = "Cancel" },
        { Name = "Delete", Style = "Danger", Callback = function() print("deleted") end },
    },
})
```
Button styles: `"Danger"` (red) and `"Primary"` (highlighted). Without `Style` the button is normal.
 
---
 
## 8. Window functions
 
```lua
Window:Show()          Window:Hide()          Window:Toggle()
Window:Minimize()      Window:Compact()       Window:Close()
Window:SetSize(Vector2.new(700, 400))
Window:SetMinSize(...) Window:SetMaxSize(...)
Window:SetResizable(true)
Window:SetPosition(UDim2.new(0.5, 0, 0.5, 0))
Window:SetTitle("New title")
Window:SetToggleKey("RightShift")
Window:SetFloatingButton(true)
Window:SetFloatingButtonIcon("home")
Window:SetConfirmClose(false)
Window:SetNotifications(false)
Window:SelectTab("Main")
Window:Destroy()
```
 
---
 
## 9. Themes
 
Three themes are built in: `Default`, `Ocean` and `Light`.
 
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
```
Any color you leave out of a new theme uses the `Default` value.
 
---
 
## 10. Saving configs
 
For an element to be saved it needs a `Flag` (a unique name) and `Save = true`.
 
### Config Manager (ready-made, with buttons)
 
```lua
-- Auto mode: a "Save all functions" toggle
Tab:AddConfigManager({ Mode = "Auto" })
 
-- Manual mode: name, save, load, delete
Tab:AddConfigManager({ Mode = "Manual" })
```
 
Options: `Name`, `Folder`, `Default` (Auto mode), `AutoLoad` (Manual mode: `true` loads the last config, `false` never, `nil` lets the user choose).
 
### From code
```lua
Azurion:SaveConfig("mine")
Azurion:LoadConfig("mine")
```
 
**Always call** `Azurion:Init()` **at the end of your script** to load saved configs.
 
Requires an executor with `writefile` and `readfile`.
 
---
 
## 11. Cursor
 
While the mouse is over the UI, the cursor uses Roblox's own images:
 
- empty area: far arrow
- clickable thing: normal arrow
- draggable thing: `HoverCursor`
- while dragging: `ActivatedCursor`
 
To change its size: `Azurion:SetCursorSize(32)`.
 
---
 
## 12. Icons (Lucide)
 
Anywhere you see `Icon = "..."` you can use:
 
- a Lucide name: `"home"`, `"settings"`, `"eye"`, `"bell"`, `"lock"`...
- a numeric id: `123456789`
- a link: `"rbxassetid://123"`, `"rbxthumb://..."`
 
Icon names: https://lucide.dev/icons
 
Icons are downloaded at runtime (needs `game:HttpGet`). If that fails, the UI still opens without icons and prints a warning in the console.
 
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
 
| Problem | Likely cause |
|---|---|
| `attempt to call a nil value` on the `loadstring` line | The link is wrong (it returned `Not Found`). Check the tag and the `source.lua` file name in the release. |
| UI opens without icons | The icon `HttpGet` failed. Check the console warning. |
| Config does not save | Missing `Flag` and `Save = true`, or the executor has no `writefile`. |
| Config saves but does not load | You forgot to call `Azurion:Init()` at the end of the script. |
| Window disappeared | Press **LeftAlt** or tap the floating button. |
 
---
 
## 15. Credits
 
**Azurion UI is the Orion Library, modified by Azurion.**
 
The base library is the Orion Library (originally created by shlexware). All Azurion changes (floating button, resizing, touch dragging, Lucide icons, tab search, Dialog, Config Manager, themes and more) were made by Azurion. The original "UI Library Upgrade" notice and the external telemetry were removed.
 
