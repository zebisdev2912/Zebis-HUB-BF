local RS = game:GetService("ReplicatedStorage")
local WS = game:GetService("Workspace")
local LP = game:GetService("Players").LocalPlayer

local out = {}
local function add(s) out[#out + 1] = s end

add("=== 1. LEVEL CAP & PLAYER FLAGS ===")
add("Level: " .. tostring(LP.Data.Level.Value) .. " | LevelCap: " .. tostring(LP:GetAttribute("LevelCap")))
local net = RS:FindFirstChild("Modules") and RS.Modules:FindFirstChild("Net")
if net then
    local rfMany = net:FindFirstChild("RF/GetManyPlayerFlags")
    if rfMany then
        local ok, res = pcall(function() return rfMany:InvokeServer() end)
        add("GetManyPlayerFlags => ok=" .. tostring(ok) .. " | type=" .. type(res))
        if ok and type(res) == "table" then
            for k, v in pairs(res) do
                add("  " .. tostring(k) .. " = " .. tostring(v))
            end
        end
    end
end

add("\n=== 2. CAU TRUC CHI TIET MAP.SEWERSYSTEM ===")
local map = WS:FindFirstChild("Map")
local sewer = map and map:FindFirstChild("SewerSystem")
if sewer then
    local seen = {}
    for _, obj in ipairs(sewer:GetDescendants()) do
        if obj:IsA("Model") or obj:IsA("BasePart") or obj:IsA("ProximityPrompt") or obj:IsA("ClickDetector") or obj:IsA("TouchTransmitter") then
            local p = obj:IsA("BasePart") and obj.Position
                or (obj:IsA("Model") and obj:GetPivot().Position)
                or (obj.Parent and obj.Parent:IsA("BasePart") and obj.Parent.Position)
            local tag = ""
            if obj:IsA("ProximityPrompt") then tag = "[Prompt:" .. tostring(obj.ActionText) .. "/" .. tostring(obj.ObjectText) .. "] "
            elseif obj:IsA("ClickDetector") then tag = "[Click] "
            elseif obj:IsA("TouchTransmitter") then tag = "[Touch] "
            elseif obj:IsA("Model") and obj:FindFirstChildOfClass("Humanoid") then tag = "[NPC] " end

            local low = obj.Name:lower()
            local interesting = tag ~= ""
                or low:find("entrance") or low:find("exit") or low:find("door") or low:find("gate")
                or low:find("valve") or low:find("lever") or low:find("button") or low:find("puzzle")
                or low:find("npc") or low:find("boss") or low:find("chest") or low:find("spawn")
                or low:find("chamber") or low:find("room") or low:find("key") or low:find("seal")

            if interesting and p then
                local k = tag .. obj.Name .. "_" .. math.floor(p.X / 2) .. "_" .. math.floor(p.Z / 2)
                if not seen[k] then
                    seen[k] = true
                    add(string.format("%s%s (%s) -> Vector3.new(%.1f, %.1f, %.1f) | Parent: %s",
                        tag, obj.Name, obj.ClassName, p.X, p.Y, p.Z, obj.Parent and obj.Parent.Name or "?"))
                end
            end
        end
    end
else
    add("Khong tim thay Map.SewerSystem!")
end

add("\n=== 3. TAT CA NPCs & ENEMIES VUNG AM (Y < -100) ===")
for _, folder in ipairs({ WS:FindFirstChild("NPCs"), WS:FindFirstChild("Enemies") }) do
    if folder then
        for _, m in ipairs(folder:GetChildren()) do
            local p = m:GetPivot().Position
            if p.Y < -100 then
                add(string.format("[%s] %s -> Vector3.new(%.1f, %.1f, %.1f)", folder.Name, m.Name, p.X, p.Y, p.Z))
            end
        end
    end
end

local finalStr = table.concat(out, "\n")
if writefile then pcall(writefile, "Sewer_FullData.txt", finalStr) end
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
    lbl.Text = ("Dump xong Sewer_FullData.txt (%d ký tự)!"):format(#finalStr)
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
