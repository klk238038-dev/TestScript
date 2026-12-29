--!strict
-- OCEAN UI
-- StarterPlayer -> StarterPlayerScripts -> PanelClient (LocalScript)

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local VirtualUser = game:GetService("VirtualUser")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

if PlayerGui:FindFirstChild("ClientPanel") then
PlayerGui.ClientPanel:Destroy()
end

-- КОНФИГ 

local ClientConfig = {
PanelName = "OCEAN UI",
ToggleKey = Enum.KeyCode.RightShift,
StartVisible = true,

Tabs = { 	"Главная", }, Theme = { 	BgMain = Color3.fromRGB(7, 21, 38), 	BgTopbar = Color3.fromRGB(10, 33, 58), 	BgSidebar = Color3.fromRGB(9, 27, 48), 	BgElement = Color3.fromRGB(15, 44, 74), 	BgElementHover = Color3.fromRGB(22, 62, 102), 	Accent1 = Color3.fromRGB(0, 235, 215), 	Accent2 = Color3.fromRGB(16, 132, 224), 	TextMain = Color3.fromRGB(228, 250, 255), 	TextMuted = Color3.fromRGB(128, 178, 202), 	Stroke = Color3.fromRGB(34, 92, 130), 	Success = Color3.fromRGB(46, 213, 115), 	Warning = Color3.fromRGB(255, 190, 55), 	Danger = Color3.fromRGB(255, 82, 105), 	FontMain = Enum.Font.GothamMedium, 	FontBold = Enum.Font.GothamBold, }, Ocean = { 	BubbleCount = 12, 	WaveAmplitude = 3.5, 	WaveSpeed = 2.4, }, 

}

