--[[
	Azurion UI  (based on the Orion Library)

	Main changes compared to the original Orion:
	  * No "UI Library Upgrade" notification and no external telemetry/analytics
	  * Open/close key = LeftAlt (configurable: ToggleKey)
	  * Three window buttons: Minimize (-> floating button), Compact (full window <-> small bar), Close (asks for confirmation)
	  * Floating button is configurable: FloatingButton = {Enabled = true, Icon = "home" | "rbxassetid://..." | "rbxthumb://...", Size = 46, Position = UDim2}
	  * Built-in pop-ups: Azurion:MakeNotification / Window:Notify (toasts) and Azurion:Dialog / Window:Dialog (confirm boxes)
	  * Draggable window on mobile (touch) + resizable (Resizable / SetSize)
	  * GUI-drawn cursor with Roblox's own assets while the mouse is over the UI
	    (ArrowFar = empty area, Arrow = clickable, DragDetector Hover/Activated = draggable)
	  * Settings menu on the top bar (toggle key, theme, user info...), saved in "ALConfigs"
	  * Tab:AddConfigManager(...) - "Save all functions" (automatic) or manual named configs
	  * Icons accept Lucide names, numeric ids and any Roblox URL (rbxassetid://, rbxthumb://, rbxasset://, ...)
	  * Tab search bar
	  * New functions: SetName / SetCallback / SetIcon / SetVisible / Destroy on elements,
	    themes (AddTheme / SetTheme), Window:Toggle/Show/Hide/Minimize/Compact/SetSize/SetTitle and more
]]

local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local LocalPlayer = Players.LocalPlayer

local Azurion = {
	Elements = {},
	ThemeObjects = {},
	Connections = {},
	Flags = {},
	Registry = {}, -- every element that holds a value (used by the config manager)
	RegistryOrder = {},
	Managers = {},
	Version = "1.1.0",
	Themes = {
		Default = {
			Main = Color3.fromRGB(25, 25, 25),
			Second = Color3.fromRGB(32, 32, 32),
			Stroke = Color3.fromRGB(60, 60, 60),
			Divider = Color3.fromRGB(60, 60, 60),
			Text = Color3.fromRGB(240, 240, 240),
			TextDark = Color3.fromRGB(150, 150, 150)
		},
		Ocean = {
			Main = Color3.fromRGB(14, 22, 36),
			Second = Color3.fromRGB(20, 31, 49),
			Stroke = Color3.fromRGB(44, 64, 94),
			Divider = Color3.fromRGB(44, 64, 94),
			Text = Color3.fromRGB(230, 240, 255),
			TextDark = Color3.fromRGB(130, 150, 180)
		},
		Light = {
			Main = Color3.fromRGB(240, 240, 244),
			Second = Color3.fromRGB(252, 252, 255),
			Stroke = Color3.fromRGB(205, 205, 215),
			Divider = Color3.fromRGB(205, 205, 215),
			Text = Color3.fromRGB(30, 30, 38),
			TextDark = Color3.fromRGB(110, 110, 125)
		}
	},
	SelectedTheme = "Default",
	Folder = nil,
	SaveCfg = false
}

--------------------------------------------------------------------------------
-- Lucide icons (same source as Rayfield, pinned to a commit so it never changes by itself)
--------------------------------------------------------------------------------
local ICON_COMMIT = "357610d89acdf0652551cbb204e4bddfafc5350e"
local ICON_SOURCE = "https://raw.githubusercontent.com/SiriusSoftwareLtd/Rayfield/" .. ICON_COMMIT .. "/icons.lua"

local Icons = nil
do
	local Success, Result = pcall(function()
		return loadstring(game:HttpGet(ICON_SOURCE))()
	end)
	if Success and type(Result) == "table" and type(Result["48px"]) == "table" then
		Icons = Result["48px"]
	else
		warn("[Azurion UI] Failed to load Lucide icons: " .. tostring(Result))
	end
end

local ZeroVector = Vector2.new(0, 0)

local function GetIcon(Name)
	if type(Name) ~= "string" or not Icons then
		return nil
	end
	local Key = string.match(string.lower(Name), "^%s*(.-)%s*$")
	local Entry = Icons[Key]
	if not Entry then
		return nil
	end
	return {
		Image = "rbxassetid://" .. Entry[1],
		RectSize = Vector2.new(Entry[2][1], Entry[2][2]),
		RectOffset = Vector2.new(Entry[3][1], Entry[3][2])
	}
end

-- Applies an icon (Lucide name, numeric id or any Roblox URL/asset) to an ImageLabel/ImageButton
local function ApplyIcon(Object, Icon)
	if Icon == nil or Icon == "" or Icon == 0 or Icon == false then
		Object.Image = ""
		Object.ImageRectOffset = ZeroVector
		Object.ImageRectSize = ZeroVector
		return
	end
	if type(Icon) == "number" then
		Object.Image = "rbxassetid://" .. Icon
		Object.ImageRectOffset = ZeroVector
		Object.ImageRectSize = ZeroVector
		return
	end
	-- Any Roblox URL/asset: rbxassetid://, rbxasset://, rbxthumb://, rbxgameasset://, http(s)://, etc.
	if type(Icon) == "string" and string.match(Icon, "^%s*%a[%w%+%.%-]*://") then
		Object.Image = (string.gsub(Icon, "^%s+", ""))
		Object.ImageRectOffset = ZeroVector
		Object.ImageRectSize = ZeroVector
		return
	end
	local Data = GetIcon(Icon)
	if Data then
		Object.Image = Data.Image
		Object.ImageRectSize = Data.RectSize
		Object.ImageRectOffset = Data.RectOffset
		return
	end
	if type(Icon) == "string" and string.match(Icon, "^%s*%d+%s*$") then
		Object.Image = "rbxassetid://" .. string.match(Icon, "%d+")
		Object.ImageRectOffset = ZeroVector
		Object.ImageRectSize = ZeroVector
		return
	end
	warn("[Azurion UI] Icon not found: \"" .. tostring(Icon) .. "\"")
	Object.Image = ""
end

--------------------------------------------------------------------------------
-- ScreenGuis
--------------------------------------------------------------------------------
local function GetGuiParent()
	local Parent
	if gethui then
		local Ok, Result = pcall(gethui)
		if Ok and Result then
			Parent = Result
		end
	end
	return Parent or game:GetService("CoreGui")
end

local function ProtectGui(Gui)
	if syn and syn.protect_gui then
		pcall(syn.protect_gui, Gui)
	end
	Gui.Parent = GetGuiParent()
end

local function DestroyOld(Name, Except)
	for _, Parent in ipairs({GetGuiParent(), game:GetService("CoreGui")}) do
		for _, Interface in ipairs(Parent:GetChildren()) do
			if Interface.Name == Name and Interface ~= Except then
				pcall(function() Interface:Destroy() end)
			end
		end
	end
end

local Gui = Instance.new("ScreenGui")
Gui.Name = "Azurion"
Gui.ResetOnSpawn = false
Gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ProtectGui(Gui)
DestroyOld("Azurion", Gui)

function Azurion:IsRunning()
	return Gui.Parent ~= nil
end

local function AddConnection(Signal, Function)
	if not Azurion:IsRunning() then
		return
	end
	local SignalConnect = Signal:Connect(Function)
	table.insert(Azurion.Connections, SignalConnect)
	return SignalConnect
end

------------------------------------------------------------------------------------------------------------------------------------------------------------
-- Cursor: drawn as a GUI image that follows the mouse (the game / CoreScripts can't override it)
--   KeyboardMouse/ArrowFarCursor.png  -> over the UI, on nothing
--   KeyboardMouse/ArrowCursor.png     -> over something clickable
--   DragDetector/HoverCursor.png      -> over something draggable
--   DragDetector/ActivatedCursor.png  -> dragging
-- Text boxes keep Roblox's own cursor. Outside the UI the game's cursor is left as it was.
--------------------------------------------------------------------------------
local CURSOR_IMAGES = {
	far = "rbxasset://textures/Cursors/KeyboardMouse/ArrowFarCursor.png",
	arrow = "rbxasset://textures/Cursors/KeyboardMouse/ArrowCursor.png",
	hover = "rbxasset://textures/Cursors/DragDetector/HoverCursor.png",
	drag = "rbxasset://textures/Cursors/DragDetector/ActivatedCursor.png"
}

local GuiService = game:GetService("GuiService")
local HasMouse = UserInputService.MouseEnabled
-- Pixel size at 100%. The arrows start at the center of their 64px texture (they only use one
-- quadrant); the DragDetector hands fill the whole texture, so they are drawn at half size.
local CURSOR_SIZES = {far = 64, arrow = 64, hover = 32, drag = 32}
local CursorScale = 1
local CursorRequests = {}
local CursorEnabled = true
local CursorActive = false
local PreviousMouseIconEnabled = true

local Draggables, Buttons, TextBoxes, MenuPanels = {}, {}, {}, {}
local NotificationHolder -- created further down

DestroyOld("AzurionCursor")
local CursorGui = Instance.new("ScreenGui")
CursorGui.Name = "AzurionCursor"
CursorGui.ResetOnSpawn = false
CursorGui.IgnoreGuiInset = true
CursorGui.DisplayOrder = 2147483647
CursorGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local CursorImage = Instance.new("ImageLabel")
CursorImage.Name = "Cursor"
CursorImage.BackgroundTransparency = 1
CursorImage.AnchorPoint = Vector2.new(0.5, 0.5)
CursorImage.ZIndex = 1000
CursorImage.Visible = false
CursorImage.Parent = CursorGui
ProtectGui(CursorGui)

-- Size of the arrow texture in pixels (64 = 100%); the other cursors scale with it
function Azurion:SetCursorSize(Size)
	Size = tonumber(Size)
	if Size then
		CursorScale = math.clamp(Size / 64, 0.25, 3)
	end
end

local function TrackObject(Object)
	if Object:IsA("TextBox") then
		TextBoxes[Object] = true
	elseif Object:IsA("GuiButton") then
		Buttons[Object] = true
	end
end
Gui.DescendantAdded:Connect(TrackObject)
Gui.DescendantRemoving:Connect(function(Object)
	TextBoxes[Object] = nil
	Buttons[Object] = nil
	Draggables[Object] = nil
	MenuPanels[Object] = nil
end)

-- Visible, inside the object and inside every ancestor that clips it
local function Contains(Object, Point)
	local Current = Object
	while Current and Current ~= Gui do
		if Current:IsA("GuiObject") then
			if not Current.Visible then
				return false
			end
			if Current == Object or Current.ClipsDescendants then
				local Pos, Size = Current.AbsolutePosition, Current.AbsoluteSize
				if Point.X < Pos.X or Point.X > Pos.X + Size.X or Point.Y < Pos.Y or Point.Y > Pos.Y + Size.Y then
					return false
				end
			end
		end
		Current = Current.Parent
	end
	return Current == Gui
end

-- The top-most part of the UI under the mouse (dialog > menu > notification > window)
local function FindLayer(Point)
	local Children = Gui:GetChildren()
	for _, Child in ipairs(Children) do
		if Child.Name == "AzurionDialog" then
			return Child
		end
	end
	for Panel in pairs(MenuPanels) do
		if Contains(Panel, Point) then
			return Panel
		end
	end
	if NotificationHolder then
		for _, Holder in ipairs(NotificationHolder:GetChildren()) do
			local Toast = Holder:IsA("Frame") and Holder:FindFirstChildOfClass("Frame")
			if Toast and Contains(Toast, Point) then
				return Toast
			end
		end
	end
	for _, Child in ipairs(Children) do
		if Child ~= NotificationHolder and Child:IsA("Frame") and Contains(Child, Point) then
			return Child
		end
	end
	return nil
end

local function FindIn(Set, Layer, Point)
	for Object in pairs(Set) do
		-- "Blocker" = menu background (the name is checked here: it may be set after the object is parented)
		if Object.Name ~= "Blocker" and (Object == Layer or Object:IsDescendantOf(Layer)) and Contains(Object, Point) then
			return true
		end
	end
	return false
end

local function CursorKind(Point)
	if CursorRequests.Drag then
		return "drag"
	end
	local Layer = FindLayer(Point)
	if not Layer then
		return nil
	elseif FindIn(TextBoxes, Layer, Point) then
		return nil
	elseif FindIn(Draggables, Layer, Point) then
		return "hover"
	elseif FindIn(Buttons, Layer, Point) then
		return "arrow"
	end
	return "far"
end

local function ReleaseCursor()
	if CursorActive then
		CursorActive = false
		CursorImage.Visible = false
		UserInputService.MouseIconEnabled = PreviousMouseIconEnabled
	end
end

local function UpdateCursor()
	if not (HasMouse and CursorEnabled and Azurion:IsRunning()) then
		ReleaseCursor()
		return
	end
	local Mouse = UserInputService:GetMouseLocation()
	local Kind = CursorKind(Mouse - GuiService:GetGuiInset())
	if not Kind then
		ReleaseCursor()
		return
	end
	if not CursorActive then
		CursorActive = true
		PreviousMouseIconEnabled = UserInputService.MouseIconEnabled
	end
	CursorImage.Image = CURSOR_IMAGES[Kind]
	local Size = math.floor(CURSOR_SIZES[Kind] * CursorScale + 0.5)
	CursorImage.Size = UDim2.fromOffset(Size, Size)
	CursorImage.Position = UDim2.fromOffset(Mouse.X, Mouse.Y)
	CursorImage.Visible = true
	if UserInputService.MouseIconEnabled then
		UserInputService.MouseIconEnabled = false
	end
end

-- Unique name: a previous execution that is still being destroyed must not unbind the new loop
local CURSOR_STEP = "AzurionCursorStep_" .. HttpService:GenerateGUID(false)

if HasMouse then
	RunService:BindToRenderStep(CURSOR_STEP, Enum.RenderPriority.Last.Value + 1, UpdateCursor)
	-- some games turn the system cursor back on; hide it again right away
	AddConnection(UserInputService:GetPropertyChangedSignal("MouseIconEnabled"), function()
		if CursorActive and UserInputService.MouseIconEnabled then
			PreviousMouseIconEnabled = true
			UserInputService.MouseIconEnabled = false
		end
	end)
end

Gui.Destroying:Connect(function()
	CursorRequests = {}
	ReleaseCursor()
	CursorGui:Destroy()
	pcall(function() RunService:UnbindFromRenderStep(CURSOR_STEP) end)
	for _, Connection in next, Azurion.Connections do
		pcall(function() Connection:Disconnect() end)
	end
end)

--------------------------------------------------------------------------------
-- Drag/resize (mouse + touch, instant movement)
--------------------------------------------------------------------------------
-- Callbacks: Begin(StartPos), Move(Delta, CurrentPos), End()
local function MakePointerDrag(Handle, Callbacks)
	local Active = false
	local StartInput, StartPos

	Draggables[Handle] = true

	local function Finish()
		if not Active then
			return
		end
		Active = false
		StartInput = nil
		CursorRequests.Drag = nil
		if Callbacks.End then
			Callbacks.End()
		end
	end

	AddConnection(Handle.InputBegan, function(Input)
		if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
			if Active then
				return
			end
			Active = true
			StartInput = Input
			StartPos = Vector2.new(Input.Position.X, Input.Position.Y)
			if Input.UserInputType == Enum.UserInputType.MouseButton1 then
				CursorRequests.Drag = true
			end
			if Callbacks.Begin then
				Callbacks.Begin(StartPos)
			end
		end
	end)

	AddConnection(UserInputService.InputChanged, function(Input)
		if not Active or not StartInput then
			return
		end
		if Input.UserInputType == Enum.UserInputType.MouseMovement or (Input.UserInputType == Enum.UserInputType.Touch and Input == StartInput) then
			local Current = Vector2.new(Input.Position.X, Input.Position.Y)
			Callbacks.Move(Current - StartPos, Current)
		end
	end)

	AddConnection(UserInputService.InputEnded, function(Input)
		if not Active or not StartInput then
			return
		end
		if Input == StartInput or (StartInput.UserInputType == Enum.UserInputType.MouseButton1 and Input.UserInputType == Enum.UserInputType.MouseButton1) then
			Finish()
		end
	end)
end

--------------------------------------------------------------------------------
-- Utilities
--------------------------------------------------------------------------------
local function Create(Name, Properties, Children)
	local Object = Instance.new(Name)
	for i, v in next, Properties or {} do
		Object[i] = v
	end
	for i, v in next, Children or {} do
		v.Parent = Object
	end
	return Object
end

local function CreateElement(ElementName, ElementFunction)
	Azurion.Elements[ElementName] = function(...)
		return ElementFunction(...)
	end
end

local function MakeElement(ElementName, ...)
	return Azurion.Elements[ElementName](...)
end

local function SetProps(Element, Props)
	for Property, Value in pairs(Props) do
		Element[Property] = Value
	end
	return Element
end

local function SetChildren(Element, Children)
	for _, Child in pairs(Children) do
		Child.Parent = Element
	end
	return Element
end

local function RoundTo(Number, Factor)
	local Result = math.floor(Number / Factor + 0.5) * Factor
	return math.floor(Result * 10000 + 0.5) / 10000
end

local function Shade(Color, Amount)
	return Color3.fromRGB(
		math.clamp(Color.R * 255 + Amount, 0, 255),
		math.clamp(Color.G * 255 + Amount, 0, 255),
		math.clamp(Color.B * 255 + Amount, 0, 255)
	)
end

local function CurrentTheme()
	return Azurion.Themes[Azurion.SelectedTheme]
end

local function ReturnProperty(Object)
	if Object:IsA("Frame") or Object:IsA("TextButton") then
		return "BackgroundColor3"
	end
	if Object:IsA("ScrollingFrame") then
		return "ScrollBarImageColor3"
	end
	if Object:IsA("UIStroke") then
		return "Color"
	end
	if Object:IsA("TextLabel") or Object:IsA("TextBox") then
		return "TextColor3"
	end
	if Object:IsA("ImageLabel") or Object:IsA("ImageButton") then
		return "ImageColor3"
	end
end

local function AddThemeObject(Object, Type)
	if not Azurion.ThemeObjects[Type] then
		Azurion.ThemeObjects[Type] = {}
	end
	table.insert(Azurion.ThemeObjects[Type], Object)
	Object[ReturnProperty(Object)] = CurrentTheme()[Type]
	return Object
end

local function ApplyTheme()
	for Name, Type in pairs(Azurion.ThemeObjects) do
		for _, Object in pairs(Type) do
			pcall(function()
				Object[ReturnProperty(Object)] = CurrentTheme()[Name]
			end)
		end
	end
end

local function PackColor(Color)
	return {R = Color.R * 255, G = Color.G * 255, B = Color.B * 255}
end

local function UnpackColor(Color)
	return Color3.fromRGB(Color.R, Color.G, Color.B)
end

local CanUseFiles = (writefile and readfile and isfile and isfolder and makefolder) and true or false

-- Creates the folder (and its parents)
local function EnsureFolder(Path)
	local Built
	for Part in string.gmatch(Path, "[^/\\]+") do
		Built = Built and (Built .. "/" .. Part) or Part
		if not isfolder(Built) then
			makefolder(Built)
		end
	end
end

local function ReadJson(Path)
	if not CanUseFiles then
		return nil
	end
	local Success, Result = pcall(function()
		if isfile(Path) then
			return HttpService:JSONDecode(readfile(Path))
		end
		return nil
	end)
	if Success and type(Result) == "table" then
		return Result
	end
	return nil
end

local function WriteJson(Folder, Path, Data)
	if not CanUseFiles then
		return false
	end
	local Success, Result = pcall(function()
		EnsureFolder(Folder)
		writefile(Path, HttpService:JSONEncode(Data))
	end)
	if not Success then
		warn("[Azurion UI] Could not write " .. Path .. ": " .. tostring(Result))
	end
	return Success
end

local function LoadCfg(Config)
	local Data = HttpService:JSONDecode(Config)
	for a, b in pairs(Data) do
		if Azurion.Flags[a] then
			task.spawn(function()
				if Azurion.Flags[a].Type == "Colorpicker" then
					Azurion.Flags[a]:Set(UnpackColor(b))
				else
					Azurion.Flags[a]:Set(b)
				end
			end)
		else
			warn("[Azurion UI] Config Loader - flag not found ", a, b)
		end
	end
end

local function SaveCfg(Name)
	if not Azurion.SaveCfg or not CanUseFiles or not Azurion.Folder then
		return
	end
	local Data = {}
	for i, v in pairs(Azurion.Flags) do
		if v.Save then
			if v.Type == "Colorpicker" then
				Data[i] = PackColor(v.Value)
			else
				Data[i] = v.Value
			end
		end
	end
	pcall(function()
		writefile(Azurion.Folder .. "/" .. Name .. ".txt", tostring(HttpService:JSONEncode(Data)))
	end)
end

local function SetValue(Object, Value)
	if Object.Type == "Colorpicker" then
		Object:Set(UnpackColor(Value))
	else
		Object:Set(Value)
	end
end

-- Every value of every registered element
local function Snapshot()
	local Data = {}
	for _, Key in ipairs(Azurion.RegistryOrder) do
		local Object = Azurion.Registry[Key]
		if Object then
			if Object.Type == "Colorpicker" then
				Data[Key] = PackColor(Object.Value)
			else
				Data[Key] = Object.Value
			end
		end
	end
	return Data
end

local function Apply(Data)
	for _, Key in ipairs(Azurion.RegistryOrder) do
		local Object = Azurion.Registry[Key]
		local Value = Data[Key]
		if Object and Value ~= nil then
			task.spawn(SetValue, Object, Value)
		end
	end
end

-- Called after the user changes any element
local function Changed()
	SaveCfg(game.GameId)
	for _, Manager in ipairs(Azurion.Managers) do
		Manager.OnChanged()
	end
end

local WhitelistedMouse = {Enum.UserInputType.MouseButton1, Enum.UserInputType.MouseButton2, Enum.UserInputType.MouseButton3}
local BlacklistedKeys = {Enum.KeyCode.Unknown, Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D, Enum.KeyCode.Up, Enum.KeyCode.Left, Enum.KeyCode.Down, Enum.KeyCode.Right, Enum.KeyCode.Slash, Enum.KeyCode.Tab, Enum.KeyCode.Backspace, Enum.KeyCode.Escape}

local function CheckKey(Table, Key)
	for _, v in next, Table do
		if v == Key then
			return true
		end
	end
end

--------------------------------------------------------------------------------
-- Base elements
--------------------------------------------------------------------------------
CreateElement("Corner", function(Scale, Offset)
	return Create("UICorner", {
		CornerRadius = UDim.new(Scale or 0, Offset or 10)
	})
end)

CreateElement("Stroke", function(Color, Thickness)
	return Create("UIStroke", {
		Color = Color or Color3.fromRGB(255, 255, 255),
		Thickness = Thickness or 1
	})
end)

CreateElement("List", function(Scale, Offset)
	return Create("UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(Scale or 0, Offset or 0)
	})
end)

CreateElement("Padding", function(Bottom, Left, Right, Top)
	return Create("UIPadding", {
		PaddingBottom = UDim.new(0, Bottom or 4),
		PaddingLeft = UDim.new(0, Left or 4),
		PaddingRight = UDim.new(0, Right or 4),
		PaddingTop = UDim.new(0, Top or 4)
	})
end)

CreateElement("TFrame", function()
	return Create("Frame", {
		BackgroundTransparency = 1
	})
end)

CreateElement("Frame", function(Color)
	return Create("Frame", {
		BackgroundColor3 = Color or Color3.fromRGB(255, 255, 255),
		BorderSizePixel = 0
	})
end)

CreateElement("RoundFrame", function(Color, Scale, Offset)
	return Create("Frame", {
		BackgroundColor3 = Color or Color3.fromRGB(255, 255, 255),
		BorderSizePixel = 0
	}, {
		Create("UICorner", {
			CornerRadius = UDim.new(Scale, Offset)
		})
	})
end)

CreateElement("Button", function()
	return Create("TextButton", {
		Text = "",
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0
	})
end)

CreateElement("ScrollFrame", function(Color, Width)
	return Create("ScrollingFrame", {
		BackgroundTransparency = 1,
		MidImage = "rbxassetid://7445543667",
		BottomImage = "rbxassetid://7445543667",
		TopImage = "rbxassetid://7445543667",
		ScrollBarImageColor3 = Color,
		BorderSizePixel = 0,
		ScrollBarThickness = Width,
		CanvasSize = UDim2.new(0, 0, 0, 0)
	})
end)

-- "Image" accepts a Lucide name, numeric id or URL
CreateElement("Image", function(ImageID)
	local ImageNew = Create("ImageLabel", {
		BackgroundTransparency = 1
	})
	ApplyIcon(ImageNew, ImageID)
	return ImageNew
end)

CreateElement("ImageButton", function(ImageID)
	local Image = Create("ImageButton", {
		BackgroundTransparency = 1
	})
	ApplyIcon(Image, ImageID)
	return Image
end)

CreateElement("Label", function(Text, TextSize, Transparency)
	return Create("TextLabel", {
		Text = Text or "",
		TextColor3 = Color3.fromRGB(240, 240, 240),
		TextTransparency = Transparency or 0,
		TextSize = TextSize or 15,
		Font = Enum.Font.Gotham,
		RichText = true,
		BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left
	})
end)

--------------------------------------------------------------------------------
-- Notifications (toast pop-ups)
--------------------------------------------------------------------------------
NotificationHolder = SetProps(SetChildren(MakeElement("TFrame"), {
	SetProps(MakeElement("List"), {
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
		Padding = UDim.new(0, 5)
	})
}), {
	Position = UDim2.new(1, -25, 1, -25),
	Size = UDim2.new(0, 300, 1, -25),
	AnchorPoint = Vector2.new(1, 1),
	Parent = Gui
})

local NotificationTypes = {
	Success = {Icon = "circle-check", Color = Color3.fromRGB(90, 210, 130)},
	Error = {Icon = "circle-x", Color = Color3.fromRGB(240, 90, 90)},
	Warning = {Icon = "triangle-alert", Color = Color3.fromRGB(245, 190, 70)},
	Info = {Icon = "info", Color = Color3.fromRGB(100, 170, 255)}
}

function Azurion:MakeNotification(NotificationConfig)
	task.spawn(function()
		NotificationConfig = NotificationConfig or {}
		NotificationConfig.Name = NotificationConfig.Name or "Notification"
		NotificationConfig.Content = NotificationConfig.Content or "Test"
		NotificationConfig.Time = NotificationConfig.Time or 5

		local Style = NotificationTypes[NotificationConfig.Type or ""]
		local IconName = NotificationConfig.Image or (Style and Style.Icon) or "bell"
		local IconColor = (Style and Style.Color) or Color3.fromRGB(240, 240, 240)
		local Theme = CurrentTheme()

		local NotificationParent = SetProps(MakeElement("TFrame"), {
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			Parent = NotificationHolder
		})

		local NotificationFrame = SetChildren(SetProps(MakeElement("RoundFrame", Theme.Main, 0, 10), {
			Parent = NotificationParent,
			Size = UDim2.new(1, 0, 0, 0),
			Position = UDim2.new(1, -55, 0, 0),
			BackgroundTransparency = 0,
			AutomaticSize = Enum.AutomaticSize.Y
		}), {
			MakeElement("Stroke", Style and Style.Color or Theme.Stroke, 1.2),
			MakeElement("Padding", 12, 12, 12, 12),
			SetProps(MakeElement("Image", IconName), {
				Size = UDim2.new(0, 20, 0, 20),
				ImageColor3 = IconColor,
				Name = "Icon"
			}),
			SetProps(MakeElement("Label", NotificationConfig.Name, 15), {
				Size = UDim2.new(1, -30, 0, 20),
				Position = UDim2.new(0, 30, 0, 0),
				Font = Enum.Font.GothamBold,
				TextColor3 = Theme.Text,
				Name = "Title"
			}),
			SetProps(MakeElement("Label", NotificationConfig.Content, 14), {
				Size = UDim2.new(1, 0, 0, 0),
				Position = UDim2.new(0, 0, 0, 25),
				Font = Enum.Font.GothamSemibold,
				Name = "Content",
				AutomaticSize = Enum.AutomaticSize.Y,
				TextColor3 = Theme.TextDark,
				TextWrapped = true
			})
		})

		TweenService:Create(NotificationFrame, TweenInfo.new(0.5, Enum.EasingStyle.Quint), {Position = UDim2.new(0, 0, 0, 0)}):Play()

		task.wait(math.max(NotificationConfig.Time - 0.88, 0.1))
		if not NotificationFrame.Parent then
			return
		end
		TweenService:Create(NotificationFrame.Icon, TweenInfo.new(0.4, Enum.EasingStyle.Quint), {ImageTransparency = 1}):Play()
		TweenService:Create(NotificationFrame, TweenInfo.new(0.8, Enum.EasingStyle.Quint), {BackgroundTransparency = 0.6}):Play()
		task.wait(0.3)
		TweenService:Create(NotificationFrame.UIStroke, TweenInfo.new(0.6, Enum.EasingStyle.Quint), {Transparency = 0.9}):Play()
		TweenService:Create(NotificationFrame.Title, TweenInfo.new(0.6, Enum.EasingStyle.Quint), {TextTransparency = 0.4}):Play()
		TweenService:Create(NotificationFrame.Content, TweenInfo.new(0.6, Enum.EasingStyle.Quint), {TextTransparency = 0.5}):Play()
		task.wait(0.05)

		NotificationFrame:TweenPosition(UDim2.new(1, 20, 0, 0), "In", "Quint", 0.8, true)
		task.wait(1.35)
		NotificationParent:Destroy()
	end)
end

--------------------------------------------------------------------------------
-- Dialog (confirmation pop-up)
--   Azurion:Dialog({
--       Title = "Close?", Content = "Are you sure?",
--       Buttons = {{Name = "Cancel"}, {Name = "Close", Style = "Danger", Callback = function() end}}
--   })
--------------------------------------------------------------------------------
function Azurion:Dialog(DialogConfig)
	DialogConfig = DialogConfig or {}
	local Theme = CurrentTheme()
	local Buttons = DialogConfig.Buttons
	if type(Buttons) ~= "table" or #Buttons == 0 then
		Buttons = {{Name = "OK"}}
	end

	local Dialog = {}
	local Closed = false

	local Overlay = SetProps(MakeElement("Frame", Color3.fromRGB(0, 0, 0)), {
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		Active = true,
		ZIndex = 200,
		Parent = Gui,
		Name = "AzurionDialog"
	})

	local Box = SetChildren(SetProps(MakeElement("RoundFrame", Theme.Main, 0, 12), {
		Size = UDim2.new(1, -40, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 14),
		BackgroundTransparency = 1,
		Parent = Overlay,
		Name = "Box"
	}), {
		Create("UISizeConstraint", {MaxSize = Vector2.new(330, math.huge)}),
		MakeElement("Stroke", Theme.Stroke, 1),
		MakeElement("Padding", 16, 16, 16, 16),
		MakeElement("List", 0, 10)
	})

	local Stroke = Box:FindFirstChildOfClass("UIStroke")
	if Stroke then
		Stroke.Transparency = 1
	end

	SetProps(MakeElement("Label", DialogConfig.Title or "Confirm", 16), {
		Size = UDim2.new(1, 0, 0, 20),
		Font = Enum.Font.GothamBold,
		TextColor3 = Theme.Text,
		LayoutOrder = 1,
		TextTransparency = 1,
		Parent = Box,
		Name = "Title"
	})

	SetProps(MakeElement("Label", DialogConfig.Content or "", 14), {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Font = Enum.Font.GothamSemibold,
		TextColor3 = Theme.TextDark,
		TextWrapped = true,
		LayoutOrder = 2,
		TextTransparency = 1,
		Parent = Box,
		Name = "Content"
	})

	local Row = SetChildren(SetProps(MakeElement("TFrame"), {
		Size = UDim2.new(1, 0, 0, 34),
		LayoutOrder = 3,
		Parent = Box,
		Name = "Buttons"
	}), {
		SetProps(MakeElement("List", 0, 8), {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			VerticalAlignment = Enum.VerticalAlignment.Center
		})
	})

	local Fade = {}

	function Dialog:Close()
		if Closed then
			return
		end
		Closed = true
		TweenService:Create(Overlay, TweenInfo.new(0.18, Enum.EasingStyle.Quint), {BackgroundTransparency = 1}):Play()
		TweenService:Create(Box, TweenInfo.new(0.18, Enum.EasingStyle.Quint), {BackgroundTransparency = 1, Position = UDim2.new(0.5, 0, 0.5, 14)}):Play()
		for _, Object in ipairs(Box:GetDescendants()) do
			if Object:IsA("TextLabel") then
				TweenService:Create(Object, TweenInfo.new(0.15), {TextTransparency = 1}):Play()
			elseif Object:IsA("Frame") and Object ~= Row then
				TweenService:Create(Object, TweenInfo.new(0.15), {BackgroundTransparency = 1}):Play()
			elseif Object:IsA("UIStroke") then
				TweenService:Create(Object, TweenInfo.new(0.15), {Transparency = 1}):Play()
			end
		end
		task.delay(0.2, function()
			pcall(function() Overlay:Destroy() end)
		end)
	end

	function Dialog:IsOpen()
		return not Closed and Overlay.Parent ~= nil
	end

	for Index, ButtonConfig in ipairs(Buttons) do
		local Style = ButtonConfig.Style
		local Background, TextColor = Theme.Second, Theme.Text
		if Style == "Danger" then
			Background, TextColor = Color3.fromRGB(220, 70, 70), Color3.fromRGB(255, 255, 255)
		elseif Style == "Primary" then
			Background, TextColor = Theme.Text, Theme.Main
		end

		local Label = SetProps(MakeElement("Label", ButtonConfig.Name or "OK", 14), {
			Size = UDim2.new(1, 0, 1, 0),
			Font = Enum.Font.GothamBold,
			TextColor3 = TextColor,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextTransparency = 1,
			Name = "Label"
		})
		local Click = SetProps(MakeElement("Button"), {
			Size = UDim2.new(1, 0, 1, 0),
			Name = "Click"
		})
		local Button = SetChildren(SetProps(MakeElement("RoundFrame", Background, 0, 8), {
			Size = UDim2.new(0, math.max(84, #(ButtonConfig.Name or "OK") * 9 + 28), 0, 32),
			BackgroundTransparency = 1,
			LayoutOrder = Index,
			Parent = Row,
			Name = "Button"
		}), {
			MakeElement("Stroke", Theme.Stroke, 1),
			Label,
			Click
		})
		local ButtonStroke = Button:FindFirstChildOfClass("UIStroke")
		if ButtonStroke then
			ButtonStroke.Transparency = 1
			table.insert(Fade, {ButtonStroke, "Transparency", 0})
		end
		table.insert(Fade, {Button, "BackgroundTransparency", 0})
		table.insert(Fade, {Label, "TextTransparency", 0})

		Click.MouseEnter:Connect(function()
			if not Closed then
				TweenService:Create(Button, TweenInfo.new(0.12), {BackgroundTransparency = 0.18}):Play()
			end
		end)
		Click.MouseLeave:Connect(function()
			if not Closed then
				TweenService:Create(Button, TweenInfo.new(0.12), {BackgroundTransparency = 0}):Play()
			end
		end)
		Click.MouseButton1Click:Connect(function()
			if Closed then
				return
			end
			Dialog:Close()
			if type(ButtonConfig.Callback) == "function" then
				task.spawn(ButtonConfig.Callback)
			end
		end)
	end

	-- open animation
	TweenService:Create(Overlay, TweenInfo.new(0.2, Enum.EasingStyle.Quint), {BackgroundTransparency = 0.55}):Play()
	TweenService:Create(Box, TweenInfo.new(0.25, Enum.EasingStyle.Quint), {BackgroundTransparency = 0, Position = UDim2.new(0.5, 0, 0.5, 0)}):Play()
	if Stroke then
		TweenService:Create(Stroke, TweenInfo.new(0.25), {Transparency = 0}):Play()
	end
	for _, Name in ipairs({"Title", "Content"}) do
		local Object = Box:FindFirstChild(Name)
		if Object then
			TweenService:Create(Object, TweenInfo.new(0.25), {TextTransparency = 0}):Play()
		end
	end
	for _, Item in ipairs(Fade) do
		TweenService:Create(Item[1], TweenInfo.new(0.25), {[Item[2]] = Item[3]}):Play()
	end

	return Dialog
end

--------------------------------------------------------------------------------
-- Global API (themes / configs)
--------------------------------------------------------------------------------
function Azurion:Init()
	Azurion.Initialized = true
	if Azurion.SaveCfg and CanUseFiles then
		pcall(function()
			if isfile(Azurion.Folder .. "/" .. game.GameId .. ".txt") then
				LoadCfg(readfile(Azurion.Folder .. "/" .. game.GameId .. ".txt"))
				Azurion:MakeNotification({
					Name = "Configuration",
					Content = "Configuration loaded automatically for game " .. game.GameId .. ".",
					Type = "Success",
					Time = 5
				})
			end
		end)
	end
	for _, Manager in ipairs(Azurion.Managers) do
		Manager.OnInit()
	end
end

function Azurion:AddTheme(Name, Theme)
	local Merged = {}
	for k, v in pairs(Azurion.Themes.Default) do
		Merged[k] = (Theme and Theme[k]) or v
	end
	Azurion.Themes[Name] = Merged
end

function Azurion:SetTheme(Name)
	if not Azurion.Themes[Name] then
		warn("[Azurion UI] Theme does not exist: " .. tostring(Name))
		return
	end
	Azurion.SelectedTheme = Name
	ApplyTheme()
end

function Azurion:SaveConfig(Name)
	SaveCfg(Name or game.GameId)
end

function Azurion:LoadConfig(Name)
	if not (Azurion.SaveCfg and CanUseFiles) then
		return false
	end
	local Path = Azurion.Folder .. "/" .. (Name or game.GameId) .. ".txt"
	if isfile(Path) then
		LoadCfg(readfile(Path))
		return true
	end
	return false
end

function Azurion:Destroy()
	Gui:Destroy()
end

--------------------------------------------------------------------------------
-- Window
--------------------------------------------------------------------------------
function Azurion:MakeWindow(WindowConfig)
	local FirstTab = true
	local Compact = false
	local HiddenByButton = false
	local Loaded = false
	local UIHidden = false
	local Tabs = {}

	WindowConfig = WindowConfig or {}
	WindowConfig.Name = WindowConfig.Name or "Azurion UI"
	WindowConfig.ConfigFolder = WindowConfig.ConfigFolder or WindowConfig.Name
	WindowConfig.SaveConfig = WindowConfig.SaveConfig or false
	WindowConfig.HidePremium = WindowConfig.HidePremium or false
	WindowConfig.Subtitle = WindowConfig.Subtitle or ("@" .. LocalPlayer.Name)
	if WindowConfig.IntroEnabled == nil then
		WindowConfig.IntroEnabled = true
	end
	WindowConfig.IntroText = WindowConfig.IntroText or "Azurion UI"
	WindowConfig.IntroTime = WindowConfig.IntroTime or 1.6
	WindowConfig.CloseCallback = WindowConfig.CloseCallback or function() end
	WindowConfig.ShowIcon = WindowConfig.ShowIcon or false
	WindowConfig.Icon = WindowConfig.Icon or "layout-dashboard"
	WindowConfig.IntroIcon = WindowConfig.IntroIcon or "gem"
	WindowConfig.SearchPlaceholder = WindowConfig.SearchPlaceholder or "Search tabs..."
	WindowConfig.NoResultsText = WindowConfig.NoResultsText or "No tabs found"
	-- FloatingButton accepts a boolean OR a table: {Enabled = true, Icon = "home", Size = 46, Position = UDim2}
	-- Icon can be a Lucide name, a number, or any Roblox URL (rbxassetid://, rbxthumb://, rbxasset://, ...)
	local FloatConfig = {Enabled = true, Icon = nil, Size = 46, Position = UDim2.new(0, 40, 0.5, 0)}
	if type(WindowConfig.FloatingButton) == "table" then
		local Given = WindowConfig.FloatingButton
		if Given.Enabled ~= nil then
			FloatConfig.Enabled = Given.Enabled and true or false
		end
		FloatConfig.Icon = Given.Icon
		FloatConfig.Size = tonumber(Given.Size) or FloatConfig.Size
		if typeof(Given.Position) == "UDim2" then
			FloatConfig.Position = Given.Position
		end
	elseif WindowConfig.FloatingButton ~= nil then
		FloatConfig.Enabled = WindowConfig.FloatingButton and true or false
	end
	if WindowConfig.FloatingButtonIcon ~= nil then
		FloatConfig.Icon = WindowConfig.FloatingButtonIcon
	end
	FloatConfig.Icon = FloatConfig.Icon or "layout-dashboard"
	WindowConfig.FloatingButton = FloatConfig.Enabled
	WindowConfig.FloatingButtonIcon = FloatConfig.Icon
	if WindowConfig.ConfirmClose == nil then
		WindowConfig.ConfirmClose = true
	end
	if WindowConfig.Notifications == nil then
		WindowConfig.Notifications = true
	end
	if WindowConfig.Resizable == nil then
		WindowConfig.Resizable = true
	end
	if WindowConfig.Draggable == nil then
		WindowConfig.Draggable = true
	end

	-- Open/close key (default: LeftAlt). Accepts an Enum.KeyCode or its name ("LeftAlt")
	local ToggleKey = WindowConfig.ToggleKey or Enum.KeyCode.LeftAlt
	if type(ToggleKey) == "string" then
		ToggleKey = Enum.KeyCode[ToggleKey] or Enum.KeyCode.LeftAlt
	end

	-- Choices made in the top bar menu are saved here and override the values above
	if WindowConfig.SettingsMenu == nil then
		WindowConfig.SettingsMenu = true
	end
	local SettingsFolder = WindowConfig.SettingsFolder or "ALConfigs"
	local SettingsPath = SettingsFolder .. "/" .. string.gsub(WindowConfig.ConfigFolder, "[^%w%-_]", "_") .. "_ui.json"
	local Saved = WindowConfig.SettingsMenu and ReadJson(SettingsPath) or {}
	local ShowUser = WindowConfig.ShowUser ~= false
	if type(Saved.ToggleKey) == "string" then
		pcall(function() ToggleKey = Enum.KeyCode[Saved.ToggleKey] end)
	end
	if Saved.Theme and Azurion.Themes[Saved.Theme] then
		Azurion:SetTheme(Saved.Theme)
	end
	if Saved.ShowUser ~= nil then
		ShowUser = Saved.ShowUser
	end
	for _, Key in ipairs({"Notifications", "ConfirmClose", "FloatingButton"}) do
		if Saved[Key] ~= nil then
			WindowConfig[Key] = Saved[Key]
		end
	end
	if type(Saved.CursorSize) == "number" then
		CursorScale = math.clamp(Saved.CursorSize / 100, 0.5, 1.5)
	end
	if Saved.CustomCursor ~= nil then
		CursorEnabled = Saved.CustomCursor
	end

	-- Sizes
	local function ToVector(Value, Default)
		if typeof(Value) == "Vector2" then
			return Value
		elseif typeof(Value) == "UDim2" then
			return Vector2.new(Value.X.Offset, Value.Y.Offset)
		end
		return Default
	end

	local function ScreenSize()
		local Size = Gui.AbsoluteSize
		if Size.X < 10 or Size.Y < 10 then
			local Camera = workspace.CurrentCamera
			Size = Camera and Camera.ViewportSize or Vector2.new(1280, 720)
		end
		return Size
	end

	local MinSize = ToVector(WindowConfig.MinSize, Vector2.new(430, 250))
	local MaxSize = ToVector(WindowConfig.MaxSize, Vector2.new(math.huge, math.huge))

	local function ClampSize(Size)
		local Screen = ScreenSize()
		local MaxW = math.max(math.min(MaxSize.X, Screen.X - 10), MinSize.X)
		local MaxH = math.max(math.min(MaxSize.Y, Screen.Y - 10), MinSize.Y)
		return Vector2.new(math.clamp(Size.X, MinSize.X, MaxW), math.clamp(Size.Y, MinSize.Y, MaxH))
	end

	local CurrentSize = ClampSize(ToVector(WindowConfig.Size, Vector2.new(615, 344)))
	-- On small screens (phones) the initial window never exceeds the screen size
	do
		local Screen = ScreenSize()
		CurrentSize = Vector2.new(math.min(CurrentSize.X, Screen.X - 10), math.min(CurrentSize.Y, Screen.Y - 10))
	end

	Azurion.Folder = WindowConfig.ConfigFolder
	Azurion.SaveCfg = WindowConfig.SaveConfig

	if WindowConfig.SaveConfig and CanUseFiles then
		pcall(function()
			if not isfolder(WindowConfig.ConfigFolder) then
				makefolder(WindowConfig.ConfigFolder)
			end
		end)
	end

	local Window = {}

	------------------------------------------------------------------ sidebar
	local TabHolder = AddThemeObject(SetChildren(SetProps(MakeElement("ScrollFrame", Color3.fromRGB(255, 255, 255), 4), {
		Size = UDim2.new(1, 0, 1, -94),
		Position = UDim2.new(0, 0, 0, 44)
	}), {
		MakeElement("List"),
		MakeElement("Padding", 8, 0, 0, 8)
	}), "Divider")

	AddConnection(TabHolder.UIListLayout:GetPropertyChangedSignal("AbsoluteContentSize"), function()
		TabHolder.CanvasSize = UDim2.new(0, 0, 0, TabHolder.UIListLayout.AbsoluteContentSize.Y + 16)
	end)

	local NoResults = AddThemeObject(SetProps(MakeElement("Label", WindowConfig.NoResultsText, 12), {
		Size = UDim2.new(1, 0, 0, 30),
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
		Name = "NoResults",
		Parent = TabHolder
	}), "TextDark")

	-- Tab search bar
	local SearchBox = AddThemeObject(Create("TextBox", {
		Size = UDim2.new(1, -50, 1, 0),
		Position = UDim2.new(0, 28, 0, 0),
		BackgroundTransparency = 1,
		Text = "",
		PlaceholderText = WindowConfig.SearchPlaceholder,
		PlaceholderColor3 = Color3.fromRGB(140, 140, 140),
		ClearTextOnFocus = false,
		Font = Enum.Font.GothamSemibold,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		Name = "Input"
	}), "Text")

	local SearchClear = SetChildren(SetProps(MakeElement("Button"), {
		Size = UDim2.new(0, 22, 0, 22),
		Position = UDim2.new(1, -4, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		Visible = false,
		Name = "Clear"
	}), {
		AddThemeObject(SetProps(MakeElement("Image", "x"), {
			Size = UDim2.new(0, 14, 0, 14),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, 0)
		}), "TextDark")
	})

	local SearchFrame = AddThemeObject(SetChildren(SetProps(MakeElement("RoundFrame", Color3.fromRGB(255, 255, 255), 0, 6), {
		Size = UDim2.new(1, -16, 0, 28),
		Position = UDim2.new(0, 8, 0, 8),
		Name = "Search"
	}), {
		AddThemeObject(MakeElement("Stroke"), "Stroke"),
		AddThemeObject(SetProps(MakeElement("Image", "search"), {
			Size = UDim2.new(0, 14, 0, 14),
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 8, 0.5, 0),
			ImageTransparency = 0.3
		}), "TextDark"),
		SearchBox,
		SearchClear
	}), "Main")

	local function FilterTabs()
		local Query = string.match(string.lower(SearchBox.Text), "^%s*(.-)%s*$")
		local Found = 0
		for _, Entry in ipairs(Tabs) do
			local Match = Query == "" or string.find(string.lower(Entry.Name), Query, 1, true) ~= nil
			Entry.Frame.Visible = Match and not Entry.Hidden
			if Match then
				Found = Found + 1
			end
		end
		NoResults.Visible = Query ~= "" and Found == 0
		SearchClear.Visible = SearchBox.Text ~= ""
	end

	AddConnection(SearchBox:GetPropertyChangedSignal("Text"), FilterTabs)
	AddConnection(SearchClear.MouseButton1Click, function()
		SearchBox.Text = ""
		FilterTabs()
	end)

	------------------------------------------------------------------ topbar
	local function MakeTopButton(IconName)
		return SetChildren(SetProps(MakeElement("Button"), {
			Size = UDim2.new(1 / 3, 0, 1, 0),
			BackgroundTransparency = 1
		}), {
			AddThemeObject(SetProps(MakeElement("Image", IconName), {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0.5, 0),
				Size = UDim2.new(0, 16, 0, 16),
				Name = "Ico"
			}), "Text")
		})
	end

	local function PickIcon(...)
		for _, Name in ipairs({...}) do
			if GetIcon(Name) then
				return Name
			end
		end
		return (...)
	end
	local CompactIcon = PickIcon("minimize-2", "shrink", "chevrons-up", "minus")
	local ExpandIcon = PickIcon("maximize-2", "expand", "maximize", "chevrons-down")

	local MinimizeBtn = MakeTopButton("minus")        -- hides the window (floating button / toggle key brings it back)
	local CompactBtn = MakeTopButton(CompactIcon)    -- full window <-> small bar
	local CloseBtn = MakeTopButton("x")               -- asks for confirmation, then closes for real
	local SettingsBtn = MakeTopButton("settings")     -- opens the settings menu

	local Dividers = {}
	for Index = 1, 3 do
		Dividers[Index] = AddThemeObject(SetProps(MakeElement("Frame"), {
			Size = UDim2.new(0, 1, 1, 0)
		}), "Stroke")
	end

	local TopButtons = AddThemeObject(SetChildren(SetProps(MakeElement("RoundFrame", Color3.fromRGB(255, 255, 255), 0, 7), {
		Name = "TopButtons"
	}), {
		AddThemeObject(MakeElement("Stroke"), "Stroke"),
		Dividers[1],
		Dividers[2],
		Dividers[3],
		SettingsBtn,
		MinimizeBtn,
		CompactBtn,
		CloseBtn
	}), "Second")

	-- The drag area does not cover the buttons; LayoutTopButtons sets its width
	local DragPoint = SetProps(MakeElement("TFrame"), {
		Active = true,
		Name = "DragPoint"
	})

	-- Normal form: [ gear ][ - ][ compact ][ x ]      Compact form (small bar): [ expand ][ x ]
	local function LayoutTopButtons()
		local List = {}
		if not Compact then
			if WindowConfig.SettingsMenu then
				table.insert(List, SettingsBtn)
			end
			table.insert(List, MinimizeBtn)
		end
		table.insert(List, CompactBtn)
		table.insert(List, CloseBtn)

		SettingsBtn.Visible = false
		MinimizeBtn.Visible = false
		local Width = 35 * #List
		TopButtons.Size = UDim2.new(0, Width, 0, 30)
		TopButtons.Position = UDim2.new(1, -Width - 20, 0, 10)
		DragPoint.Size = UDim2.new(1, -Width - 30, 0, 50)
		for Index, Button in ipairs(List) do
			Button.Visible = true
			Button.Size = UDim2.new(1 / #List, 0, 1, 0)
			Button.Position = UDim2.new((Index - 1) / #List, 0, 0, 0)
		end
		for Index, Divider in ipairs(Dividers) do
			Divider.Visible = Index < #List
			Divider.Position = UDim2.new(Index / #List, 0, 0, 0)
		end
	end
	LayoutTopButtons()

	local SidebarLabelHeight = WindowConfig.HidePremium and 14 or 13

	local WindowStuff = AddThemeObject(SetChildren(SetProps(MakeElement("RoundFrame", Color3.fromRGB(255, 255, 255), 0, 10), {
		Size = UDim2.new(0, 150, 1, -50),
		Position = UDim2.new(0, 0, 0, 50),
		Name = "Sidebar"
	}), {
		AddThemeObject(SetProps(MakeElement("Frame"), {
			Size = UDim2.new(1, 0, 0, 10),
			Position = UDim2.new(0, 0, 0, 0)
		}), "Second"),
		AddThemeObject(SetProps(MakeElement("Frame"), {
			Size = UDim2.new(0, 10, 1, 0),
			Position = UDim2.new(1, -10, 0, 0)
		}), "Second"),
		AddThemeObject(SetProps(MakeElement("Frame"), {
			Size = UDim2.new(0, 1, 1, 0),
			Position = UDim2.new(1, -1, 0, 0)
		}), "Stroke"),
		SearchFrame,
		TabHolder,
		SetChildren(SetProps(MakeElement("TFrame"), {
			Size = UDim2.new(1, 0, 0, 50),
			Position = UDim2.new(0, 0, 1, -50),
			Name = "UserInfo"
		}), {
			AddThemeObject(SetProps(MakeElement("Frame"), {
				Size = UDim2.new(1, 0, 0, 1)
			}), "Stroke"),
			AddThemeObject(SetChildren(SetProps(MakeElement("Frame"), {
				AnchorPoint = Vector2.new(0, 0.5),
				Size = UDim2.new(0, 32, 0, 32),
				Position = UDim2.new(0, 10, 0.5, 0)
			}), {
				SetChildren(SetProps(MakeElement("Image", "rbxthumb://type=AvatarHeadShot&id=" .. LocalPlayer.UserId .. "&w=150&h=150"), {
					Size = UDim2.new(1, 0, 1, 0)
				}), {
					MakeElement("Corner", 1)
				}),
				MakeElement("Corner", 1)
			}), "Divider"),
			SetChildren(SetProps(MakeElement("TFrame"), {
				AnchorPoint = Vector2.new(0, 0.5),
				Size = UDim2.new(0, 32, 0, 32),
				Position = UDim2.new(0, 10, 0.5, 0)
			}), {
				AddThemeObject(MakeElement("Stroke"), "Stroke"),
				MakeElement("Corner", 1)
			}),
			AddThemeObject(SetProps(MakeElement("Label", LocalPlayer.DisplayName, SidebarLabelHeight), {
				Size = UDim2.new(1, -60, 0, 13),
				Position = WindowConfig.HidePremium and UDim2.new(0, 50, 0, 19) or UDim2.new(0, 50, 0, 12),
				Font = Enum.Font.GothamBold,
				ClipsDescendants = true
			}), "Text"),
			AddThemeObject(SetProps(MakeElement("Label", WindowConfig.Subtitle, 12), {
				Size = UDim2.new(1, -60, 0, 12),
				Position = UDim2.new(0, 50, 1, -25),
				Visible = not WindowConfig.HidePremium,
				ClipsDescendants = true
			}), "TextDark")
		}),
	}), "Second")

	local WindowName = AddThemeObject(SetProps(MakeElement("Label", WindowConfig.Name, 14), {
		Size = UDim2.new(1, -30, 2, 0),
		Position = UDim2.new(0, 25, 0, -24),
		Font = Enum.Font.GothamBlack,
		TextSize = 20
	}), "Text")

	local WindowTopBarLine = AddThemeObject(SetProps(MakeElement("Frame"), {
		Size = UDim2.new(1, 0, 0, 1),
		Position = UDim2.new(0, 0, 1, -1)
	}), "Stroke")

	local MainWindow = AddThemeObject(SetChildren(SetProps(MakeElement("RoundFrame", Color3.fromRGB(255, 255, 255), 0, 10), {
		Parent = Gui,
		Position = UDim2.new(0.5, -CurrentSize.X / 2, 0.5, -CurrentSize.Y / 2),
		Size = UDim2.new(0, CurrentSize.X, 0, CurrentSize.Y),
		ClipsDescendants = true,
		Active = true,
		Name = "MainWindow"
	}), {
		SetChildren(SetProps(MakeElement("TFrame"), {
			Size = UDim2.new(1, 0, 0, 50),
			Name = "TopBar"
		}), {
			WindowName,
			WindowTopBarLine,
			TopButtons,
		}),
		DragPoint,
		WindowStuff
	}), "Main")

	if WindowConfig.ShowIcon then
		WindowName.Position = UDim2.new(0, 50, 0, -24)
		local WindowIcon = SetProps(MakeElement("Image", WindowConfig.Icon), {
			Size = UDim2.new(0, 20, 0, 20),
			Position = UDim2.new(0, 25, 0, 15),
			ImageColor3 = CurrentTheme().Text,
			Name = "WindowIcon"
		})
		WindowIcon.Parent = MainWindow.TopBar
	end

	------------------------------------------------------------------ resize handle
	local HandleSize = UserInputService.TouchEnabled and 30 or 22
	local ResizeHandle = SetChildren(SetProps(MakeElement("Button"), {
		Size = UDim2.new(0, HandleSize, 0, HandleSize),
		Position = UDim2.new(1, -HandleSize, 1, -HandleSize),
		ZIndex = 50,
		Visible = WindowConfig.Resizable,
		Name = "ResizeHandle",
		Parent = MainWindow
	}), {
		AddThemeObject(SetProps(MakeElement("Image", "move-diagonal-2"), {
			Size = UDim2.new(0, 14, 0, 14),
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -4, 1, -4),
			ImageTransparency = 0.45,
			ZIndex = 50
		}), "TextDark")
	})

	local function SetWindowSize(Size, Instant)
		CurrentSize = ClampSize(Size)
		if Compact then
			return
		end
		if Instant == false then
			TweenService:Create(MainWindow, TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {Size = UDim2.new(0, CurrentSize.X, 0, CurrentSize.Y)}):Play()
		else
			MainWindow.Size = UDim2.new(0, CurrentSize.X, 0, CurrentSize.Y)
		end
	end

	local ResizeStart
	MakePointerDrag(ResizeHandle, {
		Begin = function()
			ResizeStart = CurrentSize
		end,
		Move = function(Delta)
			SetWindowSize(Vector2.new(ResizeStart.X + Delta.X, ResizeStart.Y + Delta.Y), true)
		end
	})

	------------------------------------------------------------------ window drag
	local DragStartPos, DragStartAbs
	if WindowConfig.Draggable then
		MakePointerDrag(DragPoint, {
			Begin = function()
				DragStartPos = MainWindow.Position
				DragStartAbs = MainWindow.AbsolutePosition
			end,
			Move = function(Delta)
				local Screen = ScreenSize()
				local Size = MainWindow.AbsoluteSize
				local TargetX = math.clamp(DragStartAbs.X + Delta.X, -Size.X + 100, Screen.X - 100)
				local TargetY = math.clamp(DragStartAbs.Y + Delta.Y, 0, Screen.Y - 50)
				MainWindow.Position = UDim2.new(
					DragStartPos.X.Scale, DragStartPos.X.Offset + (TargetX - DragStartAbs.X),
					DragStartPos.Y.Scale, DragStartPos.Y.Offset + (TargetY - DragStartAbs.Y)
				)
			end
		})
	end

	------------------------------------------------------------------ floating button
	local FloatButton = SetChildren(SetProps(MakeElement("RoundFrame", CurrentTheme().Second, 1, 0), {
		Size = UDim2.new(0, FloatConfig.Size, 0, FloatConfig.Size),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = FloatConfig.Position,
		Active = true,
		Visible = false,
		Parent = Gui,
		Name = "FloatingButton"
	}), {
		AddThemeObject(MakeElement("Stroke"), "Stroke"),
		-- Lucide icon (tinted with the theme)
		AddThemeObject(SetProps(MakeElement("Image", "layout-dashboard"), {
			Size = UDim2.new(0.52, 0, 0.52, 0),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, 0),
			Name = "Ico"
		}), "Text"),
		-- Any other image (rbxassetid://, rbxthumb://, number...) keeps its own colors
		SetChildren(SetProps(MakeElement("Image", ""), {
			Size = UDim2.new(1, -8, 1, -8),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, 0),
			Visible = false,
			Name = "Pic"
		}), {
			MakeElement("Corner", 1)
		})
	})
	AddThemeObject(FloatButton, "Second")

	local function SetFloatIcon(Icon)
		local IsLucide = type(Icon) == "string" and GetIcon(Icon) ~= nil
		if IsLucide then
			ApplyIcon(FloatButton.Ico, Icon)
			FloatButton.Ico.Visible = true
			FloatButton.Pic.Visible = false
		else
			ApplyIcon(FloatButton.Pic, Icon)
			FloatButton.Pic.Visible = true
			FloatButton.Ico.Visible = false
		end
	end
	SetFloatIcon(FloatConfig.Icon)

	local function SetHidden(State, FromButton)
		UIHidden = State
		if State and WindowConfig.CloseSettings then
			WindowConfig.CloseSettings()
		end
		HiddenByButton = State and FromButton == true
		MainWindow.Visible = not State
		if State then
			CursorRequests.Drag = nil
		end
		FloatButton.Visible = HiddenByButton and WindowConfig.FloatingButton
	end

	local FloatMoved, FloatStartPos, FloatStartAbs = false, nil, nil
	MakePointerDrag(FloatButton, {
		Begin = function()
			FloatMoved = false
			FloatStartPos = FloatButton.Position
			FloatStartAbs = FloatButton.AbsolutePosition
		end,
		Move = function(Delta)
			if Delta.Magnitude > 6 then
				FloatMoved = true
			end
			if FloatMoved then
				local Screen = ScreenSize()
				local Size = FloatButton.AbsoluteSize
				local TargetX = math.clamp(FloatStartAbs.X + Delta.X, 0, Screen.X - Size.X)
				local TargetY = math.clamp(FloatStartAbs.Y + Delta.Y, 0, Screen.Y - Size.Y)
				FloatButton.Position = UDim2.new(
					FloatStartPos.X.Scale, FloatStartPos.X.Offset + (TargetX - FloatStartAbs.X),
					FloatStartPos.Y.Scale, FloatStartPos.Y.Offset + (TargetY - FloatStartAbs.Y)
				)
			end
		end,
		End = function()
			if not FloatMoved then
				SetHidden(false)
			end
		end
	})

	------------------------------------------------------------------ minimize / compact / close
	local function Toast(Config)
		if WindowConfig.Notifications then
			Azurion:MakeNotification(Config)
		end
	end

	-- "-" : hides the window. The floating button (if enabled) or the toggle key brings it back.
	local function DoMinimize()
		SetHidden(true, true)
		local Hint = WindowConfig.FloatingButton and "Tap the floating button or press " or "Press "
		Toast({
			Name = "Interface minimized",
			Content = Hint .. ToggleKey.Name .. " to open it again.",
			Type = "Info",
			Time = 4
		})
	end

	local CloseDialog
	local function DoClose()
		WindowConfig.CloseCallback()
		Azurion:Destroy()
	end

	local function AskClose()
		if not WindowConfig.ConfirmClose then
			DoClose()
			return
		end
		if CloseDialog and CloseDialog:IsOpen() then
			return
		end
		CloseDialog = Azurion:Dialog({
			Title = "Close " .. WindowConfig.Name .. "?",
			Content = "The interface will be closed completely. You will need to run the script again to open it.",
			Buttons = {
				{Name = "Cancel"},
				{Name = "Close", Style = "Danger", Callback = DoClose}
			}
		})
	end

	AddConnection(MinimizeBtn.MouseButton1Up, DoMinimize)
	AddConnection(CloseBtn.MouseButton1Up, AskClose)

	AddConnection(UserInputService.InputBegan, function(Input)
		if Input.KeyCode == ToggleKey and Loaded and not UserInputService:GetFocusedTextBox() and not (WindowConfig.Capturing and WindowConfig.Capturing()) then
			SetHidden(not UIHidden, false)
		end
	end)

	-- compact: the full window <-> the small bar (title + expand + close)
	local function SetCompact(State)
		if State == Compact then
			return
		end
		Compact = State
		if WindowConfig.CloseSettings then
			WindowConfig.CloseSettings()
		end
		LayoutTopButtons()
		if Compact then
			ResizeHandle.Visible = false
			WindowTopBarLine.Visible = false
			ApplyIcon(CompactBtn.Ico, ExpandIcon)
			TweenService:Create(MainWindow, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {Size = UDim2.new(0, math.max(WindowName.TextBounds.X + 140, 200), 0, 50)}):Play()
			task.delay(0.1, function()
				if Compact then
					WindowStuff.Visible = false
				end
			end)
		else
			WindowStuff.Visible = true
			WindowTopBarLine.Visible = true
			ApplyIcon(CompactBtn.Ico, CompactIcon)
			TweenService:Create(MainWindow, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {Size = UDim2.new(0, CurrentSize.X, 0, CurrentSize.Y)}):Play()
			task.delay(0.35, function()
				if not Compact then
					ResizeHandle.Visible = WindowConfig.Resizable
				end
			end)
		end
	end

	AddConnection(CompactBtn.MouseButton1Up, function()
		SetCompact(not Compact)
	end)

	------------------------------------------------------------------ intro
	local function LoadSequence()
		MainWindow.Visible = false
		local LoadSequenceLogo = SetProps(MakeElement("Image", WindowConfig.IntroIcon), {
			Parent = Gui,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.4, 0),
			Size = UDim2.new(0, 28, 0, 28),
			ImageColor3 = Color3.fromRGB(255, 255, 255),
			ImageTransparency = 1
		})

		local LoadSequenceText = SetProps(MakeElement("Label", WindowConfig.IntroText, 14), {
			Parent = Gui,
			Size = UDim2.new(1, 0, 1, 0),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 19, 0.5, 0),
			TextXAlignment = Enum.TextXAlignment.Center,
			Font = Enum.Font.GothamBold,
			TextTransparency = 1
		})

		TweenService:Create(LoadSequenceLogo, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {ImageTransparency = 0, Position = UDim2.new(0.5, 0, 0.5, 0)}):Play()
		task.wait(0.8)
		TweenService:Create(LoadSequenceLogo, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Position = UDim2.new(0.5, -(LoadSequenceText.TextBounds.X / 2), 0.5, 0)}):Play()
		task.wait(0.3)
		TweenService:Create(LoadSequenceText, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {TextTransparency = 0}):Play()
		task.wait(WindowConfig.IntroTime)
		TweenService:Create(LoadSequenceText, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {TextTransparency = 1}):Play()
		TweenService:Create(LoadSequenceLogo, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {ImageTransparency = 1}):Play()

		-- the window "opens" with a small scale effect
		MainWindow.Size = UDim2.new(0, CurrentSize.X * 0.92, 0, CurrentSize.Y * 0.92)
		MainWindow.Position = MainWindow.Position + UDim2.new(0, CurrentSize.X * 0.04, 0, CurrentSize.Y * 0.04)
		MainWindow.Visible = true
		TweenService:Create(MainWindow, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Size = UDim2.new(0, CurrentSize.X, 0, CurrentSize.Y),
			Position = MainWindow.Position - UDim2.new(0, CurrentSize.X * 0.04, 0, CurrentSize.Y * 0.04)
		}):Play()
		task.wait(0.1)
		LoadSequenceLogo:Destroy()
		LoadSequenceText:Destroy()
	end

	if WindowConfig.IntroEnabled then
		LoadSequence()
	end
	Loaded = true

	------------------------------------------------------------------ window API
	function Window:Show()
		SetHidden(false)
	end

	function Window:Hide(ShowFloatingButton)
		SetHidden(true, ShowFloatingButton == true)
	end

	function Window:Toggle()
		SetHidden(not UIHidden, false)
	end

	function Window:IsVisible()
		return not UIHidden
	end

	-- Minimize = hide the window (shows the floating button if enabled)
	function Window:Minimize(State)
		if State == nil then
			State = not UIHidden
		end
		if State then
			DoMinimize()
		else
			SetHidden(false)
		end
	end

	-- Compact = switch between the full window and the small bar
	function Window:Compact(State)
		if State == nil then
			State = not Compact
		end
		SetCompact(State)
	end

	function Window:IsCompact()
		return Compact
	end

	function Window:SetConfirmClose(State)
		WindowConfig.ConfirmClose = State and true or false
	end

	function Window:SetNotifications(State)
		WindowConfig.Notifications = State and true or false
	end

	function Window:Close()
		AskClose()
	end

	function Window:Dialog(Config)
		return Azurion:Dialog(Config)
	end

	function Window:SetSize(Size)
		SetWindowSize(ToVector(Size, CurrentSize), false)
	end

	function Window:GetSize()
		return CurrentSize
	end

	function Window:SetMinSize(Size)
		MinSize = ToVector(Size, MinSize)
		SetWindowSize(CurrentSize, true)
	end

	function Window:SetMaxSize(Size)
		MaxSize = ToVector(Size, MaxSize)
		SetWindowSize(CurrentSize, true)
	end

	function Window:SetResizable(State)
		WindowConfig.Resizable = State and true or false
		ResizeHandle.Visible = WindowConfig.Resizable and not Compact
	end

	function Window:SetPosition(Position)
		MainWindow.Position = Position
	end

	function Window:SetTitle(Text)
		WindowName.Text = Text
	end

	function Window:SetToggleKey(Key)
		if type(Key) == "string" then
			Key = Enum.KeyCode[Key]
		end
		if Key then
			ToggleKey = Key
		end
	end

	-- Enable / disable the floating button at any time
	function Window:SetFloatingButton(State)
		WindowConfig.FloatingButton = State and true or false
		FloatButton.Visible = UIHidden and HiddenByButton and WindowConfig.FloatingButton
	end

	-- Icon: Lucide name, number, or any Roblox URL (rbxassetid://, rbxthumb://, rbxasset://, ...)
	function Window:SetFloatingButtonIcon(Icon)
		SetFloatIcon(Icon)
	end

	function Window:SetFloatingButtonSize(Size)
		Size = tonumber(Size)
		if Size then
			FloatButton.Size = UDim2.new(0, Size, 0, Size)
		end
	end

	function Window:SetFloatingButtonPosition(Position)
		if typeof(Position) == "UDim2" then
			FloatButton.Position = Position
		end
	end

	function Window:Notify(Config)
		Azurion:MakeNotification(Config)
	end

	function Window:Destroy()
		Azurion:Destroy()
	end

	local TabFolders = setmetatable({}, {__mode = "k"})

	--------------------------------------------------------------- elements
	local function GetElements(ItemParent, Scope)
		local ElementFunction = {}

		-- Functions shared by all elements
		local function AddCommon(Object, Frame, NameLabel, Config)
			function Object:SetName(Text)
				if NameLabel then
					NameLabel.Text = tostring(Text)
				end
			end
			function Object:SetCallback(Function)
				Config.Callback = Function or function() end
			end
			function Object:SetVisible(State)
				Frame.Visible = State and true or false
			end
			function Object:GetFrame()
				return Frame
			end
			function Object:Destroy()
				if Config.Flag and Azurion.Flags[Config.Flag] == Object then
					Azurion.Flags[Config.Flag] = nil
				end
				Frame:Destroy()
			end
			return Object
		end

		-- Makes the element part of "Save all functions". Scope = nil (menus) or Ignore = true opt out.
	local function Register(Object, Config)
		if not Scope or Config.Ignore then
			return
		end
		local Base = Config.Flag or (Scope .. "/" .. Config.Name)
		local Key, Index = Base, 1
		while Azurion.Registry[Key] do
			Index = Index + 1
			Key = Base .. "#" .. Index
		end
		Object.Key = Key
		Azurion.Registry[Key] = Object
		table.insert(Azurion.RegistryOrder, Key)
	end

	local function HoverEffects(Click, Frame)
			AddConnection(Click.MouseEnter, function()
				TweenService:Create(Frame, TweenInfo.new(0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {BackgroundColor3 = Shade(CurrentTheme().Second, 3)}):Play()
			end)
			AddConnection(Click.MouseLeave, function()
				TweenService:Create(Frame, TweenInfo.new(0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {BackgroundColor3 = CurrentTheme().Second}):Play()
			end)
			AddConnection(Click.MouseButton1Up, function()
				TweenService:Create(Frame, TweenInfo.new(0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {BackgroundColor3 = Shade(CurrentTheme().Second, 3)}):Play()
			end)
			AddConnection(Click.MouseButton1Down, function()
				TweenService:Create(Frame, TweenInfo.new(0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {BackgroundColor3 = Shade(CurrentTheme().Second, 6)}):Play()
			end)
		end

		---------------------------------------------------------- Label
		function ElementFunction:AddLabel(Text)
			local LabelFrame = AddThemeObject(SetChildren(SetProps(MakeElement("RoundFrame", Color3.fromRGB(255, 255, 255), 0, 5), {
				Size = UDim2.new(1, 0, 0, 30),
				BackgroundTransparency = 0.7,
				Parent = ItemParent
			}), {
				AddThemeObject(SetProps(MakeElement("Label", Text, 15), {
					Size = UDim2.new(1, -12, 1, 0),
					Position = UDim2.new(0, 12, 0, 0),
					Font = Enum.Font.GothamBold,
					Name = "Content"
				}), "Text"),
				AddThemeObject(MakeElement("Stroke"), "Stroke")
			}), "Second")

			local LabelFunction = {}
			function LabelFunction:Set(ToChange)
				LabelFrame.Content.Text = ToChange
			end
			return AddCommon(LabelFunction, LabelFrame, LabelFrame.Content, {})
		end

		---------------------------------------------------------- Divider
		function ElementFunction:AddDivider()
			local DividerFrame = SetProps(MakeElement("TFrame"), {
				Size = UDim2.new(1, 0, 0, 8),
				Parent = ItemParent
			})
			AddThemeObject(SetProps(MakeElement("Frame"), {
				Size = UDim2.new(1, 0, 0, 1),
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 0, 0.5, 0),
				Parent = DividerFrame
			}), "Stroke")
			return AddCommon({}, DividerFrame, nil, {})
		end

		---------------------------------------------------------- Paragraph
		function ElementFunction:AddParagraph(Text, Content)
			Text = Text or "Text"
			Content = Content or "Content"

			local ParagraphFrame = AddThemeObject(SetChildren(SetProps(MakeElement("RoundFrame", Color3.fromRGB(255, 255, 255), 0, 5), {
				Size = UDim2.new(1, 0, 0, 30),
				BackgroundTransparency = 0.7,
				Parent = ItemParent
			}), {
				AddThemeObject(SetProps(MakeElement("Label", Text, 15), {
					Size = UDim2.new(1, -12, 0, 14),
					Position = UDim2.new(0, 12, 0, 10),
					Font = Enum.Font.GothamBold,
					Name = "Title"
				}), "Text"),
				AddThemeObject(SetProps(MakeElement("Label", "", 13), {
					Size = UDim2.new(1, -24, 0, 0),
					Position = UDim2.new(0, 12, 0, 26),
					Font = Enum.Font.GothamSemibold,
					Name = "Content",
					TextWrapped = true
				}), "TextDark"),
				AddThemeObject(MakeElement("Stroke"), "Stroke")
			}), "Second")

			AddConnection(ParagraphFrame.Content:GetPropertyChangedSignal("Text"), function()
				ParagraphFrame.Content.Size = UDim2.new(1, -24, 0, ParagraphFrame.Content.TextBounds.Y)
				ParagraphFrame.Size = UDim2.new(1, 0, 0, ParagraphFrame.Content.TextBounds.Y + 35)
			end)

			ParagraphFrame.Content.Text = Content

			local ParagraphFunction = {}
			function ParagraphFunction:Set(ToChange)
				ParagraphFrame.Content.Text = ToChange
			end
			function ParagraphFunction:SetTitle(ToChange)
				ParagraphFrame.Title.Text = ToChange
			end
			return AddCommon(ParagraphFunction, ParagraphFrame, ParagraphFrame.Title, {})
		end

		---------------------------------------------------------- Button
		function ElementFunction:AddButton(ButtonConfig)
			ButtonConfig = ButtonConfig or {}
			ButtonConfig.Name = ButtonConfig.Name or "Button"
			ButtonConfig.Callback = ButtonConfig.Callback or function() end
			if ButtonConfig.Icon == nil then
				ButtonConfig.Icon = "mouse-pointer-click"
			end

			local Button = {}

			local Click = SetProps(MakeElement("Button"), {
				Size = UDim2.new(1, 0, 1, 0)
			})

			local ButtonIcon = AddThemeObject(SetProps(MakeElement("Image", ButtonConfig.Icon), {
				Size = UDim2.new(0, 20, 0, 20),
				Position = UDim2.new(1, -30, 0, 7),
				Name = "Icon"
			}), "TextDark")

			local ButtonFrame = AddThemeObject(SetChildren(SetProps(MakeElement("RoundFrame", Color3.fromRGB(255, 255, 255), 0, 5), {
				Size = UDim2.new(1, 0, 0, 33),
				Parent = ItemParent
			}), {
				AddThemeObject(SetProps(MakeElement("Label", ButtonConfig.Name, 15), {
					Size = UDim2.new(1, -12, 1, 0),
					Position = UDim2.new(0, 12, 0, 0),
					Font = Enum.Font.GothamBold,
					Name = "Content"
				}), "Text"),
				ButtonIcon,
				AddThemeObject(MakeElement("Stroke"), "Stroke"),
				Click
			}), "Second")

			HoverEffects(Click, ButtonFrame)

			AddConnection(Click.MouseButton1Up, function()
				task.spawn(function()
					ButtonConfig.Callback()
				end)
			end)

			function Button:Set(ButtonText)
				ButtonFrame.Content.Text = ButtonText
			end
			function Button:SetIcon(Icon)
				ApplyIcon(ButtonIcon, Icon)
				ButtonIcon.Visible = Icon ~= false and Icon ~= nil and Icon ~= ""
			end
			function Button:Click()
				task.spawn(function()
					ButtonConfig.Callback()
				end)
			end

			Button:SetIcon(ButtonConfig.Icon)
			return AddCommon(Button, ButtonFrame, ButtonFrame.Content, ButtonConfig)
		end

		---------------------------------------------------------- Toggle
		function ElementFunction:AddToggle(ToggleConfig)
			ToggleConfig = ToggleConfig or {}
			ToggleConfig.Name = ToggleConfig.Name or "Toggle"
			ToggleConfig.Default = ToggleConfig.Default or false
			ToggleConfig.Callback = ToggleConfig.Callback or function() end
			ToggleConfig.Color = ToggleConfig.Color or Color3.fromRGB(9, 99, 195)
			ToggleConfig.Flag = ToggleConfig.Flag or nil
			ToggleConfig.Save = ToggleConfig.Save or false

			local Toggle = {Value = ToggleConfig.Default, Save = ToggleConfig.Save, Type = "Toggle"}

			local Click = SetProps(MakeElement("Button"), {
				Size = UDim2.new(1, 0, 1, 0)
			})

			local ToggleBox = SetChildren(SetProps(MakeElement("RoundFrame", ToggleConfig.Color, 0, 4), {
				Size = UDim2.new(0, 24, 0, 24),
				Position = UDim2.new(1, -24, 0.5, 0),
				AnchorPoint = Vector2.new(0.5, 0.5)
			}), {
				SetProps(MakeElement("Stroke"), {
					Color = ToggleConfig.Color,
					Name = "Stroke",
					Transparency = 0.5
				}),
				SetProps(MakeElement("Image", "check"), {
					Size = UDim2.new(0, 20, 0, 20),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new(0.5, 0, 0.5, 0),
					ImageColor3 = Color3.fromRGB(255, 255, 255),
					Name = "Ico"
				}),
			})

			local ToggleFrame = AddThemeObject(SetChildren(SetProps(MakeElement("RoundFrame", Color3.fromRGB(255, 255, 255), 0, 5), {
				Size = UDim2.new(1, 0, 0, 38),
				Parent = ItemParent
			}), {
				AddThemeObject(SetProps(MakeElement("Label", ToggleConfig.Name, 15), {
					Size = UDim2.new(1, -12, 1, 0),
					Position = UDim2.new(0, 12, 0, 0),
					Font = Enum.Font.GothamBold,
					Name = "Content"
				}), "Text"),
				AddThemeObject(MakeElement("Stroke"), "Stroke"),
				ToggleBox,
				Click
			}), "Second")

			function Toggle:Set(Value)
				Toggle.Value = Value
				TweenService:Create(ToggleBox, TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {BackgroundColor3 = Toggle.Value and ToggleConfig.Color or CurrentTheme().Divider}):Play()
				TweenService:Create(ToggleBox.Stroke, TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {Color = Toggle.Value and ToggleConfig.Color or CurrentTheme().Stroke}):Play()
				TweenService:Create(ToggleBox.Ico, TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {ImageTransparency = Toggle.Value and 0 or 1, Size = Toggle.Value and UDim2.new(0, 20, 0, 20) or UDim2.new(0, 8, 0, 8)}):Play()
				ToggleConfig.Callback(Toggle.Value)
			end

			function Toggle:Toggle()
				Toggle:Set(not Toggle.Value)
			end

			function Toggle:SetColor(Color)
				ToggleConfig.Color = Color
				Toggle:Set(Toggle.Value)
			end

			Toggle:Set(Toggle.Value)

			HoverEffects(Click, ToggleFrame)
			AddConnection(Click.MouseButton1Up, function()
				Toggle:Set(not Toggle.Value)
				Changed()
			end)

			if ToggleConfig.Flag then
				Azurion.Flags[ToggleConfig.Flag] = Toggle
			end
			Register(Toggle, ToggleConfig)
			return AddCommon(Toggle, ToggleFrame, ToggleFrame.Content, ToggleConfig)
		end

		---------------------------------------------------------- Slider
		function ElementFunction:AddSlider(SliderConfig)
			SliderConfig = SliderConfig or {}
			SliderConfig.Name = SliderConfig.Name or "Slider"
			SliderConfig.Min = SliderConfig.Min or 0
			SliderConfig.Max = SliderConfig.Max or 100
			SliderConfig.Increment = SliderConfig.Increment or 1
			SliderConfig.Default = SliderConfig.Default or 50
			SliderConfig.Callback = SliderConfig.Callback or function() end
			SliderConfig.ValueName = SliderConfig.ValueName or ""
			SliderConfig.Color = SliderConfig.Color or Color3.fromRGB(9, 149, 98)
			SliderConfig.Flag = SliderConfig.Flag or nil
			SliderConfig.Save = SliderConfig.Save or false

			local Slider = {Value = SliderConfig.Default, Save = SliderConfig.Save, Type = "Slider"}

			local SliderDrag = SetChildren(SetProps(MakeElement("RoundFrame", SliderConfig.Color, 0, 5), {
				Size = UDim2.new(0, 0, 1, 0),
				BackgroundTransparency = 0.3,
				ClipsDescendants = true
			}), {
				AddThemeObject(SetProps(MakeElement("Label", "value", 13), {
					Size = UDim2.new(1, -12, 0, 14),
					Position = UDim2.new(0, 12, 0, 6),
					Font = Enum.Font.GothamBold,
					Name = "Value",
					TextTransparency = 0
				}), "Text")
			})

			local SliderBar = SetChildren(SetProps(MakeElement("RoundFrame", SliderConfig.Color, 0, 5), {
				Size = UDim2.new(1, -24, 0, 26),
				Position = UDim2.new(0, 12, 0, 30),
				BackgroundTransparency = 0.9
			}), {
				SetProps(MakeElement("Stroke"), {
					Color = SliderConfig.Color
				}),
				AddThemeObject(SetProps(MakeElement("Label", "value", 13), {
					Size = UDim2.new(1, -12, 0, 14),
					Position = UDim2.new(0, 12, 0, 6),
					Font = Enum.Font.GothamBold,
					Name = "Value",
					TextTransparency = 0.8
				}), "Text"),
				SliderDrag
			})

			local SliderFrame = AddThemeObject(SetChildren(SetProps(MakeElement("RoundFrame", Color3.fromRGB(255, 255, 255), 0, 4), {
				Size = UDim2.new(1, 0, 0, 65),
				Parent = ItemParent
			}), {
				AddThemeObject(SetProps(MakeElement("Label", SliderConfig.Name, 15), {
					Size = UDim2.new(1, -12, 0, 14),
					Position = UDim2.new(0, 12, 0, 10),
					Font = Enum.Font.GothamBold,
					Name = "Content"
				}), "Text"),
				AddThemeObject(MakeElement("Stroke"), "Stroke"),
				SliderBar
			}), "Second")

			local function FromPointer(PointerX)
				local Scale = math.clamp((PointerX - SliderBar.AbsolutePosition.X) / SliderBar.AbsoluteSize.X, 0, 1)
				Slider:Set(SliderConfig.Min + ((SliderConfig.Max - SliderConfig.Min) * Scale))
			end

			MakePointerDrag(SliderBar, {
				Begin = function(StartPos)
					FromPointer(StartPos.X)
				end,
				Move = function(_, Current)
					FromPointer(Current.X)
				end,
				End = function()
					Changed()
				end
			})

			function Slider:Set(Value)
				self.Value = math.clamp(RoundTo(Value, SliderConfig.Increment), SliderConfig.Min, SliderConfig.Max)
				local Range = SliderConfig.Max - SliderConfig.Min
				local Scale = Range == 0 and 0 or (self.Value - SliderConfig.Min) / Range
				TweenService:Create(SliderDrag, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Size = UDim2.fromScale(Scale, 1)}):Play()
				SliderBar.Value.Text = tostring(self.Value) .. " " .. SliderConfig.ValueName
				SliderDrag.Value.Text = tostring(self.Value) .. " " .. SliderConfig.ValueName
				SliderConfig.Callback(self.Value)
			end

			function Slider:SetRange(Min, Max)
				SliderConfig.Min = Min
				SliderConfig.Max = Max
				Slider:Set(Slider.Value)
			end

			Slider:Set(Slider.Value)
			if SliderConfig.Flag then
				Azurion.Flags[SliderConfig.Flag] = Slider
			end
			Register(Slider, SliderConfig)
			return AddCommon(Slider, SliderFrame, SliderFrame.Content, SliderConfig)
		end

		---------------------------------------------------------- Dropdown
		function ElementFunction:AddDropdown(DropdownConfig)
			DropdownConfig = DropdownConfig or {}
			DropdownConfig.Name = DropdownConfig.Name or "Dropdown"
			DropdownConfig.Options = DropdownConfig.Options or {}
			DropdownConfig.Default = DropdownConfig.Default or ""
			DropdownConfig.Callback = DropdownConfig.Callback or function() end
			DropdownConfig.Flag = DropdownConfig.Flag or nil
			DropdownConfig.Save = DropdownConfig.Save or false

			local Dropdown = {Value = DropdownConfig.Default, Options = DropdownConfig.Options, Buttons = {}, Toggled = false, Type = "Dropdown", Save = DropdownConfig.Save}
			local MaxElements = 5

			if not table.find(Dropdown.Options, Dropdown.Value) then
				Dropdown.Value = "..."
			end

			local DropdownList = MakeElement("List")

			local DropdownContainer = AddThemeObject(SetProps(SetChildren(MakeElement("ScrollFrame", Color3.fromRGB(40, 40, 40), 4), {
				DropdownList
			}), {
				Parent = ItemParent,
				Position = UDim2.new(0, 0, 0, 38),
				Size = UDim2.new(1, 0, 1, -38),
				ClipsDescendants = true
			}), "Divider")

			local Click = SetProps(MakeElement("Button"), {
				Size = UDim2.new(1, 0, 1, 0)
			})

			local DropdownFrame = AddThemeObject(SetChildren(SetProps(MakeElement("RoundFrame", Color3.fromRGB(255, 255, 255), 0, 5), {
				Size = UDim2.new(1, 0, 0, 38),
				Parent = ItemParent,
				ClipsDescendants = true
			}), {
				DropdownContainer,
				SetProps(SetChildren(MakeElement("TFrame"), {
					AddThemeObject(SetProps(MakeElement("Label", DropdownConfig.Name, 15), {
						Size = UDim2.new(1, -12, 1, 0),
						Position = UDim2.new(0, 12, 0, 0),
						Font = Enum.Font.GothamBold,
						Name = "Content"
					}), "Text"),
					AddThemeObject(SetProps(MakeElement("Image", "chevron-down"), {
						Size = UDim2.new(0, 20, 0, 20),
						AnchorPoint = Vector2.new(0, 0.5),
						Position = UDim2.new(1, -30, 0.5, 0),
						Name = "Ico"
					}), "TextDark"),
					AddThemeObject(SetProps(MakeElement("Label", "Selecionado", 13), {
						Size = UDim2.new(1, -40, 1, 0),
						Font = Enum.Font.Gotham,
						Name = "Selected",
						TextXAlignment = Enum.TextXAlignment.Right
					}), "TextDark"),
					AddThemeObject(SetProps(MakeElement("Frame"), {
						Size = UDim2.new(1, 0, 0, 1),
						Position = UDim2.new(0, 0, 1, -1),
						Name = "Line",
						Visible = false
					}), "Stroke"),
					Click
				}), {
					Size = UDim2.new(1, 0, 0, 38),
					ClipsDescendants = true,
					Name = "F"
				}),
				AddThemeObject(MakeElement("Stroke"), "Stroke"),
				MakeElement("Corner")
			}), "Second")

			AddConnection(DropdownList:GetPropertyChangedSignal("AbsoluteContentSize"), function()
				DropdownContainer.CanvasSize = UDim2.new(0, 0, 0, DropdownList.AbsoluteContentSize.Y)
			end)

			local function AddOptions(Options)
				for _, Option in pairs(Options) do
					local OptionBtn = AddThemeObject(SetProps(SetChildren(MakeElement("Button"), {
						MakeElement("Corner", 0, 6),
						AddThemeObject(SetProps(MakeElement("Label", Option, 13, 0.4), {
							Position = UDim2.new(0, 8, 0, 0),
							Size = UDim2.new(1, -8, 1, 0),
							Name = "Title"
						}), "Text")
					}), {
						Parent = DropdownContainer,
						Size = UDim2.new(1, 0, 0, 28),
						BackgroundTransparency = 1,
						ClipsDescendants = true
					}), "Divider")

					AddConnection(OptionBtn.MouseButton1Click, function()
						Dropdown:Set(Option)
						Changed()
					end)

					Dropdown.Buttons[Option] = OptionBtn
				end
			end

			local function ResetButtons()
				for _, v in pairs(Dropdown.Buttons) do
					TweenService:Create(v, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {BackgroundTransparency = 1}):Play()
					TweenService:Create(v.Title, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {TextTransparency = 0.4}):Play()
				end
			end

			function Dropdown:Refresh(Options, Delete)
				Options = Options or {}
				local Copy = {}
				for i, v in ipairs(Options) do
					Copy[i] = v
				end
				if Delete then
					for _, v in pairs(Dropdown.Buttons) do
						v:Destroy()
					end
					Dropdown.Buttons = {}
					Dropdown.Options = {}
				end
				for _, v in ipairs(Copy) do
					table.insert(Dropdown.Options, v)
				end
				AddOptions(Copy)
			end

			function Dropdown:Set(Value)
				if not table.find(Dropdown.Options, Value) then
					Dropdown.Value = "..."
					DropdownFrame.F.Selected.Text = Dropdown.Value
					ResetButtons()
					return
				end

				Dropdown.Value = Value
				DropdownFrame.F.Selected.Text = Dropdown.Value

				ResetButtons()
				TweenService:Create(Dropdown.Buttons[Value], TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {BackgroundTransparency = 0}):Play()
				TweenService:Create(Dropdown.Buttons[Value].Title, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {TextTransparency = 0}):Play()
				return DropdownConfig.Callback(Dropdown.Value)
			end

			function Dropdown:Get()
				return Dropdown.Value
			end

			AddConnection(Click.MouseButton1Click, function()
				Dropdown.Toggled = not Dropdown.Toggled
				DropdownFrame.F.Line.Visible = Dropdown.Toggled
				TweenService:Create(DropdownFrame.F.Ico, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Rotation = Dropdown.Toggled and 180 or 0}):Play()
				if #Dropdown.Options > MaxElements then
					TweenService:Create(DropdownFrame, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Size = Dropdown.Toggled and UDim2.new(1, 0, 0, 38 + (MaxElements * 28)) or UDim2.new(1, 0, 0, 38)}):Play()
				else
					TweenService:Create(DropdownFrame, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Size = Dropdown.Toggled and UDim2.new(1, 0, 0, DropdownList.AbsoluteContentSize.Y + 38) or UDim2.new(1, 0, 0, 38)}):Play()
				end
			end)

			local InitialOptions = Dropdown.Options
			Dropdown.Options = {}
			Dropdown:Refresh(InitialOptions, false)
			Dropdown:Set(Dropdown.Value)
			if DropdownConfig.Flag then
				Azurion.Flags[DropdownConfig.Flag] = Dropdown
			end
			Register(Dropdown, DropdownConfig)
			return AddCommon(Dropdown, DropdownFrame, DropdownFrame.F.Content, DropdownConfig)
		end

		---------------------------------------------------------- Bind
		function ElementFunction:AddBind(BindConfig)
			BindConfig = BindConfig or {}
			BindConfig.Name = BindConfig.Name or "Keybind"
			BindConfig.Default = BindConfig.Default or Enum.KeyCode.Unknown
			BindConfig.Hold = BindConfig.Hold or false
			BindConfig.Callback = BindConfig.Callback or function() end
			BindConfig.Flag = BindConfig.Flag or nil
			BindConfig.Save = BindConfig.Save or false

			local Bind = {Value = nil, Binding = false, Type = "Bind", Save = BindConfig.Save}
			local Holding = false

			local Click = SetProps(MakeElement("Button"), {
				Size = UDim2.new(1, 0, 1, 0)
			})

			local BindBox = AddThemeObject(SetChildren(SetProps(MakeElement("RoundFrame", Color3.fromRGB(255, 255, 255), 0, 4), {
				Size = UDim2.new(0, 24, 0, 24),
				Position = UDim2.new(1, -12, 0.5, 0),
				AnchorPoint = Vector2.new(1, 0.5)
			}), {
				AddThemeObject(MakeElement("Stroke"), "Stroke"),
				AddThemeObject(SetProps(MakeElement("Label", BindConfig.Name, 14), {
					Size = UDim2.new(1, 0, 1, 0),
					Font = Enum.Font.GothamBold,
					TextXAlignment = Enum.TextXAlignment.Center,
					Name = "Value"
				}), "Text")
			}), "Main")

			local BindFrame = AddThemeObject(SetChildren(SetProps(MakeElement("RoundFrame", Color3.fromRGB(255, 255, 255), 0, 5), {
				Size = UDim2.new(1, 0, 0, 38),
				Parent = ItemParent
			}), {
				AddThemeObject(SetProps(MakeElement("Label", BindConfig.Name, 15), {
					Size = UDim2.new(1, -12, 1, 0),
					Position = UDim2.new(0, 12, 0, 0),
					Font = Enum.Font.GothamBold,
					Name = "Content"
				}), "Text"),
				AddThemeObject(MakeElement("Stroke"), "Stroke"),
				BindBox,
				Click
			}), "Second")

			AddConnection(BindBox.Value:GetPropertyChangedSignal("Text"), function()
				TweenService:Create(BindBox, TweenInfo.new(0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {Size = UDim2.new(0, BindBox.Value.TextBounds.X + 16, 0, 24)}):Play()
			end)

			AddConnection(Click.InputEnded, function(Input)
				if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
					if Bind.Binding then return end
					Bind.Binding = true
					BindBox.Value.Text = ""
				end
			end)

			AddConnection(UserInputService.InputBegan, function(Input)
				if UserInputService:GetFocusedTextBox() then return end
				if (Input.KeyCode.Name == Bind.Value or Input.UserInputType.Name == Bind.Value) and not Bind.Binding then
					if BindConfig.Hold then
						Holding = true
						BindConfig.Callback(Holding)
					else
						BindConfig.Callback()
					end
				elseif Bind.Binding then
					local Key
					pcall(function()
						if not CheckKey(BlacklistedKeys, Input.KeyCode) then
							Key = Input.KeyCode
						end
					end)
					pcall(function()
						if CheckKey(WhitelistedMouse, Input.UserInputType) and not Key then
							Key = Input.UserInputType
						end
					end)
					Key = Key or Bind.Value
					Bind:Set(Key)
					Changed()
				end
			end)

			AddConnection(UserInputService.InputEnded, function(Input)
				if Input.KeyCode.Name == Bind.Value or Input.UserInputType.Name == Bind.Value then
					if BindConfig.Hold and Holding then
						Holding = false
						BindConfig.Callback(Holding)
					end
				end
			end)

			HoverEffects(Click, BindFrame)

			function Bind:Set(Key)
				Bind.Binding = false
				Bind.Value = Key or Bind.Value
				Bind.Value = Bind.Value.Name or Bind.Value
				BindBox.Value.Text = Bind.Value
				if BindConfig.Changed then
					BindConfig.Changed(Bind.Value)
				end
			end

			Bind:Set(BindConfig.Default)
			if BindConfig.Flag then
				Azurion.Flags[BindConfig.Flag] = Bind
			end
			Register(Bind, BindConfig)
			return AddCommon(Bind, BindFrame, BindFrame.Content, BindConfig)
		end

		---------------------------------------------------------- Textbox
		function ElementFunction:AddTextbox(TextboxConfig)
			TextboxConfig = TextboxConfig or {}
			TextboxConfig.Name = TextboxConfig.Name or "Textbox"
			TextboxConfig.Default = TextboxConfig.Default or ""
			TextboxConfig.Placeholder = TextboxConfig.Placeholder or "Type here..."
			TextboxConfig.TextDisappear = TextboxConfig.TextDisappear or false
			TextboxConfig.Callback = TextboxConfig.Callback or function() end
			TextboxConfig.Flag = TextboxConfig.Flag or nil
			TextboxConfig.Save = TextboxConfig.Save or false

			local Textbox = {Value = TextboxConfig.Default, Save = TextboxConfig.Save, Type = "Textbox"}

			local Click = SetProps(MakeElement("Button"), {
				Size = UDim2.new(1, 0, 1, 0)
			})

			local TextboxActual = AddThemeObject(Create("TextBox", {
				Size = UDim2.new(1, 0, 1, 0),
				BackgroundTransparency = 1,
				TextColor3 = Color3.fromRGB(255, 255, 255),
				PlaceholderColor3 = Color3.fromRGB(210, 210, 210),
				PlaceholderText = TextboxConfig.Placeholder,
				Font = Enum.Font.GothamSemibold,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextSize = 14,
				ClearTextOnFocus = false
			}), "Text")

			local TextContainer = AddThemeObject(SetChildren(SetProps(MakeElement("RoundFrame", Color3.fromRGB(255, 255, 255), 0, 4), {
				Size = UDim2.new(0, 24, 0, 24),
				Position = UDim2.new(1, -12, 0.5, 0),
				AnchorPoint = Vector2.new(1, 0.5)
			}), {
				AddThemeObject(MakeElement("Stroke"), "Stroke"),
				TextboxActual
			}), "Main")

			local TextboxFrame = AddThemeObject(SetChildren(SetProps(MakeElement("RoundFrame", Color3.fromRGB(255, 255, 255), 0, 5), {
				Size = UDim2.new(1, 0, 0, 38),
				Parent = ItemParent
			}), {
				AddThemeObject(SetProps(MakeElement("Label", TextboxConfig.Name, 15), {
					Size = UDim2.new(1, -12, 1, 0),
					Position = UDim2.new(0, 12, 0, 0),
					Font = Enum.Font.GothamBold,
					Name = "Content"
				}), "Text"),
				AddThemeObject(MakeElement("Stroke"), "Stroke"),
				TextContainer,
				Click
			}), "Second")

			AddConnection(TextboxActual:GetPropertyChangedSignal("Text"), function()
				local Width = math.clamp(TextboxActual.TextBounds.X + 16, 24, 220)
				TweenService:Create(TextContainer, TweenInfo.new(0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {Size = UDim2.new(0, Width, 0, 24)}):Play()
			end)

			AddConnection(TextboxActual.FocusLost, function()
				Textbox.Value = TextboxActual.Text
				TextboxConfig.Callback(TextboxActual.Text)
				Changed()
				if TextboxConfig.TextDisappear then
					TextboxActual.Text = ""
				end
			end)

			function Textbox:Set(Text)
				Textbox.Value = tostring(Text)
				TextboxActual.Text = Textbox.Value
				TextboxConfig.Callback(Textbox.Value)
			end

			function Textbox:Get()
				return TextboxActual.Text
			end

			function Textbox:SetPlaceholder(Text)
				TextboxActual.PlaceholderText = tostring(Text)
			end

			TextboxActual.Text = TextboxConfig.Default

			HoverEffects(Click, TextboxFrame)
			AddConnection(Click.MouseButton1Up, function()
				TextboxActual:CaptureFocus()
			end)

			if TextboxConfig.Flag then
				Azurion.Flags[TextboxConfig.Flag] = Textbox
			end
			Register(Textbox, TextboxConfig)
			return AddCommon(Textbox, TextboxFrame, TextboxFrame.Content, TextboxConfig)
		end

		---------------------------------------------------------- Colorpicker
		function ElementFunction:AddColorpicker(ColorpickerConfig)
			ColorpickerConfig = ColorpickerConfig or {}
			ColorpickerConfig.Name = ColorpickerConfig.Name or "Color picker"
			ColorpickerConfig.Default = ColorpickerConfig.Default or Color3.fromRGB(255, 255, 255)
			ColorpickerConfig.Callback = ColorpickerConfig.Callback or function() end
			ColorpickerConfig.Flag = ColorpickerConfig.Flag or nil
			ColorpickerConfig.Save = ColorpickerConfig.Save or false

			local ColorH, ColorS, ColorV = Color3.toHSV(ColorpickerConfig.Default)
			local Colorpicker = {Value = ColorpickerConfig.Default, Toggled = false, Type = "Colorpicker", Save = ColorpickerConfig.Save}

			local ColorSelection = Create("ImageLabel", {
				Size = UDim2.new(0, 18, 0, 18),
				Position = UDim2.new(ColorS, 0, 1 - ColorV, 0),
				ScaleType = Enum.ScaleType.Fit,
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				ImageColor3 = Color3.fromRGB(255, 255, 255)
			})
			ApplyIcon(ColorSelection, "circle")

			local HueSelection = Create("ImageLabel", {
				Size = UDim2.new(0, 18, 0, 18),
				Position = UDim2.new(0.5, 0, 1 - ColorH, 0),
				ScaleType = Enum.ScaleType.Fit,
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				ImageColor3 = Color3.fromRGB(255, 255, 255)
			})
			ApplyIcon(HueSelection, "circle")

			local Color = Create("ImageLabel", {
				Size = UDim2.new(1, -25, 1, 0),
				Visible = false,
				Image = "rbxassetid://4155801252",
				BackgroundColor3 = Color3.fromHSV(ColorH, 1, 1)
			}, {
				Create("UICorner", {CornerRadius = UDim.new(0, 5)}),
				ColorSelection
			})

			local Hue = Create("Frame", {
				Size = UDim2.new(0, 20, 1, 0),
				Position = UDim2.new(1, -20, 0, 0),
				Visible = false
			}, {
				Create("UIGradient", {Rotation = 270, Color = ColorSequence.new{ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 0, 4)), ColorSequenceKeypoint.new(0.20, Color3.fromRGB(234, 255, 0)), ColorSequenceKeypoint.new(0.40, Color3.fromRGB(21, 255, 0)), ColorSequenceKeypoint.new(0.60, Color3.fromRGB(0, 255, 255)), ColorSequenceKeypoint.new(0.80, Color3.fromRGB(0, 17, 255)), ColorSequenceKeypoint.new(0.90, Color3.fromRGB(255, 0, 251)), ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 0, 4))}}),
				Create("UICorner", {CornerRadius = UDim.new(0, 5)}),
				HueSelection
			})

			local ColorpickerContainer = Create("Frame", {
				Position = UDim2.new(0, 0, 0, 32),
				Size = UDim2.new(1, 0, 1, -32),
				BackgroundTransparency = 1,
				ClipsDescendants = true
			}, {
				Hue,
				Color,
				Create("UIPadding", {
					PaddingLeft = UDim.new(0, 35),
					PaddingRight = UDim.new(0, 35),
					PaddingBottom = UDim.new(0, 10),
					PaddingTop = UDim.new(0, 17)
				})
			})

			local Click = SetProps(MakeElement("Button"), {
				Size = UDim2.new(1, 0, 1, 0)
			})

			local ColorpickerBox = AddThemeObject(SetChildren(SetProps(MakeElement("RoundFrame", Color3.fromRGB(255, 255, 255), 0, 4), {
				Size = UDim2.new(0, 24, 0, 24),
				Position = UDim2.new(1, -12, 0.5, 0),
				AnchorPoint = Vector2.new(1, 0.5)
			}), {
				AddThemeObject(MakeElement("Stroke"), "Stroke")
			}), "Main")

			local ColorpickerFrame = AddThemeObject(SetChildren(SetProps(MakeElement("RoundFrame", Color3.fromRGB(255, 255, 255), 0, 5), {
				Size = UDim2.new(1, 0, 0, 38),
				Parent = ItemParent
			}), {
				SetProps(SetChildren(MakeElement("TFrame"), {
					AddThemeObject(SetProps(MakeElement("Label", ColorpickerConfig.Name, 15), {
						Size = UDim2.new(1, -12, 1, 0),
						Position = UDim2.new(0, 12, 0, 0),
						Font = Enum.Font.GothamBold,
						Name = "Content"
					}), "Text"),
					ColorpickerBox,
					Click,
					AddThemeObject(SetProps(MakeElement("Frame"), {
						Size = UDim2.new(1, 0, 0, 1),
						Position = UDim2.new(0, 0, 1, -1),
						Name = "Line",
						Visible = false
					}), "Stroke"),
				}), {
					Size = UDim2.new(1, 0, 0, 38),
					ClipsDescendants = true,
					Name = "F"
				}),
				ColorpickerContainer,
				AddThemeObject(MakeElement("Stroke"), "Stroke"),
			}), "Second")

			AddConnection(Click.MouseButton1Click, function()
				Colorpicker.Toggled = not Colorpicker.Toggled
				TweenService:Create(ColorpickerFrame, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Size = Colorpicker.Toggled and UDim2.new(1, 0, 0, 148) or UDim2.new(1, 0, 0, 38)}):Play()
				Color.Visible = Colorpicker.Toggled
				Hue.Visible = Colorpicker.Toggled
				ColorpickerFrame.F.Line.Visible = Colorpicker.Toggled
			end)

			local function UpdateColorPicker()
				local NewColor = Color3.fromHSV(ColorH, ColorS, ColorV)
				ColorpickerBox.BackgroundColor3 = NewColor
				Color.BackgroundColor3 = Color3.fromHSV(ColorH, 1, 1)
				Colorpicker.Value = NewColor
				ColorpickerConfig.Callback(NewColor)
			end

			MakePointerDrag(Color, {
				Begin = function(StartPos)
					ColorS = math.clamp((StartPos.X - Color.AbsolutePosition.X) / Color.AbsoluteSize.X, 0, 1)
					ColorV = 1 - math.clamp((StartPos.Y - Color.AbsolutePosition.Y) / Color.AbsoluteSize.Y, 0, 1)
					ColorSelection.Position = UDim2.new(ColorS, 0, 1 - ColorV, 0)
					UpdateColorPicker()
				end,
				Move = function(_, Current)
					ColorS = math.clamp((Current.X - Color.AbsolutePosition.X) / Color.AbsoluteSize.X, 0, 1)
					ColorV = 1 - math.clamp((Current.Y - Color.AbsolutePosition.Y) / Color.AbsoluteSize.Y, 0, 1)
					ColorSelection.Position = UDim2.new(ColorS, 0, 1 - ColorV, 0)
					UpdateColorPicker()
				end,
				End = function()
					Changed()
				end
			})

			MakePointerDrag(Hue, {
				Begin = function(StartPos)
					local HueY = math.clamp((StartPos.Y - Hue.AbsolutePosition.Y) / Hue.AbsoluteSize.Y, 0, 1)
					HueSelection.Position = UDim2.new(0.5, 0, HueY, 0)
					ColorH = 1 - HueY
					UpdateColorPicker()
				end,
				Move = function(_, Current)
					local HueY = math.clamp((Current.Y - Hue.AbsolutePosition.Y) / Hue.AbsoluteSize.Y, 0, 1)
					HueSelection.Position = UDim2.new(0.5, 0, HueY, 0)
					ColorH = 1 - HueY
					UpdateColorPicker()
				end,
				End = function()
					Changed()
				end
			})

			function Colorpicker:Set(Value)
				ColorH, ColorS, ColorV = Color3.toHSV(Value)
				ColorSelection.Position = UDim2.new(ColorS, 0, 1 - ColorV, 0)
				HueSelection.Position = UDim2.new(0.5, 0, 1 - ColorH, 0)
				Color.BackgroundColor3 = Color3.fromHSV(ColorH, 1, 1)
				Colorpicker.Value = Value
				ColorpickerBox.BackgroundColor3 = Value
				ColorpickerConfig.Callback(Value)
			end

			Colorpicker:Set(Colorpicker.Value)
			if ColorpickerConfig.Flag then
				Azurion.Flags[ColorpickerConfig.Flag] = Colorpicker
			end
			Register(Colorpicker, ColorpickerConfig)
			return AddCommon(Colorpicker, ColorpickerFrame, ColorpickerFrame.F.Content, ColorpickerConfig)
		end

	---------------------------------------------------------- Config manager
	--   Mode = "Auto" (default): a "Save all functions" toggle. While on, every change is saved
	--          and everything is applied again on the next execution (in Azurion:Init()).
	--   Mode = "Manual": the user names, saves, loads and deletes configs.
	--          AutoLoad = true (load the last one used) | false (never) | nil (the user chooses)
	--   Folder defaults to the tab's ConfigFolder, then the window's ConfigFolder.
	function ElementFunction:AddConfigManager(ManagerConfig)
		ManagerConfig = ManagerConfig or {}
		local Folder = ManagerConfig.Folder or TabFolders[ItemParent] or WindowConfig.ConfigFolder
		local Prefix = Folder .. "/" .. tostring(game.GameId)
		local Manager = {Folder = Folder}

		local function Notify(Content, Type)
			Toast({Name = "Configs", Content = Content, Type = Type or "Success", Time = 3})
		end

		local function Ready()
			if not CanUseFiles then
				Notify("Your executor has no file functions (writefile/readfile).", "Error")
			end
			return CanUseFiles
		end

		if (ManagerConfig.Mode or "Auto") == "Auto" then
			local Path = Prefix .. "_all.json"
			local File = ReadJson(Path)
			local Enabled = ManagerConfig.Default == true
			if File and File.Enabled ~= nil then
				Enabled = File.Enabled
			end
			-- Until Init applies the file, nothing may overwrite it
			local Applied = File == nil or Azurion.Initialized

			function Manager:Save()
				if not Ready() then
					return false
				end
				return WriteJson(Folder, Path, {Enabled = Enabled, Data = Snapshot()})
			end
			function Manager:Load()
				local Current = ReadJson(Path)
				if Current and type(Current.Data) == "table" then
					Apply(Current.Data)
					return true
				end
				return false
			end
			function Manager.OnChanged()
				if Enabled and Applied then
					Manager:Save()
				end
			end
			function Manager.OnInit()
				if Enabled then
					Manager:Load()
				end
				Applied = true
			end

			local UserReady = false
			Manager.Toggle = self:AddToggle({
				Name = ManagerConfig.Name or "Save all functions",
				Default = Enabled,
				Ignore = true,
				Callback = function(Value)
					Enabled = Value
					if UserReady then
						Applied = true
						if Manager:Save() then
							Notify(Value and ("Saving everything in " .. Folder) or "Automatic saving turned off.")
						end
					end
				end
			})
			UserReady = true
		else
			local IndexPath = Prefix .. "_index.json"
			local Index = ReadJson(IndexPath) or {}
			Index.List = Index.List or {}

			local function ConfigPath(Name)
				return Prefix .. "_cfg_" .. Name .. ".json"
			end
			local function Clean(Name)
				return (string.match((string.gsub(tostring(Name or ""), "[^%w%-_ ]", "")), "^%s*(.-)%s*$"))
			end
			local function SaveIndex()
				return WriteJson(Folder, IndexPath, Index)
			end

			local NameBox, List
			local Selected = Index.Last

			local function RefreshList()
				List:Refresh(Index.List, true)
				List:Set(Selected or "...")
			end

			function Manager:List()
				return table.clone(Index.List)
			end
			function Manager:Save(Name)
				Name = Clean(Name)
				if Name == "" or not Ready() then
					return false
				end
				if not WriteJson(Folder, ConfigPath(Name), Snapshot()) then
					return false
				end
				if not table.find(Index.List, Name) then
					table.insert(Index.List, Name)
				end
				Index.Last, Selected = Name, Name
				SaveIndex()
				RefreshList()
				return true
			end
			function Manager:Load(Name)
				Name = Clean(Name)
				local Data = Name ~= "" and ReadJson(ConfigPath(Name))
				if not Data then
					return false
				end
				Apply(Data)
				Index.Last, Selected = Name, Name
				SaveIndex()
				return true
			end
			function Manager:Delete(Name)
				Name = Clean(Name)
				local Position = table.find(Index.List, Name)
				if not Position or not Ready() then
					return false
				end
				table.remove(Index.List, Position)
				pcall(function()
					if delfile then
						delfile(ConfigPath(Name))
					end
				end)
				if Index.Last == Name then
					Index.Last = nil
				end
				Selected = nil
				SaveIndex()
				RefreshList()
				return true
			end
			function Manager.OnChanged()
			end
			function Manager.OnInit()
				local Auto = ManagerConfig.AutoLoad
				if Auto == nil then
					Auto = Index.AutoLoad == true
				end
				if Auto and Index.Last then
					Manager:Load(Index.Last)
				end
			end

			NameBox = self:AddTextbox({Name = "Config name", Placeholder = "name", Ignore = true})
			List = self:AddDropdown({
				Name = "Saved configs",
				Options = table.clone(Index.List),
				Default = Selected,
				Ignore = true,
				Callback = function(Value)
					Selected = Value
				end
			})
			self:AddButton({Name = "Save", Icon = "save", Callback = function()
				local Name = Clean(NameBox:Get())
				if Name == "" then
					Name = Selected or ""
				end
				if Name == "" then
					Notify("Type a name for the config.", "Warning")
				elseif Manager:Save(Name) then
					Notify("Saved \"" .. Name .. "\".")
				end
			end})
			self:AddButton({Name = "Load", Icon = "folder-open", Callback = function()
				if Manager:Load(Selected) then
					Notify("Loaded \"" .. Selected .. "\".")
				else
					Notify("Pick a saved config first.", "Warning")
				end
			end})
			self:AddButton({Name = "Delete", Icon = "trash-2", Callback = function()
				local Name = Selected
				if Manager:Delete(Name) then
					Notify("Deleted \"" .. Name .. "\".")
				else
					Notify("Pick a saved config first.", "Warning")
				end
			end})
			if ManagerConfig.AutoLoad == nil then
				self:AddToggle({
					Name = "Auto load last config",
					Default = Index.AutoLoad == true,
					Ignore = true,
					Callback = function(Value)
						if (Index.AutoLoad == true) ~= Value then
							Index.AutoLoad = Value
							SaveIndex()
						end
					end
				})
			end
		end

		table.insert(Azurion.Managers, Manager)
		-- added after Init: apply right away
		if Azurion.Initialized then
			Manager.OnInit()
		end
		return Manager
	end

	return ElementFunction
