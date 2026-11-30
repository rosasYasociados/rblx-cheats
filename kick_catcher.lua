--[[ Kick Catcher v3.1 - Kick Interceptor + Trace Logger
     Standalone | Delta Executor | Mobile/Tablet/Desktop
     Interfaz consistente con Local Chat

     Features:
     - Interceptar kicks client-side (toggle independiente)
     - Trace remotes sospechosos con resumen agrupado (toggle independiente)
     - Rejoin al JobId guardado con TTL de 1 hora + deep link fallback
     - Export de log al portapapeles (ordenado)
     - Migración automática desde AntiBan_v2_config.json

     Changelog v3.1:
     - Fix: realKick usa solo fallback (no invoca originalNamecall directo)
     - Fix: InvokeServer captura RemoteFunction también
     - Fix: Export ordenado por LayoutOrder
     - Fix: cleanupOwnTraces sin prefijo KickCat (evita destruir objetos ajenos)
     - Fix: migración limpia savedJobId explícitamente
     - Fix: eliminados prints vacíos de cleanup
     - Fix: typeof redundante removido del hook
     - Add: rejoin v2 con deep link fallback
]]

local Players          = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService     = game:GetService("TweenService")
local TeleportService  = game:GetService("TeleportService")
local HttpService      = game:GetService("HttpService")
local CoreGui          = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
local PlayerGui   = LocalPlayer:WaitForChild("PlayerGui")

local CONFIG_FILE  = "KickCatcher_config.json"
local OLD_CONFIG   = "AntiBan_v2_config.json"
local TTL_SECONDS  = 3600
local MAX_LOGS     = 200
local MAX_REMOTES  = 50
local WIN_W, WIN_H = 340, 580

local State = {
    interceptKicks = true,
    traceRemotes   = true,
    hidden         = false,
    minimized      = false,
    ghostActive    = false,
    currentGhostMode = "kick",
    savedJobId     = nil,
    savedJobIdTime = nil,
    savedPlaceId   = nil,
    lastKickReason = nil,
    logs           = {},
    recentRemotes  = {},
    kickHookInstalled = false,
    originalNamecall = nil,
    pendingRejoinOffer = false,
    rejoinDismissedFor = nil,
}

local function log(...) print("[KickCatcher]", ...) end

-- ============ MIGRACIÓN (fix: limpia savedJobId) ============
local function migrateOldConfig()
    pcall(function()
        if type(isfile) ~= "function" or type(readfile) ~= "function"
        or type(writefile) ~= "function" then return end
        if not isfile(OLD_CONFIG) or isfile(CONFIG_FILE) then return end

        local content = readfile(OLD_CONFIG)
        if not content or #content == 0 then return end

        local ok, d = pcall(function() return HttpService:JSONDecode(content) end)
        if ok and type(d) == "table" then
            -- Migrar preferencias y logs, pero NO el JobId (puede ser viejo)
            d.savedJobId     = nil
            d.savedJobIdTime = nil
            d.savedPlaceId   = nil
            writefile(CONFIG_FILE, HttpService:JSONEncode(d))
            print("[KickCatcher] Migrated from " .. OLD_CONFIG .. " (savedJobId cleared)")
        end
    end)
end
migrateOldConfig()

-- ============ PERSISTENCIA ============
local function saveState()
    pcall(function()
        if type(writefile) == "function" then
            writefile(CONFIG_FILE, HttpService:JSONEncode({
                interceptKicks     = State.interceptKicks,
                traceRemotes       = State.traceRemotes,
                savedJobId         = State.savedJobId,
                savedJobIdTime     = State.savedJobIdTime,
                savedPlaceId       = State.savedPlaceId,
                lastKickReason     = State.lastKickReason,
                logs               = State.logs,
                rejoinDismissedFor = State.rejoinDismissedFor,
            }))
        end
    end)
end

local function loadState()
    pcall(function()
        if type(isfile) == "function" and isfile(CONFIG_FILE)
        and type(readfile) == "function" then
            local d = HttpService:JSONDecode(readfile(CONFIG_FILE))
            if type(d) == "table" then
                State.interceptKicks = d.interceptKicks ~= false
                State.traceRemotes   = d.traceRemotes ~= false
                State.savedJobId     = d.savedJobId
                State.savedJobIdTime = tonumber(d.savedJobIdTime) or nil
                State.savedPlaceId   = d.savedPlaceId
                State.lastKickReason = d.lastKickReason
                State.logs           = type(d.logs) == "table" and d.logs or {}
                State.rejoinDismissedFor = d.rejoinDismissedFor
            end
        end
    end)
end
loadState()

-- TTL check
if State.savedJobId and State.savedJobId ~= ""
and State.savedJobId ~= game.JobId then
    local age = os.time() - (State.savedJobIdTime or 0)
    if age > TTL_SECONDS then
        log("[TTL] savedJobId expiró (edad:", age, "s)")
        State.savedJobId     = nil
        State.savedJobIdTime = nil
        State.savedPlaceId   = nil
        saveState()
    end
end

-- Detectar cambio de servidor
if State.savedJobId and State.savedJobId ~= ""
and State.savedJobId ~= game.JobId
and State.rejoinDismissedFor ~= State.savedJobId then
    State.pendingRejoinOffer = true
    log("Cambio de servidor. Previo:", State.savedJobId, "Actual:", game.JobId)
end

