-- Core: Quản lý cấu hình, log, luồng chạy và dọn dẹp triệt để khi tắt chức năng / unload
local Core = {}
Core.config = {
    prefix = "[Zebis]",
    verbose = true,
    logToFile = false,
}
Core.logs = {}
Core._conns = {}
Core._threads = {}
Core._cleanups = {}
Core.modules = {}

local LOG_CAP = 1000
local spawn = (task and task.spawn) or function(f, ...) return coroutine.wrap(f)(...) end
local cancel = task and task.cancel

function Core.configure(overrides)
    for k, v in pairs(overrides or {}) do
        Core.config[k] = v
    end
    return Core.config
end

function Core.log(level, ...)
    local n = select("#", ...)
    local parts = {}
    for i = 1, n do
        parts[i] = tostring(select(i, ...))
    end
    local msg = table.concat(parts, " ")
    local now = (os.clock and os.clock()) or 0
    Core.logs[#Core.logs + 1] = { t = now, level = level, msg = msg }
    if #Core.logs > LOG_CAP then
        table.remove(Core.logs, 1)
    end
    if Core.config.verbose then
        print(("%s %s: %s"):format(Core.config.prefix, level, msg))
    end
    return msg
end

function Core.info(...) return Core.log("INFO", ...) end
function Core.warn(...) return Core.log("WARN", ...) end

function Core.track(conn)
    if conn then
        Core._conns[#Core._conns + 1] = conn
    end
    return conn
end

function Core.spawn(fn, ...)
    local th = spawn(fn, ...)
    Core._threads[#Core._threads + 1] = th
    return th
end

function Core.onCleanup(fn)
    Core._cleanups[#Core._cleanups + 1] = fn
end

function Core.register(name, mod)
    Core.modules[name] = mod
    return mod
end

-- Dừng khẩn cấp toàn bộ chức năng đang chạy (dùng cho nút Tắt Tất Cả hoặc khi tắt từng mục)
function Core.stopAllFeatures()
    for name, m in pairs(Core.modules) do
        if name ~= "ui" and name ~= "info" and type(m) == "table" and type(m.stop) == "function" then
            pcall(m.stop)
        end
    end
    local ui = Core.modules.ui
    if ui and ui._toggles then
        for _, api in pairs(ui._toggles) do
            if api.Get and api.Get() == true and api.SetSilent then
                api.SetSilent(false)
            end
        end
    end
    Core.info("Đã dừng toàn bộ chức năng và khôi phục trạng thái nhân vật.")
end

local HttpService = game:GetService("HttpService")
local CONFIG_FILE = "Zebis_BF_config.json"

function Core.gatherConfig()
    local t = {}
    local ui = Core.modules.ui
    if ui and ui._controls then
        for key, c in pairs(ui._controls) do
            local ok, v = pcall(c.get)
            if ok and v ~= nil then
                t[key] = v
            end
        end
    end
    return t
end

function Core.applyConfig(data)
    local ui = Core.modules.ui
    if not (ui and ui._controls) then return end
    for key, v in pairs(data or {}) do
        local c = ui._controls[key]
        if c then
            pcall(c.set, v)
        end
    end
end

function Core.saveConfig(file)
    if not writefile then return false, "Thiếu hàm writefile" end
    local ok, s = pcall(function() return HttpService:JSONEncode(Core.gatherConfig()) end)
    if not ok then return false, "Lỗi mã hóa JSON" end
    return pcall(writefile, file or CONFIG_FILE, s)
end

function Core.loadConfig(file)
    file = file or CONFIG_FILE
    if not (isfile and readfile) then return false, "Thiếu hàm readfile" end
    local ok = pcall(isfile, file)
    if not (ok and isfile(file)) then return false, "Chưa có file cấu hình" end
    local rok, data = pcall(function() return HttpService:JSONDecode(readfile(file)) end)
    if rok and type(data) == "table" then
        Core.applyConfig(data)
        return true
    end
    return false, "Lỗi đọc file JSON"
end

local LAST_FILE = "Zebis_BF_lastcfg.txt"
local function cfgFile(name) return "Zebis_BF_cfg_" .. name .. ".json" end

function Core.listConfigs()
    local names = {}
    if not listfiles then return names end
    local ok, files = pcall(listfiles, "")
    if not ok or not files then ok, files = pcall(listfiles, ".") end
    if files then
        for _, f in ipairs(files) do
            local n = tostring(f):match("Zebis_BF_cfg_(.+)%.json$")
            if n then names[#names + 1] = n end
        end
    end
    return names
end

function Core.saveNamedConfig(name)
    if not writefile or not name or name == "" then return false end
    local ok, s = pcall(function() return HttpService:JSONEncode(Core.gatherConfig()) end)
    if not ok then return false end
    local wok = pcall(writefile, cfgFile(name), s)
    if wok then pcall(writefile, LAST_FILE, name) end
    return wok
end

function Core.loadNamedConfig(name)
    if not name or name == "" or not (isfile and readfile) then return false end
    local f = cfgFile(name)
    if not (pcall(isfile, f) and isfile(f)) then return false end
    local rok, data = pcall(function() return HttpService:JSONDecode(readfile(f)) end)
    if rok and type(data) == "table" then
        Core.applyConfig(data)
        if writefile then pcall(writefile, LAST_FILE, name) end
        return true
    end
    return false
end

function Core.loadLastConfig()
    if not (isfile and readfile) then return false end
    if not (pcall(isfile, LAST_FILE) and isfile(LAST_FILE)) then return false end
    local ok, name = pcall(readfile, LAST_FILE)
    if ok and name and name ~= "" then return Core.loadNamedConfig(name) end
    return false
end

function Core.unload()
    for _, m in pairs(Core.modules) do
        if type(m) == "table" and type(m.stop) == "function" then
            pcall(m.stop)
        end
    end
    for _, fn in ipairs(Core._cleanups) do pcall(fn) end
    for _, c in ipairs(Core._conns) do pcall(function() c:Disconnect() end) end
    for _, th in ipairs(Core._threads) do if cancel then pcall(cancel, th) end end
    Core._conns, Core._threads, Core._cleanups, Core.modules = {}, {}, {}, {}
end

return Core
