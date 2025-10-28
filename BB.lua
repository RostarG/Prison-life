local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local TeamsService = game:GetService("Teams")

local LocalPlayer = Players.LocalPlayer
local Mouse = LocalPlayer:GetMouse()

local AimRadius = 100
local AimEnabled = false
local ToggleKey = Enum.KeyCode.E
local MinimizeKey = Enum.KeyCode.F4
local HideKey = Enum.KeyCode.F5
local Smoothness = 20
local TeamCheck = true
local VisibleCheck = true
local ForceFieldCheck = true
local GUIVisible = true
local HiddenByF5 = false
local AutoDisableOnKill = true
local CurrentTarget = nil
local WhitelistedTeams = {} 

local IsRightMouseDown = false

local camera = workspace.CurrentCamera
local raycastParams = RaycastParams.new()
raycastParams.FilterType = Enum.RaycastFilterType.Blacklist

local lastVisibilityCheck = {}
local VISIBILITY_CHECK_COOLDOWN = 0.1

local guns = {
    ["ak"] = CFrame.new(-922.312683, 91.2782822, 2051.95361, -0.173624277, 0, 0.984811902, 0, 1, 0, -0.984811902, 0, -0.173624277),
    ["so"] = CFrame.new(820.298584, 97.8500061, 2217.39624, 1, 0, 0, 0, 1, 0, 0, 0, 1),
    ["m9"] = CFrame.new(813.698669, 97.8500061, 2217.39624, 1, 0, 0, 0, 1, 0, 0, 0, 1),
    ["m4"] = CFrame.new(847.498596, 97.8500061, 2217.39624, 1, 0, 0, 0, 1, 0, 0, 0, 1)
}

local gunCache = {}

local function findGunPart(targetPos)

    for cached, part in pairs(gunCache) do
        if part and part.Parent and (part.Position - targetPos).Magnitude < 1 then
            return part
        end
    end

    local region = Region3.new(targetPos - Vector3.new(5, 5, 5), targetPos + Vector3.new(5, 5, 5))
    region = region:ExpandToGrid(4)

    local parts = workspace:FindPartsInRegion3(region, nil, math.huge)
    for _, part in pairs(parts) do
        if part:IsA("BasePart") and part.Name == "TouchGiver" and (part.Position - targetPos).Magnitude < 1 then
            gunCache[targetPos] = part
            return part
        end
    end

    local searchAreas = {workspace:FindFirstChild("Weapons"), workspace:FindFirstChild("GunSpawns")}
    for _, area in pairs(searchAreas) do
        if area then
            for _, part in pairs(area:GetDescendants()) do
                if part:IsA("BasePart") and part.Name == "TouchGiver" and (part.Position - targetPos).Magnitude < 1 then
                    gunCache[targetPos] = part
                    return part
                end
            end
        end
    end

    return nil
end

local function giveGun(gunName)

    task.spawn(function()
        local character = LocalPlayer.Character or LocalPlayer.CharacterAdded:Wait()
        local hrp = character:FindFirstChild("HumanoidRootPart")
        if not hrp then return end

        local targetCFrame = guns[gunName]
        if not targetCFrame then warn("Gun not found in table") return end

        local targetPos = targetCFrame.Position
        local targetPart = findGunPart(targetPos)

        if not targetPart then 
            print("Gun not found - " .. gunName) 
            return 
        end

        local item = targetPart.Parent
        local originalProps = {}
        local originalPivot = item:GetPivot()

        for _, part in pairs(item:GetDescendants()) do
            if part:IsA("BasePart") and part.Transparency < 1 then
                originalProps[part] = {part.CanCollide, part.Transparency}
                part.CanCollide = false
                part.Transparency = 1
            end
        end

        item:PivotTo(hrp.CFrame)

        local timeout = 0
        repeat 
            task.wait(0.05)
            timeout = timeout + 0.05
        until LocalPlayer.Backpack:FindFirstChild(gunName) or timeout >= 3

        item:PivotTo(originalPivot)

        for part, props in pairs(originalProps) do
            if part:IsA("BasePart") then
                part.CanCollide = props[1]
                part.Transparency = props[2]
            end
        end

        if LocalPlayer.Backpack:FindFirstChild(gunName) then
            print("Success - " .. gunName)
        else
            print("Timeout - " .. gunName)
        end
    end)
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "AimbotGUI"
ScreenGui.ResetOnSpawn = false
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.IgnoreGuiInset = true
ScreenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")