-- ============ UI HELPERS ============
local function make(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props) do o[k] = v end
    if parent then o.Parent = parent end
    return o
end

local screen = make("ScreenGui", {
    Name = "KickCatcher_" .. tostring(math.random(1, 99999)),
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    DisplayOrder = 999,
})
pcall(function() screen.Parent = CoreGui end)
if not screen.Parent then screen.Parent = PlayerGui end

local root = make("Frame", {
    Size = UDim2.new(1, 0, 1, 0),
    BackgroundTransparency = 1,
    ZIndex = 10,
}, screen)

local uiScale = Instance.new("UIScale")
uiScale.Parent = root

local function computeScale()
    local cam = workspace.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
    if vp.Y < 600 then return math.clamp(vp.Y / 700, 0.5, 1) end
    return 1
end
uiScale.Scale = computeScale()
pcall(function()
    workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
        uiScale.Scale = computeScale()
    end)
end)

-- ============ MAIN PANEL ============
local main = make("Frame", {
    Name = "Main",
    Size = UDim2.new(0, WIN_W, 0, WIN_H),
    Position = UDim2.new(0.5, -WIN_W/2, 0.5, -WIN_H/2),
    BackgroundColor3 = Color3.fromRGB(22, 22, 28),
    BorderSizePixel = 0,
    ClipsDescendants = true,
}, root)
make("UICorner", { CornerRadius = UDim.new(0, 10) }, main)
make("UIStroke", { Color = Color3.fromRGB(70, 70, 90), Thickness = 1.5 }, main)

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
    Text = "Kick Catcher v3.1",
    TextColor3 = Color3.fromRGB(235, 235, 245),
    Font = Enum.Font.GothamBold, TextSize = 13,
    TextXAlignment = Enum.TextXAlignment.Left,
}, topBar)

local minBtn = make("TextButton", {
    Size = UDim2.new(0, 34, 0, 26),
    Position = UDim2.new(1, -114, 0, 3),
    BackgroundColor3 = Color3.fromRGB(45, 45, 60),
    Text = "-", TextColor3 = Color3.fromRGB(220, 220, 235),
    Font = Enum.Font.GothamBold, TextSize = 18,
    BorderSizePixel = 0, AutoButtonColor = false,
}, topBar)
make("UICorner", { CornerRadius = UDim.new(0, 6) }, minBtn)

local hideBtn = make("TextButton", {
    Size = UDim2.new(0, 34, 0, 26),
    Position = UDim2.new(1, -76, 0, 3),
    BackgroundColor3 = Color3.fromRGB(45, 45, 60),
    Text = "◐", TextColor3 = Color3.fromRGB(220, 220, 235),
    Font = Enum.Font.GothamBold, TextSize = 16,
    BorderSizePixel = 0, AutoButtonColor = false,
}, topBar)
make("UICorner", { CornerRadius = UDim.new(0, 6) }, hideBtn)

local closeBtn = make("TextButton", {
    Size = UDim2.new(0, 34, 0, 26),
    Position = UDim2.new(1, -38, 0, 3),
    BackgroundColor3 = Color3.fromRGB(60, 30, 35),
    Text = "x", TextColor3 = Color3.fromRGB(240, 180, 180),
    Font = Enum.Font.GothamBold, TextSize = 16,
    BorderSizePixel = 0, AutoButtonColor = false,
}, topBar)
make("UICorner", { CornerRadius = UDim.new(0, 6) }, closeBtn)

-- Hook indicator
local indicatorFrame = make("Frame", {
    Size = UDim2.new(1, -16, 0, 20),
    Position = UDim2.new(0, 8, 0, 38),
    BackgroundTransparency = 1,
}, main)

local indicatorDot = make("Frame", {
    Size = UDim2.new(0, 8, 0, 8),
    Position = UDim2.new(0, 0, 0.5, -4),
    BackgroundColor3 = Color3.fromRGB(120, 120, 130),
    BorderSizePixel = 0,
}, indicatorFrame)
make("UICorner", { CornerRadius = UDim.new(1, 0) }, indicatorDot)

local indicatorLabel = make("TextLabel", {
    Size = UDim2.new(1, -16, 1, 0),
    Position = UDim2.new(0, 16, 0, 0),
    BackgroundTransparency = 1,
    Text = "Hook: comprobando...",
    TextColor3 = Color3.fromRGB(180, 180, 200),
    Font = Enum.Font.GothamSemibold, TextSize = 11,
    TextXAlignment = Enum.TextXAlignment.Left,
}, indicatorFrame)

-- Toggle 1: Interceptar kicks
local toggle1Frame = make("Frame", {
    Size = UDim2.new(1, -16, 0, 46),
    Position = UDim2.new(0, 8, 0, 64),
    BackgroundColor3 = Color3.fromRGB(30, 30, 40),
    BorderSizePixel = 0,
}, main)
make("UICorner", { CornerRadius = UDim.new(0, 6) }, toggle1Frame)
make("UIStroke", { Color = Color3.fromRGB(60, 60, 75), Thickness = 1 }, toggle1Frame)

make("TextLabel", {
    Size = UDim2.new(1, -80, 1, 0),
    Position = UDim2.new(0, 12, 0, 0),
    BackgroundTransparency = 1,
    Text = "Interceptar kicks",
    TextColor3 = Color3.fromRGB(230, 230, 240),
    Font = Enum.Font.GothamSemibold, TextSize = 14,
    TextXAlignment = Enum.TextXAlignment.Left,
}, toggle1Frame)