local Theme = ClientConfig.Theme
local TWEEN_FAST = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local TWEEN_SMOOTH = TweenInfo.new(0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

-- НАСТРОЙКИ ФУНКЦИЙ 

local BASE_SPEED = 16
local FAST_TIME = 0.25
local NORMAL_TIME = 1

local speedValue = 50
local speedEnabled = false

local farmRadius = 12
local farmEnabled = false
local circleVisible = true
local farmCenter: Vector3? = nil

local antiAfkEnabled = false

local farmGeneration = 0
local speedGeneration = 0

local POINTS = 96

-- ПЕРСОНАЖ 

local function getCharacter(): Model?
return LocalPlayer.Character
end

local function getHumanoid(): Humanoid?
local char = getCharacter()
if not char then
return nil
end

return char:FindFirstChildOfClass("Humanoid") 

end

local function getRoot(): BasePart?
local char = getCharacter()
if not char then
return nil
end

return char:FindFirstChild("HumanoidRootPart") :: BasePart? 

end

LocalPlayer.CharacterAdded:Connect(function()
task.wait(0.5)

local humanoid = getHumanoid() if humanoid then 	humanoid.WalkSpeed = BASE_SPEED end 

end)

-- ВСПОМОГАТЕЛЬНЫЕ ФУНКЦИИ UI 

local function create(className: string, props: { [string]: any }, children: { Instance }?): any
local inst = Instance.new(className)

for k, v in pairs(props) do 	(inst :: any)[k] = v end if children then 	for _, child in ipairs(children) do 		child.Parent = inst 	end end return inst 

end

local function addCorner(parent: Instance, radius: number)
return create("UICorner", {
CornerRadius = UDim.new(0, radius),
Parent = parent,
})
end

local function addStroke(parent: Instance, color: Color3, thickness: number, transparency: number?)
return create("UIStroke", {
Color = color,
Thickness = thickness,
Transparency = transparency or 0,
ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
Parent = parent,
})
end

local function addAccentGradient(parent: Instance, rotation: number?)
return create("UIGradient", {
Color = ColorSequence.new({
ColorSequenceKeypoint.new(0, Theme.Accent1),
ColorSequenceKeypoint.new(1, Theme.Accent2),
}),
Rotation = rotation or 45,
Parent = parent,
})
end

local function tween(inst: Instance, info: TweenInfo, props: { [string]: any })
local tw = TweenService:Create(inst, info, props)
tw:Play()
return tw
end

-- СОЗДАНИЕ ОСНОВНОГО ОКНА 

local ScreenGui = create("ScreenGui", {
Name = "ClientPanel",
ResetOnSpawn = false,
ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
IgnoreGuiInset = true,
Parent = PlayerGui,
})

local NotifContainer = create("Frame", {
Name = "Notifications",
Size = UDim2.new(0, 290, 1, -24),
Position = UDim2.new(1, -306, 0, 12),
BackgroundTransparency = 1,
ZIndex = 20,
Parent = ScreenGui,
}, {
create("UIListLayout", {
SortOrder = Enum.SortOrder.LayoutOrder,
VerticalAlignment = Enum.VerticalAlignment.Bottom,
Padding = UDim.new(0, 8),
}),
})

local isMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

local PANEL_WIDTH = isMobile and 460 or 580
local PANEL_HEIGHT = isMobile and 300 or 380
local TOPBAR_HEIGHT = 44

local MainFrame = create("Frame", {
Name = "MainFrame",
Size = UDim2.fromOffset(PANEL_WIDTH, PANEL_HEIGHT),
Position = UDim2.new(0.5, -PANEL_WIDTH / 2, 0.5, -PANEL_HEIGHT / 2),
BackgroundColor3 = Theme.BgMain,
Visible = ClientConfig.StartVisible,
ClipsDescendants = true,
ZIndex = 1,
Parent = ScreenGui,
})

addCorner(MainFrame, 14)

local MainStroke = addStroke(MainFrame, Theme.Accent1, 1.5, 0.25)
addAccentGradient(MainStroke, 45)

create("UISizeConstraint", {
MinSize = Vector2.new(320, 44),
MaxSize = Vector2.new(800, 600),
Parent = MainFrame,
})

local BubbleLayer = create("Frame", {
Name = "OceanBubbles",
Size = UDim2.new(1, 0, 1, 0),
BackgroundTransparency = 1,
ClipsDescendants = true,
Active = false,
ZIndex = 1,
Parent = MainFrame,
})

-- TOPBAR 

local Topbar = create("Frame", {
Name = "Topbar",
Size = UDim2.new(1, 0, 0, TOPBAR_HEIGHT),
BackgroundColor3 = Theme.BgTopbar,
BorderSizePixel = 0,
ClipsDescendants = true,
ZIndex = 3,
Parent = MainFrame,
})

addCorner(Topbar, 14)

create("Frame", {
Name = "BottomFill",
Size = UDim2.new(1, 0, 0, 14),
Position = UDim2.new(0, 0, 1, -14),
BackgroundColor3 = Theme.BgTopbar,
BorderSizePixel = 0,
Active = false,
ZIndex = 3,
Parent = Topbar,
})

local WaveContainer = create("Frame", {
Name = "WaveContainer",
Size = UDim2.new(1, 0, 0, 14),
Position = UDim2.new(0, 0, 1, -14),
BackgroundTransparency = 1,
Active = false,
ZIndex = 4,
Parent = Topbar,
})

local WAVE_SEGMENTS = 28
local waveBars: { Frame } = {}

for i = 1, WAVE_SEGMENTS do
local seg = create("Frame", {
Name = "Wave_" .. i,
Size = UDim2.new(1 / WAVE_SEGMENTS + 0.01, 0, 0, 4),
Position = UDim2.new((i - 1) / WAVE_SEGMENTS, 0, 1, -4),
BackgroundColor3 = Theme.Accent1,
BackgroundTransparency = 0.55,
BorderSizePixel = 0,
Active = false,
ZIndex = 4,
Parent = WaveContainer,
})

table.insert(waveBars, seg) 

end

local AccentDot = create("Frame", {
Size = UDim2.fromOffset(10, 10),
Position = UDim2.new(0, 16, 0.5, -5),
BackgroundColor3 = Color3.new(1, 1, 1),
Active = false,
ZIndex = 5,
Parent = Topbar,
})

addCorner(AccentDot, 5)
addAccentGradient(AccentDot, 45)

local TitleLabel = create("TextLabel", {
Size = UDim2.new(1, -140, 1, 0),
Position = UDim2.new(0, 34, 0, 0),
BackgroundTransparency = 1,
Text = ClientConfig.PanelName,
Visible = true,
Font = Theme.FontBold,
TextSize = 15,
TextColor3 = Theme.TextMain,
TextXAlignment = Enum.TextXAlignment.Left,
Active = false,
ZIndex = 5,
Parent = Topbar,
})

local MinimizeBtn = create("TextButton", {
Name = "MinimizeBtn",
Size = UDim2.fromOffset(30, 30),
Position = UDim2.new(1, -72, 0.5, -15),
BackgroundColor3 = Theme.BgElement,
Text = "—",
Font = Theme.FontBold,
TextSize = 14,
TextColor3 = Theme.TextMain,
AutoButtonColor = false,
ZIndex = 5,
Parent = Topbar,
})

addCorner(MinimizeBtn, 8)
addStroke(MinimizeBtn, Theme.Stroke, 1)

local CloseBtn = create("TextButton", {
Name = "CloseBtn",
Size = UDim2.fromOffset(30, 30),
Position = UDim2.new(1, -36, 0.5, -15),
BackgroundColor3 = Theme.BgElement,
Text = "×",
Font = Theme.FontBold,
TextSize = 18,
TextColor3 = Theme.TextMain,
AutoButtonColor = false,
ZIndex = 5,
Parent = Topbar,
})

addCorner(CloseBtn, 8)
addStroke(CloseBtn, Theme.Stroke, 1)

local OpenFab = create("TextButton", {
Name = "OpenPanelFab",
Size = UDim2.fromOffset(48, 48),
Position = UDim2.new(0.5, -24, 0.5, -24),
BackgroundColor3 = Theme.BgTopbar,
Text = "UI",
Font = Theme.FontBold,
TextSize = 14,
TextColor3 = Theme.TextMain,
Visible = not ClientConfig.StartVisible,
AutoButtonColor = false,
ZIndex = 10,
Parent = ScreenGui,
})

addCorner(OpenFab, 24)

local FabStroke = addStroke(OpenFab, Theme.Accent1, 2)
addAccentGradient(FabStroke, 45)

-- BODY / SIDEBAR / PAGES 

local BodyFrame = create("Frame", {
Name = "Body",
Size = UDim2.new(1, 0, 1, -TOPBAR_HEIGHT),
Position = UDim2.new(0, 0, 0, TOPBAR_HEIGHT),
BackgroundTransparency = 1,
ZIndex = 2,
Parent = MainFrame,
})

local Sidebar = create("ScrollingFrame", {
Name = "Sidebar",
Size = UDim2.new(0, isMobile and 120 or 148, 1, -16),
Position = UDim2.new(0, 8, 0, 8),
BackgroundColor3 = Theme.BgSidebar,
BackgroundTransparency = 0.15,
BorderSizePixel = 0,
ScrollBarThickness = 2,
ScrollBarImageColor3 = Theme.Accent1,
CanvasSize = UDim2.new(0, 0, 0, 0),
AutomaticCanvasSize = Enum.AutomaticSize.Y,
ZIndex = 3,
Parent = BodyFrame,
}, {
create("UIPadding", {
PaddingTop = UDim.new(0, 8),
PaddingBottom = UDim.new(0, 8),
PaddingLeft = UDim.new(0, 8),
PaddingRight = UDim.new(0, 8),
}),

create("UIListLayout", { 	SortOrder = Enum.SortOrder.LayoutOrder, 	Padding = UDim.new(0, 6), }), 

})

addCorner(Sidebar, 10)
addStroke(Sidebar, Theme.Stroke, 1, 0.4)

local PagesContainer = create("Frame", {
Name = "Pages",
Size = UDim2.new(1, isMobile and -142 or -170, 1, -16),
Position = UDim2.new(0, isMobile and 134 or 162, 0, 8),
BackgroundColor3 = Theme.BgSidebar,
BackgroundTransparency = 0.15,
BorderSizePixel = 0,
ZIndex = 3,
Parent = BodyFrame,
})

addCorner(PagesContainer, 10)
addStroke(PagesContainer, Theme.Stroke, 1, 0.4)

-- АНИМАЦИЯ ОКЕАНА 

type BubbleData = {
frame: Frame,
xScale: number,
yScale: number,
speed: number,
swayPhase: number,
size: number,
}

local bubbles: { BubbleData } = {}
local rng = Random.new()

for i = 1, ClientConfig.Ocean.BubbleCount do
local size = rng:NextInteger(5, 13)

local bFrame = create("Frame", { 	Name = "Bubble_" .. i, 	Size = UDim2.fromOffset(size, size), 	Position = UDim2.fromScale(rng:NextNumber(0.05, 0.95), rng:NextNumber(0.1, 1.0)), 	BackgroundColor3 = Theme.Accent1, 	BackgroundTransparency = rng:NextNumber(0.72, 0.9), 	Active = false, 	ZIndex = 1, 	Parent = BubbleLayer, }) addCorner(bFrame, size // 2) addStroke(bFrame, Theme.TextMain, 1, 0.78) table.insert(bubbles, { 	frame = bFrame, 	xScale = bFrame.Position.X.Scale, 	yScale = bFrame.Position.Y.Scale, 	speed = rng:NextNumber(0.035, 0.09), 	swayPhase = rng:NextNumber(0, math.pi * 2), 	size = size, }) 

end

local elapsed = 0

RunService.RenderStepped:Connect(function(dt: number)
if not MainFrame.Visible then
return
end

elapsed += dt * ClientConfig.Ocean.WaveSpeed for i, seg in ipairs(waveBars) do 	local phase = elapsed + (i * 0.42) 	local h = math.clamp( 		3 + (math.sin(phase) * 0.5 + 0.5) * ClientConfig.Ocean.WaveAmplitude * 2.2, 		2, 		12 	) 	seg.Size = UDim2.new(1 / WAVE_SEGMENTS + 0.01, 0, 0, h) 	seg.Position = UDim2.new((i - 1) / WAVE_SEGMENTS, 0, 1, -h) end for _, b in ipairs(bubbles) do 	b.yScale -= b.speed * dt 	if b.yScale < -0.08 then 		b.yScale = 1.05 		b.xScale = rng:NextNumber(0.05, 0.95) 	end 	local sway = math.sin(elapsed * 0.9 + b.swayPhase) * 8 	b.frame.Position = UDim2.new(b.xScale, sway, b.yScale, 0) end 

end)

-- ПЕРЕТАСКИВАНИЕ 

local function makeDraggable(dragHandle: GuiObject, targetFrame: Frame)
local dragging = false
local dragInput: InputObject? = nil
local dragStart = Vector2.zero
local startPos = UDim2.new()

dragHandle.InputBegan:Connect(function(input: InputObject) 	if input.UserInputType == Enum.UserInputType.MouseButton1 		or input.UserInputType == Enum.UserInputType.Touch then 		dragging = true 		dragStart = Vector2.new(input.Position.X, input.Position.Y) 		startPos = targetFrame.Position 		input.Changed:Connect(function() 			if input.UserInputState == Enum.UserInputState.End then 				dragging = false 			end 		end) 	end end) dragHandle.InputChanged:Connect(function(input: InputObject) 	if input.UserInputType == Enum.UserInputType.MouseMovement 		or input.UserInputType == Enum.UserInputType.Touch then 		dragInput = input 	end end) UserInputService.InputChanged:Connect(function(input: InputObject) 	if input == dragInput and dragging then 		local delta = Vector2.new(input.Position.X, input.Position.Y) - dragStart 		targetFrame.Position = UDim2.new( 			startPos.X.Scale, 			startPos.X.Offset + delta.X, 			startPos.Y.Scale, 			startPos.Y.Offset + delta.Y 		) 	end end) 

end

makeDraggable(Topbar, MainFrame)

-- СВОРАЧИВАНИЕ / ЗАКРЫТИЕ + ПЕРЕТАСКИВАНИЕ ПЛАВАЮЩЕЙ КНОПКИ 

local isMinimized = false

local function toggleMinimize()
isMinimized = not isMinimized

if isMinimized then 	MinimizeBtn.Text = "+" 	tween(MainFrame, TWEEN_SMOOTH, { 		Size = UDim2.fromOffset(PANEL_WIDTH, TOPBAR_HEIGHT), 	}) else 	MinimizeBtn.Text = "—" 	tween(MainFrame, TWEEN_SMOOTH, { 		Size = UDim2.fromOffset(PANEL_WIDTH, PANEL_HEIGHT), 	}) end 

end

local function setPanelVisible(visible: boolean)
MainFrame.Visible = visible
OpenFab.Visible = not visible
end

MinimizeBtn.MouseButton1Click:Connect(toggleMinimize)

MinimizeBtn.MouseEnter:Connect(function()
tween(MinimizeBtn, TWEEN_FAST, {
BackgroundColor3 = Theme.BgElementHover,
})
end)

MinimizeBtn.MouseLeave:Connect(function()
tween(MinimizeBtn, TWEEN_FAST, {
BackgroundColor3 = Theme.BgElement,
})
end)

CloseBtn.MouseButton1Click:Connect(function()
setPanelVisible(false)
end)

CloseBtn.MouseEnter:Connect(function()
tween(CloseBtn, TWEEN_FAST, {
BackgroundColor3 = Theme.Danger,
})
end)

CloseBtn.MouseLeave:Connect(function()
tween(CloseBtn, TWEEN_FAST, {
BackgroundColor3 = Theme.BgElement,
})
end)

-- ПЕРЕТАСКИВАНИЕ КНОПКИ UI 

local fabDragging = false
local fabMoved = false
local fabStartPosition = Vector2.zero
local fabStartGuiPosition = UDim2.new()
local fabDragInput: InputObject? = nil

local DRAG_THRESHOLD = 6

OpenFab.InputBegan:Connect(function(input: InputObject)
if input.UserInputType == Enum.UserInputType.MouseButton1
or input.UserInputType == Enum.UserInputType.Touch then

	fabDragging = true 	fabMoved = false 	fabStartPosition = Vector2.new( 		input.Position.X, 		input.Position.Y 	) 	fabStartGuiPosition = OpenFab.Position 	if input.UserInputType == Enum.UserInputType.Touch then 		fabDragInput = input 	end end 

end)

OpenFab.InputChanged:Connect(function(input: InputObject)
if input.UserInputType == Enum.UserInputType.MouseMovement then
fabDragInput = input
end
end)

UserInputService.InputChanged:Connect(function(input: InputObject)
if not fabDragging or input ~= fabDragInput then
return
end

local currentPosition = Vector2.new( 	input.Position.X, 	input.Position.Y ) local delta = currentPosition - fabStartPosition if delta.Magnitude > DRAG_THRESHOLD then 	fabMoved = true end if fabMoved then 	local viewport = workspace.CurrentCamera 	local screenSize = viewport and viewport.ViewportSize 	local newX = fabStartGuiPosition.X.Offset + delta.X 	local newY = fabStartGuiPosition.Y.Offset + delta.Y 	if screenSize then 		newX = math.clamp(newX, 0, screenSize.X - OpenFab.AbsoluteSize.X) 		newY = math.clamp(newY, 0, screenSize.Y - OpenFab.AbsoluteSize.Y) 		OpenFab.Position = UDim2.fromOffset(newX, newY) 	end end 

end)

UserInputService.InputEnded:Connect(function(input: InputObject)
if not fabDragging then
return
end

if input.UserInputType == Enum.UserInputType.MouseButton1 	or input.UserInputType == Enum.UserInputType.Touch then 	fabDragging = false 	fabDragInput = nil 	if not fabMoved then 		setPanelVisible(true) 	end end 

end)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
if not gameProcessed and input.KeyCode == ClientConfig.ToggleKey then
setPanelVisible(not MainFrame.Visible)
end
end) -- API ПАНЕЛИ 

local PanelUI = {}
PanelUI.Tabs = {}

local activeTabName: string? = nil

function PanelUI:Notify(title: string, message: string, kind: string?, duration: number?)
local accentColor = Theme.Accent1

if kind == "success" then 	accentColor = Theme.Success elseif kind == "warning" then 	accentColor = Theme.Warning elseif kind == "error" then 	accentColor = Theme.Danger end local toast = create("Frame", { 	Size = UDim2.new(1, 0, 0, 0), 	AutomaticSize = Enum.AutomaticSize.Y, 	BackgroundColor3 = Theme.BgTopbar, 	BackgroundTransparency = 1, 	Parent = NotifContainer, }, { 	create("UIPadding", { 		PaddingTop = UDim.new(0, 10), 		PaddingBottom = UDim.new(0, 10), 		PaddingLeft = UDim.new(0, 14), 		PaddingRight = UDim.new(0, 12), 	}), 	create("UIListLayout", { 		SortOrder = Enum.SortOrder.LayoutOrder, 		Padding = UDim.new(0, 2), 	}), }) addCorner(toast, 10) local stroke = addStroke(toast, accentColor, 1.2, 1) local tLabel = create("TextLabel", { 	Size = UDim2.new(1, 0, 0, 18), 	BackgroundTransparency = 1, 	Text = title, 	Font = Theme.FontBold, 	TextSize = 13, 	TextColor3 = accentColor, 	TextXAlignment = Enum.TextXAlignment.Left, 	TextTransparency = 1, 	Parent = toast, }) local mLabel = create("TextLabel", { 	Size = UDim2.new(1, 0, 0, 0), 	AutomaticSize = Enum.AutomaticSize.Y, 	BackgroundTransparency = 1, 	Text = message, 	Font = Theme.FontMain, 	TextSize = 12, 	TextColor3 = Theme.TextMain, 	TextWrapped = true, 	TextXAlignment = Enum.TextXAlignment.Left, 	TextTransparency = 1, 	Parent = toast, }) tween(toast, TWEEN_SMOOTH, { 	BackgroundTransparency = 0.05, }) tween(stroke, TWEEN_SMOOTH, { 	Transparency = 0.2, }) tween(tLabel, TWEEN_SMOOTH, { 	TextTransparency = 0, }) tween(mLabel, TWEEN_SMOOTH, { 	TextTransparency = 0, }) task.delay(duration or 3.5, function() 	if toast and toast.Parent then 		tween(toast, TWEEN_SMOOTH, { 			BackgroundTransparency = 1, 		}) 		tween(stroke, TWEEN_SMOOTH, { 			Transparency = 1, 		}) 		tween(tLabel, TWEEN_SMOOTH, { 			TextTransparency = 1, 		}) 		local tw = tween(mLabel, TWEEN_SMOOTH, { 			TextTransparency = 1, 		}) 		tw.Completed:Wait() 		toast:Destroy() 	end end) 

end

function PanelUI:AddTab(name: string)
local tabBtn = create("TextButton", {
Name = "Tab_" .. name,
Size = UDim2.new(1, 0, 0, 36),
BackgroundColor3 = Theme.BgElement,
Text = name,
Font = Theme.FontMain,
TextSize = 13,
TextColor3 = Theme.TextMuted,
AutoButtonColor = false,
ZIndex = 4,
Parent = Sidebar,
})

addCorner(tabBtn, 8) local tabStroke = addStroke(tabBtn, Theme.Stroke, 1, 0.7) local page = create("ScrollingFrame", { 	Name = "Page_" .. name, 	Size = UDim2.new(1, 0, 1, 0), 	BackgroundTransparency = 1, 	BorderSizePixel = 0, 	ScrollBarThickness = 3, 	ScrollBarImageColor3 = Theme.Accent1, 	CanvasSize = UDim2.new(0, 0, 0, 0), 	AutomaticCanvasSize = Enum.AutomaticSize.Y, 	Visible = false, 	ZIndex = 4, 	Parent = PagesContainer, }, { 	create("UIPadding", { 		PaddingTop = UDim.new(0, 12), 		PaddingBottom = UDim.new(0, 12), 		PaddingLeft = UDim.new(0, 12), 		PaddingRight = UDim.new(0, 12), 	}), 	create("UIListLayout", { 		SortOrder = Enum.SortOrder.LayoutOrder, 		Padding = UDim.new(0, 8), 	}), }) local function activate() 	activeTabName = name 	for tName, tObj in pairs(PanelUI.Tabs) do 		local isActive = tName == name 		tObj.Page.Visible = isActive 		tween(tObj.Button, TWEEN_FAST, { 			BackgroundColor3 = isActive and Theme.BgElementHover or Theme.BgElement, 			TextColor3 = isActive and Theme.TextMain or Theme.TextMuted, 		}) 		tween(tObj.Stroke, TWEEN_FAST, { 			Color = isActive and Theme.Accent1 or Theme.Stroke, 			Transparency = isActive and 0.15 or 0.7, 		}) 	end end tabBtn.MouseButton1Click:Connect(activate) tabBtn.MouseEnter:Connect(function() 	if activeTabName ~= name then 		tween(tabBtn, TWEEN_FAST, { 			BackgroundColor3 = Theme.BgElementHover, 			TextColor3 = Theme.TextMain, 		}) 	end end) tabBtn.MouseLeave:Connect(function() 	if activeTabName ~= name then 		tween(tabBtn, TWEEN_FAST, { 			BackgroundColor3 = Theme.BgElement, 			TextColor3 = Theme.TextMuted, 		}) 	end end) local tabObject = { 	Name = name, 	Button = tabBtn, 	Stroke = tabStroke, 	Page = page, } function tabObject:AddLabel(text: string) 	return create("TextLabel", { 		Size = UDim2.new(1, 0, 0, 22), 		BackgroundTransparency = 1, 		Text = text, 		Font = Theme.FontBold, 		TextSize = 13, 		TextColor3 = Theme.TextMuted, 		TextXAlignment = Enum.TextXAlignment.Left, 		ZIndex = 5, 		Parent = page, 	}) end function tabObject:AddButton(text: string, callback: () -> ()) 	local btn = create("TextButton", { 		Size = UDim2.new(1, 0, 0, 38), 		BackgroundColor3 = Theme.BgElement, 		Text = text, 		Font = Theme.FontMain, 		TextSize = 13, 		TextColor3 = Theme.TextMain, 		AutoButtonColor = false, 		ZIndex = 5, 		Parent = page, 	}) 	addCorner(btn, 8) 	local stroke = addStroke(btn, Theme.Stroke, 1, 0.4) 	btn.MouseEnter:Connect(function() 		tween(btn, TWEEN_FAST, { 			BackgroundColor3 = Theme.BgElementHover, 		}) 		tween(stroke, TWEEN_FAST, { 			Color = Theme.Accent1, 			Transparency = 0.2, 		}) 	end) 	btn.MouseLeave:Connect(function() 		tween(btn, TWEEN_FAST, { 			BackgroundColor3 = Theme.BgElement, 		}) 		tween(stroke, TWEEN_FAST, { 			Color = Theme.Stroke, 			Transparency = 0.4, 		}) 	end) 	btn.MouseButton1Click:Connect(callback) 	return btn end function tabObject:AddToggle(text: string, defaultState: boolean, callback: (state: boolean) -> ()) 	local state = defaultState 	local row = create("Frame", { 		Size = UDim2.new(1, 0, 0, 40), 		BackgroundColor3 = Theme.BgElement, 		ZIndex = 5, 		Parent = page, 	}) 	addCorner(row, 8) 	addStroke(row, Theme.Stroke, 1, 0.4) 	create("TextLabel", { 		Size = UDim2.new(1, -68, 1, 0), 		Position = UDim2.new(0, 12, 0, 0), 		BackgroundTransparency = 1, 		Text = text, 		Font = Theme.FontMain, 		TextSize = 13, 		TextColor3 = Theme.TextMain, 		TextXAlignment = Enum.TextXAlignment.Left, 		ZIndex = 6, 		Parent = row, 	}) 	local switchBg = create("TextButton", { 		Size = UDim2.fromOffset(44, 22), 		Position = UDim2.new(1, -54, 0.5, -11), 		BackgroundColor3 = state and Theme.Accent1 or Color3.fromRGB(16, 48, 76), 		Text = "", 		AutoButtonColor = false, 		ZIndex = 6, 		Parent = row, 	}) 	addCorner(switchBg, 11) 	local knob = create("Frame", { 		Size = UDim2.fromOffset(16, 16), 		Position = state and UDim2.new(1, -19, 0.5, -8) or UDim2.new(0, 3, 0.5, -8), 		BackgroundColor3 = Color3.new(1, 1, 1), 		ZIndex = 7, 		Parent = switchBg, 	}) 	addCorner(knob, 8) 	switchBg.MouseButton1Click:Connect(function() 		state = not state 		tween(switchBg, TWEEN_FAST, { 			BackgroundColor3 = state and Theme.Accent1 or Color3.fromRGB(16, 48, 76), 		}) 		tween(knob, TWEEN_FAST, { 			Position = state and UDim2.new(1, -19, 0.5, -8) or UDim2.new(0, 3, 0.5, -8), 		}) 		callback(state) 	end) 	return row end function tabObject:AddSlider(text: string, minVal: number, maxVal: number, defaultVal: number, callback: (val: number) -> ()) 	local currentVal = math.clamp(defaultVal, minVal, maxVal) 	local card = create("Frame", { 		Size = UDim2.new(1, 0, 0, 56), 		BackgroundColor3 = Theme.BgElement, 		ZIndex = 5, 		Parent = page, 	}) 	addCorner(card, 8) 	addStroke(card, Theme.Stroke, 1, 0.4) 	create("TextLabel", { 		Size = UDim2.new(1, -60, 0, 22), 		Position = UDim2.new(0, 12, 0, 6), 		BackgroundTransparency = 1, 		Text = text, 		Font = Theme.FontMain, 		TextSize = 13, 		TextColor3 = Theme.TextMain, 		TextXAlignment = Enum.TextXAlignment.Left, 		ZIndex = 6, 		Parent = card, 	}) 	local valLabel = create("TextLabel", { 		Size = UDim2.new(0, 50, 0, 22), 		Position = UDim2.new(1, -62, 0, 6), 		BackgroundTransparency = 1, 		Text = tostring(currentVal), 		Font = Theme.FontBold, 		TextSize = 13, 		TextColor3 = Theme.Accent1, 		TextXAlignment = Enum.TextXAlignment.Right, 		ZIndex = 6, 		Parent = card, 	}) 	local bar = create("Frame", { 		Size = UDim2.new(1, -24, 0, 8), 		Position = UDim2.new(0, 12, 0, 36), 		BackgroundColor3 = Color3.fromRGB(16, 48, 76), 		ZIndex = 6, 		Parent = card, 	}) 	addCorner(bar, 4) 	local initialPct = (currentVal - minVal) / (maxVal - minVal) 	local fill = create("Frame", { 		Size = UDim2.new(initialPct, 0, 1, 0), 		BackgroundColor3 = Color3.new(1, 1, 1), 		ZIndex = 7, 		Parent = bar, 	}) 	addCorner(fill, 4) 	addAccentGradient(fill, 0) 	local sliding = false 	local function updateFromX(inputX: number) 		if bar.AbsoluteSize.X <= 0 then 			return 		end 		local pct = math.clamp( 			(inputX - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 			0, 			1 		) 		local val = math.floor(minVal + (maxVal - minVal) * pct + 0.5) 		currentVal = val 		fill.Size = UDim2.new(pct, 0, 1, 0) 		valLabel.Text = tostring(val) 		callback(val) 	end 	bar.InputBegan:Connect(function(input) 		if input.UserInputType == Enum.UserInputType.MouseButton1 			or input.UserInputType == Enum.UserInputType.Touch then 			sliding = true 			updateFromX(input.Position.X) 		end 	end) 	UserInputService.InputChanged:Connect(function(input) 		if sliding and ( 			input.UserInputType == Enum.UserInputType.MouseMovement 			or input.UserInputType == Enum.UserInputType.Touch 		) then 			updateFromX(input.Position.X) 		end 	end) 	UserInputService.InputEnded:Connect(function(input) 		if input.UserInputType == Enum.UserInputType.MouseButton1 			or input.UserInputType == Enum.UserInputType.Touch then 			sliding = false 		end 	end) 	return card end PanelUI.Tabs[name] = tabObject if not activeTabName then 	activate() end return tabObject 

end

-- СОЗДАНИЕ ЕДИНСТВЕННОЙ ВКЛАДКИ 

for _, tabName in ipairs(ClientConfig.Tabs) do
PanelUI:AddTab(tabName)
end

local MainTab = PanelUI.Tabs["Главная"]

-- AUTO FARM: КРУГ 

local oldCircle = workspace:FindFirstChild(
"OceanFarmCircle_" .. tostring(LocalPlayer.UserId)
)

if oldCircle then
oldCircle:Destroy()
end

local CircleFolder = Instance.new("Folder")
CircleFolder.Name = "OceanFarmCircle_" .. tostring(LocalPlayer.UserId)
CircleFolder.Parent = workspace

local CircleParts: { BasePart } = {}

for i = 1, POINTS do
local part = Instance.new("Part")

part.Name = "CirclePoint_" .. tostring(i) part.Shape = Enum.PartType.Ball part.Size = Vector3.new(0.55, 0.55, 0.55) part.Material = Enum.Material.Neon part.Color = Theme.Accent1 part.Transparency = 0.08 part.Anchored = true part.CanCollide = false part.CanTouch = false part.CanQuery = false part.CastShadow = false part.Parent = CircleFolder table.insert(CircleParts, part) 

end

local function getGroundPosition(position: Vector3): Vector3
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

local exclusions = { CircleFolder } local char = getCharacter() if char then 	table.insert(exclusions, char) end params.FilterDescendantsInstances = exclusions local result = workspace:Raycast( 	position + Vector3.new(0, 100, 0), 	Vector3.new(0, -250, 0), 	params ) if result then 	return result.Position end return position 

end

local function updateCircle()
if not farmCenter then
return
end

for i, part in ipairs(CircleParts) do 	local angle = (i / POINTS) * math.pi * 2 	local x = math.cos(angle) * farmRadius 	local z = math.sin(angle) * farmRadius 	local position = farmCenter + Vector3.new(x, 0, z) 	local ground = getGroundPosition(position) 	part.Position = ground + Vector3.new(0, 0.5, 0) 	part.Transparency = circleVisible and 0.08 or 1 end 

end

local function setCircleVisible(value: boolean)
circleVisible = value

if value and not farmCenter then 	local hrp = getRoot() 	if hrp then 		farmCenter = hrp.Position 	end end updateCircle() 

end

local function randomPointInsideCircle(): Vector3?
if not farmCenter then
return nil
end

local angle = math.random() * math.pi * 2 local distance = math.sqrt(math.random()) * math.max( 	farmRadius - 2.5, 	1 ) local x = math.cos(angle) * distance local z = math.sin(angle) * distance local position = farmCenter + Vector3.new(x, 0, z) local ground = getGroundPosition(position) return ground + Vector3.new(0, 3, 0) 

end

local function stopFarm()
farmEnabled = false
farmGeneration += 1

local h = getHumanoid() local hrp = getRoot() if h and hrp then 	h:Move(Vector3.zero, false) 	h:MoveTo(hrp.Position) end 

end

local function startFarm(): boolean
local h = getHumanoid()
local hrp = getRoot()

if not h or not hrp or h.Health <= 0 then 	PanelUI:Notify("Auto Farm", "Персонаж не найден", "error") 	return false end farmEnabled = true farmGeneration += 1 local generation = farmGeneration farmCenter = hrp.Position updateCircle() PanelUI:Notify("Auto Farm", "Фарм включён", "success") task.spawn(function() 	while farmEnabled and generation == farmGeneration do 		local currentHumanoid = getHumanoid() 		if not currentHumanoid or currentHumanoid.Health <= 0 then 			task.wait(1) 			continue 		end 		local target = randomPointInsideCircle() 		if target then 			currentHumanoid:MoveTo(target) 			local finished = false 			local connection = currentHumanoid.MoveToFinished:Connect(function() 				finished = true 			end) 			local startedAt = os.clock() 			while farmEnabled 				and generation == farmGeneration 				and not finished 				and os.clock() - startedAt < 6 do 				task.wait(0.1) 			end 			connection:Disconnect() 		end 		task.wait(0.15) 	end end) return true 

end

-- SPEED 

local function stopSpeed()
speedEnabled = false
speedGeneration += 1

local h = getHumanoid() if h then 	h.WalkSpeed = BASE_SPEED end 

end

local function startSpeed()
speedEnabled = true
speedGeneration += 1

local generation = speedGeneration PanelUI:Notify("Speed", "Чередование скорости включено", "success") task.spawn(function() 	while speedEnabled and generation == speedGeneration do 		local h = getHumanoid() 		if h and h.Health > 0 then 			h.WalkSpeed = speedValue 		end 		task.wait(FAST_TIME) 		if not speedEnabled or generation ~= speedGeneration then 			break 		end 		h = getHumanoid() 		if h and h.Health > 0 then 			h.WalkSpeed = BASE_SPEED 		end 		task.wait(NORMAL_TIME) 	end 	local currentHumanoid = getHumanoid() 	if currentHumanoid and not speedEnabled then 		currentHumanoid.WalkSpeed = BASE_SPEED 	end end) 

end

-- ANTI-AFK 

LocalPlayer.Idled:Connect(function()
if not antiAfkEnabled then
return
end

pcall(function() 	VirtualUser:CaptureController() 	VirtualUser:ClickButton2(Vector2.new()) end) 

end)

-- ФУНКЦИИ НА ГЛАВНОЙ 

MainTab:AddLabel("🌊 ОСНОВНЫЕ ФУНКЦИИ")
MainTab:AddLabel("Все настройки находятся на этой странице.")

MainTab:AddLabel("⭕ AUTO FARM")

MainTab:AddToggle("Показывать круг", true, function(enabled)
setCircleVisible(enabled)

if enabled then 	PanelUI:Notify("Auto Farm", "Круг показан", "success") else 	PanelUI:Notify("Auto Farm", "Круг скрыт", "warning") end 

end)

MainTab:AddSlider("Радиус круга", 5, 50, 12, function(value)
farmRadius = value
updateCircle()
end)

MainTab:AddToggle("Auto Farm", false, function(enabled)
if enabled then
local success = startFarm()

	if not success then 		farmEnabled = false 	end else 	stopFarm() 	PanelUI:Notify("Auto Farm", "Фарм выключен", "warning") end 

end)

MainTab:AddLabel("Персонаж выбирает случайные точки внутри площади круга.")

MainTab:AddLabel("⚡ SPEED")

MainTab:AddSlider("Выбранная скорость", 16, 50, 50, function(value)
speedValue = value
end)

MainTab:AddToggle("Чередование скорости", false, function(enabled)
if enabled then
startSpeed()
else
stopSpeed()
PanelUI:Notify("Speed", "Скорость возвращена к 16", "warning")
end
end)

MainTab:AddLabel("Выбранная скорость — 250 мс. Обычная скорость 16 — 1 секунда.")

MainTab:AddLabel("🛡 ANTI-AFK")

MainTab:AddToggle("Anti-AFK", false, function(enabled)
antiAfkEnabled = enabled

if enabled then 	PanelUI:Notify("Anti-AFK", "Anti-AFK включён", "success") else 	PanelUI:Notify("Anti-AFK", "Anti-AFK выключен", "warning") end 

end)

MainTab:AddLabel("Обрабатывает событие простоя Player.Idled.")

-- ЗАПУСК 

PanelUI:Notify(
"OCEAN UI",
"Панель успешно загружена!",
"success",
4
)

print("[OCEAN UI] Loaded successfully")