local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Size = UDim2.new(0, 420, 0, 480)
MainFrame.Position = UDim2.new(0.5, -210, 0.5, -240)
MainFrame.BackgroundColor3 = Color3.fromRGB(15, 15, 20)
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.ClipsDescendants = true
MainFrame.Parent = ScreenGui

local Shadow = Instance.new("ImageLabel")
Shadow.Name = "Shadow"
Shadow.Size = UDim2.new(1, 30, 1, 30)
Shadow.Position = UDim2.new(0, -15, 0, -15)
Shadow.BackgroundTransparency = 1
Shadow.Image = "rbxasset://textures/ui/GuiImagePlaceholders/GuiImagePlaceholder.png"
Shadow.ImageColor3 = Color3.fromRGB(0, 0, 0)
Shadow.ImageTransparency = 0.5
Shadow.ScaleType = Enum.ScaleType.Slice
Shadow.SliceCenter = Rect.new(10, 10, 118, 118)
Shadow.ZIndex = 0
Shadow.Parent = MainFrame

local MainCorner = Instance.new("UICorner")
MainCorner.CornerRadius = UDim.new(0, 16)
MainCorner.Parent = MainFrame

local GradientOverlay = Instance.new("Frame")
GradientOverlay.Size = UDim2.new(1, 0, 1, 0)
GradientOverlay.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
GradientOverlay.BackgroundTransparency = 0.97
GradientOverlay.BorderSizePixel = 0
GradientOverlay.Parent = MainFrame

local OverlayCorner = Instance.new("UICorner")
OverlayCorner.CornerRadius = UDim.new(0, 16)
OverlayCorner.Parent = GradientOverlay

local GradientUI = Instance.new("UIGradient")
GradientUI.Color = ColorSequence.new{
    ColorSequenceKeypoint.new(0, Color3.fromRGB(100, 150, 255)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 100, 255))
}
GradientUI.Rotation = 45
GradientUI.Parent = GradientOverlay

local BorderGlow = Instance.new("UIStroke")
BorderGlow.Color = Color3.fromRGB(80, 100, 140)
BorderGlow.Thickness = 1.5
BorderGlow.Transparency = 0.3
BorderGlow.Parent = MainFrame

local dragging, dragInput, dragStart, startPos
local function update(input)
    local delta = input.Position - dragStart
    local targetPos = UDim2.new(
        startPos.X.Scale, startPos.X.Offset + delta.X,
        startPos.Y.Scale, startPos.Y.Offset + delta.Y
    )
    MainFrame.Position = targetPos
end

MainFrame.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging = true
        dragStart = input.Position
        startPos = MainFrame.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                dragging = false
            end
        end)
    end
end)

MainFrame.InputChanged:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseMovement then
        dragInput = input
    end
end)

UserInputService.InputChanged:Connect(function(input)
    if input == dragInput and dragging then
        update(input)
    end
end)

local TopBar = Instance.new("Frame")
TopBar.Name = "TopBar"
TopBar.Size = UDim2.new(1, 0, 0, 60)
TopBar.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
TopBar.BorderSizePixel = 0
TopBar.Parent = MainFrame

local TopCorner = Instance.new("UICorner")
TopCorner.CornerRadius = UDim.new(0, 16)
TopCorner.Parent = TopBar

local BottomCover = Instance.new("Frame")
BottomCover.Size = UDim2.new(1, 0, 0, 16)
BottomCover.Position = UDim2.new(0, 0, 1, -16)
BottomCover.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
BottomCover.BorderSizePixel = 0
BottomCover.Parent = TopBar

local AccentLine = Instance.new("Frame")
AccentLine.Size = UDim2.new(1, 0, 0, 2)
AccentLine.Position = UDim2.new(0, 0, 1, -2)
AccentLine.BorderSizePixel = 0
AccentLine.Parent = TopBar

local LineGradient = Instance.new("UIGradient")
LineGradient.Color = ColorSequence.new{
    ColorSequenceKeypoint.new(0, Color3.fromRGB(100, 150, 255)),
    ColorSequenceKeypoint.new(0.5, Color3.fromRGB(120, 130, 255)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 100, 255))
}
LineGradient.Parent = AccentLine