local toggle1Btn = make("TextButton", {
    Size = UDim2.new(0, 60, 0, 28),
    Position = UDim2.new(1, -70, 0, 9),
    BackgroundColor3 = State.interceptKicks and Color3.fromRGB(46, 120, 90) or Color3.fromRGB(60, 60, 75),
    Text = State.interceptKicks and "ON" or "OFF",
    TextColor3 = Color3.fromRGB(240, 240, 245),
    Font = Enum.Font.GothamBold, TextSize = 12,
    BorderSizePixel = 0, AutoButtonColor = false,
}, toggle1Frame)
make("UICorner", { CornerRadius = UDim.new(0, 6) }, toggle1Btn)

-- Toggle 2: Trace remotes
local toggle2Frame = make("Frame", {
    Size = UDim2.new(1, -16, 0, 46),
    Position = UDim2.new(0, 8, 0, 116),
    BackgroundColor3 = Color3.fromRGB(30, 30, 40),
    BorderSizePixel = 0,
}, main)
make("UICorner", { CornerRadius = UDim.new(0, 6) }, toggle2Frame)
make("UIStroke", { Color = Color3.fromRGB(60, 60, 75), Thickness = 1 }, toggle2Frame)

make("TextLabel", {
    Size = UDim2.new(1, -80, 1, 0),
    Position = UDim2.new(0, 12, 0, 0),
    BackgroundTransparency = 1,
    Text = "Trace remotes",
    TextColor3 = Color3.fromRGB(230, 230, 240),
    Font = Enum.Font.GothamSemibold, TextSize = 14,
    TextXAlignment = Enum.TextXAlignment.Left,
}, toggle2Frame)

local toggle2Btn = make("TextButton", {
    Size = UDim2.new(0, 60, 0, 28),
    Position = UDim2.new(1, -70, 0, 9),
    BackgroundColor3 = State.traceRemotes and Color3.fromRGB(46, 120, 90) or Color3.fromRGB(60, 60, 75),
    Text = State.traceRemotes and "ON" or "OFF",
    TextColor3 = Color3.fromRGB(240, 240, 245),
    Font = Enum.Font.GothamBold, TextSize = 12,
    BorderSizePixel = 0, AutoButtonColor = false,
}, toggle2Frame)
make("UICorner", { CornerRadius = UDim.new(0, 6) }, toggle2Btn)

-- Rejoin button
local rejoinBtn = make("TextButton", {
    Size = UDim2.new(1, -16, 0, 32),
    Position = UDim2.new(0, 8, 0, 168),
    BackgroundColor3 = Color3.fromRGB(40, 40, 50),
    Text = "↻  Volver (sin historial)",
    TextColor3 = Color3.fromRGB(200, 200, 215),
    Font = Enum.Font.GothamSemibold, TextSize = 13,
    BorderSizePixel = 0, AutoButtonColor = false,
}, main)
make("UICorner", { CornerRadius = UDim.new(0, 6) }, rejoinBtn)
make("UIStroke", { Color = Color3.fromRGB(70, 70, 90), Thickness = 1 }, rejoinBtn)

-- Test rejoin button
local testBtn = make("TextButton", {
    Size = UDim2.new(1, -16, 0, 32),
    Position = UDim2.new(0, 8, 0, 206),
    BackgroundColor3 = Color3.fromRGB(120, 90, 40),
    Text = "⚡  Probar rejoin",
    TextColor3 = Color3.fromRGB(255, 235, 200),
    Font = Enum.Font.GothamSemibold, TextSize = 13,
    BorderSizePixel = 0, AutoButtonColor = false,
}, main)
make("UICorner", { CornerRadius = UDim.new(0, 6) }, testBtn)
make("UIStroke", { Color = Color3.fromRGB(180, 140, 60), Thickness = 1 }, testBtn)

local function updateRejoinBtn()
    if State.savedJobId and State.savedJobId ~= "" then
        rejoinBtn.BackgroundColor3 = Color3.fromRGB(46, 120, 90)
        rejoinBtn.Text = "↻  Volver al servidor anterior"
        rejoinBtn.TextColor3 = Color3.fromRGB(240, 255, 245)
    else
        rejoinBtn.BackgroundColor3 = Color3.fromRGB(40, 40, 50)
        rejoinBtn.Text = "↻  Volver (sin historial)"
        rejoinBtn.TextColor3 = Color3.fromRGB(200, 200, 215)
    end
end
updateRejoinBtn()

-- Log title + Export + Clear
local logTitle = make("TextLabel", {
    Size = UDim2.new(0, 100, 0, 22),
    Position = UDim2.new(0, 12, 0, 244),
    BackgroundTransparency = 1,
    Text = "Log",
    TextColor3 = Color3.fromRGB(180, 180, 200),
    Font = Enum.Font.GothamBold, TextSize = 13,
    TextXAlignment = Enum.TextXAlignment.Left,
}, main)

local exportBtn = make("TextButton", {
    Size = UDim2.new(0, 80, 0, 22),
    Position = UDim2.new(1, -168, 0, 244),
    BackgroundColor3 = Color3.fromRGB(40, 60, 90),
    Text = "📋 Copiar",
    TextColor3 = Color3.fromRGB(200, 220, 245),
    Font = Enum.Font.GothamSemibold, TextSize = 11,
    BorderSizePixel = 0, AutoButtonColor = false,
}, main)
make("UICorner", { CornerRadius = UDim.new(0, 5) }, exportBtn)

