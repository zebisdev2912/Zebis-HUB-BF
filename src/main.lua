-- Entry point: wires Core + modules, builds the UI, restores the last saved config (excluding farm toggles).
local genv = (getgenv and getgenv()) or _G

if genv.BF then pcall(genv.BF.unload) end

local Core = genv.__BF_CORE or require(script.Parent.core)
genv.BF = Core

Core.configure({ verbose = true })
Core.info("core loaded")

local UI = genv.__BF_UI or require(script.Parent.ui)
Core.register("ui", UI)
UI.build(Core)

local TABS = {
    { "Info",         "Thông tin nhân vật và script" },
    { "Farm",         "Tự làm nhiệm vụ và cày cấp", "Sea1" },
    { "Farm 2",       "Tự làm nhiệm vụ và cày cấp", "Sea2" },
    { "Farm 3",       "Tự làm nhiệm vụ và cày cấp", "Sea3" },
    { "PVP",          "Chiến đấu và người chơi" },
    { "Teleport",     "Đảo và điểm dịch chuyển" },
    { "Sea",          "Di chuyển giữa các biển", "Sea1,Sea2" },
    { "Fruit",        "Tìm và quản lý trái ác quỷ" },
    { "Shop Sea 1",         "Mua vật phẩm Biển 1", "Sea1" },
    { "Shop Sea 2",       "Mua vật phẩm Biển 2", "Sea2" },
    { "Shop Sea 3",       "Mua vật phẩm Biển 3", "Sea3" },
    { "Raids/Events", "Raid, sự kiện biển và Leviathan", "Sea2,Sea3" },
    { "Extras",       "Tộc V4 và boss đặc biệt", "Sea3" },
    { "ESP",          "Định vị người chơi, trái ác quỷ, rương, boss và đảo" },
    { "Tối Ưu FPS",   "Giảm hiệu ứng và tối ưu khung hình" },
    { "Player",       "Hiển thị và di chuyển" },
    { "Config",       "Lưu và khôi phục cài đặt" },
    { "Logs",         "Lịch sử hoạt động" },
}
for _, t in ipairs(TABS) do UI.addTab(t[1], t[2], t[3]) end

local Teleport = genv.__BF_TELEPORT or require(script.Parent.teleport)
Teleport.init(Core, UI)
local Combat = genv.__BF_COMBAT or require(script.Parent.combat)
Combat.init(Core, UI)
local Farm = genv.__BF_FARM or require(script.Parent.farm)
Farm.init(Core, UI)
local Player = genv.__BF_PLAYER or require(script.Parent.player)
Player.init(Core, UI)
local ESP = genv.__BF_ESP or require(script.Parent.esp)
ESP.init(Core, UI)
local FPS = genv.__BF_FPS or require(script.Parent.fps)
FPS.init(Core, UI)
local Fruits = genv.__BF_FRUITS or require(script.Parent.fruits)
Fruits.init(Core, UI)
local Shop = genv.__BF_SHOP or require(script.Parent.shop)
Shop.init(Core, UI)
local Events = genv.__BF_EVENTS or require(script.Parent.events)
Events.init(Core, UI)
local Extras = genv.__BF_EXTRAS or require(script.Parent.extras)
Extras.init(Core, UI)
local Info = genv.__BF_INFO or require(script.Parent.info)
Info.init(Core, UI)

-- Hàm ép tắt toàn bộ chế độ tự động đánh/farm sau khi khôi phục config
local function forceStopAllFarms()
    if Farm and Farm.stop then pcall(Farm.stop) end
    if Combat and Combat.stop then pcall(Combat.stop) end
    if Teleport and Teleport.stop then pcall(Teleport.stop) end
    if Fruits and Fruits.stop then pcall(Fruits.stop) end
    if Events and Events.stop then pcall(Events.stop) end
    if Extras and Extras.stop then pcall(Extras.stop) end

    -- Đặt lại các toggle farm trên giao diện về false để đồng bộ hiển thị
    local farmKeys = {
        "Auto level farm", "Farm Nearest", "Auto Next Island",
        "Auto attack (mobs)", "Auto attack (players)",
        "Farm Boss", "Auto Saber", "Material Farm",
        "Auto add points", "Auto collect berries",
        "Auto Second Sea", "Auto Third Sea",
        "Auto Collect", "Auto Random Fruit", "Auto Store Fruit",
        "Auto Buy", "Auto Raid", "Auto Awakening",
        "Auto Buy Microchip", "Auto Random Bone",
        "Auto Trial", "Auto Race V4",
    }
    if UI._controls then
        for _, k in ipairs(farmKeys) do
            local ctrl = UI._controls[k]
            if ctrl and ctrl.Set then
                pcall(function() ctrl.Set(false, true) end)
            end
        end
    end
end

do
    local page = UI.page("Config")
    local nameBox = UI.textbox(page, "Tên cấu hình...")
    UI.button(page, "Lưu cấu hình", "Save current settings under this name", function()
        local n = (nameBox.Text ~= "" and nameBox.Text) or "default"
        UI.notify(Core.saveNamedConfig(n) and ("Saved: " .. n) or "Save failed (executor?)")
    end)
    UI.section(page, "TẢI CẤU HÌNH ĐÃ LƯU")
    local saved = Core.listConfigs()
    if #saved == 0 then saved = { "(type name above)" } end
    local dd = UI.dropdown(page, "Đã lưu", "Cấu hình có sẵn khi khởi chạy", saved, function(_) end)
    UI.button(page, "Tải cấu hình", "Load the name in the box, else the dropdown", function()
        local n = (nameBox.Text ~= "" and nameBox.Text) or dd.Get()
        local ok = Core.loadNamedConfig(n)
        if ok then forceStopAllFarms() end
        UI.notify(ok and ("Loaded: " .. n) or "Not found: " .. tostring(n))
    end)
    UI.section(page, "Cấu hình gần nhất tự tải khi mở script")
end

do
    local page = UI.page("Logs")
    local out
    UI.button(page, "Làm mới", "Tải lại nhật ký hoạt động", function() out.Text = Core.dumpLogs() end)
    UI.button(page, "Xóa nhật ký", "Xóa toàn bộ nhật ký", function() Core.logs = {}; out.Text = "" end)
    out = UI.output(page)
    out.Text = Core.dumpLogs()
end

-- Khôi phục cấu hình cũ nhưng luôn tắt các nút Auto Farm để không tự chạy
if Core.loadLastConfig() then
    forceStopAllFarms()
    Core.info("last config restored (farm toggles kept OFF)")
else
    forceStopAllFarms()
end

-- Tự động lưu cấu hình định kỳ mỗi khi có thay đổi (chỉ lưu khi không đang farm hoặc lưu trạng thái cài đặt)
Core.spawn(function()
    local lastHash = ""
    while Core.alive do
        task.wait(2)
        if Core.saveLastConfig and UI._controls then
            local parts = {}
            for k, ctrl in pairs(UI._controls) do
                if ctrl.Get then
                    parts[#parts + 1] = tostring(k) .. "=" .. tostring(ctrl.Get())
                end
            end
            table.sort(parts)
            local h = table.concat(parts, "|")
            if h ~= lastHash then
                lastHash = h
                pcall(Core.saveLastConfig)
            end
        end
    end
end)

Core.info("all modules loaded")
return Core