local Title = Instance.new("TextLabel")
Title.Name = "Title"
Title.Size = UDim2.new(1, -200, 0, 24)
Title.Position = UDim2.new(0, 24, 0, 12)
Title.BackgroundTransparency = 1
Title.Text = "Buhay Bilibid"
Title.TextColor3 = Color3.fromRGB(255, 255, 255)
Title.TextSize = 20
Title.Font = Enum.Font.GothamBold
Title.TextXAlignment = Enum.TextXAlignment.Left
Title.Parent = TopBar

local Subtitle = Instance.new("TextLabel")
Subtitle.Name = "Subtitle"
Subtitle.Size = UDim2.new(1, -200, 0, 16)
Subtitle.Position = UDim2.new(0, 24, 0, 35)
Subtitle.BackgroundTransparency = 1
Subtitle.Text = "Created by VincenzoXIII"
Subtitle.TextColor3 = Color3.fromRGB(140, 150, 180)
Subtitle.TextSize = 11
Subtitle.Font = Enum.Font.Gotham
Subtitle.TextXAlignment = Enum.TextXAlignment.Left
Subtitle.Parent = TopBar

local StatusContainer = Instance.new("Frame")
StatusContainer.Size = UDim2.new(0, 70, 0, 32)
StatusContainer.Position = UDim2.new(1, -128, 0.5, -16)
StatusContainer.BackgroundColor3 = Color3.fromRGB(25, 25, 35)
StatusContainer.BorderSizePixel = 0
StatusContainer.Parent = TopBar

local StatusCorner = Instance.new("UICorner")
StatusCorner.CornerRadius = UDim.new(0, 8)
StatusCorner.Parent = StatusContainer

local StatusIndicator = Instance.new("Frame")
StatusIndicator.Name = "StatusIndicator"
StatusIndicator.Size = UDim2.new(0, 8, 0, 8)
StatusIndicator.Position = UDim2.new(0, 10, 0.5, -4)
StatusIndicator.BackgroundColor3 = Color3.fromRGB(220, 50, 50)
StatusIndicator.BorderSizePixel = 0
StatusIndicator.Parent = StatusContainer

local IndicatorCorner = Instance.new("UICorner")
IndicatorCorner.CornerRadius = UDim.new(1, 0)
IndicatorCorner.Parent = StatusIndicator

local function pulseStatus()
    while true do
        if AimEnabled then
            TweenService:Create(StatusIndicator, TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { BackgroundTransparency = 0.3 }):Play()
            wait(0.8)
            TweenService:Create(StatusIndicator, TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { BackgroundTransparency = 0 }):Play()
            wait(0.8)
        else
            wait(0.2)
        end
    end
end
spawn(pulseStatus)

local StatusLabel = Instance.new("TextLabel")
StatusLabel.Size = UDim2.new(1, -25, 1, 0)
StatusLabel.Position = UDim2.new(0, 25, 0, 0)
StatusLabel.BackgroundTransparency = 1
StatusLabel.Text = "OFF"
StatusLabel.TextColor3 = Color3.fromRGB(180, 180, 190)
StatusLabel.TextSize = 11
StatusLabel.Font = Enum.Font.GothamBold
StatusLabel.Parent = StatusContainer

local MinimizeButton = Instance.new("TextButton")
MinimizeButton.Name = "MinimizeButton"
MinimizeButton.Size = UDim2.new(0, 32, 0, 32)
MinimizeButton.Position = UDim2.new(1, -46, 0.5, -16)
MinimizeButton.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
MinimizeButton.Text = "−"
MinimizeButton.TextColor3 = Color3.fromRGB(200, 200, 210)
MinimizeButton.TextSize = 18
MinimizeButton.Font = Enum.Font.GothamBold
MinimizeButton.BorderSizePixel = 0
MinimizeButton.AutoButtonColor = false
MinimizeButton.Parent = TopBar

local MinimizeCorner = Instance.new("UICorner")
MinimizeCorner.CornerRadius = UDim.new(0, 8)
MinimizeCorner.Parent = MinimizeButton

MinimizeButton.MouseEnter:Connect(function()
    TweenService:Create(MinimizeButton, TweenInfo.new(0.2), {
        BackgroundColor3 = Color3.fromRGB(50, 50, 65),
        TextColor3 = Color3.fromRGB(255, 255, 255)
    }):Play()
end)