local clearLogsBtn = make("TextButton", {
    Size = UDim2.new(0, 80, 0, 22),
    Position = UDim2.new(1, -84, 0, 244),
    BackgroundColor3 = Color3.fromRGB(60, 30, 35),
    Text = "Borrar",
    TextColor3 = Color3.fromRGB(240, 180, 180),
    Font = Enum.Font.GothamSemibold, TextSize = 11,
    BorderSizePixel = 0, AutoButtonColor = false,
}, main)
make("UICorner", { CornerRadius = UDim.new(0, 5) }, clearLogsBtn)

local logScroll = make("ScrollingFrame", {
    Size = UDim2.new(1, -16, 1, -280),
    Position = UDim2.new(0, 8, 0, 272),
    BackgroundColor3 = Color3.fromRGB(18, 18, 24),
    BorderSizePixel = 0,
    ScrollBarThickness = 6,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
    ScrollingEnabled = true,
    ScrollingDirection = Enum.ScrollingDirection.Y,
}, main)
make("UICorner", { CornerRadius = UDim.new(0, 6) }, logScroll)
make("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }, logScroll)
make("UIPadding", {
    PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6),
    PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8),
}, logScroll)

-- ============ GHOST OVERLAY ============
local overlay = make("TextButton", {
    Name = "GhostOverlay",
    Size = UDim2.new(1, 0, 1, 0),
    BackgroundColor3 = Color3.fromRGB(0, 0, 0),
    BackgroundTransparency = 1,
    Text = "", AutoButtonColor = false,
    Visible = false,
    ZIndex = 60,
}, screen)

local card = make("Frame", {
    Size = UDim2.new(0, 360, 0, 320),
    Position = UDim2.new(0.5, 0, 0.5, 0),
    AnchorPoint = Vector2.new(0.5, 0.5),
    BackgroundColor3 = Color3.fromRGB(22, 22, 28),
    BorderSizePixel = 0,
    ZIndex = 61,
}, overlay)
make("UICorner", { CornerRadius = UDim.new(0, 12) }, card)
make("UIStroke", { Color = Color3.fromRGB(245, 190, 110), Thickness = 2 }, card)

local cardScale = Instance.new("UIScale")
cardScale.Parent = card
cardScale.Scale = computeScale()

local cardTitle = make("TextLabel", {
    Size = UDim2.new(1, -24, 0, 28),
    Position = UDim2.new(0, 12, 0, 18),
    BackgroundTransparency = 1,
    Text = "Kick interceptado",
    TextColor3 = Color3.fromRGB(245, 190, 110),
    Font = Enum.Font.GothamBold, TextSize = 20,
    TextXAlignment = Enum.TextXAlignment.Center,
    ZIndex = 62,
}, card)

local cardSubtitle = make("TextLabel", {
    Size = UDim2.new(1, -24, 0, 60),
    Position = UDim2.new(0, 12, 0, 54),
    BackgroundTransparency = 1,
    Text = "El juego intentó expulsarte.\nTu cliente rechazó la llamada.",
    TextColor3 = Color3.fromRGB(235, 235, 245),
    Font = Enum.Font.GothamSemibold, TextSize = 13,
    TextWrapped = true,
    TextXAlignment = Enum.TextXAlignment.Center,
    TextYAlignment = Enum.TextYAlignment.Center,
    ZIndex = 62,
}, card)

local ghostReason = make("TextLabel", {
    Size = UDim2.new(1, -24, 0, 44),
    Position = UDim2.new(0, 12, 0, 122),
    BackgroundTransparency = 1,
    Text = "Razón: ?",
    TextColor3 = Color3.fromRGB(160, 160, 180),
    Font = Enum.Font.Code, TextSize = 11,
    TextWrapped = true,
    TextXAlignment = Enum.TextXAlignment.Center,
    TextYAlignment = Enum.TextYAlignment.Center,
    ZIndex = 62,
}, card)

local cardQuestion = make("TextLabel", {
    Size = UDim2.new(1, -24, 0, 24),
    Position = UDim2.new(0, 12, 0, 174),
    BackgroundTransparency = 1,
    Text = "¿Quieres reconectar al servidor anterior?",
    TextColor3 = Color3.fromRGB(220, 220, 235),
    Font = Enum.Font.GothamSemibold, TextSize = 13,
    TextXAlignment = Enum.TextXAlignment.Center,
    ZIndex = 62,
}, card)

local RW = 140
local ghostYes = make("TextButton", {
    Size = UDim2.new(0, RW, 0, 40),
    Position = UDim2.new(0.5, -RW - 8, 0, 222),
    BackgroundColor3 = Color3.fromRGB(46, 120, 90),
    Text = "Sí, volver",
    TextColor3 = Color3.fromRGB(240, 255, 245),
    Font = Enum.Font.GothamBold, TextSize = 15,
    BorderSizePixel = 0, AutoButtonColor = false,
    ZIndex = 62,
}, card)
make("UICorner", { CornerRadius = UDim.new(0, 8) }, ghostYes)

local ghostNo = make("TextButton", {
    Size = UDim2.new(0, RW, 0, 40),
    Position = UDim2.new(0.5, 8, 0, 222),
    BackgroundColor3 = Color3.fromRGB(60, 30, 35),
    Text = "No, continuar",
    TextColor3 = Color3.fromRGB(240, 180, 180),
    Font = Enum.Font.GothamBold, TextSize = 15,
    BorderSizePixel = 0, AutoButtonColor = false,
    ZIndex = 62,
}, card)
make("UICorner", { CornerRadius = UDim.new(0, 8) }, ghostNo)

