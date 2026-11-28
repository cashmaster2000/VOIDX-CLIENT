-- voidx.lua | VOID X v6 | Blox Fruits Auto Farm Nearest + Auto Raid (draggable GUI)
-- Tested target executor: Delta (Android)

local VERSION = "v6"

pcall(function()
    game:GetService("StarterGui"):SetCore("SendNotification", {
        Title = "VOID X " .. VERSION, Text = "Script executed", Duration = 5
    })
end)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local VirtualUser = game:GetService("VirtualUser")
local UserInputService = game:GetService("UserInputService")

if not game:IsLoaded() then game.Loaded:Wait() end
local player = Players.LocalPlayer
while not player do task.wait() player = Players.LocalPlayer end

local env = (getgenv and getgenv()) or _G

-- Clean up any previous run (re-execute without rejoining)
if env.VOIDX_CLEANUP then pcall(env.VOIDX_CLEANUP) end
local TOKEN = {}
env.VOIDX_TOKEN = TOKEN
local function alive() return env.VOIDX_TOKEN == TOKEN end

env.AutoFarmNearest = false
env.AutoRaid = false

-- SETTINGS
local CFG = {
    RADIUS = 150,         -- farm search radius (studs)
    RAID_RADIUS = 700,    -- raid search radius
    HEIGHT_FARM = 30,     -- hover height while auto farming (adjustable in GUI)
    HEIGHT_RAID = 40,     -- hover height during raids (adjustable in GUI)
    AURA_RANGE = 120,     -- kill aura range
    STUCK_TIMEOUT = 10,   -- seconds before skipping a mob that won't die
    BUY_WITH_FRUIT = false,
}
local RAID_TYPES = {"Flame","Ice","Quake","Light","Dark","Spider","Rumble","Magma","Buddha","Sand","Phoenix","Dough"}
local raidIndex = 1

local statusText = "Loading..."
local function setStatus(s) statusText = s end

local target, targetSince
local blacklist = {}

local function safe(name, fn)
    local ok, err = pcall(fn)
    if not ok then
        setStatus("Err: " .. name)
        warn("[VOID X] " .. name .. ": " .. tostring(err))
    end
end

-- ============ GUI ============
local PURPLE = Color3.fromRGB(150, 60, 255)
local PINK = Color3.fromRGB(255, 40, 160)
local BLACK = Color3.fromRGB(10, 10, 14)
local PANEL = Color3.fromRGB(22, 20, 30)
local GREEN = Color3.fromRGB(0, 255, 140)
local RED = Color3.fromRGB(255, 70, 90)

local gui = Instance.new("ScreenGui")
gui.Name = "VOIDX"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 999999
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local function safeParent(g)
    local tries = {
        function() g.Parent = player:WaitForChild("PlayerGui", 10) end,
        function() if gethui then g.Parent = gethui() end end,
        function() g.Parent = game:GetService("CoreGui") end,
    }
    for _, fn in ipairs(tries) do
        pcall(fn)
        if g.Parent then return true end
    end
    return false
end
if not safeParent(gui) then warn("[VOID X] Could not parent GUI.") end

local function getRoot(m) return m and m:FindFirstChild("HumanoidRootPart") end

local function clearBV()
    local r = getRoot(player.Character)
    local bv = r and r:FindFirstChild("VOIDX_BV")
    if bv then bv:Destroy() end
end

env.VOIDX_CLEANUP = function()
    env.VOIDX_TOKEN = nil
    env.AutoFarmNearest = false
    env.AutoRaid = false
    for _, k in ipairs({"VOIDX_HB", "VOIDX_ST", "VOIDX_IDLE"}) do
        if env[k] then pcall(function() env[k]:Disconnect() end) end
    end
    pcall(clearBV)
    pcall(function() gui:Destroy() end)
end

local FULL_H = 275
local main = Instance.new("Frame")
main.Name = "Main"
main.Size = UDim2.new(0, 210, 0, FULL_H)
main.Position = UDim2.new(0, 20, 0.25, 0)
main.BackgroundColor3 = BLACK
main.BorderSizePixel = 0
main.Active = true
main.Parent = gui
Instance.new("UICorner", main).CornerRadius = UDim.new(0, 10)
local stroke = Instance.new("UIStroke", main)
stroke.Color = PURPLE
stroke.Thickness = 2