MinimizeButton.MouseLeave:Connect(function()
    TweenService:Create(MinimizeButton, TweenInfo.new(0.2), {
        BackgroundColor3 = Color3.fromRGB(35, 35, 45),
        TextColor3 = Color3.fromRGB(200, 200, 210)
    }):Play()
end)

MinimizeButton.MouseButton1Click:Connect(function()
    GUIVisible = not GUIVisible
    local targetSize = GUIVisible and UDim2.new(0, 420, 0, 480) or UDim2.new(0, 420, 0, 60)
    TweenService:Create(MainFrame, TweenInfo.new(0.4, Enum.EasingStyle.Quint), { Size = targetSize }):Play()
    MinimizeButton.Text = GUIVisible and "−" or "+"
    wait(0.1)
    if ContentContainer then
        ContentContainer.Visible = GUIVisible and not HiddenByF5
    end
end)

local ContentContainer = Instance.new("ScrollingFrame")
ContentContainer.Name = "ContentContainer"
ContentContainer.Size = UDim2.new(1, -40, 1, -90)
ContentContainer.Position = UDim2.new(0, 20, 0, 75)
ContentContainer.BackgroundTransparency = 1
ContentContainer.BorderSizePixel = 0
ContentContainer.ScrollBarThickness = 6
ContentContainer.ScrollBarImageColor3 = Color3.fromRGB(100, 110, 140)
ContentContainer.CanvasSize = UDim2.new(0, 0, 0, 0)
ContentContainer.AutomaticCanvasSize = Enum.AutomaticSize.Y
ContentContainer.ScrollingDirection = Enum.ScrollingDirection.Y
ContentContainer.Parent = MainFrame

local ContentLayout = Instance.new("UIListLayout")
ContentLayout.SortOrder = Enum.SortOrder.LayoutOrder
ContentLayout.Padding = UDim.new(0, 16)
ContentLayout.Parent = ContentContainer

local function CreateSection(title)
    local Section = Instance.new("Frame")
    Section.Size = UDim2.new(1, 0, 0, 0)
    Section.BackgroundTransparency = 1
    Section.AutomaticSize = Enum.AutomaticSize.Y

    local SectionLayout = Instance.new("UIListLayout")
    SectionLayout.SortOrder = Enum.SortOrder.LayoutOrder
    SectionLayout.Padding = UDim.new(0, 10)
    SectionLayout.Parent = Section

    local SectionTitle = Instance.new("TextLabel")
    SectionTitle.Size = UDim2.new(1, 0, 0, 28)
    SectionTitle.BackgroundTransparency = 1
    SectionTitle.Text = title
    SectionTitle.TextColor3 = Color3.fromRGB(160, 170, 200)
    SectionTitle.TextSize = 13
    SectionTitle.Font = Enum.Font.GothamBold
    SectionTitle.TextXAlignment = Enum.TextXAlignment.Left
    SectionTitle.Parent = Section

    return Section
end

local InfoSection = CreateSection("INFORMATION")
InfoSection.Parent = ContentContainer

local InfoFrame = Instance.new("Frame")
InfoFrame.Size = UDim2.new(1, 0, 0, 100)
InfoFrame.BackgroundColor3 = Color3.fromRGB(22, 22, 30)
InfoFrame.BorderSizePixel = 0
InfoFrame.Parent = InfoSection

local InfoCorner = Instance.new("UICorner")
InfoCorner.CornerRadius = UDim.new(0, 10)
InfoCorner.Parent = InfoFrame

local InfoStroke = Instance.new("UIStroke")
InfoStroke.Color = Color3.fromRGB(40, 40, 50)
InfoStroke.Thickness = 1
InfoStroke.Transparency = 0.5
InfoStroke.Parent = InfoFrame

local InfoIcon = Instance.new("TextLabel")
InfoIcon.Size = UDim2.new(0, 40, 0, 40)
InfoIcon.Position = UDim2.new(0, 18, 0, 15)
InfoIcon.BackgroundColor3 = Color3.fromRGB(35, 35, 45)
InfoIcon.Text = "ⓘ"
InfoIcon.TextColor3 = Color3.fromRGB(120, 180, 255)
InfoIcon.TextSize = 20
InfoIcon.Font = Enum.Font.GothamBold
InfoIcon.BorderSizePixel = 0
InfoIcon.Parent = InfoFrame