-- ============ LOGS ============
local logCounter = 0

local function timestamp()
    local t = os.date("*t")
    return string.format("[%02d:%02d:%02d]", t.hour, t.min, t.sec)
end

local function addLogEntry(text, color)
    logCounter = logCounter + 1
    local label = make("TextLabel", {
        Size = UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 1,
        Text = text,
        TextColor3 = color or Color3.fromRGB(200, 200, 215),
        Font = Enum.Font.Code, TextSize = 11,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        LayoutOrder = logCounter,
    }, logScroll)
    task.defer(function()
        logScroll.CanvasPosition = Vector2.new(0, logScroll.AbsoluteCanvasSize.Y)
    end)
    return label
end

local function logEvent(text, source, color)
    local entry = { time = os.time(), text = text or "?", source = source or "system" }
    table.insert(State.logs, entry)
    if #State.logs > MAX_LOGS then table.remove(State.logs, 1) end
    addLogEntry(timestamp() .. " [" .. entry.source .. "] " .. entry.text,
        color or Color3.fromRGB(245, 190, 110))
    saveState()
end

-- Render logs persistidos
for _, e in ipairs(State.logs) do
    local t = tonumber(e.time) or 0
    local timeStr = t > 1000000000 and os.date("%H:%M:%S", math.floor(t)) or "--:--:--"
    addLogEntry(string.format("[%s] [%s] %s", timeStr, e.source or "?", e.text or "?"),
        Color3.fromRGB(160, 160, 180))
end

-- ============ SUSPICIOUS + SUMMARIZE ============
local SUSPICIOUS = {
    "report","flag","detect","kick","ban","cheat","sus","suspicious","verify","watch",
}

local function isSuspicious(name, parentName)
    local n = (name or ""):lower()
    local p = (parentName or ""):lower()
    for _, kw in ipairs(SUSPICIOUS) do
        if n:find(kw, 1, true) or p:find(kw, 1, true) then return true, kw end
    end
    return false, nil
end

