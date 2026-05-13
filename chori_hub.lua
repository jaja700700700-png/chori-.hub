if not game:IsLoaded() then game.Loaded:Wait() end

-- Cargar Rayfield (UI Library)
local Success, Rayfield = pcall(function()
    return loadstring(game:HttpGet("https://sirius.menu/rayfield"))()
end)
if not Success or not Rayfield then
    game:GetService("StarterGui"):SetCore("SendNotification", {
        Title = "Error",
        Text = "No se pudo cargar Rayfield. Revisa tu conexión.",
        Duration = 5
    })
    return
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local lp = Players.LocalPlayer

-- ==================== VARIABLES GLOBALES ====================
getgenv().FruitM1Enabled = false
getgenv().FruitM1Range = 1800
getgenv().AutoV4Enabled = false
getgenv().AutoDungeonEnabled = false
getgenv().MagnetEnabled = false
getgenv().MagnetRange = 800
getgenv().MagnetDistance = 6
getgenv().MagnetForce = 0.7

local FruitRemote = nil          -- se actualiza dinámicamente
local FruitAttackLoop = nil
local AutoV4Loop = nil
local AutoDungeonLoop = nil
local MagnetLoop = nil

-- ==================== UTILIDADES ====================
local function GetCurrentFruitRemote()
    -- Busca en el personaje un modelo de fruta que tenga "LeftClickRemote"
    local char = lp.Character
    if not char then return nil end
    for _, child in pairs(char:GetChildren()) do
        if child:IsA("Tool") or child:IsA("Model") then
            local remote = child:FindFirstChild("LeftClickRemote")
            if remote and remote:IsA("RemoteEvent") then
                return remote
            end
        end
    end
    return nil
end

local function GetNearestTarget()
    local char = lp.Character
    local myHRP = char and char:FindFirstChild("HumanoidRootPart")
    if not myHRP then return nil, nil end
    local nearest = nil
    local minDist = getgenv().FruitM1Range
    -- Jugadores
    for _, plr in pairs(Players:GetPlayers()) do
        if plr ~= lp and plr.Character then
            local hrp = plr.Character:FindFirstChild("HumanoidRootPart")
            local hum = plr.Character:FindFirstChild("Humanoid")
            if hrp and hum and hum.Health > 0 then
                local dist = (hrp.Position - myHRP.Position).Magnitude
                if dist < minDist then
                    minDist = dist
                    nearest = hrp
                end
            end
        end
    end
    -- NPCs (Enemies)
    local enemies = workspace:FindFirstChild("Enemies")
    if enemies then
        for _, npc in pairs(enemies:GetChildren()) do
            local hrp = npc:FindFirstChild("HumanoidRootPart")
            local hum = npc:FindFirstChild("Humanoid")
            if hrp and hum and hum.Health > 0 then
                local dist = (hrp.Position - myHRP.Position).Magnitude
                if dist < minDist then
                    minDist = dist
                    nearest = hrp
                end
            end
        end
    end
    return nearest, minDist
end

local function AttackTarget(targetPart)
    if not targetPart or not FruitRemote then return end
    local myHRP = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
    if not myHRP then return end
    local direction = (targetPart.Position - myHRP.Position).Unit
    -- Los argumentos varían según la fruta, pero normalmente {Vector3, 1, true}
    FruitRemote:FireServer(direction, 1, true)
end

-- ==================== FAST ATTACK (FRUTA M1) ====================
local function StartFruitM1()
    if FruitAttackLoop then task.cancel(FruitAttackLoop) end
    FruitAttackLoop = task.spawn(function()
        while getgenv().FruitM1Enabled do
            task.wait(0.05)
            -- Actualizar el remote cada ciclo (por si cambia de fruta)
            FruitRemote = GetCurrentFruitRemote()
            if not FruitRemote then continue end
            local target, _ = GetNearestTarget()
            if target then
                AttackTarget(target)
            end
        end
    end)
end

local function StopFruitM1()
    if FruitAttackLoop then
        task.cancel(FruitAttackLoop)
        FruitAttackLoop = nil
    end
end

-- ==================== AUTO V4 ====================
local function StartAutoV4()
    if AutoV4Loop then task.cancel(AutoV4Loop) end
    AutoV4Loop = task.spawn(function()
        while getgenv().AutoV4Enabled do
            task.wait(0.5)
            pcall(function()
                local awakening = lp.Backpack:FindFirstChild("Awakening")
                if awakening then
                    local remote = awakening:FindFirstChild("RemoteFunction")
                    if remote then
                        remote:InvokeServer(true)
                    end
                end
            end)
        end
    end)
