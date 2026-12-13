--[[
	Azurion UI  (baseada na Orion Library)

	Principais mudanças em relação à Orion original:
	  • Sem notificação de "UI Library Upgrade" e sem telemetria/analytics externa
	  • Tecla de abrir/fechar = LeftAlt (configurável: ToggleKey)
	  • Botão flutuante ao fechar no X (FloatingButton), arrastável no PC e no celular
	  • Janela arrastável no celular (touch) + redimensionável (Resizable / SetSize)
	  • Cursor-UI com os assets do Roblox (DragDetector Hover/Activated) ao passar/arrastar, movimento instantâneo
	  • Todos os ícones agora são Lucide (mesma fonte de ícones usada pelo Rayfield)
	  • Barra de pesquisa nas abas
	  • Novas funções: SetName / SetCallback / SetIcon / SetVisible / Destroy nos elementos,
	    temas (AddTheme / SetTheme), Window:Toggle/Show/Hide/Minimize/SetSize/SetTitle e mais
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
	Version = "1.0.5",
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
-- Ícones Lucide (mesma fonte do Rayfield, fixada num commit para não mudar sozinha)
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
		warn("[Azurion UI] Falha ao carregar os ícones Lucide: " .. tostring(Result))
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

-- Aplica um ícone (nome Lucide, id numérico ou url/asset) em um ImageLabel/ImageButton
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
	local Data = GetIcon(Icon)
	if Data then
		Object.Image = Data.Image
		Object.ImageRectSize = Data.RectSize
		Object.ImageRectOffset = Data.RectOffset
		return
	end
	if string.find(Icon, "rbxasset", 1, true) or string.find(Icon, "http", 1, true) then
		Object.Image = Icon
		Object.ImageRectOffset = ZeroVector
		Object.ImageRectSize = ZeroVector
		return
	end
	warn("[Azurion UI] Ícone Lucide não encontrado: \"" .. tostring(Icon) .. "\"")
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
-- Cursor de arrastar: uma UI que segue o mouse usando os assets do Roblox
--   DragDetector/HoverCursor.png     -> arrastável (sem arrastar)
--   DragDetector/ActivatedCursor.png -> arrastando
-- Se os assets não existirem nesse cliente, usa ícones Lucide como reserva.
--------------------------------------------------------------------------------
local HOVER_CURSOR = "rbxasset://textures/Cursors/DragDetector/HoverCursor.png"
local ACTIVATED_CURSOR = "rbxasset://textures/Cursors/DragDetector/ActivatedCursor.png"
local CURSOR_SIZE = 32 -- tamanho em pixels (mude com Azurion:SetCursorSize)

local HasMouse = UserInputService.MouseEnabled
local CursorRequests = {}
local CursorActive = false
local PreviousMouseIconEnabled = true
local UseFallbackCursor = false

local CursorGui = Instance.new("ScreenGui")
CursorGui.Name = "AzurionCursor"
CursorGui.ResetOnSpawn = false
CursorGui.IgnoreGuiInset = true
CursorGui.DisplayOrder = 999999
CursorGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ProtectGui(CursorGui)
DestroyOld("AzurionCursor", CursorGui)

local CursorImage = Instance.new("ImageLabel")
CursorImage.Name = "DragCursor"
CursorImage.BackgroundTransparency = 1
CursorImage.Size = UDim2.new(0, CURSOR_SIZE, 0, CURSOR_SIZE)
CursorImage.AnchorPoint = Vector2.new(0.5, 0.5)
CursorImage.ZIndex = 100
CursorImage.Visible = false
CursorImage.Active = false
CursorImage.Parent = CursorGui

function Azurion:SetCursorSize(Size)
	CURSOR_SIZE = Size
	CursorImage.Size = UDim2.new(0, CURSOR_SIZE, 0, CURSOR_SIZE)
end

-- Verifica se os assets do Roblox carregam; senão usa o reserva Lucide
task.spawn(function()
	local Test = Instance.new("ImageLabel")
	Test.Size = UDim2.new(0, 1, 0, 1)
	Test.BackgroundTransparency = 1
	Test.ImageTransparency = 1
	Test.Image = HOVER_CURSOR
	Test.Parent = CursorGui
	local Waited = 0
	while not Test.IsLoaded and Waited < 2 do
		task.wait(0.1)
		Waited = Waited + 0.1
	end
	if not Test.IsLoaded then
		UseFallbackCursor = true
	end
	Test:Destroy()
end)

local function SetCursorVisual(Dragging)
	if UseFallbackCursor then
		ApplyIcon(CursorImage, Dragging and "grab" or "hand")
		CursorImage.ImageColor3 = Color3.fromRGB(255, 255, 255)
	else
		CursorImage.ImageRectOffset = ZeroVector
		CursorImage.ImageRectSize = ZeroVector
		CursorImage.Image = Dragging and ACTIVATED_CURSOR or HOVER_CURSOR
		CursorImage.ImageColor3 = Color3.fromRGB(255, 255, 255)
	end
end

local GuiService = game:GetService("GuiService")
local HoverTargets = {}
local HoverEvents = {}
local DebugCursor = (getgenv and getgenv().AzurionDebug) and true or false

local function RefreshCursor()
	local Wanted = CursorRequests.Drag or CursorRequests.Hover
	if Wanted and HasMouse and Azurion:IsRunning() then
		SetCursorVisual(CursorRequests.Drag and true or false)
		if not CursorActive then
			CursorActive = true
			PreviousMouseIconEnabled = UserInputService.MouseIconEnabled
			UserInputService.MouseIconEnabled = false
			CursorImage.Visible = true
			if DebugCursor then print("[Azurion] cursor ON") end
		end
	elseif CursorActive then
		CursorActive = false
		CursorImage.Visible = false
		UserInputService.MouseIconEnabled = PreviousMouseIconEnabled
		if DebugCursor then print("[Azurion] cursor OFF") end
	end
end

local function IsShown(Object)
	local Current = Object
	while Current and Current ~= Gui do
		if Current:IsA("GuiObject") and not Current.Visible then
			return false
		end
		Current = Current.Parent
	end
	return Current == Gui
end

-- Registra uma área "arrastável": hover detectado por eventos E por checagem de posição
local function BindHoverCursor(Object)
	table.insert(HoverTargets, Object)
	AddConnection(Object.MouseEnter, function()
		HoverEvents[Object] = true
	end)
	AddConnection(Object.MouseLeave, function()
		HoverEvents[Object] = nil
	end)
end

-- Um único loop: acompanha o mouse, detecta hover e posiciona a UI do cursor
if HasMouse then
	AddConnection(RunService.RenderStepped, function()
		local Mouse = UserInputService:GetMouseLocation()
		local Inset = GuiService:GetGuiInset()
		local Local = Mouse - Inset

		local Hovering = false
		for _, Object in ipairs(HoverTargets) do
			if Object.Parent and IsShown(Object) then
				local Pos, Size = Object.AbsolutePosition, Object.AbsoluteSize
				local InsideLocal = Local.X >= Pos.X and Local.X <= Pos.X + Size.X and Local.Y >= Pos.Y and Local.Y <= Pos.Y + Size.Y
				if InsideLocal or HoverEvents[Object] then
					Hovering = true
					break
				end
			end
		end

		local NewHover = Hovering and true or nil
		if CursorRequests.Hover ~= NewHover then
			CursorRequests.Hover = NewHover
			RefreshCursor()
		end

		if CursorActive then
			CursorImage.Position = UDim2.new(0, Mouse.X, 0, Mouse.Y)
		end
	end)
end

Gui.Destroying:Connect(function()
	CursorRequests = {}
	RefreshCursor()
	pcall(function() CursorGui:Destroy() end)
	for _, Connection in next, Azurion.Connections do
		pcall(function() Connection:Disconnect() end)
	end
end)

--------------------------------------------------------------------------------
-- Arrastar/redimensionar (mouse + touch, movimento instantâneo)
--------------------------------------------------------------------------------
-- Callbacks: Begin(StartPos), Move(Delta, CurrentPos), End()
local function MakePointerDrag(Handle, Callbacks)
	local Active = false
	local StartInput, StartPos

	local function Finish()
		if not Active then
			return
		end
		Active = false
		StartInput = nil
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
-- Utilidades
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
			warn("[Azurion UI] Config Loader - não encontrei a flag ", a, b)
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
-- Elementos base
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

-- "Image" aceita nome Lucide, id numérico ou url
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
-- Notificações
--------------------------------------------------------------------------------
local NotificationHolder = SetProps(SetChildren(MakeElement("TFrame"), {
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
		NotificationConfig.Name = NotificationConfig.Name or "Notificação"
		NotificationConfig.Content = NotificationConfig.Content or "Teste"
		NotificationConfig.Time = NotificationConfig.Time or 15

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
-- API global (temas / configs)
--------------------------------------------------------------------------------
function Azurion:Init()
	if Azurion.SaveCfg and CanUseFiles then
		pcall(function()
			if isfile(Azurion.Folder .. "/" .. game.GameId .. ".txt") then
				LoadCfg(readfile(Azurion.Folder .. "/" .. game.GameId .. ".txt"))
				Azurion:MakeNotification({
					Name = "Configuração",
					Content = "Configuração carregada automaticamente para o jogo " .. game.GameId .. ".",
					Type = "Success",
					Time = 5
				})
			end
		end)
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
		warn("[Azurion UI] Tema não existe: " .. tostring(Name))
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
-- Janela
--------------------------------------------------------------------------------
function Azurion:MakeWindow(WindowConfig)
	local FirstTab = true
	local Minimized = false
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
	WindowConfig.SearchPlaceholder = WindowConfig.SearchPlaceholder or "Pesquisar aba..."
	WindowConfig.NoResultsText = WindowConfig.NoResultsText or "Nenhuma aba encontrada"
	if WindowConfig.FloatingButton == nil then
		WindowConfig.FloatingButton = true
	end
	WindowConfig.FloatingButtonIcon = WindowConfig.FloatingButtonIcon or "layout-dashboard"
	if WindowConfig.Resizable == nil then
		WindowConfig.Resizable = true
	end
	if WindowConfig.Draggable == nil then
		WindowConfig.Draggable = true
	end

	-- Tecla para abrir/fechar (padrão: LeftAlt). Aceita Enum.KeyCode ou o nome ("LeftAlt")
	local ToggleKey = WindowConfig.ToggleKey or Enum.KeyCode.LeftAlt
	if type(ToggleKey) == "string" then
		ToggleKey = Enum.KeyCode[ToggleKey] or Enum.KeyCode.LeftAlt
	end

	-- Tamanhos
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
	-- Em telas pequenas (celular) a janela inicial nunca passa do tamanho da tela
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

	-- Barra de pesquisa das abas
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
	local CloseBtn = SetChildren(SetProps(MakeElement("Button"), {
		Size = UDim2.new(0.5, 0, 1, 0),
		Position = UDim2.new(0.5, 0, 0, 0),
		BackgroundTransparency = 1
	}), {
		AddThemeObject(SetProps(MakeElement("Image", "x"), {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, 0),
			Size = UDim2.new(0, 16, 0, 16)
		}), "Text")
	})

	local MinimizeBtn = SetChildren(SetProps(MakeElement("Button"), {
		Size = UDim2.new(0.5, 0, 1, 0),
		BackgroundTransparency = 1
	}), {
		AddThemeObject(SetProps(MakeElement("Image", "minus"), {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, 0),
			Size = UDim2.new(0, 16, 0, 16),
			Name = "Ico"
		}), "Text")
	})

	-- A área de arrastar não cobre os botões (evita cursor "grab" em cima do X)
	local DragPoint = SetProps(MakeElement("TFrame"), {
		Size = UDim2.new(1, -100, 0, 50),
		Active = true,
		Name = "DragPoint"
	})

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
			Position = UDim2.new(0, 0, 1, -50)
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
			AddThemeObject(SetChildren(SetProps(MakeElement("RoundFrame", Color3.fromRGB(255, 255, 255), 0, 7), {
				Size = UDim2.new(0, 70, 0, 30),
				Position = UDim2.new(1, -90, 0, 10)
			}), {
				AddThemeObject(MakeElement("Stroke"), "Stroke"),
				AddThemeObject(SetProps(MakeElement("Frame"), {
					Size = UDim2.new(0, 1, 1, 0),
					Position = UDim2.new(0.5, 0, 0, 0)
				}), "Stroke"),
				CloseBtn,
				MinimizeBtn
			}), "Second"),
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
		if Minimized then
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
			CursorRequests.Drag = true
			RefreshCursor()
		end,
		Move = function(Delta)
			SetWindowSize(Vector2.new(ResizeStart.X + Delta.X, ResizeStart.Y + Delta.Y), true)
		end,
		End = function()
			CursorRequests.Drag = nil
			RefreshCursor()
		end
	})
	BindHoverCursor(ResizeHandle)

	------------------------------------------------------------------ drag da janela
	local DragStartPos, DragStartAbs
	if WindowConfig.Draggable then
		MakePointerDrag(DragPoint, {
			Begin = function()
				DragStartPos = MainWindow.Position
				DragStartAbs = MainWindow.AbsolutePosition
				CursorRequests.Drag = true
				RefreshCursor()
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
			end,
			End = function()
				CursorRequests.Drag = nil
				RefreshCursor()
			end
		})
		BindHoverCursor(DragPoint)
	end

	------------------------------------------------------------------ botão flutuante
	local FloatButton = SetChildren(SetProps(MakeElement("RoundFrame", CurrentTheme().Second, 1, 0), {
		Size = UDim2.new(0, 46, 0, 46),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, 40, 0.5, 0),
		Active = true,
		Visible = false,
		Parent = Gui,
		Name = "FloatingButton"
	}), {
		AddThemeObject(MakeElement("Stroke"), "Stroke"),
		AddThemeObject(SetProps(MakeElement("Image", WindowConfig.FloatingButtonIcon), {
			Size = UDim2.new(0, 24, 0, 24),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, 0),
			Name = "Ico"
		}), "Text")
	})
	AddThemeObject(FloatButton, "Second")

	local function SetHidden(State, FromClose)
		UIHidden = State
		MainWindow.Visible = not State
		if State then
			CursorRequests.Hover = nil
			CursorRequests.Drag = nil
			RefreshCursor()
		end
		FloatButton.Visible = State and FromClose == true and WindowConfig.FloatingButton
	end

	local FloatMoved, FloatStartPos, FloatStartAbs = false, nil, nil
	MakePointerDrag(FloatButton, {
		Begin = function()
			FloatMoved = false
			FloatStartPos = FloatButton.Position
			FloatStartAbs = FloatButton.AbsolutePosition
			CursorRequests.Drag = true
			RefreshCursor()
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
			CursorRequests.Drag = nil
			RefreshCursor()
			if not FloatMoved then
				SetHidden(false)
			end
		end
	})
	BindHoverCursor(FloatButton)

	------------------------------------------------------------------ fechar / abrir / minimizar
	AddConnection(CloseBtn.MouseButton1Up, function()
		SetHidden(true, true)
		local Hint = WindowConfig.FloatingButton and "Toque no botão flutuante ou pressione " or "Pressione "
		Azurion:MakeNotification({
			Name = "Interface oculta",
			Content = Hint .. ToggleKey.Name .. " para reabrir a interface.",
			Type = "Info",
			Time = 5
		})
		WindowConfig.CloseCallback()
	end)

	AddConnection(UserInputService.InputBegan, function(Input)
		if Input.KeyCode == ToggleKey and Loaded and not UserInputService:GetFocusedTextBox() then
			SetHidden(not UIHidden, false)
		end
	end)

	local function SetMinimized(State)
		if State == Minimized then
			return
		end
		Minimized = State
		if Minimized then
			ResizeHandle.Visible = false
			WindowTopBarLine.Visible = false
			ApplyIcon(MinimizeBtn.Ico, "maximize-2")
			TweenService:Create(MainWindow, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {Size = UDim2.new(0, math.max(WindowName.TextBounds.X + 140, 200), 0, 50)}):Play()
			task.delay(0.1, function()
				if Minimized then
					WindowStuff.Visible = false
				end
			end)
		else
			WindowStuff.Visible = true
			WindowTopBarLine.Visible = true
			ApplyIcon(MinimizeBtn.Ico, "minus")
			TweenService:Create(MainWindow, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {Size = UDim2.new(0, CurrentSize.X, 0, CurrentSize.Y)}):Play()
			task.delay(0.35, function()
				if not Minimized then
					ResizeHandle.Visible = WindowConfig.Resizable
				end
			end)
		end
	end

	AddConnection(MinimizeBtn.MouseButton1Up, function()
		SetMinimized(not Minimized)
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

		-- janela "abre" com um pequeno efeito de escala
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

	------------------------------------------------------------------ API da janela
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

	function Window:Minimize(State)
		if State == nil then
			State = not Minimized
		end
		SetMinimized(State)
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
		ResizeHandle.Visible = WindowConfig.Resizable and not Minimized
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

	function Window:SetFloatingButton(State)
		WindowConfig.FloatingButton = State and true or false
		if not WindowConfig.FloatingButton then
			FloatButton.Visible = false
		end
	end

	function Window:SetFloatingButtonIcon(Icon)
		ApplyIcon(FloatButton.Ico, Icon)
	end

	function Window:Notify(Config)
		Azurion:MakeNotification(Config)
	end

	function Window:Destroy()
		Azurion:Destroy()
	end

	------------------------------------------------------------------ abas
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
		TabConfig.Name = TabConfig.Name or "Aba"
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

		--------------------------------------------------------------- elementos
		local function GetElements(ItemParent)
			local ElementFunction = {}

			-- Funções comuns a todos os elementos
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
				Text = Text or "Texto"
				Content = Content or "Conteúdo"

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
				ButtonConfig.Name = ButtonConfig.Name or "Botão"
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
					SaveCfg(game.GameId)
					Toggle:Set(not Toggle.Value)
				end)

				if ToggleConfig.Flag then
					Azurion.Flags[ToggleConfig.Flag] = Toggle
				end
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
						SaveCfg(game.GameId)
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
							SaveCfg(game.GameId)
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
				return AddCommon(Dropdown, DropdownFrame, DropdownFrame.F.Content, DropdownConfig)
			end

			---------------------------------------------------------- Bind
			function ElementFunction:AddBind(BindConfig)
				BindConfig = BindConfig or {}
				BindConfig.Name = BindConfig.Name or "Atalho"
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
						SaveCfg(game.GameId)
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
				end

				Bind:Set(BindConfig.Default)
				if BindConfig.Flag then
					Azurion.Flags[BindConfig.Flag] = Bind
				end
				return AddCommon(Bind, BindFrame, BindFrame.Content, BindConfig)
			end

			---------------------------------------------------------- Textbox
			function ElementFunction:AddTextbox(TextboxConfig)
				TextboxConfig = TextboxConfig or {}
				TextboxConfig.Name = TextboxConfig.Name or "Caixa de texto"
				TextboxConfig.Default = TextboxConfig.Default or ""
				TextboxConfig.Placeholder = TextboxConfig.Placeholder or "Digite..."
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
					SaveCfg(game.GameId)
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
				return AddCommon(Textbox, TextboxFrame, TextboxFrame.Content, TextboxConfig)
			end

			---------------------------------------------------------- Colorpicker
			function ElementFunction:AddColorpicker(ColorpickerConfig)
				ColorpickerConfig = ColorpickerConfig or {}
				ColorpickerConfig.Name = ColorpickerConfig.Name or "Seletor de cor"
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
						SaveCfg(game.GameId)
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
						SaveCfg(game.GameId)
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
				return AddCommon(Colorpicker, ColorpickerFrame, ColorpickerFrame.F.Content, ColorpickerConfig)
			end

			return ElementFunction
		end

		--------------------------------------------------------------- seção
		local ElementFunction = {}

		function ElementFunction:AddSection(SectionConfig)
			SectionConfig = SectionConfig or {}
			SectionConfig.Name = SectionConfig.Name or "Seção"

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

			local SectionFunction = {}
			for i, v in next, GetElements(SectionFrame.Holder) do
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

		for i, v in next, GetElements(Container) do
			ElementFunction[i] = v
		end

		-- Funções da própria aba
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
				AddThemeObject(SetProps(MakeElement("Label", TabConfig.LockedTitle or "Acesso bloqueado", 14), {
					Size = UDim2.new(1, -38, 0, 14),
					Position = UDim2.new(0, 38, 0, 18),
					TextTransparency = 0.4
				}), "Text"),
				AddThemeObject(SetProps(MakeElement("Image", "lock"), {
					Size = UDim2.new(0, 56, 0, 56),
					Position = UDim2.new(0, 84, 0, 110)
				}), "Text"),
				AddThemeObject(SetProps(MakeElement("Label", TabConfig.LockedHeader or "Recursos bloqueados", 14), {
					Size = UDim2.new(1, -150, 0, 14),
					Position = UDim2.new(0, 150, 0, 112),
					Font = Enum.Font.GothamBold
				}), "Text"),
				AddThemeObject(SetProps(MakeElement("Label", TabConfig.LockedText or "Esta parte do script está bloqueada para o seu usuário.", 12), {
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