local IconCorner = Instance.new("UICorner")
IconCorner.CornerRadius = UDim.new(1, 0)
IconCorner.Parent = InfoIcon

local InfoText = Instance.new("TextLabel")
InfoText.Size = UDim2.new(1, -80, 1, -30)
InfoText.Position = UDim2.new(0, 68, 0, 15)
InfoText.BackgroundTransparency = 1
InfoText.Text = "Press [E] to toggle aimbot\nPress [F4] to minimize GUI\nPress [F5] to hide GUI\nDrag anywhere to reposition"
InfoText.TextColor3 = Color3.fromRGB(190, 200, 220)
InfoText.TextSize = 13
InfoText.Font = Enum.Font.Gotham
InfoText.TextXAlignment = Enum.TextXAlignment.Left
InfoText.TextYAlignment = Enum.TextYAlignment.Top
InfoText.TextWrapped = true
InfoText.LineHeight = 1.3
InfoText.Parent = InfoFrame

local MainSection = CreateSection("MAIN CONTROLS")
MainSection.Parent = ContentContainer

local function CreateToggle(parent, name, default, callback)
    local ToggleFrame = Instance.new("Frame")
    ToggleFrame.Size = UDim2.new(1, 0, 0, 50)
    ToggleFrame.BackgroundColor3 = Color3.fromRGB(22, 22, 30)
    ToggleFrame.BorderSizePixel = 0
    ToggleFrame.Parent = parent

    local ToggleCorner = Instance.new("UICorner")
    ToggleCorner.CornerRadius = UDim.new(0, 10)
    ToggleCorner.Parent = ToggleFrame

    local ToggleStroke = Instance.new("UIStroke")
    ToggleStroke.Color = Color3.fromRGB(40, 40, 50)
    ToggleStroke.Thickness = 1
    ToggleStroke.Transparency = 0.5
    ToggleStroke.Parent = ToggleFrame

    local ToggleLabel = Instance.new("TextLabel")
    ToggleLabel.Size = UDim2.new(1, -80, 1, 0)
    ToggleLabel.Position = UDim2.new(0, 18, 0, 0)
    ToggleLabel.BackgroundTransparency = 1
    ToggleLabel.Text = name
    ToggleLabel.TextColor3 = Color3.fromRGB(230, 230, 240)
    ToggleLabel.TextSize = 15
    ToggleLabel.Font = Enum.Font.GothamMedium
    ToggleLabel.TextXAlignment = Enum.TextXAlignment.Left
    ToggleLabel.Parent = ToggleFrame

    local ToggleButton = Instance.new("TextButton")
    ToggleButton.Size = UDim2.new(0, 54, 0, 28)
    ToggleButton.Position = UDim2.new(1, -68, 0.5, -14)
    ToggleButton.BackgroundColor3 = default and Color3.fromRGB(80, 200, 120) or Color3.fromRGB(50, 50, 65)
    ToggleButton.Text = ""
    ToggleButton.BorderSizePixel = 0
    ToggleButton.AutoButtonColor = false
    ToggleButton.Parent = ToggleFrame

    local ButtonCorner = Instance.new("UICorner")
    ButtonCorner.CornerRadius = UDim.new(1, 0)
    ButtonCorner.Parent = ToggleButton

    local ToggleCircle = Instance.new("Frame")
    ToggleCircle.Size = UDim2.new(0, 22, 0, 22)
    ToggleCircle.Position = default and UDim2.new(1, -25, 0.5, -11) or UDim2.new(0, 3, 0.5, -11)
    ToggleCircle.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    ToggleCircle.BorderSizePixel = 0
    ToggleCircle.Parent = ToggleButton

    local CircleCorner = Instance.new("UICorner")
    CircleCorner.CornerRadius = UDim.new(1, 0)
    CircleCorner.Parent = ToggleCircle

    local CircleShadow = Instance.new("UIStroke")
    CircleShadow.Color = Color3.fromRGB(0, 0, 0)
    CircleShadow.Thickness = 0
    CircleShadow.Transparency = 0.7
    CircleShadow.Parent = ToggleCircle

    local enabled = default

    ToggleButton.MouseButton1Click:Connect(function()
        enabled = not enabled
        callback(enabled)

        local colorTween = TweenService:Create(ToggleButton, TweenInfo.new(0.3, Enum.EasingStyle.Quart), {
            BackgroundColor3 = enabled and Color3.fromRGB(80, 200, 120) or Color3.fromRGB(50, 50, 65)
        })
        local posTween = TweenService:Create(ToggleCircle, TweenInfo.new(0.3, Enum.EasingStyle.Quart), {
            Position = enabled and UDim2.new(1, -25, 0.5, -11) or UDim2.new(0, 3, 0.5, -11)
        })
        colorTween:Play()
        posTween:Play()
    end)

    ToggleButton.MouseEnter:Connect(function()
        TweenService:Create(ToggleStroke, TweenInfo.new(0.2), {
            Color = enabled and Color3.fromRGB(80, 200, 120) or Color3.fromRGB(80, 80, 100),
            Transparency = 0.2
        }):Play()
    end)

    ToggleButton.MouseLeave:Connect(function()
        TweenService:Create(ToggleStroke, TweenInfo.new(0.2), {
            Color = Color3.fromRGB(40, 40, 50),
            Transparency = 0.5
        }):Play()
    end)

    return ToggleFrame
