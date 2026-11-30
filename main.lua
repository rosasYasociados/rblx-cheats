--[[ Rblx-cheats Launcher v1.0
     Muestra los scripts disponibles en el repositorio de GitHub.
     Filtra main.lua y archivos que no sean .lua
]]

local Players          = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService     = game:GetService("TweenService")
local HttpService      = game:GetService("HttpService")
local CoreGui          = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
local PlayerGui   = LocalPlayer:WaitForChild("PlayerGui")

-- CONFIGURACIÓN DEL REPO
local USER = "rosasYasociados"
local REPO = "rblx-cheats"
local BRANCH = "main"

local API_URL = "https://api.github.com/repos/" .. USER .. "/" .. REPO .. "/contents/"
local RAW_BASE = "https://cdn.jsdelivr.net/gh/" .. USER .. "/" .. REPO .. "@" .. BRANCH .. "/"

local WIN_W, WIN_H = 320, 400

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
    Name = "RblxCheats_Launcher",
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
    Size = UDim2.new(1, -40, 1, 0),
    Position = UDim2.new(0, 10, 0, 0),
    BackgroundTransparency = 1,
    Text = "Rblx-cheats",
    TextColor3 = Color3.fromRGB(235, 235, 245),
    Font = Enum.Font.GothamBold, TextSize = 13,
    TextXAlignment = Enum.TextXAlignment.Left,
}, topBar)

local closeBtn = make("TextButton", {
    Size = UDim2.new(0, 34, 0, 26), Position = UDim2.new(1, -38, 0, 3),
    BackgroundColor3 = Color3.fromRGB(60, 30, 35), Text = "X",
    TextColor3 = Color3.fromRGB(240, 180, 180),
    Font = Enum.Font.GothamBold, TextSize = 14,
    BorderSizePixel = 0, AutoButtonColor = false,
}, topBar)
make("UICorner", { CornerRadius = UDim.new(0, 6) }, closeBtn)

-- Textos
make("TextLabel", {
    Size = UDim2.new(1, -20, 0, 40), Position = UDim2.new(0, 10, 0, 42),
    BackgroundTransparency = 1,
    Text = "Por favor seleccione el script para ejecutar",
    TextColor3 = Color3.fromRGB(220, 220, 235),
    Font = Enum.Font.GothamMedium, TextSize = 14,
    TextWrapped = true,
    TextXAlignment = Enum.TextXAlignment.Left,
}, main)

-- Contenedor de Archivos
local listFrame = make("Frame", {
    Size = UDim2.new(1, -20, 1, -140), Position = UDim2.new(0, 10, 0, 90),
    BackgroundColor3 = Color3.fromRGB(18, 18, 24),
    BorderSizePixel = 0,
}, main)
make("UICorner", { CornerRadius = UDim.new(0, 8) }, listFrame)
make("UIStroke", { Color = Color3.fromRGB(60, 60, 75), Thickness = 1 }, listFrame)

make("TextLabel", {
    Size = UDim2.new(1, -10, 0, 24), Position = UDim2.new(0, 5, 0, 5),
    BackgroundTransparency = 1, Text = "Archivos que cargaron:",
    TextColor3 = Color3.fromRGB(150, 150, 170),
    Font = Enum.Font.GothamBold, TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left,
}, listFrame)

local scroll = make("ScrollingFrame", {
    Size = UDim2.new(1, -10, 1, -35), Position = UDim2.new(0, 5, 0, 30),
    BackgroundTransparency = 1, BorderSizePixel = 0,
    ScrollBarThickness = 4,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, listFrame)
make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, scroll)

-- Status Label (para errores)
local statusLabel = make("TextLabel", {
    Size = UDim2.new(1, -20, 0, 20), Position = UDim2.new(0, 10, 1, -30),
    BackgroundTransparency = 1, Text = "Cargando archivos...",
    TextColor3 = Color3.fromRGB(180, 180, 200),
    Font = Enum.Font.Gotham, TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Center,
}, main)