end

local function StopAutoV4()
    if AutoV4Loop then
        task.cancel(AutoV4Loop)
        AutoV4Loop = nil
    end
end

-- ==================== AUTO DUNGEON (con manejo de objetos especiales) ====================
local function TeleportTo(part)
    local hrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
    if hrp and part then
        hrp.CFrame = part.CFrame + Vector3.new(0, 3, 0)
        task.wait(0.1)
    end
end

local function DestroySpecialObjects(bossName)
    -- Para el boss de gas (ronda 15) destruir "Vent" o "GasVent"
    if bossName:lower():find("gas") then
        for _, obj in pairs(workspace:GetDescendants()) do
            if obj:IsA("BasePart") and (obj.Name:lower():find("vent") or obj.Name:lower():find("gasvent")) then
                TeleportTo(obj)
                for _ = 1, 5 do
                    AttackTarget(obj)
                    task.wait(0.1)
                end
            end
        end
    end
    -- Para el boss Kitsune destruir "Shrine" o "KitsuneShrine"
    if bossName:lower():find("kitsune") then
        for _, obj in pairs(workspace:GetDescendants()) do
            if obj:IsA("BasePart") and (obj.Name:lower():find("shrine") or obj.Name:lower():find("kitsuneshrine")) then
                TeleportTo(obj)
                for _ = 1, 8 do
                    AttackTarget(obj)
                    task.wait(0.1)
                end
            end
        end
    end
end

local function ClearCurrentWave()
    local enemies = workspace:FindFirstChild("Enemies")
    if not enemies then return false end
    local alive = {}
    for _, npc in pairs(enemies:GetChildren()) do
        local hum = npc:FindFirstChild("Humanoid")
        if hum and hum.Health > 0 then
            table.insert(alive, npc)
        end
    end
    for _, npc in pairs(alive) do
        local hrp = npc:FindFirstChild("HumanoidRootPart")
        if hrp then
            TeleportTo(hrp)
            -- Atacar varias veces para asegurar muerte
            for _ = 1, 3 do
                AttackTarget(hrp)
                task.wait(0.1)
            end
        end
        -- Verificar si es boss para objetos especiales
        if npc.Name:lower():find("gas") or npc.Name:lower():find("kitsune") then
            DestroySpecialObjects(npc.Name)
        end
        task.wait(0.2)
    end
    return #alive == 0
end

local function StartAutoDungeon()
    if AutoDungeonLoop then task.cancel(AutoDungeonLoop) end
    AutoDungeonLoop = task.spawn(function()
        while getgenv().AutoDungeonEnabled do
            pcall(function()
                -- Esperar a que haya enemigos
                local enemies = workspace:FindFirstChild("Enemies")
                if enemies and #enemies:GetChildren() > 0 then
                    ClearCurrentWave()
                else
                    -- Si no hay enemigos, buscar puerta de siguiente ronda
                    local nextDoor = nil
                    for _, obj in pairs(workspace:GetDescendants()) do
                        if obj:IsA("BasePart") and (obj.Name:lower():find("door") or obj.Name:lower():find("gate") or obj.Name:lower():find("portal")) then
                            nextDoor = obj
                            break
                        end
                    end
                    if nextDoor then
                        TeleportTo(nextDoor)
                        task.wait(1)
                    end
                end
            end)
            task.wait(0.5)
        end
    end)
end

local function StopAutoDungeon()
    if AutoDungeonLoop then
        task.cancel(AutoDungeonLoop)
        AutoDungeonLoop = nil
    end
end

-- ==================== MAGNET (BRING MOBS) ====================
local function StartMagnet()
    if MagnetLoop then task.cancel(MagnetLoop) end
    MagnetLoop = task.spawn(function()
        while getgenv().MagnetEnabled do
            task.wait(0.05)
            pcall(function()
                local myHRP = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
                if not myHRP then return end
                local enemies = workspace:FindFirstChild("Enemies")
                if enemies then
                    for _, npc in pairs(enemies:GetChildren()) do
                        local eHRP = npc:FindFirstChild("HumanoidRootPart")
                        local eHum = npc:FindFirstChild("Humanoid")
                        if eHRP and eHum and eHum.Health > 0 then
                            local dist = (eHRP.Position - myHRP.Position).Magnitude
                            if dist <= getgenv().MagnetRange then
                                local targetPos = myHRP.CFrame * CFrame.new(0, 0, -getgenv().MagnetDistance)
                                eHRP.CFrame = eHRP.CFrame:Lerp(targetPos, getgenv().MagnetForce)
                                eHRP.CanCollide = false
                            end
                        end
                    end
                end
            end)
        end
    end)