local title = Instance.new("Frame")
title.Name = "TitleBar"
title.Size = UDim2.new(1, 0, 0, 34)
title.BackgroundColor3 = PANEL
title.BorderSizePixel = 0
title.Parent = main
Instance.new("UICorner", title).CornerRadius = UDim.new(0, 10)

local titleLabel = Instance.new("TextLabel")
titleLabel.Size = UDim2.new(1, -80, 1, 0)
titleLabel.Position = UDim2.new(0, 12, 0, 0)
titleLabel.BackgroundTransparency = 1
titleLabel.Font = Enum.Font.GothamBlack
titleLabel.TextSize = 16
titleLabel.TextColor3 = PINK
titleLabel.TextXAlignment = Enum.TextXAlignment.Left
titleLabel.Text = "VOID X " .. VERSION
titleLabel.Parent = title

local function titleButton(text, xOffset, color)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0, 28, 0, 24)
    b.Position = UDim2.new(1, xOffset, 0, 5)
    b.BackgroundColor3 = BLACK
    b.TextColor3 = color
    b.Font = Enum.Font.GothamBold
    b.TextSize = 16
    b.Text = text
    b.Parent = title
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
    return b
end
local minBtn = titleButton("-", -66, PURPLE)
local closeBtn = titleButton("X", -34, RED)

local body = Instance.new("Frame")
body.Name = "Body"
body.Size = UDim2.new(1, -20, 1, -44)
body.Position = UDim2.new(0, 10, 0, 40)
body.BackgroundTransparency = 1
body.Parent = main

local layout = Instance.new("UIListLayout", body)
layout.Padding = UDim.new(0, 8)
layout.SortOrder = Enum.SortOrder.LayoutOrder

local function makeToggle(text, flag, order)
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, 0, 0, 40)
    btn.LayoutOrder = order
    btn.BackgroundColor3 = PANEL
    btn.TextColor3 = RED
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 14
    btn.Text = text .. ": OFF"
    btn.Parent = body
    Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)
    local s = Instance.new("UIStroke", btn)
    s.Color = RED
    s.Thickness = 1
    btn.MouseButton1Click:Connect(function()
        env[flag] = not env[flag]
        local on = env[flag]
        btn.Text = text .. ": " .. (on and "ON" or "OFF")
        btn.TextColor3 = on and GREEN or RED
        s.Color = on and GREEN or RED
        if not on then
            target = nil
            if not (env.AutoFarmNearest or env.AutoRaid) then
                setStatus("Idle")
                pcall(clearBV)
            end
        end
    end)
end
makeToggle("AutoFarm", "AutoFarmNearest", 1)
makeToggle("AutoRaid", "AutoRaid", 2)

-- Raid type cycler
local raidBtn = Instance.new("TextButton")
raidBtn.Size = UDim2.new(1, 0, 0, 34)
raidBtn.LayoutOrder = 3
raidBtn.BackgroundColor3 = PANEL
raidBtn.TextColor3 = PURPLE
raidBtn.Font = Enum.Font.GothamBold
raidBtn.TextSize = 13
raidBtn.Text = "Raid: " .. RAID_TYPES[raidIndex] .. " (tap to change)"
raidBtn.Parent = body
Instance.new("UICorner", raidBtn).CornerRadius = UDim.new(0, 8)
raidBtn.MouseButton1Click:Connect(function()
    raidIndex = raidIndex % #RAID_TYPES + 1
    raidBtn.Text = "Raid: " .. RAID_TYPES[raidIndex] .. " (tap to change)"
end)

-- Height control row: [-]  Height farm/raid  [+]
local heightRow = Instance.new("Frame")
heightRow.Size = UDim2.new(1, 0, 0, 34)
heightRow.LayoutOrder = 4
heightRow.BackgroundTransparency = 1
heightRow.Parent = body