local function summarizeRemotes()
    if #State.recentRemotes == 0 then return end
    local grouped, order = {}, {}
    for _, r in ipairs(State.recentRemotes) do
        local key = (r.parent or "?") .. "/" .. (r.name or "?")
        if not grouped[key] then
            grouped[key] = { count = 0, sus = false }
            table.insert(order, key)
        end
        grouped[key].count = grouped[key].count + 1
        if isSuspicious(r.name, r.parent) then grouped[key].sus = true end
    end

    table.sort(order, function(a, b) return grouped[a].count > grouped[b].count end)

    addLogEntry(string.format("[%s] Trace: %d eventos, %d únicos",
        timestamp(), #State.recentRemotes, #order), Color3.fromRGB(110, 190, 245))

    for _, k in ipairs(order) do
        local g = grouped[k]
        addLogEntry(string.format("  → %s x%d%s", k, g.count, g.sus and " ⚠" or ""),
            g.sus and Color3.fromRGB(245, 120, 120) or Color3.fromRGB(160, 160, 180))
    end
end

-- ============ CLEANUP (fix: sin prefijo KickCat, sin prints) ============
local function cleanupOwnTraces()
    local env = (typeof(getgenv) == "function" and getgenv()) or _G
    local destroyed = 0
    for _, obj in ipairs(workspace:GetDescendants()) do
        local n = obj.Name
        if n:sub(1, 3) == "ND_" or n:sub(1, 9) == "AntiBan_" then
            pcall(function() obj:Destroy() end)
            destroyed = destroyed + 1
        end
    end
    for k in pairs(env) do
        if type(k) == "string" and (k:sub(1, 3) == "ND_" or k:sub(1, 9) == "AntiBan_") then
            pcall(function() env[k] = nil end)
        end
    end
    local char = LocalPlayer.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if hum then hum.PlatformStand = false end
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if hrp then
        pcall(function()
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.AssemblyAngularVelocity = Vector3.zero
        end)
    end
    log("Traces cleaned:", destroyed)
    return destroyed
end

-- ============ GHOST KICK ============
local function showGhostKick(reason, mode)
    State.ghostActive = true
    State.currentGhostMode = mode or "kick"

    if State.currentGhostMode == "rejoin" then
        cardTitle.Text = "Estás en otro servidor"
        cardTitle.TextColor3 = Color3.fromRGB(110, 190, 245)
        cardSubtitle.Text = "Fuiste expulsado de un servidor anterior\ny estás en uno diferente ahora."
        cardQuestion.Text = "¿Quieres volver al servidor anterior?"
        ghostYes.Text = "Sí, volver"
        ghostNo.Text = "No, quedarme"
        card.UIStroke.Color = Color3.fromRGB(110, 190, 245)
    else
        cardTitle.Text = "Kick interceptado"
        cardTitle.TextColor3 = Color3.fromRGB(245, 190, 110)
        cardSubtitle.Text = "El juego intentó expulsarte.\nTu cliente rechazó la llamada."
        cardQuestion.Text = "¿Quieres reconectar al servidor anterior?"
        ghostYes.Text = "Sí, volver"
        ghostNo.Text = "No, continuar"
        card.UIStroke.Color = Color3.fromRGB(245, 190, 110)
    end

    ghostReason.Text = "Razón: " .. (reason or "?")
    overlay.Visible = true
    overlay.BackgroundTransparency = 1
    TweenService:Create(overlay, TweenInfo.new(0.3), {
        BackgroundTransparency = 0.15,
    }):Play()
    updateRejoinBtn()
    log("Ghost kick shown, mode:", State.currentGhostMode, "reason:", reason)
end

local function dismissGhostKick()
    State.ghostActive = false
    TweenService:Create(overlay, TweenInfo.new(0.25), {
        BackgroundTransparency = 1,
    }):Play()
    task.delay(0.3, function()
        if not State.ghostActive then overlay.Visible = false end
    end)
    log("Ghost kick dismissed")
end

-- ============ REAL KICK (fix: solo fallback) ============
local function realKick(message)
    log("Real kick ejecutado:", (message or ""):sub(1, 50))
    local prev = State.interceptKicks
    State.interceptKicks = false
    pcall(function() LocalPlayer:Kick(message) end)
    State.interceptKicks = prev
    return true
end

-- ============ TELEPORT + DEEP LINK (v2) ============
local function buildDeepLink(placeId, jobId)
    return string.format(
        "https://www.roblox.com/games/start?placeId=%d&gameInstanceId=%s",
        placeId, jobId
    )
end

local function tryTeleport(placeId, jobId)
    local ok, err = pcall(function()
        TeleportService:TeleportToPlaceInstance(placeId, jobId, LocalPlayer)
    end)
    if ok then
        log("[Rejoin] TeleportToPlaceInstance enviado")
        return true
    end
    log("[Rejoin] TeleportToPlaceInstance falló:", tostring(err))
    return false
end

local function safeTeleport(placeId, jobId)
    if not jobId or jobId == "" then
        logEvent("JobId vacío", "rejoin", Color3.fromRGB(245, 120, 120))
        return false
    end

    if #jobId < 20 then
        logEvent("JobId inválido: " .. jobId, "rejoin", Color3.fromRGB(245, 120, 120))
        return false
    end

    local success = tryTeleport(placeId, jobId)

    if success then
        logEvent("Teleport iniciado a " .. jobId:sub(1, 8) .. "...",
            "rejoin", Color3.fromRGB(110, 190, 245))
        return true
    end

    -- Fallback: deep link al portapapeles + overlay informativo
    local link = buildDeepLink(placeId, jobId)

    if type(setclipboard) == "function" then
        pcall(setclipboard, link)
        logEvent("Teleport falló. Deep link copiado.",
            "rejoin", Color3.fromRGB(245, 190, 110))
        cardSubtitle.Text = "Teleport directo falló (limitación de Roblox).\n"
            .. "Deep link copiado al portapapeles. Pégalo en tu navegador."
        cardQuestion.Text = "O copia el JobId manualmente:"
        ghostReason.Text = "JobId: " .. jobId
    else
        logEvent("Teleport falló. Sin setclipboard.",
            "rejoin", Color3.fromRGB(245, 120, 120))
        ghostReason.Text = "JobId: " .. jobId
        cardSubtitle.Text = "Teleport falló.\nCopia el JobId y únete manualmente."
    end

    return false
end

local function doRejoin()
    if not State.savedJobId or State.savedJobId == "" then
        logEvent("Sin JobId guardado", "rejoin", Color3.fromRGB(245, 120, 120))
        dismissGhostKick()
        return
    end

    if State.savedJobId == game.JobId then
        logEvent("Ya estás en el servidor guardado",
            "rejoin", Color3.fromRGB(120, 230, 150))
        dismissGhostKick()
        return
    end

    safeTeleport(State.savedPlaceId or game.PlaceId, State.savedJobId)
end

-- ============ REMOTE BUFFER ============
local function recordRemote(remote, args)
    table.insert(State.recentRemotes, {
        time = os.time(),
        name = remote.Name,
        parent = (remote.Parent and remote.Parent.Name) or "?",
        argCount = #args,
    })
    if #State.recentRemotes > MAX_REMOTES then
        table.remove(State.recentRemotes, 1)
    end
end

-- ============ HOOK STATUS ============
local function updateHookStatus()
    if State.kickHookInstalled then
        if State.interceptKicks then
            indicatorDot.BackgroundColor3 = Color3.fromRGB(120, 230, 150)
            indicatorLabel.Text = "Hook: ACTIVO (interceptando kicks)"
            indicatorLabel.TextColor3 = Color3.fromRGB(120, 230, 150)
        else
            indicatorDot.BackgroundColor3 = Color3.fromRGB(180, 180, 200)
            indicatorLabel.Text = "Hook: inactivo (toggle OFF)"
            indicatorLabel.TextColor3 = Color3.fromRGB(180, 180, 200)
        end
    else
        indicatorDot.BackgroundColor3 = Color3.fromRGB(245, 120, 120)
        indicatorLabel.Text = "Hook: SIN SOPORTE (getrawmetatable)"
        indicatorLabel.TextColor3 = Color3.fromRGB(245, 120, 120)
    end
end

-- ============ INSTALL HOOKS (fix: InvokeServer + typeof) ============
local function installHooks()
    if type(getrawmetatable) ~= "function" then
        log("getrawmetatable no disponible")
        return false
    end
    local mt = getrawmetatable(game)
    if not mt then log("no rawmetatable"); return false end

    local old = mt.__namecall
    State.originalNamecall = old
    setreadonly(mt, false)
    local innerOk = pcall(function()
        mt.__namecall = newcclosure(function(self, ...)
            local method = getnamecallmethod()

            if method == "Kick" and State.interceptKicks
            and typeof(self) == "Instance" and self:IsA("Player")
            and self == LocalPlayer then
                local args = {...}
                local reason = type(args[1]) == "string" and args[1] or "Razón desconocida"
                log("Kick interceptado:", reason)

                State.savedJobId     = game.JobId
                State.savedJobIdTime = os.time()
                State.savedPlaceId   = game.PlaceId
                State.lastKickReason = reason
                State.rejoinDismissedFor = nil
                saveState()

                logEvent("Kick: " .. reason, "Kick()", Color3.fromRGB(245, 190, 110))
                summarizeRemotes()
                State.recentRemotes = {}

                cleanupOwnTraces()
                updateRejoinBtn()
                showGhostKick(reason, "kick")

                return  -- bloquea
            end

            if (method == "FireServer" or method == "InvokeServer")
            and State.traceRemotes
            and (self:IsA("RemoteEvent") or self:IsA("RemoteFunction")) then
                local args = {...}
                recordRemote(self, args)
                local sus, kw = isSuspicious(self.Name, self.Parent and self.Parent.Name)
                if sus then
                    logEvent("Remote sospechoso [" .. kw .. "]: " .. self.Name,
                        "FireServer", Color3.fromRGB(245, 190, 110))
                end
            end

            return old(self, ...)
        end)
    end)
    setreadonly(mt, true)

    if innerOk then
        State.kickHookInstalled = true
        log("Hooks instalados")
        return true
    end
    log("Falló instalación de hooks")
    return false
end

-- ============ HANDLERS ============
toggle1Btn.MouseButton1Click:Connect(function()
    State.interceptKicks = not State.interceptKicks
    TweenService:Create(toggle1Btn, TweenInfo.new(0.15), {
        BackgroundColor3 = State.interceptKicks and Color3.fromRGB(46, 120, 90) or Color3.fromRGB(60, 60, 75),
    }):Play()
    toggle1Btn.Text = State.interceptKicks and "ON" or "OFF"
    logEvent("Interceptar kicks " .. (State.interceptKicks and "ON" or "OFF"),
        "toggle", State.interceptKicks and Color3.fromRGB(120, 230, 150) or Color3.fromRGB(180, 180, 200))
    updateHookStatus()
    saveState()
end)

toggle2Btn.MouseButton1Click:Connect(function()
    State.traceRemotes = not State.traceRemotes
    TweenService:Create(toggle2Btn, TweenInfo.new(0.15), {
        BackgroundColor3 = State.traceRemotes and Color3.fromRGB(46, 120, 90) or Color3.fromRGB(60, 60, 75),
    }):Play()
    toggle2Btn.Text = State.traceRemotes and "ON" or "OFF"
    logEvent("Trace remotes " .. (State.traceRemotes and "ON" or "OFF"),
        "toggle", State.traceRemotes and Color3.fromRGB(120, 230, 150) or Color3.fromRGB(180, 180, 200))
    saveState()
end)

-- fix: export ordenado por LayoutOrder
exportBtn.MouseButton1Click:Connect(function()
    local labels = {}
    for _, c in ipairs(logScroll:GetChildren()) do
        if c:IsA("TextLabel") then table.insert(labels, c) end
    end
    table.sort(labels, function(a, b)
        return (a.LayoutOrder or 0) < (b.LayoutOrder or 0)
    end)
    local lines = {}
    for _, label in ipairs(labels) do
        table.insert(lines, label.Text)
    end
    local txt = table.concat(lines, "\n")
    if type(setclipboard) == "function" then
        pcall(setclipboard, txt)
        logEvent("Log copiado (" .. #lines .. " líneas)", "export", Color3.fromRGB(120, 230, 150))
    else
        logEvent("setclipboard no disponible", "export", Color3.fromRGB(245, 120, 120))
    end
end)

clearLogsBtn.MouseButton1Click:Connect(function()
    State.logs = {}
    State.recentRemotes = {}
    saveState()
    for _, c in ipairs(logScroll:GetChildren()) do
        if c:IsA("TextLabel") then c:Destroy() end
    end
    logEvent("Logs borrados", "system", Color3.fromRGB(180, 180, 200))
end)

rejoinBtn.MouseButton1Click:Connect(function()
    if State.savedJobId then
        showGhostKick(State.lastKickReason or "Kick previo", "rejoin")
    else
        logEvent("Sin historial", "rejoin", Color3.fromRGB(180, 180, 200))
    end
end)

testBtn.MouseButton1Click:Connect(function()
    if State.ghostActive then
        logEvent("Test rechazado: overlay abierto", "test", Color3.fromRGB(245, 120, 120))
        return
    end
    State.savedJobId     = game.JobId
    State.savedJobIdTime = os.time()
    State.savedPlaceId   = game.PlaceId
    State.lastKickReason = "Probar rejoin (manual)"
    State.rejoinDismissedFor = nil
    saveState()

    logEvent("Probar rejoin iniciado. JobId: " .. game.JobId:sub(1, 8) .. "...",
        "test", Color3.fromRGB(245, 190, 110))
    log("Kick real en 1s...")

    task.delay(1, function()
        realKick(
            "Kick Catcher - Probar rejoin\n\n"
            .. "Razón: Test manual\n"
            .. "Servidor: " .. game.JobId
        )
    end)
end)

ghostYes.MouseButton1Click:Connect(function()
    doRejoin()
end)

ghostNo.MouseButton1Click:Connect(function()
    if State.currentGhostMode == "rejoin" then
        State.rejoinDismissedFor = State.savedJobId
        saveState()
    end
    dismissGhostKick()
    logEvent("Ghost kick descartado (" .. (State.currentGhostMode or "?") .. ")",
        "user", Color3.fromRGB(180, 180, 200))
end)

-- ============ DRAG ============
local dragging, dragStart, startPos = false, nil, nil
topBar.InputBegan:Connect(function(input)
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
UserInputService.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
    or input.UserInputType == Enum.UserInputType.Touch) then
        local d = input.Position - dragStart
        local s = uiScale.Scale > 0 and uiScale.Scale or 1
        main.Position = UDim2.new(
            startPos.X.Scale, startPos.X.Offset + d.X / s,
            startPos.Y.Scale, startPos.Y.Offset + d.Y / s)
        local sSize, wPos, wSize = screen.AbsoluteSize, main.AbsolutePosition, main.AbsoluteSize
        local cx = math.clamp(wPos.X, 0, math.max(0, sSize.X - wSize.X))
        local cy = math.clamp(wPos.Y, 0, math.max(0, sSize.Y - wSize.Y))
        if cx ~= wPos.X or cy ~= wPos.Y then
            main.Position = UDim2.new(0, cx / s, 0, cy / s)
        end
    end
end)

-- ============ ENTRY ANIM ============
main.Size = UDim2.new(0, 0, 0, 0)
main.BackgroundTransparency = 1
local finalPos = main.Position
main.Position = UDim2.new(finalPos.X.Scale, finalPos.X.Offset + WIN_W/2,
                          finalPos.Y.Scale, finalPos.Y.Offset + WIN_H/2)
TweenService:Create(main, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
    Size = UDim2.new(0, WIN_W, 0, WIN_H),
    Position = finalPos,
    BackgroundTransparency = 0,
}):Play()

-- ============ MINIMIZE ============
local expandedSize  = UDim2.new(0, WIN_W, 0, WIN_H)
local collapsedSize = UDim2.new(0, WIN_W, 0, 32)

minBtn.MouseButton1Click:Connect(function()
    State.minimized = not State.minimized
    TweenService:Create(main, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        Size = State.minimized and collapsedSize or expandedSize,
    }):Play()
    indicatorFrame.Visible = not State.minimized
    toggle1Frame.Visible = not State.minimized
    toggle2Frame.Visible = not State.minimized
    rejoinBtn.Visible = not State.minimized
    testBtn.Visible = not State.minimized
    logTitle.Visible = not State.minimized
    exportBtn.Visible = not State.minimized
    clearLogsBtn.Visible = not State.minimized
    logScroll.Visible = not State.minimized
    minBtn.Text = State.minimized and "+" or "-"
end)