-- =========================================================
-- LÓGICA
-- =========================================================
local function executeScript(filename)
    statusLabel.Text = "Descargando " .. filename .. "..."
    statusLabel.TextColor3 = Color3.fromRGB(110, 190, 245)
    
    local url = RAW_BASE .. filename
    local ok, code = pcall(function() return game:HttpGet(url, true) end)
    
    if not ok or not code or #code < 50 then
        statusLabel.Text = "Error al descargar el script."
        statusLabel.TextColor3 = Color3.fromRGB(245, 120, 120)
        return
    end
    
    local fn, err = loadstring(code)
    if not fn then
        statusLabel.Text = "Error de sintaxis en el script."
        statusLabel.TextColor3 = Color3.fromRGB(245, 120, 120)
        warn("Error loadstring:", err)
        return
    end
    
    -- Destruir menú y ejecutar
    screen:Destroy()
    pcall(fn)
end

local function formatName(filename)
    -- Quita el .lua, cambia guiones bajos por espacios y pone en Title Case
    local name = filename:gsub("%.lua$", "")
    name = name:gsub("_", " ")
    name = name:gsub("(%a)([%w_']*)", function(first, rest)
        return first:upper() .. rest:lower()
    end)
    return name
end

local function createFileButton(filename, order)
    local displayName = formatName(filename)
    
    local btn = make("TextButton", {
        Size = UDim2.new(1, 0, 0, 36),
        BackgroundColor3 = Color3.fromRGB(30, 30, 40),
        Text = displayName,
        TextColor3 = Color3.fromRGB(235, 235, 245),
        Font = Enum.Font.GothamSemibold, TextSize = 13,
        BorderSizePixel = 0, AutoButtonColor = false,
        LayoutOrder = order,
    }, scroll)
    make("UICorner", { CornerRadius = UDim.new(0, 6) }, btn)
    make("UIStroke", { Color = Color3.fromRGB(60, 60, 75), Thickness = 1 }, btn)
    
    -- Efecto Hover
    btn.MouseEnter:Connect(function()
        TweenService:Create(btn, TweenInfo.new(0.15), { BackgroundColor3 = Color3.fromRGB(46, 120, 90) }):Play()
    end)
    btn.MouseLeave:Connect(function()
        TweenService:Create(btn, TweenInfo.new(0.15), { BackgroundColor3 = Color3.fromRGB(30, 30, 40) }):Play()
    end)
    
    btn.MouseButton1Click:Connect(function()
        executeScript(filename)
    end)
end

local function loadFiles()
    statusLabel.Text = "Obteniendo lista del repositorio..."
    
    local success, result = pcall(function()
        return game:HttpGet(API_URL, true)
    end)
    
    local filesFound = false
    
    if success and result then
        local decodedOk, data = pcall(function()
            return HttpService:JSONDecode(result)
        end)
        
        if decodedOk and type(data) == "table" then
            local order = 0
            for _, file in ipairs(data) do
                -- FILTRO: Solo archivos .lua, ignorar main.lua
                if file.type == "file" 
                and file.name:match("%.lua$") 
                and file.name ~= "main.lua" then
                    createFileButton(file.name, order)
                    order = order + 1
                    filesFound = true
                end
            end
        end
    end
    
    -- Fallback (Si la API falla por Rate Limit)
    if not filesFound then
        statusLabel.Text = "Mostrando archivos locales (API offline)"
        local fallbackFiles = {
            "tools_scripts.lua",
            "kick_catcher.lua",
            "local_chat.lua",
            "natural_disaster.lua"
        }
        for i, fname in ipairs(fallbackFiles) do
            createFileButton(fname, i)
        end
    else
        statusLabel.Text = "Haz clic en un script para ejecutarlo"
        statusLabel.TextColor3 = Color3.fromRGB(120, 230, 150)
    end
end

-- =========================================================
-- CONTROLES BÁSICOS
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

closeBtn.MouseButton1Click:Connect(function()
    screen:Destroy()
end)

-- Arrancar carga
loadFiles()