end

local function StopMagnet()
    if MagnetLoop then
        task.cancel(MagnetLoop)
        MagnetLoop = nil
    end
end

-- ==================== INTERFAZ GRÁFICA (Rayfield) ====================
local Window = Rayfield:CreateWindow({
    Name = "chori hub",
    LoadingTitle = "by Chori",
    ThemeCustomization = {
        TextColor = Color3.fromRGB(255,255,255),
        Background = Color3.fromRGB(15,15,15),
        AccentColor = Color3.fromRGB(255,105,180),
        TopBar = Color3.fromRGB(25,25,25)
    }
})

-- Pestaña: Fast Attack
local Tab1 = Window:CreateTab("Fast Attack (Fruta)", 4483362458)
Tab1:CreateSection("M1 Automático")
Tab1:CreateToggle({
    Name = "Activar Fast Attack (M1 de fruta)",
    CurrentValue = false,
    Callback = function(v)
        getgenv().FruitM1Enabled = v
        if v then StartFruitM1() else StopFruitM1() end
    end
})
Tab1:CreateSlider({
    Name = "Rango de ataque",
    Range = {500, 5000},
    Increment = 50,
    CurrentValue = 1800,
    Callback = function(v) getgenv().FruitM1Range = v end
})

-- Pestaña: Auto V4
local Tab2 = Window:CreateTab("Auto V4", 4483362458)
Tab2:CreateSection("Transformación Automática")
Tab2:CreateToggle({
    Name = "Auto V4 (cuando esté cargada)",
    CurrentValue = false,
    Callback = function(v)
        getgenv().AutoV4Enabled = v
        if v then StartAutoV4() else StopAutoV4() end
    end
})

-- Pestaña: Auto Dungeon
local Tab3 = Window:CreateTab("Auto Dungeon", 4483362458)
Tab3:CreateSection("Limpieza de Mazmorras")
Tab3:CreateToggle({
    Name = "Auto Clear Dungeon (Ctrl Derecho)",
    CurrentValue = false,
    Callback = function(v)
        getgenv().AutoDungeonEnabled = v
        if v then StartAutoDungeon() else StopAutoDungeon() end
    end
})
Tab3:CreateParagraph({
    Title = "Información",
    Content = "Se teletransporta a cada enemigo y los mata con M1.\n" ..
              "En rondas especiales destruye:\n" ..
              "- Ventilación (boss Gas, ronda 15)\n" ..
              "- Santuario (boss Kitsune)\n" ..
              "Activa/desactiva con Ctrl Derecho."
})

-- Pestaña: Magnet
local Tab4 = Window:CreateTab("Bring Mobs", 4483362458)
Tab4:CreateSection("Atraer NPCs")
Tab4:CreateToggle({
    Name = "Activar Magnet",
    CurrentValue = false,
    Callback = function(v)
        getgenv().MagnetEnabled = v
        if v then StartMagnet() else StopMagnet() end
    end
})
Tab4:CreateSlider({ Name = "Rango", Range = {100, 2000}, Increment = 50, CurrentValue = 800, Callback = function(v) getgenv().MagnetRange = v end })
Tab4:CreateSlider({ Name = "Distancia final", Range = {1, 20}, Increment = 1, CurrentValue = 6, Callback = function(v) getgenv().MagnetDistance = v end })
Tab4:CreateSlider({ Name = "Fuerza (Lerp)", Range = {0.1, 1}, Increment = 0.05, CurrentValue = 0.7, Callback = function(v) getgenv().MagnetForce = v end })

-- ==================== TOGGLE CON TECLA CTRL DERECHO ====================
UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end
    if input.KeyCode == Enum.KeyCode.RightControl then
        getgenv().AutoDungeonEnabled = not getgenv().AutoDungeonEnabled
        if getgenv().AutoDungeonEnabled then
            StartAutoDungeon()
            Rayfield:Notify({Title = "chori hub", Content = "Auto Dungeon: ON", Duration = 2})
        else
            StopAutoDungeon()
            Rayfield:Notify({Title = "chori hub", Content = "Auto Dungeon: OFF", Duration = 2})
        end
    end
end)

-- ==================== INICIALIZACIÓN ====================
Rayfield:Load()
Rayfield:Notify({Title = "chori hub", Content = "Cargado correctamente", Duration = 3})