end

local AimbotToggleButton
AimbotToggleButton = CreateToggle(MainSection, "Enable Aimbot", false, function(state)
    AimEnabled = state
    StatusIndicator.BackgroundColor3 = state and Color3.fromRGB(70, 220, 100) or Color3.fromRGB(220, 50, 50)
    StatusLabel.Text = state and "ON" or "OFF"
    StatusLabel.TextColor3 = state and Color3.fromRGB(100, 255, 150) or Color3.fromRGB(180, 180, 190)
    if not AimEnabled then CurrentTarget = nil end
end)

CreateToggle(MainSection, "Team Check", true, function(state)
    TeamCheck = state
end)

CreateToggle(MainSection, "Visible Check", true, function(state)
    VisibleCheck = state
end)

CreateToggle(MainSection, "ForceField Check", true, function(state)
    ForceFieldCheck = state
end)

CreateToggle(MainSection, "Alive Check", true, function(state)
    AutoDisableOnKill = state
end)

local TeamSection = CreateSection("TEAM WHITELIST")
TeamSection.Parent = ContentContainer

local function CreateTeamToggle(team)
    local teamName = team.Name
    local enabled = false 

    local Toggle = CreateToggle(TeamSection, teamName, enabled, function(state)
        enabled = state
        if state then
            WhitelistedTeams[teamName] = true
        else
            WhitelistedTeams[teamName] = nil
        end
    end)

    return Toggle
end

for _, team in pairs(TeamsService:GetTeams()) do
    CreateTeamToggle(team)
end

local WeaponSection = CreateSection("WEAPON SELECTOR")
WeaponSection.Parent = ContentContainer  

local WeaponFrame = Instance.new("Frame")
WeaponFrame.Size = UDim2.new(1,0,0,0)
WeaponFrame.BackgroundTransparency = 1
WeaponFrame.AutomaticSize = Enum.AutomaticSize.Y
WeaponFrame.Parent = WeaponSection

local WeaponLayout = Instance.new("UIListLayout")
WeaponLayout.SortOrder = Enum.SortOrder.LayoutOrder
WeaponLayout.Padding = UDim.new(0,10)
WeaponLayout.Parent = WeaponFrame

local weapons = { {name="AK47", key="ak"}, {name="Remington 870", key="so"}, {name="M9", key="m9"}, {name="M4A1", key="m4"} }
for _, gun in ipairs(weapons) do
    local Button = Instance.new("TextButton")
    Button.Size = UDim2.new(1,0,0,36)
    Button.BackgroundColor3 = Color3.fromRGB(35,35,45)
    Button.BorderSizePixel = 0
    Button.AutoButtonColor = false
    Button.Text = gun.name
    Button.TextColor3 = Color3.fromRGB(220,220,230)
    Button.Font = Enum.Font.GothamMedium
    Button.TextSize = 15
    Button.TextXAlignment = Enum.TextXAlignment.Center
    Button.Parent = WeaponFrame

    local Corner = Instance.new("UICorner")
    Corner.CornerRadius = UDim.new(0,8)
    Corner.Parent = Button

    local Stroke = Instance.new("UIStroke")
    Stroke.Color = Color3.fromRGB(60,60,70)
    Stroke.Thickness = 1
    Stroke.Transparency = 0.6
    Stroke.Parent = Button

    Button.MouseEnter:Connect(function()
        TweenService:Create(Button, TweenInfo.new(0.2), {BackgroundColor3 = Color3.fromRGB(55,55,65)}):Play()
    end)
    Button.MouseLeave:Connect(function()
        TweenService:Create(Button, TweenInfo.new(0.2), {BackgroundColor3 = Color3.fromRGB(35,35,45)}):Play()
    end)

    Button.MouseButton1Click:Connect(function()
        giveGun(gun.key)
        TweenService:Create(Button, TweenInfo.new(0.1), {BackgroundColor3 = Color3.fromRGB(0,170,0)}):Play()
        task.delay(0.2, function()
            TweenService:Create(Button, TweenInfo.new(0.1), {BackgroundColor3 = Color3.fromRGB(35,35,45)}):Play()
        end)
    end)