-- ============ HIDE / REOPEN ============
local reopenBtn = make("TextButton", {
    Size = UDim2.new(0, 52, 0, 52),
    Position = UDim2.new(1, -68, 0, 68),
    BackgroundColor3 = Color3.fromRGB(120, 90, 40),
    BackgroundTransparency = 0.15,
    Text = "🎯", TextColor3 = Color3.fromRGB(255, 240, 210),
    Font = Enum.Font.GothamBold, TextSize = 22,
    BorderSizePixel = 0, AutoButtonColor = false,
    Visible = false,
}, root)
make("UICorner", { CornerRadius = UDim.new(1, 0) }, reopenBtn)
make("UIStroke", { Color = Color3.fromRGB(200, 160, 80), Thickness = 2 }, reopenBtn)

local function setHidden(h)
    State.hidden = h
    main.Visible = not h
    reopenBtn.Visible = h
end

hideBtn.MouseButton1Click:Connect(function() setHidden(true) end)
reopenBtn.MouseButton1Click:Connect(function() setHidden(false) end)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end
    if input.KeyCode == Enum.KeyCode.RightShift then
        setHidden(not State.hidden)
    end
end)

-- ============ CLOSE ============
closeBtn.MouseButton1Click:Connect(function()
    saveState()
    TweenService:Create(main, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
        Size = UDim2.new(0, 0, 0, 0),
        BackgroundTransparency = 1,
    }):Play()
    task.wait(0.3)
    screen:Destroy()
end)

-- ============ STARTUP ============
local hookOk = installHooks()
updateHookStatus()
logEvent("Kick Catcher v3.1 iniciado. Hook: " .. (hookOk and "OK" or "FALLIDO"),
    "system", hookOk and Color3.fromRGB(120, 230, 150) or Color3.fromRGB(245, 120, 120))
log("Ready. Hook:", hookOk)

if State.pendingRejoinOffer then
    log("Pending rejoin offer — showing in 1.5s")
    task.delay(1.5, function()
        local ageMin = math.floor((os.time() - (State.savedJobIdTime or os.time())) / 60)
        showGhostKick(
            string.format("Servidor previo: %s...\nHace %d min. Razón: %s",
                (State.savedJobId or "?"):sub(1, 8), ageMin, State.lastKickReason or "?"),
            "rejoin")
        logEvent("Cambio de servidor. Ofreciendo rejoin.", "system", Color3.fromRGB(110, 190, 245))
    end)
end