end


	------------------------------------------------------------------ settings menu (top bar)
	local SettingsPanel, ToggleBind
	local function CloseSettings()
		if SettingsPanel then
			SettingsPanel.Visible = false
		end
	end

	local UserInfo = WindowStuff.UserInfo
	local function SetUserVisible(State)
		ShowUser = State and true or false
		UserInfo.Visible = ShowUser
		TabHolder.Size = UDim2.new(1, 0, 1, ShowUser and -94 or -44)
	end
	SetUserVisible(ShowUser)

	local function BuildSettings()
		local Ready = false
		-- signal handlers have no guaranteed order: ignore the toggle key right after rebinding it
		local ReboundAt = 0
		local function Store(Key, Value)
			if Ready then
				Saved[Key] = Value
				WriteJson(SettingsFolder, SettingsPath, Saved)
			end
		end

		-- a TextButton so that clicks don't reach what is behind the menu
		SettingsPanel = AddThemeObject(SetProps(MakeElement("Button"), {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -10, 0, 50),
			Size = UDim2.new(0, 260, 1, -58),
			BackgroundTransparency = 0,
			ClipsDescendants = true,
			Visible = false,
			ZIndex = 100,
			Name = "Blocker",
			Parent = MainWindow
		}), "Main")
		Create("UICorner", {CornerRadius = UDim.new(0, 8), Parent = SettingsPanel})
		AddThemeObject(Create("UIStroke", {
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Parent = SettingsPanel
		}), "Stroke")
		MenuPanels[SettingsPanel] = true

		local Scroll = AddThemeObject(SetChildren(SetProps(MakeElement("ScrollFrame", Color3.fromRGB(255, 255, 255), 3), {
			Size = UDim2.new(1, 0, 1, 0),
			Parent = SettingsPanel
		}), {
			MakeElement("List", 0, 6),
			MakeElement("Padding", 8, 8, 8, 8)
		}), "Divider")
		AddConnection(Scroll.UIListLayout:GetPropertyChangedSignal("AbsoluteContentSize"), function()
			Scroll.CanvasSize = UDim2.new(0, 0, 0, Scroll.UIListLayout.AbsoluteContentSize.Y + 16)
		end)

		local Menu = GetElements(Scroll, nil)

		ToggleBind = Menu:AddBind({
			Name = "Minimize key",
			Default = ToggleKey,
			Changed = function(Name)
				if not Ready then
					return
				end
				local Found, Key = pcall(function() return Enum.KeyCode[Name] end)
				if Found and Key then
					ToggleKey = Key
					ReboundAt = os.clock()
					Store("ToggleKey", Name)
				else
					-- mouse buttons can't open the window: keep the previous key
					Ready = false
					ToggleBind:Set(ToggleKey)
					Ready = true
				end
			end
		})

		local Names = {}
		for Name in pairs(Azurion.Themes) do
			table.insert(Names, Name)
		end
		table.sort(Names)
		Menu:AddDropdown({
			Name = "Theme",
			Options = Names,
			Default = Azurion.SelectedTheme,
			Callback = function(Name)
				if Ready then
					Azurion:SetTheme(Name)
					Store("Theme", Name)
				end
			end
		})

		local function Option(Name, Key, Default, Callback)
			Menu:AddToggle({
				Name = Name,
				Default = Default,
				Callback = function(Value)
					if Ready then
						Callback(Value)
						Store(Key, Value)
					end
				end
			})
		end
		Option("Show user", "ShowUser", ShowUser, SetUserVisible)
		Option("Floating button", "FloatingButton", WindowConfig.FloatingButton, function(Value)
			Window:SetFloatingButton(Value)
		end)
		Option("Notifications", "Notifications", WindowConfig.Notifications, function(Value)
			Window:SetNotifications(Value)
		end)
		Option("Confirm on close", "ConfirmClose", WindowConfig.ConfirmClose, function(Value)
			Window:SetConfirmClose(Value)
		end)
		Option("Custom cursor", "CustomCursor", CursorEnabled, function(Value)
			CursorEnabled = Value
		end)
		Menu:AddSlider({
			Name = "Cursor size",
			Min = 50, Max = 150, Increment = 5, ValueName = "%",
			Default = math.floor(CursorScale * 100 + 0.5),
			Callback = function(Value)
				if Ready then
					CursorScale = Value / 100
					Store("CursorSize", Value)
				end
			end
		})
		Ready = true
		WindowConfig.Capturing = function()
			return ToggleBind.Binding or os.clock() - ReboundAt < 0.1
		end

		AddConnection(SettingsBtn.MouseButton1Up, function()
			SettingsPanel.Visible = not SettingsPanel.Visible
		end)

		-- click anywhere outside the menu closes it
		AddConnection(UserInputService.InputBegan, function(Input)
			local Type = Input.UserInputType
			if not SettingsPanel.Visible or (Type ~= Enum.UserInputType.MouseButton1 and Type ~= Enum.UserInputType.Touch) then
				return
			end
			local Point = Vector2.new(Input.Position.X, Input.Position.Y)
			if not Contains(SettingsPanel, Point) and not Contains(SettingsBtn, Point) and not ToggleBind.Binding then
				CloseSettings()
			end
		end)
	end

	WindowConfig.CloseSettings = CloseSettings
	if WindowConfig.SettingsMenu then
		BuildSettings()
	end

	------------------------------------------------------------------ tabs
	local function SelectTab(Entry)
		for _, Other in ipairs(Tabs) do
			Other.Frame.Title.Font = Enum.Font.GothamSemibold
			TweenService:Create(Other.Frame.Ico, TweenInfo.new(0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {ImageTransparency = 0.4}):Play()
			TweenService:Create(Other.Frame.Title, TweenInfo.new(0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {TextTransparency = 0.4}):Play()
			Other.Container.Visible = false
		end
		TweenService:Create(Entry.Frame.Ico, TweenInfo.new(0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {ImageTransparency = 0}):Play()
		TweenService:Create(Entry.Frame.Title, TweenInfo.new(0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {TextTransparency = 0}):Play()
		Entry.Frame.Title.Font = Enum.Font.GothamBlack
		Entry.Container.Visible = true
	end

	function Window:SelectTab(Target)
		for Index, Entry in ipairs(Tabs) do
			if Index == Target or Entry.Name == Target then
				SelectTab(Entry)
				return true
			end
		end
		return false
	end

	function Window:MakeTab(TabConfig)
		TabConfig = TabConfig or {}
		TabConfig.Name = TabConfig.Name or "Tab"
		TabConfig.Icon = TabConfig.Icon or ""
		TabConfig.PremiumOnly = TabConfig.PremiumOnly or TabConfig.Locked or false

		local TabFrame = SetChildren(SetProps(MakeElement("Button"), {
			Size = UDim2.new(1, 0, 0, 30),
			Parent = TabHolder
		}), {
			AddThemeObject(SetProps(MakeElement("Image", TabConfig.Icon), {
				AnchorPoint = Vector2.new(0, 0.5),
				Size = UDim2.new(0, 18, 0, 18),
				Position = UDim2.new(0, 10, 0.5, 0),
				ImageTransparency = 0.4,
				Name = "Ico"
			}), "Text"),
			AddThemeObject(SetProps(MakeElement("Label", TabConfig.Name, 14), {
				Size = UDim2.new(1, -35, 1, 0),
				Position = UDim2.new(0, 35, 0, 0),
				Font = Enum.Font.GothamSemibold,
				TextTransparency = 0.4,
				Name = "Title"
			}), "Text")
		})

		local Container = AddThemeObject(SetChildren(SetProps(MakeElement("ScrollFrame", Color3.fromRGB(255, 255, 255), 5), {
			Size = UDim2.new(1, -150, 1, -50),
			Position = UDim2.new(0, 150, 0, 50),
			Parent = MainWindow,
			Visible = false,
			Name = "ItemContainer"
		}), {
			MakeElement("List", 0, 6),
			MakeElement("Padding", 15, 10, 10, 15)
		}), "Divider")

		AddConnection(Container.UIListLayout:GetPropertyChangedSignal("AbsoluteContentSize"), function()
			Container.CanvasSize = UDim2.new(0, 0, 0, Container.UIListLayout.AbsoluteContentSize.Y + 30)
		end)

		TabFolders[Container] = TabConfig.ConfigFolder

		local Entry = {Name = TabConfig.Name, Frame = TabFrame, Container = Container, Hidden = false}
		table.insert(Tabs, Entry)

		if FirstTab then
			FirstTab = false
			TabFrame.Ico.ImageTransparency = 0
			TabFrame.Title.TextTransparency = 0
			TabFrame.Title.Font = Enum.Font.GothamBlack
			Container.Visible = true
		end

		AddConnection(TabFrame.MouseButton1Click, function()
			SelectTab(Entry)
		end)

		FilterTabs()

		--------------------------------------------------------------- section
		local ElementFunction = {}

		function ElementFunction:AddSection(SectionConfig)
			SectionConfig = SectionConfig or {}
			SectionConfig.Name = SectionConfig.Name or "Section"

			local SectionTitle = AddThemeObject(SetProps(MakeElement("Label", SectionConfig.Name, 14), {
				Size = UDim2.new(1, -12, 0, 16),
				Position = UDim2.new(0, 0, 0, 3),
				Font = Enum.Font.GothamSemibold,
				Name = "Title"
			}), "TextDark")

			local SectionFrame = SetChildren(SetProps(MakeElement("TFrame"), {
				Size = UDim2.new(1, 0, 0, 26),
				Parent = Container
			}), {
				SectionTitle,
				SetChildren(SetProps(MakeElement("TFrame"), {
					AnchorPoint = Vector2.new(0, 0),
					Size = UDim2.new(1, 0, 1, -24),
					Position = UDim2.new(0, 0, 0, 23),
					Name = "Holder"
				}), {
					MakeElement("List", 0, 6)
				}),
			})

			AddConnection(SectionFrame.Holder.UIListLayout:GetPropertyChangedSignal("AbsoluteContentSize"), function()
				SectionFrame.Size = UDim2.new(1, 0, 0, SectionFrame.Holder.UIListLayout.AbsoluteContentSize.Y + 31)
				SectionFrame.Holder.Size = UDim2.new(1, 0, 0, SectionFrame.Holder.UIListLayout.AbsoluteContentSize.Y)
			end)

			TabFolders[SectionFrame.Holder] = TabConfig.ConfigFolder

			local SectionFunction = {}
			for i, v in next, GetElements(SectionFrame.Holder, TabConfig.Name .. "/" .. SectionConfig.Name) do
				SectionFunction[i] = v
			end
			function SectionFunction:SetName(Text)
				SectionTitle.Text = tostring(Text)
			end
			function SectionFunction:SetVisible(State)
				SectionFrame.Visible = State and true or false
			end
			function SectionFunction:Destroy()
				SectionFrame:Destroy()
			end
			return SectionFunction
		end

		for i, v in next, GetElements(Container, TabConfig.Name) do
			ElementFunction[i] = v
		end

		-- Tab functions
		function ElementFunction:SetName(Text)
			Entry.Name = tostring(Text)
			TabFrame.Title.Text = Entry.Name
			FilterTabs()
		end

		function ElementFunction:SetIcon(Icon)
			ApplyIcon(TabFrame.Ico, Icon)
		end

		function ElementFunction:SetVisible(State)
			Entry.Hidden = not State
			FilterTabs()
		end

		function ElementFunction:Select()
			SelectTab(Entry)
		end

		function ElementFunction:Destroy()
			for Index, Other in ipairs(Tabs) do
				if Other == Entry then
					table.remove(Tabs, Index)
					break
				end
			end
			TabFrame:Destroy()
			Container:Destroy()
			FilterTabs()
		end

		if TabConfig.PremiumOnly then
			for i, v in next, ElementFunction do
				if string.sub(i, 1, 3) == "Add" then
					ElementFunction[i] = function() end
				end
			end
			local ListLayout = Container:FindFirstChild("UIListLayout")
			local Padding = Container:FindFirstChild("UIPadding")
			if ListLayout then ListLayout:Destroy() end
			if Padding then Padding:Destroy() end
			SetChildren(SetProps(MakeElement("TFrame"), {
				Size = UDim2.new(1, 0, 1, 0),
				Parent = Container
			}), {
				AddThemeObject(SetProps(MakeElement("Image", "lock"), {
					Size = UDim2.new(0, 18, 0, 18),
					Position = UDim2.new(0, 15, 0, 15),
					ImageTransparency = 0.4
				}), "Text"),
				AddThemeObject(SetProps(MakeElement("Label", TabConfig.LockedTitle or "Access locked", 14), {
					Size = UDim2.new(1, -38, 0, 14),
					Position = UDim2.new(0, 38, 0, 18),
					TextTransparency = 0.4
				}), "Text"),
				AddThemeObject(SetProps(MakeElement("Image", "lock"), {
					Size = UDim2.new(0, 56, 0, 56),
					Position = UDim2.new(0, 84, 0, 110)
				}), "Text"),
				AddThemeObject(SetProps(MakeElement("Label", TabConfig.LockedHeader or "Locked features", 14), {
					Size = UDim2.new(1, -150, 0, 14),
					Position = UDim2.new(0, 150, 0, 112),
					Font = Enum.Font.GothamBold
				}), "Text"),
				AddThemeObject(SetProps(MakeElement("Label", TabConfig.LockedText or "This part of the script is locked for your user.", 12), {
					Size = UDim2.new(1, -200, 0, 14),
					Position = UDim2.new(0, 150, 0, 138),
					TextWrapped = true,
					TextTransparency = 0.4
				}), "Text")
			})
		end

		return ElementFunction
	end

	return Window
end

return Azurion
