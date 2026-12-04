-- Entry point: wires Core + modules, builds the UI, restores the last saved config.
local genv = (getgenv and getgenv()) or _G

if genv.BF then genv.BF.unload() end

local Core = genv.__BF_CORE or require(script.Parent.core)
genv.BF = Core

Core.configure({ verbose = true })
Core.info("core loaded")

local UI = genv.__BF_UI or require(script.Parent.ui)
Core.register("ui", UI)
UI.build(Core)
local TABS = {
    { "Info",     "Thông tin nhân vật và script" },
    { "Farm",     "Tự làm nhiệm vụ và cày cấp", "Sea1" },
    { "Farm 2",   "Tự làm nhiệm vụ và cày cấp", "Sea2" },
    { "Farm 3",   "Tự làm nhiệm vụ và cày cấp", "Sea3" },
    { "PVP",      "Chiến đấu và người chơi" },
    { "Teleport", "Đảo và điểm dịch chuyển" },
    { "Sea",      "Di chuyển giữa các biển", "Sea1,Sea2" },
    { "Fruit",    "Tìm và quản lý trái ác quỷ" },
    { "Shop",     "Mua vật phẩm Biển 1", "Sea1" },
    { "Shop 2",   "Mua vật phẩm Biển 2", "Sea2" },
    { "Shop 3",   "Mua vật phẩm Biển 3", "Sea3" },
    { "Raids/Events", "Raid, sự kiện biển và Leviathan", "Sea2,Sea3" },
    { "Extras",   "Tộc V4 và boss đặc biệt", "Sea3" },
    { "Player",   "Hiển thị và di chuyển" },
    { "Config",   "Lưu và khôi phục cài đặt" },
    { "Logs",     "Lịch sử hoạt động" },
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
        UI.notify(Core.loadNamedConfig(n) and ("Loaded: " .. n) or "Not found: " .. tostring(n))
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

if Core.loadLastConfig() then Core.info("last config restored") end

Core.info("all modules loaded")
return Core