local function heightButton(text, xScale, xOffset)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0, 40, 1, 0)
    b.Position = UDim2.new(xScale, xOffset, 0, 0)
    b.BackgroundColor3 = PANEL
    b.TextColor3 = PINK
    b.Font = Enum.Font.GothamBold
    b.TextSize = 18
    b.Text = text
    b.Parent = heightRow
    Instance.new("UICorner", b).CornerRadius = UDim.new(0, 8)
    return b
end
local hMinus = heightButton("-", 0, 0)
local hPlus = heightButton("+", 1, -40)

local heightLabel = Instance.new("TextLabel")
heightLabel.Size = UDim2.new(1, -90, 1, 0)
heightLabel.Position = UDim2.new(0, 45, 0, 0)
heightLabel.BackgroundTransparency = 1
heightLabel.Font = Enum.Font.GothamBold
heightLabel.TextSize = 12
heightLabel.TextColor3 = Color3.fromRGB(190, 170, 255)
heightLabel.Parent = heightRow

local function refreshHeight()
    heightLabel.Text = "Height " .. CFG.HEIGHT_FARM .. " / " .. CFG.HEIGHT_RAID
end
refreshHeight()

local function changeHeight(delta)
    CFG.HEIGHT_FARM = math.clamp(CFG.HEIGHT_FARM + delta, 10, 80)
    CFG.HEIGHT_RAID = math.clamp(CFG.HEIGHT_RAID + delta, 10, 90)
    refreshHeight()
end
hMinus.MouseButton1Click:Connect(function() changeHeight(-5) end)
hPlus.MouseButton1Click:Connect(function() changeHeight(5) end)

local statusLabel = Instance.new("TextLabel")
statusLabel.Size = UDim2.new(1, 0, 0, 40)
statusLabel.LayoutOrder = 5
statusLabel.BackgroundTransparency = 1
statusLabel.Font = Enum.Font.Gotham
statusLabel.TextSize = 12
statusLabel.TextColor3 = Color3.fromRGB(190, 170, 255)
statusLabel.TextWrapped = true
statusLabel.Text = "Loading..."
statusLabel.Parent = body

task.spawn(function()
    while alive() and gui.Parent do
        statusLabel.Text = statusText
        task.wait(0.3)
    end
end)

local minimized = false
minBtn.MouseButton1Click:Connect(function()
    minimized = not minimized
    body.Visible = not minimized
    minBtn.Text = minimized and "+" or "-"
    main.Size = minimized and UDim2.new(0, 210, 0, 34) or UDim2.new(0, 210, 0, FULL_H)
end)
closeBtn.MouseButton1Click:Connect(function()
    if env.VOIDX_CLEANUP then env.VOIDX_CLEANUP() end
end)

-- Dragging (title bar, mouse + touch)
local dragging, dragStart, startPos, dragInput
title.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = main.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then dragging = false end
        end)
    end
end)
title.InputChanged:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch then
        dragInput = input
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if dragging and input == dragInput then
        local d = input.Position - dragStart
        main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
    end
end)

print("[VOID X " .. VERSION .. "] GUI loaded.")

-- ============ GAME LOGIC ============
if game.PlaceId ~= 2753915549 and game.PlaceId ~= 4442272183 and game.PlaceId ~= 7449423635 then
    warn("[VOID X] Unknown PlaceId " .. game.PlaceId .. ". Farming may not work.")
end

local CommF, RegisterAttack, RegisterHit
task.spawn(function()
    pcall(function()
        local remotes = ReplicatedStorage:WaitForChild("Remotes", 10)
        CommF = remotes and remotes:WaitForChild("CommF_", 10)
    end)
    pcall(function()
        local Net = ReplicatedStorage:WaitForChild("Modules", 10):WaitForChild("Net", 10)
        RegisterAttack = Net:FindFirstChild("RE/RegisterAttack")
        RegisterHit = Net:FindFirstChild("RE/RegisterHit")
    end)
    if not (RegisterAttack and RegisterHit) then
        warn("[VOID X] Attack remotes not found. Using tool/click fallback only.")
    end
    if not CommF then warn("[VOID X] CommF_ not found. Chip buying won't work.") end
    if alive() and statusText == "Loading..." then setStatus("Idle") end
end)