end

local MiscSection = CreateSection("MISC")
MiscSection.Parent = ContentContainer

local RespawnAtDeathEnabled = false
local lastDeathPosition = nil

local function saveDeathLocation()
    if not RespawnAtDeathEnabled then return end
    local character = LocalPlayer.Character
    if character then
        local humanoidRootPart = character:FindFirstChild("HumanoidRootPart")
        if humanoidRootPart then
            lastDeathPosition = humanoidRootPart.CFrame
        end
    end
end

local function teleportToDeathLocation()
    if not RespawnAtDeathEnabled then return end
    if not lastDeathPosition then return end

    local character = LocalPlayer.Character
    if not character then return end

    local humanoidRootPart = character:WaitForChild("HumanoidRootPart", 5)
    local humanoid = character:WaitForChild("Humanoid", 5)

    if humanoidRootPart and humanoid then
        task.wait(0.5)
        humanoidRootPart.CFrame = lastDeathPosition
    end
end

local function setupCharacter(character)
    local humanoid = character:WaitForChild("Humanoid", 5)
    if humanoid then
        humanoid.Died:Connect(function()
            saveDeathLocation()
        end)
    end
end

if LocalPlayer.Character then
    setupCharacter(LocalPlayer.Character)
end

LocalPlayer.CharacterAdded:Connect(function(character)
    setupCharacter(character)
    task.spawn(function()
        teleportToDeathLocation()
    end)
end)

CreateToggle(MiscSection, "Respawn at Death Location", false, function(state)
    RespawnAtDeathEnabled = state
end)

local doorClones = {}
local doorsRemoved = false

CreateToggle(MiscSection, "Destroy All Doors", false, function(state)
    if state then
        local doors = workspace:FindFirstChild("Doors")
        if doors then
            doorClones = {}
            for _, door in pairs(doors:GetChildren()) do
                table.insert(doorClones, door:Clone()) 
                door:Destroy() 
            end
        end
        doorsRemoved = true
    else
        if doorsRemoved then
            local doorsFolder = workspace:FindFirstChild("Doors") or Instance.new("Folder", workspace)
            doorsFolder.Name = "Doors"
            for _, clone in pairs(doorClones) do
                clone.Parent = doorsFolder
            end
            doorClones = {}
            doorsRemoved = false
        end
    end
end)

UserInputService.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton2 then
        IsRightMouseDown = true
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton2 then
        IsRightMouseDown = false
    end
end)

local function IsAlive(player)
    local character = player.Character
    if not character then return false end
    local humanoid = character:FindFirstChild("Humanoid")
    return humanoid and humanoid.Health > 0
end

local function IsEnemy(player)
    if not TeamCheck then return true end

    if player.Team and WhitelistedTeams[player.Team.Name] then
        return false 
    end

    if player.Team and LocalPlayer.Team then
        if player.Team == LocalPlayer.Team then return false end
    end

    if ForceFieldCheck then
        local character = player.Character
        if character and character:FindFirstChildWhichIsA("ForceField") then
            return false 
        end
    end
    return true
end

