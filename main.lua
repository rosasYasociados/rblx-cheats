--[[ Kick Catcher Suite v1.0 - Unified Loader
     Loads: Kick Catcher, Local Chat, Natural Disaster

     Repo structure required:
       main.lua              (este archivo)
       kick_catcher.lua      (v3.0+)
       local_chat.lua        (v1.1+)
       natural_disaster.lua  (v2.3+)

     CAMBIA USUARIO y REPO abajo con tus datos de GitHub.
     Si no sabes qué URL usar, jsDelivr es el recomendado.
]]

local CONFIG = {
    jsdelivrBase = "https://cdn.jsdelivr.net/gh/rosasYasociados/rblx-cheats@main/",
    rawBase      = "https://raw.githubusercontent.com/rosasYasociados/rblx-cheats/main/",
}

local MODULES = {
    { name = "Kick Catcher",     file = "kick_catcher.lua" },
    { name = "Local Chat",       file = "local_chat.lua" },
    { name = "Natural Disaster", file = "natural_disaster.lua" },
}

local function log(...) print("[Suite]", ...) end

local function fetch(file)
    -- Primario: jsDelivr
    local ok, code = pcall(function()
        return game:HttpGet(CONFIG.jsdelivrBase .. file, true)
    end)
    if ok and type(code) == "string" and #code > 100 then
        log("Fetched " .. file .. " [jsDelivr, " .. #code .. " bytes]")
        return code
    end

    -- Fallback: raw.githubusercontent.com con cache-bust
    log("jsDelivr falló para " .. file .. ", probando raw...")
    ok, code = pcall(function()
        return game:HttpGet(
            CONFIG.rawBase .. file .. "?v=" .. tostring(os.time()), true
        )
    end)
    if ok and type(code) == "string" and #code > 100 then
        log("Fetched " .. file .. " [raw, " .. #code .. " bytes]")
        return code
    end

    log("Ambas fuentes fallaron para " .. file)
    return nil
end

local function loadModule(mod)
    log("Loading " .. mod.name .. "...")
    local code = fetch(mod.file)
    if not code then
        log("  ✗ Descarga fallida: " .. mod.name)
        return false
    end

    local fn, err = loadstring(code)
    if not fn then
        log("  ✗ Error de sintaxis: " .. tostring(err))
        return false
    end

    local ok, execErr = pcall(fn)
    if not ok then
        log("  ✗ Error en runtime: " .. tostring(execErr))
        return false
    end

    log("  ✓ " .. mod.name .. " cargado")
    return true
end

local stats = { loaded = 0, failed = 0 }
for _, mod in ipairs(MODULES) do
    if loadModule(mod) then
        stats.loaded = stats.loaded + 1
    else
        stats.failed = stats.failed + 1
    end
end

log("Terminado. Cargados: " .. stats.loaded .. ", Fallidos: " .. stats.failed)