local function isAlive(mob)
    if not (mob and mob.Parent) then return false end
    local hum = mob:FindFirstChildOfClass("Humanoid")
    return hum and hum.Health > 0 and hum:GetState() ~= Enum.HumanoidStateType.Dead and getRoot(mob)
end

local function findNearestMob(radius)
    local myRoot = getRoot(player.Character)
    local enemies = workspace:FindFirstChild("Enemies")
    if not (myRoot and enemies) then return nil end
    local closest, best = nil, radius
    local now = os.clock()
    for _, mob in ipairs(enemies:GetChildren()) do
        if (not blacklist[mob] or blacklist[mob] < now) and isAlive(mob) then
            local d = (getRoot(mob).Position - myRoot.Position).Magnitude
            if d <= best then closest, best = mob, d end
        end
    end
    return closest
end

local function equipMelee()
    local char = player.Character
    if not char or char:FindFirstChildOfClass("Tool") then return end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then return end
    for _, t in ipairs(player.Backpack:GetChildren()) do
        if t:IsA("Tool") and t.ToolTip == "Melee" then hum:EquipTool(t) return end
    end
    local any = player.Backpack:FindFirstChildOfClass("Tool")
    if any then hum:EquipTool(any) end
end

local function killAura()
    local char = player.Character
    local myRoot = getRoot(char)
    local enemies = workspace:FindFirstChild("Enemies")
    if not (myRoot and enemies) then return end

    if RegisterAttack and RegisterHit then
        local hits, first = {}, nil
        for _, mob in ipairs(enemies:GetChildren()) do
            if isAlive(mob) and (getRoot(mob).Position - myRoot.Position).Magnitude <= CFG.AURA_RANGE then
                first = first or (mob:FindFirstChild("Head") or getRoot(mob))
                table.insert(hits, {mob, getRoot(mob)})
            end
        end
        if first then
            pcall(function()
                RegisterAttack:FireServer(0)
                RegisterHit:FireServer(first, hits)
            end)
        end
    end

    -- fallbacks in case the remotes are outdated
    local tool = char:FindFirstChildOfClass("Tool")
    if tool then pcall(function() tool:Activate() end) end
    pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:Button1Down(Vector2.new(1280, 672))
        VirtualUser:Button1Up(Vector2.new(1280, 672))
    end)
end

local function ensureBV(root)
    if root:FindFirstChild("VOIDX_BV") then return end
    local bv = Instance.new("BodyVelocity")
    bv.Name = "VOIDX_BV"
    bv.MaxForce = Vector3.new(1e9, 1e9, 1e9)
    bv.Velocity = Vector3.zero
    bv.Parent = root
end

-- RAID HELPERS
local function inRaid()
    local ok, vis = pcall(function() return player.PlayerGui.Main.Timer.Visible end)
    local loc = workspace:FindFirstChild("_WorldOrigin") and workspace._WorldOrigin:FindFirstChild("Locations")
    return (ok and vis) or (loc and loc:FindFirstChild("Island 1") ~= nil)
end

local function hasChip()
    local char = player.Character
    return player.Backpack:FindFirstChild("Special Microchip") or (char and char:FindFirstChild("Special Microchip"))
end

local function buyChip()
    if not CommF then return end
    pcall(function()
        if CFG.BUY_WITH_FRUIT then
            for _, t in ipairs(player.Backpack:GetChildren()) do
                if t:IsA("Tool") and t:FindFirstChild("Fruit") then
                    CommF:InvokeServer("LoadFruit", t.Name)
                    break
                end
            end
        end
        CommF:InvokeServer("RaidsNpc", "Select", RAID_TYPES[raidIndex])
    end)
end

local function startRaid()
    local myRoot = getRoot(player.Character)
    local map = workspace:FindFirstChild("Map")
    if not (myRoot and map) then return end
    for _, name in ipairs({"CircleIsland", "Boat Castle"}) do
        local isl = map:FindFirstChild(name)
        local summon = isl and isl:FindFirstChild("RaidSummon2")
        local btn = summon and summon:FindFirstChild("Button") and summon.Button:FindFirstChild("Main")
        if btn then
            myRoot.CFrame = btn.CFrame + Vector3.new(0, 4, 0)
            task.wait(0.4)
            local cd = btn:FindFirstChildOfClass("ClickDetector")
            if cd and fireclickdetector then fireclickdetector(cd) end
            return true
        end
    end
    return false
