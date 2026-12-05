-- FPS Optimizer: Xóa hiệu ứng, giảm đồ họa, tắt bóng, xóa xác quái, tối ưu nước, tắt render 3D, mở khóa FPS.
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local M = {}
M.config = {
    removeEffects = false,
    lowGraphics = false,
    noShadows = false,
    lowWater = false,
    autoCleanMap = false,
    disable3DRender = false,
    fpsCap = 240,
}

M._conns = {}
M._cleanRunning = false
M._origLighting = {}

local EFFECT_CLASSES = {
    ParticleEmitter = true,
    Trail = true,
    Beam = true,
    Fire = true,
    Smoke = true,
    Sparkles = true,
    Explosion = true,
}

local POST_EFFECT_CLASSES = {
    BloomEffect = true,
    BlurEffect = true,
    SunRaysEffect = true,
    DepthOfFieldEffect = true,
    ColorCorrectionEffect = true,
}

local function stripEffect(obj)
    if not obj then return end
    if EFFECT_CLASSES[obj.ClassName] then
        pcall(function() obj.Enabled = false end)
        pcall(function()
            if obj:IsA("ParticleEmitter") then obj.Rate = 0 end
        end)
    elseif obj:IsA("Highlight") and obj.Name ~= "ZebisESP_HL" then
        pcall(function() obj.Enabled = false end)
    end
end

local function simplifyPart(obj)
    if not obj then return end
    if obj:IsA("BasePart") then
        pcall(function()
            obj.Material = Enum.Material.SmoothPlastic
            obj.Reflectance = 0
            obj.CastShadow = false
        end)
        if obj:IsA("MeshPart") then
            pcall(function()
                obj.TextureID = ""
                obj.RenderFidelity = Enum.RenderFidelity.Performance
            end)
        elseif obj:IsA("UnionOperation") then
            pcall(function()
                obj.RenderFidelity = Enum.RenderFidelity.Performance
            end)
        end
    elseif obj:IsA("Decal") or obj:IsA("Texture") or obj:IsA("SurfaceAppearance") then
        pcall(function()
            if obj:IsA("Decal") or obj:IsA("Texture") then
                obj.Transparency = 1
            else
                obj:Destroy()
            end
        end)
    elseif obj:IsA("ShirtGraphic") then
        pcall(function() obj.Graphic = "" end)
    end
end

function M.setRemoveEffects(on)
    M.config.removeEffects = on and true or false
    if M._conns.effects then
        pcall(function() M._conns.effects:Disconnect() end)
        M._conns.effects = nil
    end
    if not on then return end

    for _, d in ipairs(workspace:GetDescendants()) do
        stripEffect(d)
    end
    for _, d in ipairs(Lighting:GetDescendants()) do
        if POST_EFFECT_CLASSES[d.ClassName] then
            pcall(function() d.Enabled = false end)
        end
    end

    M._conns.effects = workspace.DescendantAdded:Connect(function(d)
        if M.config.removeEffects then
            stripEffect(d)
        end
    end)
    if M._core then M._core.track(M._conns.effects) end
end

function M.setLowGraphics(on)
    M.config.lowGraphics = on and true or false
    if M._conns.gfx then
        pcall(function() M._conns.gfx:Disconnect() end)
        M._conns.gfx = nil
    end
    if not on then return end

    pcall(function()
        settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
    end)

    local terrain = workspace:FindFirstChildOfClass("Terrain")
    if terrain then
        pcall(function() terrain.Decoration = false end)
    end

    task.spawn(function()
        local list = workspace:GetDescendants()
        for i = 1, #list do
            if not M.config.lowGraphics then break end
            simplifyPart(list[i])
            if i % 800 == 0 then task.wait() end
        end
    end)

    M._conns.gfx = workspace.DescendantAdded:Connect(function(d)
        if M.config.lowGraphics then
            simplifyPart(d)
        end
    end)
    if M._core then M._core.track(M._conns.gfx) end
end

function M.setNoShadows(on)
    M.config.noShadows = on and true or false
    if on then
        if next(M._origLighting) == nil then
            M._origLighting.GlobalShadows = Lighting.GlobalShadows
            M._origLighting.FogEnd = Lighting.FogEnd
            M._origLighting.Brightness = Lighting.Brightness
        end
        pcall(function()
            Lighting.GlobalShadows = false
            Lighting.FogEnd = 9e9
            Lighting.ShadowSoftness = 0
        end)
        for _, d in ipairs(Lighting:GetChildren()) do
            if POST_EFFECT_CLASSES[d.ClassName] or d:IsA("Atmosphere") or d:IsA("Sky") then
                pcall(function()
                    if d:IsA("PostEffect") then d.Enabled = false end
                end)
            end
        end
    else
        if next(M._origLighting) ~= nil then
            pcall(function()
                Lighting.GlobalShadows = M._origLighting.GlobalShadows
                Lighting.FogEnd = M._origLighting.FogEnd
            end)
        end
    end
end

function M.setLowWater(on)
    M.config.lowWater = on and true or false
    local terrain = workspace:FindFirstChildOfClass("Terrain")
    if not terrain then return end
    if on then
        pcall(function()
            terrain.WaterWaveSize = 0
            terrain.WaterWaveSpeed = 0
            terrain.WaterReflectance = 0
            terrain.WaterTransparency = 0
            terrain.Decoration = false
        end)
    else
        pcall(function()
            terrain.WaterWaveSize = 0.15
            terrain.WaterWaveSpeed = 10
            terrain.WaterReflectance = 1
            terrain.WaterTransparency = 0.3
        end)
    end
end

