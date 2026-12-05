-- FPS: Tối ưu đồ họa siêu mượt, Giới hạn FPS (ô nhập số) & Màn hình đen (Black Screen) treo máy giảm lag
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local LP = Players.LocalPlayer

local M = {}
M._boosted = false
M._blackScreenOn = false
M._blackGui = nil
M._fpsCap = 60

function M.applyBoost(level)
    M._boosted = true
    pcall(function()
        settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
    end)

    pcall(function()
        Lighting.GlobalShadows = false
        Lighting.FogEnd = 9e9
        Lighting.Brightness = 1
        for _, v in ipairs(Lighting:GetChildren()) do
            if v:IsA("PostEffect") or v:IsA("BloomEffect") or v:IsA("BlurEffect") or v:IsA("DepthOfFieldEffect") or v:IsA("SunRaysEffect") or v:IsA("ColorCorrectionEffect") then
                v.Enabled = false
            end
        end
    end)

    local terrain = Workspace:FindFirstChildOfClass("Terrain")
    if terrain then
        pcall(function()
            terrain.WaterWaveSize = 0
            terrain.WaterWaveSpeed = 0
            terrain.WaterReflectance = 0
            terrain.WaterTransparency = 0
            terrain.Decoration = false
        end)
    end

    for _, obj in ipairs(Workspace:GetDescendants()) do
        pcall(function()
            if obj:IsA("ParticleEmitter") or obj:IsA("Trail") or obj:IsA("Smoke") or obj:IsA("Fire") or obj:IsA("Sparkles") then
                obj.Enabled = false
            elseif obj:IsA("Decal") or obj:IsA("Texture") then
                if level == "ultra" then
                    obj.Transparency = 1
                end
            elseif obj:IsA("BasePart") and not obj:IsA("MeshPart") then
                obj.Material = Enum.Material.SmoothPlastic
                obj.Reflectance = 0
                obj.CastShadow = false
            elseif obj:IsA("MeshPart") then
                obj.Material = Enum.Material.SmoothPlastic
                obj.Reflectance = 0
                obj.CastShadow = false
                if level == "ultra" then
                    obj.TextureID = ""
                end
            end
        end)
    end
end

function M.setFpsCap(cap)
    M._fpsCap = cap
    if setfpscap then
        pcall(setfpscap, cap)
    end
end

-- Màn hình đen giảm tải GPU tuyệt đối khi treo máy farm đêm
function M.setBlackScreen(on)
    M._blackScreenOn = on and true or false
    pcall(function()
        RunService:Set3dRenderingEnabled(not M._blackScreenOn)
    end)

    if not M._blackScreenOn then
        if M._blackGui then
            pcall(function() M._blackGui:Destroy() end)
            M._blackGui = nil
        end
        return
    end

    if M._blackGui and M._blackGui.Parent then return end
    local host = (gethui and gethui()) or game:GetService("CoreGui")
    local sg = Instance.new("ScreenGui")
    sg.Name = "ZebisBlackScreen"
    sg.IgnoreGuiInset = true
    sg.DisplayOrder = 1
    sg.Parent = host

    local bg = Instance.new("Frame")
    bg.Size = UDim2.fromScale(1, 1)
    bg.BackgroundColor3 = Color3.fromRGB(8, 9, 12)
    bg.BorderSizePixel = 0
    bg.Parent = sg

    local infoLbl = Instance.new("TextLabel")
    infoLbl.Name = "Stats"
    infoLbl.Size = UDim2.new(1, -40, 0, 120)
    infoLbl.Position = UDim2.new(0, 20, 0.5, -80)
    infoLbl.BackgroundTransparency = 1
    infoLbl.Font = Enum.Font.GothamBold
    infoLbl.TextSize = 15
    infoLbl.TextColor3 = Color3.fromRGB(235, 238, 245)
    infoLbl.Text = "ZEBIS HUB • CHẾ ĐỘ TREO MÁY TIẾT KIỆM GPU"
    infoLbl.Parent = bg

    local offBtn = Instance.new("TextButton")
    offBtn.Size = UDim2.fromOffset(190, 34)
    offBtn.Position = UDim2.new(0.5, -95, 0.5, 45)
    offBtn.BackgroundColor3 = Color3.fromRGB(220, 48, 62)
    offBtn.BorderSizePixel = 0
    offBtn.Font = Enum.Font.GothamBold
    offBtn.TextSize = 13
    offBtn.TextColor3 = Color3.new(1, 1, 1)
    offBtn.Text = "Tắt Màn Hình Đen"
    offBtn.Parent = bg
    local c = Instance.new("UICorner", offBtn)
    c.CornerRadius = UDim.new(0, 8)
    offBtn.MouseButton1Click:Connect(function()
        M.setBlackScreen(false)
    end)

    M._blackGui = sg
end

function M.stop()
    M.setBlackScreen(false)
end

function M.init(Core, UI)
    M._core = Core

    -- Cập nhật thông số nhân vật trên màn hình đen mỗi giây
    Core.spawn(function()
        while task.wait(1) do
            if M._blackScreenOn and M._blackGui then
                local lbl = M._blackGui:FindFirstChild("Stats", true)
                if lbl then
                    local d = LP:FindFirstChild("Data")
                    local lv = d and d:FindFirstChild("Level") and d.Level.Value or 0
                    local beli = d and d:FindFirstChild("Beli") and d.Beli.Value or 0
                    local frag = d and d:FindFirstChild("Fragments") and d.Fragments.Value or 0
                    lbl.Text = ("ZEBIS HUB • TREO MÁY GIẢM LAG\n\nLevel: %s   |   Beli: %s   |   Fragments: %s\n(Bấm nút bên dưới để khôi phục hình ảnh 3D)"):format(
                        tostring(lv), tostring(beli), tostring(frag)
                    )
                end
            end
        end
    end)

    local p = UI.page("Tối Ưu FPS")
    if p then
        UI.section(p, "GIẢM LAG & ĐỒ HỌA")
        UI.button(p, "Tối ưu FPS (Cân bằng)", "Tắt bóng đổ, hạt hiệu ứng & chuyển vật liệu nhẹ", function()
            M.applyBoost("normal")
            UI.notify("Đã áp dụng tối ưu FPS (Cân bằng)!")
        end)
        UI.button(p, "Siêu giảm lag (Potato Mode)", "Xóa toàn bộ Texture & chi tiết thừa để đạt FPS tối đa", function()
            M.applyBoost("ultra")
            UI.notify("Đã bật chế độ Siêu giảm lag!")
        end)
        UI.toggle(p, "Màn hình đen treo máy (Black Screen)", "Tắt render 3D giảm 90% tải GPU khi cắm farm", false, function(v)
            M.setBlackScreen(v)
        end)

        UI.section(p, "GIỚI HẠN FPS")
        UI.numberInput(p, "Giới hạn FPS tối đa", "Nhập số FPS mong muốn (15 - 240)", 15, 240, 60, function(v)
            M.setFpsCap(v)
        end)
    end

    Core.register("fps", M)
    return M
end

return M