end

local function currentIsland()
    local loc = workspace:FindFirstChild("_WorldOrigin") and workspace._WorldOrigin:FindFirstChild("Locations")
    if not loc then return nil end
    for i = 5, 1, -1 do
        local isl = loc:FindFirstChild("Island " .. i)
        if isl then return isl, i end
    end
end

-- Hover loop (target lock, stuck-mob skip, hover height)
env.VOIDX_HB = RunService.Heartbeat:Connect(function()
    if not alive() then return end
    local myRoot = getRoot(player.Character)
    if not myRoot then return end
    if not (env.AutoFarmNearest or env.AutoRaid) then return end

    local raiding = env.AutoRaid and inRaid()
    if not isAlive(target) then
        target = findNearestMob(raiding and CFG.RAID_RADIUS or CFG.RADIUS)
        targetSince = os.clock()
    elseif os.clock() - targetSince > CFG.STUCK_TIMEOUT then
        blacklist[target] = os.clock() + 30
        target = nil
        return
    end

    if target then
        local tRoot = getRoot(target)
        local h = raiding and CFG.HEIGHT_RAID or CFG.HEIGHT_FARM
        ensureBV(myRoot)
        myRoot.CFrame = CFrame.new(tRoot.Position + Vector3.new(0, h, 0), tRoot.Position)
        myRoot.AssemblyLinearVelocity = Vector3.zero
        setStatus("Killing: " .. target.Name)
    else
        clearBV()
        if env.AutoFarmNearest and not env.AutoRaid then setStatus("Searching for mobs...") end
    end
end)

-- Noclip while active
env.VOIDX_ST = RunService.Stepped:Connect(function()
    if not alive() or not (env.AutoFarmNearest or env.AutoRaid) then return end
    local char = player.Character
    if not char then return end
    for _, p in ipairs(char:GetDescendants()) do
        if p:IsA("BasePart") then p.CanCollide = false end
    end
end)

-- Anti-AFK
env.VOIDX_IDLE = player.Idled:Connect(function()
    pcall(function()
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new())
    end)
end)

-- Attack loop
task.spawn(function()
    while alive() do
        if (env.AutoFarmNearest or env.AutoRaid) and isAlive(target) then
            safe("equip", equipMelee)
            safe("attack", killAura)
        end
        RunService.Heartbeat:Wait()
    end
end)

-- Raid loop
task.spawn(function()
    while alive() do
        task.wait(0.5)
        if env.AutoRaid then
            safe("raid", function()
                if not inRaid() then
                    target = nil
                    if not hasChip() then
                        setStatus("Buying chip: " .. RAID_TYPES[raidIndex])
                        buyChip()
                        task.wait(1.5)
                    end
                    if hasChip() then
                        setStatus("Starting raid")
                        local pressed = startRaid()
                        for _ = 1, 12 do
                            if inRaid() then break end
                            task.wait(0.5)
                        end
                        if not inRaid() then
                            setStatus(pressed and "Raid didn't start, retrying" or "Raid button not found")
                            task.wait(2)
                        end
                    else
                        setStatus("No chip (buy failed)")
                        task.wait(3)
                    end
                else
                    local isl, num = currentIsland()
                    setStatus("Raid: island " .. tostring(num or "?") .. "/5")
                    if not findNearestMob(CFG.RAID_RADIUS) then
                        local myRoot = getRoot(player.Character)
                        if isl and myRoot then
                            local cf = isl:IsA("BasePart") and isl.CFrame or (isl:IsA("Model") and isl:GetPivot())
                            if cf then
                                myRoot.CFrame = cf + Vector3.new(0, CFG.HEIGHT_RAID, 0)
                                task.wait(1)
                            end
                        end
                    end
                end
            end)
        end
    end
end)