function M.cleanMapNow()
    local removed = 0
    local wo = workspace:FindFirstChild("_WorldOrigin")
    if wo then
        for _, folderName in ipairs({ "Debris", "Effects", "VFX", "Bullets" }) do
            local f = wo:FindFirstChild(folderName)
            if f then
                for _, item in ipairs(f:GetChildren()) do
                    pcall(function() item:Destroy(); removed = removed + 1 end)
                end
            end
        end
    end

    for _, obj in ipairs(workspace:GetChildren()) do
        if obj:IsA("Accessory") or obj:IsA("Hat") or obj.Name == "Debris" or obj.Name == "Effect" then
            pcall(function() obj:Destroy(); removed = removed + 1 end)
        end
    end

    local enemies = workspace:FindFirstChild("Enemies")
    if enemies then
        for _, m in ipairs(enemies:GetChildren()) do
            local hum = m:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health <= 0 then
                pcall(function() m:Destroy(); removed = removed + 1 end)
            end
        end
    end

    pcall(function() collectgarbage("collect") end)
    return removed
end

function M.setAutoCleanMap(on)
    M.config.autoCleanMap = on and true or false
    if M._cleanRunning or not on or not M._core then return end
    M._cleanRunning = true
    M._core.spawn(function()
        while M.config.autoCleanMap do
            M.cleanMapNow()
            task.wait(15)
        end
        M._cleanRunning = false
    end)
end

function M.setDisable3DRender(on)
    M.config.disable3DRender = on and true or false
    pcall(function()
        RunService:Set3dRenderingEnabled(not M.config.disable3DRender)
    end)
end

function M.applyFpsCap(fps)
    M.config.fpsCap = fps
    local setcap = setfpscap or set_fps_cap
    if setcap then
        pcall(setcap, fps)
    end
end

function M.boostAll()
    if M._toggles.effects then M._toggles.effects.Set(true) else M.setRemoveEffects(true) end
    if M._toggles.graphics then M._toggles.graphics.Set(true) else M.setLowGraphics(true) end
    if M._toggles.shadows then M._toggles.shadows.Set(true) else M.setNoShadows(true) end
    if M._toggles.water then M._toggles.water.Set(true) else M.setLowWater(true) end
    if M._toggles.clean then M._toggles.clean.Set(true) else M.setAutoCleanMap(true) end
    M.applyFpsCap(M.config.fpsCap)
    local n = M.cleanMapNow()
    if M._ui then
        M._ui.notify(("Đã kích hoạt Boost FPS tối đa! (Dọn %d rác)"):format(n))
    end
end

function M.stop()
    M.config.removeEffects = false
    M.config.lowGraphics = false
    M.config.autoCleanMap = false
    if M.config.disable3DRender then
        M.setDisable3DRender(false)
    end
    for _, c in pairs(M._conns) do
        pcall(function() c:Disconnect() end)
    end
    M._conns = {}
end

function M.init(Core, UI)
    M._core, M._ui = Core, UI
    M._toggles = {}

    local page = UI.page("Tối Ưu FPS")
    if not page then return M end

    UI.section(page, "TỐI ƯU NHANH (ONE-CLICK)")
    UI.button(page, "⚡ Kích hoạt Boost FPS Tối Đa", "Bật toàn bộ chế độ giảm lag, xóa hiệu ứng & dọn RAM", function()
        M.boostAll()
    end)
    UI.button(page, "🧹 Dọn rác & Giải phóng RAM ngay", "Xóa xác quái chết, mảnh vỡ, hiệu ứng thừa trên map", function()
        local n = M.cleanMapNow()
        UI.notify(("Đã dọn sạch %d vật thể thừa & giải phóng RAM"):format(n))
    end)

    UI.section(page, "ĐỒ HỌA & HIỆU ỨNG")
    M._toggles.effects = UI.toggle(page, "Xóa hiệu ứng chiêu thức (No VFX)", "Tắt Particle, Trail, Beam, lửa, khói, vụ nổ khi đánh", false, function(v)
        M.setRemoveEffects(v)
    end)
    M._toggles.graphics = UI.toggle(page, "Giảm đồ họa siêu nhẹ (Potato Mode)", "Chuyển vật thể sang nhựa trơn, xóa Texture/Decal", false, function(v)
        M.setLowGraphics(v)
    end)
    M._toggles.shadows = UI.toggle(page, "Tắt bóng đổ & Ánh sáng nặng", "Tắt GlobalShadows, Bloom, Blur, SunRays", false, function(v)
        M.setNoShadows(v)
    end)
    M._toggles.water = UI.toggle(page, "Tối ưu nước & Địa hình", "Tắt sóng nước, phản chiếu mặt nước và cỏ", false, function(v)
        M.setLowWater(v)
    end)

    UI.section(page, "TREO MÁY & HIỆU NĂNG")
    M._toggles.clean = UI.toggle(page, "Tự động dọn rác map (15s)", "Định kỳ xóa xác quái và hiệu ứng tồn đọng", false, function(v)
        M.setAutoCleanMap(v)
    end)
    M._toggles.render3d = UI.toggle(page, "Tắt Render 3D (Màn hình đen AFK)", "Giảm 90% tải GPU/CPU khi treo Auto Farm (vẫn hiện menu)", false, function(v)
        M.setDisable3DRender(v)
    end)
    UI.slider(page, "Giới hạn FPS (Unlock FPS)", "Đặt mức FPS tối đa (cần Executor hỗ trợ setfpscap)", 30, 999, M.config.fpsCap, function(v)
        M.applyFpsCap(v)
    end)

    Core.register("fps", M)
    return M
end

return M
