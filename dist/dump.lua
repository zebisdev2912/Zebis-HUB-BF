local WS = game:GetService("Workspace")
local LP = game:GetService("Players").LocalPlayer

local h = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
local entrancePos = Vector3.new(-251.9, -568.8, -121.5)

-- 1. Bay tới cửa vào SewerSystem và tương tác Prompt
if h then
    h.CFrame = CFrame.new(entrancePos + Vector3.new(0, 4, 0))
    task.wait(1.2)
end

local sewer = WS:FindFirstChild("Map") and WS.Map:FindFirstChild("SewerSystem")
if sewer then
    for _, d in ipairs(sewer:GetDescendants()) do
        if d:IsA("ProximityPrompt") and fireproximityprompt then
            pcall(fireproximityprompt, d)
        end
    end
end

task.wait(2.5)

-- 2. Quét toàn bộ cấu trúc, NPC, nút bấm, cửa, quái bên trong SewerSystem
local out = {}
local function add(s) out[#out + 1] = s end

local hNow = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
add("=== SEWER SYSTEM DUMP ===")
add("LevelCap: " .. tostring(LP:GetAttribute("LevelCap")))
if hNow then
    add(string.format("Pos sau khi vao: %.1f, %.1f, %.1f", hNow.Position.X, hNow.Position.Y, hNow.Position.Z))
end

if sewer then
    add("\n--- TAT CA VAT THE QUAN TRONG TRONG SEWER SYSTEM ---")
    local seen = {}
    for _, obj in ipairs(sewer:GetDescendants()) do
        local isTarget = (obj:IsA("Model") and obj:FindFirstChildOfClass("Humanoid"))
            or obj:IsA("ProximityPrompt")
            or obj:IsA("ClickDetector")
            or obj:IsA("TouchTransmitter")
            or obj.Name:lower():find("npc")
            or obj.Name:lower():find("puzzle")
            or obj.Name:lower():find("button")
            or obj.Name:lower():find("lever")
            or obj.Name:lower():find("valve")
            or obj.Name:lower():find("door")
            or obj.Name:lower():find("gate")
            or obj.Name:lower():find("boss")
            or obj.Name:lower():find("chest")
            or obj.Name:lower():find("key")
            or obj.Name:lower():find("code")
        if isTarget then
            local target = (obj:IsA("ProximityPrompt") or obj:IsA("ClickDetector") or obj:IsA("TouchTransmitter")) and obj.Parent or obj
            local p = target:IsA("BasePart") and target.Position or (target:IsA("Model") and target:GetPivot().Position)
            if p then
                local k = target.Name .. "_" .. math.floor(p.X / 3) .. "_" .. math.floor(p.Z / 3)
                if not seen[k] then
                    seen[k] = true
                    add(string.format("[%s] %s -> Vector3.new(%.1f, %.1f, %.1f) | Parent: %s",
                        target.ClassName, target.Name, p.X, p.Y, p.Z, target.Parent and target.Parent.Name or "?"))
                end
            end
        end
    end
else
    add("Khong tim thay Map.SewerSystem!")
end

-- Quét thêm NPCs & Enemies gần vùng âm dưới đất (Y < -200)
add("\n--- NPCs & ENEMIES VUNG NGAM (Y < -200) ---")
for _, folder in ipairs({ WS:FindFirstChild("NPCs"), WS:FindFirstChild("Enemies") }) do
    if folder then
        for _, m in ipairs(folder:GetChildren()) do
            local p = m:GetPivot().Position
            if p.Y < -200 then
                add(string.format("[%s] %s -> Vector3.new(%.1f, %.1f, %.1f)", folder.Name, m.Name, p.X, p.Y, p.Z))
            end
        end
    end
end

local finalStr = table.concat(out, "\n")
if writefile then pcall(writefile, "Sewer_Dump.txt", finalStr) end
if setclipboard then pcall(setclipboard, finalStr) end

local pg = LP:FindFirstChild("PlayerGui")
if pg then
    local old = pg:FindFirstChild("ZebisDumpUI")
    if old then old:Destroy() end
    local sg = Instance.new("ScreenGui", pg)
    sg.Name = "ZebisDumpUI"
    local f = Instance.new("Frame", sg)
    f.Size = UDim2.new(0.75, 0, 0, 110)
    f.Position = UDim2.new(0.125, 0, 0.35, 0)
    f.BackgroundColor3 = Color3.fromRGB(20, 23, 30)
    local lbl = Instance.new("TextLabel", f)
    lbl.Size = UDim2.new(1, -16, 0, 44)
    lbl.Position = UDim2.new(0, 8, 0, 8)
    lbl.BackgroundTransparency = 1
    lbl.Font = Enum.Font.GothamBold
    lbl.TextSize = 13
    lbl.TextColor3 = Color3.fromRGB(110, 255, 150)
    lbl.Text = ("Xong Sewer_Dump.txt (%d ký tự)"):format(#finalStr)
    local btn = Instance.new("TextButton", f)
    btn.Size = UDim2.new(0.6, -12, 0, 40)
    btn.Position = UDim2.new(0, 8, 0, 60)
    btn.BackgroundColor3 = Color3.fromRGB(46, 160, 67)
    btn.TextColor3 = Color3.new(1, 1, 1)
    btn.Font = Enum.Font.GothamBold
    btn.Text = "COPY LẠI"
    btn.MouseButton1Click:Connect(function() if setclipboard then setclipboard(finalStr) end end)
    local cls = Instance.new("TextButton", f)
    cls.Size = UDim2.new(0.4, -12, 0, 40)
    cls.Position = UDim2.new(0.6, 4, 0, 60)
    cls.BackgroundColor3 = Color3.fromRGB(200, 55, 55)
    cls.TextColor3 = Color3.new(1, 1, 1)
    cls.Font = Enum.Font.GothamBold
    cls.Text = "ĐÓNG"
    cls.MouseButton1Click:Connect(function() sg:Destroy() end)
end
