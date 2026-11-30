--[[ Tools Scripts v1.0 - Delta Executor
     Interfaz basada en diseño de usuario
     - Sidebar con pestañas Tools / Logs
     - TextInput para el nombre del usuario
     - Give All Tools / Quit All Tools
]]

local Players          = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService     = game:GetService("TweenService")
local CoreGui          = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
local PlayerGui   = LocalPlayer:WaitForChild("PlayerGui")

local WIN_W, WIN_H = 380, 300

-- =========================================================
-- UI BASE
-- =========================================================
local function make(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    if parent then o.Parent = parent end
    return o
end

local screen = make("ScreenGui", {
    Name = "ToolsScripts_" .. tostring(math.random(1, 99999)),
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    DisplayOrder = 999,
})
pcall(function() screen.Parent = CoreGui end)
if not screen.Parent then screen.Parent = PlayerGui end

local main = make("Frame", {
    Name = "Main",
    Size = UDim2.new(0, WIN_W, 0, WIN_H),
    Position = UDim2.new(0.5, -WIN_W/2, 0.5, -WIN_H/2),
    BackgroundColor3 = Color3.fromRGB(22, 22, 28),
    BorderSizePixel = 0,
    ClipsDescendants = true,
}, screen)
make("UICorner", { CornerRadius = UDim.new(0, 10) }, main)
make("UIStroke", { Color = Color3.fromRGB(70, 70, 90), Thickness = 1.5 }, main)

-- Topbar
local topBar = make("Frame", {
    Size = UDim2.new(1, 0, 0, 32),
    BackgroundColor3 = Color3.fromRGB(30, 30, 40),
    BorderSizePixel = 0,
}, main)
make("UICorner", { CornerRadius = UDim.new(0, 10) }, topBar)

make("TextLabel", {
    Size = UDim2.new(1, -120, 1, 0),
    Position = UDim2.new(0, 10, 0, 0),
    BackgroundTransparency = 1,
    Text = "Tools Scripts",
    TextColor3 = Color3.fromRGB(235, 235, 245),
    Font = Enum.Font.GothamBold, TextSize = 13,
    TextXAlignment = Enum.TextXAlignment.Left,
}, topBar)

local minBtn = make("TextButton", {
    Size = UDim2.new(0, 34, 0, 26), Position = UDim2.new(1, -114, 0, 3),
    BackgroundColor3 = Color3.fromRGB(45, 45, 60), Text = "-",
    TextColor3 = Color3.fromRGB(220, 220, 235),
    Font = Enum.Font.GothamBold, TextSize = 18,
    BorderSizePixel = 0, AutoButtonColor = false,
}, topBar)
make("UICorner", { CornerRadius = UDim.new(0, 6) }, minBtn)

local hideBtn = make("TextButton", {
    Size = UDim2.new(0, 34, 0, 26), Position = UDim2.new(1, -76, 0, 3),
    BackgroundColor3 = Color3.fromRGB(45, 45, 60), Text = "◐",
    TextColor3 = Color3.fromRGB(220, 220, 235),
    Font = Enum.Font.GothamBold, TextSize = 16,
    BorderSizePixel = 0, AutoButtonColor = false,
}, topBar)
make("UICorner", { CornerRadius = UDim.new(0, 6) }, hideBtn)

local closeBtn = make("TextButton", {
    Size = UDim2.new(0, 34, 0, 26), Position = UDim2.new(1, -38, 0, 3),
    BackgroundColor3 = Color3.fromRGB(60, 30, 35), Text = "x",
    TextColor3 = Color3.fromRGB(240, 180, 180),
    Font = Enum.Font.GothamBold, TextSize = 16,
    BorderSizePixel = 0, AutoButtonColor = false,
}, topBar)
make("UICorner", { CornerRadius = UDim.new(0, 6) }, closeBtn)

-- =========================================================
-- SIDEBAR (Izquierda)
-- =========================================================
local sidebar = make("Frame", {
    Size = UDim2.new(0, 100, 1, -32),
    Position = UDim2.new(0, 0, 0, 32),
    BackgroundColor3 = Color3.fromRGB(25, 25, 32),
    BorderSizePixel = 0,
}, main)

-- Separador
make("Frame", {
    Size = UDim2.new(0, 1, 1, 0), Position = UDim2.new(1, -1, 0, 0),
    BackgroundColor3 = Color3.fromRGB(50, 50, 65), BorderSizePixel = 0,
}, sidebar)

make("TextLabel", {
    Size = UDim2.new(1, -10, 0, 30), Position = UDim2.new(0, 5, 0, 5),
    BackgroundTransparency = 1, Text = "GENERAL",
    TextColor3 = Color3.fromRGB(150, 150, 170),
    Font = Enum.Font.GothamBold, TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left,
}, sidebar)

local toolsTabBtn = make("TextButton", {
    Size = UDim2.new(1, -10, 0, 32), Position = UDim2.new(0, 5, 0, 35),
    BackgroundColor3 = Color3.fromRGB(40, 40, 50), Text = "Tools",
    TextColor3 = Color3.fromRGB(235, 235, 245),
    Font = Enum.Font.GothamSemibold, TextSize = 13,
    BorderSizePixel = 0, AutoButtonColor = false,
}, sidebar)
make("UICorner", { CornerRadius = UDim.new(0, 6) }, toolsTabBtn)

local logsTabBtn = make("TextButton", {
    Size = UDim2.new(1, -10, 0, 30), Position = UDim2.new(0, 5, 1, -35),
    BackgroundColor3 = Color3.fromRGB(40, 40, 50), Text = "Logs",
    TextColor3 = Color3.fromRGB(235, 235, 245),
    Font = Enum.Font.GothamSemibold, TextSize = 13,
    BorderSizePixel = 0, AutoButtonColor = false,
}, sidebar)
make("UICorner", { CornerRadius = UDim.new(0, 6) }, logsTabBtn)

-- =========================================================
-- ÁREA DE CONTENIDO (Derecha)
-- =========================================================
local contentArea = make("Frame", {
    Size = UDim2.new(1, -100, 1, -32),
    Position = UDim2.new(0, 100, 0, 32),
    BackgroundTransparency = 1,
}, main)

-- PÁGINA: TOOLS
local toolsPage = make("Frame", {
    Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Visible = true,
}, contentArea)

make("TextLabel", {
    Size = UDim2.new(1, -20, 0, 20), Position = UDim2.new(0, 10, 0, 15),
    BackgroundTransparency = 1, Text = "Nombre del usuario:",
    TextColor3 = Color3.fromRGB(200, 200, 215),
    Font = Enum.Font.Gotham, TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Left,
}, toolsPage)

local userInput = make("TextBox", {
    Size = UDim2.new(1, -20, 0, 32), Position = UDim2.new(0, 10, 0, 38),
    BackgroundColor3 = Color3.fromRGB(18, 18, 24),
    Text = "", PlaceholderText = "Ej: chavixq",
    PlaceholderColor3 = Color3.fromRGB(100, 100, 120),
    TextColor3 = Color3.fromRGB(240, 240, 245),
    Font = Enum.Font.GothamSemibold, TextSize = 13,
    BorderSizePixel = 0, ClearTextOnFocus = false,
}, toolsPage)
make("UICorner", { CornerRadius = UDim.new(0, 6) }, userInput)
make("UIStroke", { Color = Color3.fromRGB(60, 60, 75), Thickness = 1 }, userInput)

local giveBtn = make("TextButton", {
    Size = UDim2.new(1, -20, 0, 42), Position = UDim2.new(0, 10, 0, 85),
    BackgroundColor3 = Color3.fromRGB(46, 120, 90),
    Text = "Give [user] all tools",
    TextColor3 = Color3.fromRGB(240, 255, 245),
    Font = Enum.Font.GothamBold, TextSize = 13,
    BorderSizePixel = 0, AutoButtonColor = false,
}, toolsPage)
make("UICorner", { CornerRadius = UDim.new(0, 8) }, giveBtn)

local quitBtn = make("TextButton", {
    Size = UDim2.new(1, -20, 0, 42), Position = UDim2.new(0, 10, 0, 135),
    BackgroundColor3 = Color3.fromRGB(90, 40, 45),
    Text = "Quit [user] all tools",
    TextColor3 = Color3.fromRGB(255, 220, 220),
    Font = Enum.Font.GothamBold, TextSize = 13,
    BorderSizePixel = 0, AutoButtonColor = false,
}, toolsPage)
make("UICorner", { CornerRadius = UDim.new(0, 8) }, quitBtn)

-- PÁGINA: LOGS
local logsPage = make("Frame", {
    Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Visible = false,
}, contentArea)

local logScroll = make("ScrollingFrame", {
    Size = UDim2.new(1, -20, 1, -20), Position = UDim2.new(0, 10, 0, 10),
    BackgroundColor3 = Color3.fromRGB(18, 18, 24),
    BorderSizePixel = 0, ScrollBarThickness = 4,
    CanvasSize = UDim2.new(0, 0, 0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, logsPage)
make("UICorner", { CornerRadius = UDim.new(0, 6) }, logScroll)
make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, logScroll)
make("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, logScroll)

-- Cambio de pestañas
toolsTabBtn.MouseButton1Click:Connect(function()
    toolsPage.Visible = true; logsPage.Visible = false
    toolsTabBtn.BackgroundColor3 = Color3.fromRGB(40, 40, 50)
    logsTabBtn.BackgroundColor3 = Color3.fromRGB(25, 25, 32)
end)

logsTabBtn.MouseButton1Click:Connect(function()
    toolsPage.Visible = false; logsPage.Visible = true
    logsTabBtn.BackgroundColor3 = Color3.fromRGB(40, 40, 50)
    toolsTabBtn.BackgroundColor3 = Color3.fromRGB(25, 25, 32)
end)
toolsTabBtn.BackgroundColor3 = Color3.fromRGB(40, 40, 50) -- default

-- =========================================================
-- LÓGICA Y LOGS
-- =========================================================
local logCounter = 0

local function log(msg, color)
    logCounter = logCounter + 1
    local t = os.date("%H:%M:%S")
    local label = make("TextLabel", {
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1, Text = "[" .. t .. "] " .. msg,
        TextColor3 = color or Color3.fromRGB(200, 200, 215),
        Font = Enum.Font.Code, TextSize = 11,
        TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
        LayoutOrder = logCounter,
    }, logScroll)
    
    task.defer(function()
        logScroll.CanvasPosition = Vector2.new(0, logScroll.AbsoluteCanvasSize.Y)
    end)
end

local function getTargetUser()
    local name = userInput.Text
    if name == "" then return nil, "El nombre está vacío" end
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr.Name:lower() == name:lower() then return plr, nil end
    end
    return nil, "Usuario incorrecto"
end

local function getAllToolsInGame()
    local tools = {}
    -- Buscar en ReplicatedStorage y Workspace (ignorando inventarios)
    for _, obj in ipairs(game:GetDescendants()) do
        if obj:IsA("Tool") then
            local inPlayer = false
            local parent = obj.Parent
            while parent and parent ~= game do
                if parent:IsA("Player") or parent:IsA("Backpack") or (parent:IsA("Model") and Players:GetPlayerFromCharacter(parent)) then
                    inPlayer = true
                    break
                end
                parent = parent.Parent
            end
            if not inPlayer then
                table.insert(tools, obj)
            end
        end
    end
    -- Remover duplicados por nombre
    local uniqueTools = {}
    local seen = {}
    for _, t in ipairs(tools) do
        if not seen[t.Name] then
            seen[t.Name] = true
            table.insert(uniqueTools, t)
        end
    end
    return uniqueTools
end

local function clearUserTools(plr)
    local count = 0
    local backpack = plr:FindFirstChild("Backpack")
    if backpack then
        for _, item in ipairs(backpack:GetChildren()) do
            if item:IsA("Tool") then item:Destroy(); count = count + 1 end
        end
    end
    if plr.Character then
        for _, item in ipairs(plr.Character:GetChildren()) do
            if item:IsA("Tool") then item:Destroy(); count = count + 1 end
        end
    end
    return count
end

-- =========================================================
-- EVENTOS DE BOTONES
-- =========================================================
giveBtn.MouseButton1Click:Connect(function()
    local target, err = getTargetUser()
    if not target then
        log("Error: " .. err, Color3.fromRGB(245, 120, 120))
        return
    end

    local availableTools = getAllToolsInGame()
    if #availableTools == 0 then
        log("Error: No se puede hacer esta acción, Razon: No se encontraron tools en el juego", Color3.fromRGB(245, 120, 120))
        return
    end

    local success, actionErr = pcall(function()
        local backpack = target:FindFirstChild("Backpack") or target:WaitForChild("Backpack", 2)
        if not backpack then error("El usuario no tiene Backpack") end

        -- Verificar si ya tiene todas
        local hasAll = true
        for _, t in ipairs(availableTools) do
            if not backpack:FindFirstChild(t.Name) and not (target.Character and target.Character:FindFirstChild(t.Name)) then
                hasAll = false
                break
            end
        end

        if hasAll then
            -- Borrar las viejas y dar nuevas
            clearUserTools(target)
            for _, t in ipairs(availableTools) do
                t:Clone().Parent = backpack
            end
            log("El usuario tenia las tools, entonces se le volvieron a dar y le quitamos las antiguas", Color3.fromRGB(245, 190, 110))
        else
            -- Dar solo las que faltan
            for _, t in ipairs(availableTools) do
                if not backpack:FindFirstChild(t.Name) and not (target.Character and target.Character:FindFirstChild(t.Name)) then
                    t:Clone().Parent = backpack
                end
            end
            log(target.Name .. " Ahora tiene todos los tools", Color3.fromRGB(120, 230, 150))
        end
    end)

    if not success then
        log("Error: No se puede hacer esta acción, Razon: " .. tostring(actionErr), Color3.fromRGB(245, 120, 120))
    end
end)

quitBtn.MouseButton1Click:Connect(function()
    local target, err = getTargetUser()
    if not target then
        log("Error: " .. err, Color3.fromRGB(245, 120, 120))
        return
    end

    local success, actionErr = pcall(function()
        local count = clearUserTools(target)
        if count > 0 then
            log("Se le quitaron " .. count .. " tools a " .. target.Name, Color3.fromRGB(120, 230, 150))
        else
            log("El usuario no tenia tools para quitar", Color3.fromRGB(245, 190, 110))
        end
    end)

    if not success then
        log("Error: No se puede hacer esta acción, Razon: " .. tostring(actionErr), Color3.fromRGB(245, 120, 120))
    end
end)

-- =========================================================
-- DRAG, MINIMIZE, HIDE, CLOSE
-- =========================================================
local dragging, dragStart, startPos = false, nil, nil
topBar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true; dragStart = input.Position; startPos = main.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then dragging = false end
        end)
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local d = input.Position - dragStart
        main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
    end
end)

local minimized = false
local expandedSize = UDim2.new(0, WIN_W, 0, WIN_H)
local collapsedSize = UDim2.new(0, WIN_W, 0, 32)

minBtn.MouseButton1Click:Connect(function()
    minimized = not minimized
    TweenService:Create(main, TweenInfo.new(0.25), { Size = minimized and collapsedSize or expandedSize }):Play()
    sidebar.Visible = not minimized
    contentArea.Visible = not minimized
    minBtn.Text = minimized and "+" or "-"
end)

local reopenBtn = make("TextButton", {
    Size = UDim2.new(0, 52, 0, 52), Position = UDim2.new(1, -68, 0, 68),
    BackgroundColor3 = Color3.fromRGB(40, 60, 90), BackgroundTransparency = 0.15,
    Text = "🔧", TextColor3 = Color3.fromRGB(220, 240, 255),
    Font = Enum.Font.GothamBold, TextSize = 22,
    BorderSizePixel = 0, AutoButtonColor = false, Visible = false,
}, screen)
make("UICorner", { CornerRadius = UDim.new(1, 0) }, reopenBtn)
make("UIStroke", { Color = Color3.fromRGB(100, 150, 200), Thickness = 2 }, reopenBtn)

local hidden = false
local function setHidden(h)
    hidden = h; main.Visible = not h; reopenBtn.Visible = h
end

hideBtn.MouseButton1Click:Connect(function() setHidden(true) end)
reopenBtn.MouseButton1Click:Connect(function() setHidden(false) end)

closeBtn.MouseButton1Click:Connect(function()
    screen:Destroy()
end)

-- Entrada
main.Size = UDim2.new(0, 0, 0, 0)
TweenService:Create(main, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
    Size = UDim2.new(0, WIN_W, 0, WIN_H),
}):Play()

log("Tools Scripts cargado.", Color3.fromRGB(120, 230, 150))