local function CanSeeTarget(target)
    if not VisibleCheck then return true end

    local currentTime = tick()
    local lastCheck = lastVisibilityCheck[target]

    if lastCheck and (currentTime - lastCheck.time) < VISIBILITY_CHECK_COOLDOWN then
        return lastCheck.result
    end

    local character = target.Character
    if not character then return false end
    local root = character:FindFirstChild("HumanoidRootPart")
    if not root then return false end

    local origin = camera.CFrame.Position
    local direction = (root.Position - origin)

    raycastParams.FilterDescendantsInstances = {LocalPlayer.Character}

    local result = workspace:Raycast(origin, direction, raycastParams)
    local visible = result and result.Instance:IsDescendantOf(character) or false

    lastVisibilityCheck[target] = {
        time = currentTime,
        result = visible
    }

    return visible
end

local function GetClosestToMouse()
    local closestPlayer = nil
    local shortestDistance = AimRadius
    local mousePos = Vector2.new(Mouse.X, Mouse.Y)

    for _, player in pairs(Players:GetPlayers()) do
        if player == LocalPlayer then continue end
        if not IsAlive(player) then continue end
        if not IsEnemy(player) then continue end

        local character = player.Character
        if not character then continue end

        local head = character:FindFirstChild("Head") or character:FindFirstChild("HumanoidRootPart")
        if not head then continue end

        local screenPos, onScreen = camera:WorldToScreenPoint(head.Position)
        if not onScreen then continue end

        local distance = (Vector2.new(screenPos.X, screenPos.Y) - mousePos).Magnitude
        if distance >= shortestDistance then continue end

        if VisibleCheck and not CanSeeTarget(player) then continue end

        closestPlayer = player
        shortestDistance = distance
    end

    return closestPlayer
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end

    if input.KeyCode == ToggleKey then
        local newState = not AimEnabled
        local toggleButton = AimbotToggleButton:FindFirstChildWhichIsA("TextButton")
        local toggleCircle = toggleButton and toggleButton:FindFirstChildWhichIsA("Frame")
        if toggleButton and toggleCircle then
            TweenService:Create(toggleButton, TweenInfo.new(0.3, Enum.EasingStyle.Quart), {
                BackgroundColor3 = newState and Color3.fromRGB(80, 200, 120) or Color3.fromRGB(50, 50, 65)
            }):Play()
            TweenService:Create(toggleCircle, TweenInfo.new(0.3, Enum.EasingStyle.Quart), {
                Position = newState and UDim2.new(1, -25, 0.5, -11) or UDim2.new(0, 3, 0.5, -11)
            }):Play()
        end

        AimEnabled = newState
        StatusIndicator.BackgroundColor3 = AimEnabled and Color3.fromRGB(70, 220, 100) or Color3.fromRGB(220, 50, 50)
        StatusLabel.Text = AimEnabled and "ON" or "OFF"
        StatusLabel.TextColor3 = AimEnabled and Color3.fromRGB(100, 255, 150) or Color3.fromRGB(180, 180, 190)
        if not AimEnabled then CurrentTarget = nil end

    elseif input.KeyCode == MinimizeKey then
        GUIVisible = not GUIVisible
        local targetSize = GUIVisible and UDim2.new(0, 420, 0, 480) or UDim2.new(0, 420, 0, 60)
        TweenService:Create(MainFrame, TweenInfo.new(0.4, Enum.EasingStyle.Quint), { Size = targetSize }):Play()
        MinimizeButton.Text = GUIVisible and "−" or "+"
        wait(0.1)
        if ContentContainer then
            ContentContainer.Visible = GUIVisible
        end

    elseif input.KeyCode == HideKey then
        HiddenByF5 = not HiddenByF5
        MainFrame.Visible = not HiddenByF5
    end
end)

RunService.Heartbeat:Connect(function()

    if not AimEnabled or IsRightMouseDown then return end

    if CurrentTarget then
        if not IsAlive(CurrentTarget) or not IsEnemy(CurrentTarget) then
            CurrentTarget = nil
        elseif VisibleCheck and not CanSeeTarget(CurrentTarget) then
            CurrentTarget = nil
        end
    end

    if not CurrentTarget then
        CurrentTarget = GetClosestToMouse()
    end

    if CurrentTarget and CurrentTarget.Character then
        local head = CurrentTarget.Character:FindFirstChild("Head")
        if head then
            local screenPos = camera:WorldToScreenPoint(head.Position)

            local moveX = (screenPos.X - Mouse.X) * (Smoothness / 100)
            local moveY = (screenPos.Y - Mouse.Y) * (Smoothness / 100)
            pcall(function()
                mousemoverel(moveX, moveY)
            end)
        end
    end
end)
