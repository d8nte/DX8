--[[
__________                   __               __    __________              .__
\______   \_______  ____    |__| ____   _____/  |_  \______   \ ____ _____  |  |
 |     ___/\_  __ \/  _ \   |  |/ __ \_/ ___\   __\  |       _// __ \\__  \ |  |
 |    |     |  | \(  <_> )  |  \  ___/\  \___|  |    |    |   \  ___/ / __ \|  |__
 |____|     |__|   \____/\__|  |\___  >\___  >__|    |____|_  /\___  >____  /____/
                        \______|    \/     \/               \/     \/     \/
]]
--                           Project Real  |  Luau Decompiler
--                                   Made by @zinvera
--                 File: ReplicatedStorage.Controllers.FishingController
--                               Dumped in 0.0192 seconds
--                          Bytecode version 9  |  81 functions

local Attribute
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local HapticService = game:GetService("HapticService")
game:GetService("CollectionService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
game:GetService("Lighting")
local Players = game:GetService("Players")
local Replion = require(ReplicatedStorage.Packages.Replion)
local NumberSpinner = require(ReplicatedStorage.Packages.NumberSpinner)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Trove = require(ReplicatedStorage.Packages.Trove)
local Net = require(ReplicatedStorage.Packages.Net)
require(ReplicatedStorage.Packages.Thread)
local spr = require(ReplicatedStorage.Packages.spr)
local RaycastUtility = require(ReplicatedStorage.Shared.RaycastUtility)
local VFXUtility = require(ReplicatedStorage.Shared.VFXUtility)
local Constants = require(ReplicatedStorage.Shared.Constants)
local Soundbook = require(ReplicatedStorage.Shared.Soundbook)
local ItemUtility = require(ReplicatedStorage.Shared.ItemUtility)
local TierUtility = require(ReplicatedStorage.Shared.TierUtility)
require(ReplicatedStorage.Shared.Effects)
require(ReplicatedStorage.Shared.PlayerStatsUtility)
local BlockedHumanoidStates = require(ReplicatedStorage.Shared.BlockedHumanoidStates)
local AreaUtility = require(ReplicatedStorage.Shared.AreaUtility)
local GuiControl = require(ReplicatedStorage.Modules.GuiControl)
require(ReplicatedStorage.Modules.CameraShaker)
local VFXController = require(ReplicatedStorage.Controllers.VFXController)
local PlayVFX = VFXController.PlayVFX
local PlayEffect = VFXController.PlayEffect
local Device = require(ReplicatedStorage.Modules.Device)
local HUDController = require(ReplicatedStorage.Controllers.HUDController)
local AnimationController = require(ReplicatedStorage.Controllers.AnimationController)
require(ReplicatedStorage.Modules.InputControl)
local TextNotificationController = require(ReplicatedStorage.Controllers.TextNotificationController)
require(ReplicatedStorage.Controllers.VendorController)
local InventoryUtility = require(ReplicatedStorage.Controllers.InteractionController.Internal.InventoryUtility)
local InputStates = require(script:WaitForChild("InputStates"))
local WeightRanges = require(script:WaitForChild("WeightRanges"))
local Effects_2 = script:WaitForChild("Effects")
local animateBobber = require(Effects_2:WaitForChild("animateBobber"))
local FishCaughtVisual = require(script:WaitForChild("FishCaughtVisual"))
require(script:WaitForChild("FishBaitVisual"))
local RodEffectCallbacks = require(script:WaitForChild("RodEffectCallbacks"))
require(ReplicatedStorage.Types.Fishing)
require(ReplicatedStorage.Types.Modifiers)
require(ReplicatedStorage.Shared.Effects.Types)
local u211 = nil
local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer.PlayerGui
local CurrentCamera = workspace.CurrentCamera
local u219 = Net:RemoteEvent("CaughtFishVisual")
Net:RemoteEvent("ReplicateTextEffect")
Net:RemoteFunction("UpdateFishingRadar")
local u231 = Net:RemoteEvent("BaitSpawned")
local u235 = Net:RemoteEvent("FishCaught")
local u239 = Net:RemoteFunction("CancelFishingInputs")
local u243 = Net:RemoteEvent("UpdateChargeState")
local u247 = Net:RemoteFunction("ChargeFishingRod")
local u251 = Net:RemoteFunction("RequestFishingMinigameStarted")
local u255 = Net:RemoteEvent("FishingMinigameChanged")
local u259 = Net:RemoteEvent("FishingStopped")
local u263 = Net:RemoteEvent("CatchFishCompleted")
Net:RemoteEvent("SpawnTotem")
local u269 = Signal.new()
PlayerGui:WaitForChild("!!! Daily Login")
local Charge = PlayerGui:WaitForChild("Charge")
local Indicator = PlayerGui:WaitForChild("Indicator")
local MobileFishingButton = PlayerGui:WaitForChild("HUD"):WaitForChild("MobileFishingButton")
local Fishing = PlayerGui:WaitForChild("Fishing")
local Main = Fishing.Main
local Exit = Main.Exit
local CanvasGroup = Main.Display.CanvasGroup
local TopTop = Main.TopTop
Main.Position = UDim2.fromScale(0.5, 1.5)
Fishing.Enabled = false
local u309 = Trove.new()
local u311 = Trove.new()
local u313 = Trove.new()
local u315 = Signal.new()
local u317 = Signal.new()
local u318 = nil
local u319 = nil
local u320 = nil
local function updateTestServerMode() -- Line: 124 -- upvalues: u319 (ref), u320 (ref)
    local v1
    local Attribute = workspace:GetAttribute("__GOD_MODE")
    if Attribute then
        Attribute = game.GameId == 6902403037
    end
    u319 = Attribute
    if not u319 then
        v1 = 1
    else
        v1 = 0.3
    end
    u320 = v1
end
Attribute = workspace:GetAttribute("__GOD_MODE")
if Attribute then
    Attribute = game.GameId == 6902403037
end
u319 = Attribute
if not u319 then
    u320 = 1
else
    u320 = 0.3
end
local AttributeChangedSignal = workspace:GetAttributeChangedSignal("__GOD_MODE")
AttributeChangedSignal:Connect(function() -- Line: 130 -- upvalues: u319 (ref), u320 (ref)
    local v1
    local Attribute = workspace:GetAttribute("__GOD_MODE")
    if Attribute then
        Attribute = game.GameId == 6902403037
    end
    u319 = Attribute
    if not u319 then
        v1 = 1
    else
        v1 = 0.3
    end
    u320 = v1
end)
local u346 = false
local u347 = false
local u348 = false
local u349 = false
local u350 = false
local u351 = false
local TapScreenHint = PlayerGui:WaitForChild("TapScreenHint")
local Click = TapScreenHint:FindFirstChild("Click")
local Size = Click.Size
local u363 = 0
local u364 = 0
local u365 = 0
local u367 = {Vector3.new(130, 4.0320000648498535, 2768), (Vector3.new(-62.46200180053711, 4.0320000648498535, 2767.468994140625))}
local function getVolume() -- Line: 157 -- upvalues: Players (val), Soundbook (val)
    if Players.LocalPlayer:GetAttribute("InCutscene") then
        return 0
    end
    return Soundbook.Sounds.Reel.Volume
end
local function isNearFishingHint() -- Line: 166 -- upvalues: LocalPlayer (val), u367 (val)
    local Character = LocalPlayer.Character
    if not Character then
        return false
    end
    local HumanoidRootPart = Character:FindFirstChild("HumanoidRootPart")
    if not HumanoidRootPart then
        return false
    end
    local v1 = u367
    local v2 = nil
    local v3 = nil
    for i, j in v1, v2, v3 do
        if (HumanoidRootPart.Position - j).Magnitude <= 10 then
            return true
        end
    end
    return false
end
local u378 = 0
local u386 = NumberSpinner.fromGuiObject(Main.TopTop.Top.Counter.ClickCount)
u386.Prefix = "("
u386.Suffix = ")"
u386.Decimals = 0
u386.Duration = 0.12
u386.ZeroPadding = 3
u386.Value = 0
local u398 = GuiControl:Hook("Click")
local u399 = false
local u400 = false
local u401 = false
local u402 = nil
local u403 = nil
local u404 = nil
local u405 = 0
local u406 = nil
local u410 = Trove.new()
local u414 = Signal.new()
local v1 = {Enum.KeyCode.ButtonB, Enum.KeyCode.ButtonR2}
local function destroyFirstCastHint() -- Line: 219 -- upvalues: TapScreenHint (val), Click (val), u364 (ref)
    TapScreenHint.Enabled = false
    Click.Visible = false
    u364 = u364 + 1
end
local function stopHintLoop() -- Line: 225 -- upvalues: u365 (ref), destroyFirstCastHint (ref)
    u365 = u365 + 1
    destroyFirstCastHint()
end
local function cancelIdleHint() -- Line: 230 -- upvalues: u363 (ref), u365 (ref), destroyFirstCastHint (ref)
    u363 = u363 + 1
    u365 = u365 + 1
    destroyFirstCastHint()
end
local function placeFirstCastHint(p1) -- Line: 235 -- upvalues: u351 (ref), destroyFirstCastHint (ref), u403 (ref), u211 (ref), u365 (ref), CurrentCamera (val), TapScreenHint (val), Click (val), Size (val), TweenService (val), u364 (ref)
    if u351 then
        destroyFirstCastHint()
        return
    end
    if p1 then
        local v1 = u211
        if v1 then
            v1 = u211:Get({"Statistics", "FishCaught"})
        end
        if not v1 then
            local ViewportSize = CurrentCamera.ViewportSize
            local v2 = ViewportSize.X * 0.5
            local v3 = ViewportSize.Y * 0.5
            local v4 = math.min(200, ViewportSize.X * 0.25)
            local v5 = math.min(140, ViewportSize.Y * 0.25)
            local v6 = v2 + math.random(-v4, v4)
            local v7 = v3 + math.random(-v5, v5)
            TapScreenHint.Enabled = true
            Click.Visible = true
            Click.Position = UDim2.fromOffset(v6, v7)
            local Size_2 = Size
            if not Size_2 then
                Size_2 = Click.Size
            end
            Click.Size = Size_2
            local v8 = Click.Size.X.Offset + 12
            local v9 = UDim2.new(Click.Size.X.Scale, v8, Click.Size.Y.Scale, Click.Size.Y.Offset + 12)
            local v10 = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
            local v11 = TweenService:Create(Click, v10, {Size = v9})
            local v12 = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
            local v13 = {}
            local Size_3 = Size
            if not Size_3 then
                Size_3 = Click.Size
            end
            v13.Size = Size_3
            local u112 = TweenService:Create(Click, v12, v13)
            v11.Completed:Connect(function() -- Line: 279 -- upvalues: u112 (val)
                u112:Play()
            end)
            v11:Play()
            u364 = u364 + 1
            local u124 = u364
            task.spawn(function() -- Line: 286 -- upvalues: u124 (val), u364 (upval), Click (upval), Size (upval), TweenService (upval)
                local Position, Size_2, v1, v2, v3, v4, v5, v6, v7, v8
                while u124 == u364 do
                    if not Click or not Click.Visible then
                        break
                    end
                    v1 = math.random(35, 80) / 100
                    task.wait(v1)
                    if u124 ~= u364 or not Click or not Click.Visible then
                        break
                    end
                    Position = Click.Position
                    Size_2 = Size
                    if not Size_2 then
                        Size_2 = Click.Size
                    end
                    v4 = math.random(-5, 5)
                    v5 = math.random(-5, 5)
                    v6 = math.random(-8, 8)
                    v7 = UDim2.new(Size_2.X.Scale, Size_2.X.Offset + 8, Size_2.Y.Scale, Size_2.Y.Offset + 8)
                    v2 = TweenInfo.new(0.12, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
                    v8 = TweenService:Create(Click, v2, {Position = UDim2.fromOffset(Position.X.Offset + v4, Position.Y.Offset + v5), Rotation = v6, Size = v7})
                    v3 = TweenInfo.new(0.12, Enum.EasingStyle.Sine, Enum.EasingDirection.In)
                    local u78 = TweenService:Create(Click, v3, {Rotation = 0, Position = Position, Size = Size_2})
                    v8.Completed:Connect(function() -- Line: 314 -- upvalues: u124 (upval), u364 (upval), Click (upval), u78 (val)
                        if u124 == u364 and Click and Click.Visible then
                            u78:Play()
                        end
                    end)
                    v8:Play()
                end
            end)
            return
        elseif 0 < v1 then
            u351 = true
            u365 = u365 + 1
            destroyFirstCastHint()
            return
        end
    elseif not u403 then
        destroyFirstCastHint()
        return
    end
end
local function startHintLoop(p1, p2) -- Line: 324 -- upvalues: u365 (ref), isNearFishingHint (val), u403 (ref), placeFirstCastHint (val), destroyFirstCastHint (ref)
    u365 = u365 + 1
    local u4 = u365
    task.delay(p2, function() -- Line: 327 -- upvalues: u4 (val), u365 (upval), isNearFishingHint (upval), p1 (val), u403 (upval), placeFirstCastHint (upval), destroyFirstCastHint (upval)
        if u4 ~= u365 then
            return
        end
        while u4 == u365 do
            if not (isNearFishingHint()) then
                task.wait(0.25)
            elseif p1 then
                placeFirstCastHint(p1)
                local u17 = u365
                task.delay(1, function() -- Line: 346 -- upvalues: u17 (val), u365 (upval), destroyFirstCastHint (upval)
                    if u17 == u365 then
                        destroyFirstCastHint()
                    end
                end)
                task.wait(0.75)
            elseif not u403 then
                task.wait(0.25)
            end
        end
    end)
end
local function showIdleRodHint(p1) -- Line: 357 -- upvalues: u351 (ref), InventoryUtility (val), u211 (ref), u365 (ref), destroyFirstCastHint (ref), placeFirstCastHint (val)
    if u351 then
        return
    end
    local ItemDataFromEquippedItem = InventoryUtility:GetItemDataFromEquippedItem(u211, p1)
    if not ItemDataFromEquippedItem or ItemDataFromEquippedItem.Data.Type ~= "Fishing Rods" then
        u365 = u365 + 1
        destroyFirstCastHint()
        return
    end
    local v1 = u211
    if v1 then
        v1 = u211:Get({"Statistics", "FishCaught"})
    end
    if not v1 or 0 >= v1 then
        placeFirstCastHint(true)
        return
    end
    u351 = true
    destroyFirstCastHint()
end
local function scheduleIdleRodHint(p1) -- Line: 378 -- upvalues: u363 (ref), showIdleRodHint (val)
    u363 = u363 + 1
    local u3 = u363
    task.delay(2, function() -- Line: 381 -- upvalues: u363 (upval), u3 (val), showIdleRodHint (upval), p1 (val)
        if u363 ~= u3 then
            return
        end
        showIdleRodHint(p1)
    end)
end
workspace:WaitForChild("CosmeticFolder")
workspace:WaitForChild("Characters")
workspace:WaitForChild("Locations")
workspace:WaitForChild("Zones")
local function getZoneParams() -- Line: 396 -- upvalues: RaycastUtility (val), LocalPlayer (val)
    local v1 = RaycastUtility:getFilteredTargets(LocalPlayer)
    local v2 = RaycastParams.new()
    v2.IgnoreWater = true
    v2.RespectCanCollide = false
    v2.FilterType = Enum.RaycastFilterType.Exclude
    v2.FilterDescendantsInstances = v1
    return v2
end
local function returnValue(p1) -- Line: 407
    return function() -- Line: 408 -- upvalues: p1 (val)
        return p1
    end
end
local u457 = {
    ConfirmInputUpdated = u317,
    ConfirmClick = function(p1) -- Line: 426 -- upvalues: u403 (ref), u404 (ref), u401 (ref), LocalPlayer (val), u315 (val), u313 (val), u263 (val)
        if not u403 or not u404 or u401 or u404.ClickInputLocked then
            return
        end
        local Attribute = LocalPlayer:GetAttribute("IsTrading")
        if not Attribute then
            Attribute = LocalPlayer:GetAttribute("SellAll")
        end
        if Attribute then
            return
        end
        local v1 = math.clamp(u404.Progress + u404.FishingClickPower, 0, 1)
        u404.Progress = v1
        local v2 = u404
        v2.Inputs = v2.Inputs + 1
        u315:Fire(u404)
        if 1 <= v1 then
            u401 = true
            u313:Clean()
            u263:FireServer()
            u401 = false
        end
    end,
    OnCooldown = function(p1) -- Line: 461 -- upvalues: LocalPlayer (val), BlockedHumanoidStates (val)
        local Character = LocalPlayer.Character
        if not Character then
            return true
        end
        local Humanoid = Character:FindFirstChildWhichIsA("Humanoid")
        if not Humanoid then
            return true
        end
        local State = Humanoid:GetState()
        if table.find(BlockedHumanoidStates.Fishing, State) or Humanoid.FloorMaterial == Enum.Material.Water then
            return true
        end
        if not Humanoid.SeatPart then
            return false
        end
        if Humanoid.SeatPart:IsDescendantOf(workspace.Vehicles) then
            return true
        end
        return false
    end,
    SendFishingRequestToServer = function(p1, p2, p3) -- Line: 489 -- upvalues: LocalPlayer (val), InventoryUtility (val), u211 (ref), Constants (val), RaycastUtility (val), AreaUtility (val), u251 (val)
        local v1
        local Character = LocalPlayer.Character
        local HumanoidRootPart = Character
        if HumanoidRootPart then
            HumanoidRootPart = Character:FindFirstChild("HumanoidRootPart")
        end
        if not HumanoidRootPart then
            return false
        end
        if not (InventoryUtility:FishingRodEquipped(u211, u211.Data.EquippedId)) then
            return false, "No fishing rod equipped!"
        end
        local CFrame = HumanoidRootPart.CFrame
        local v2 = CFrame.Position + CFrame.LookVector * (p3 * 15 + 10)
        local v3 = Vector3.new(0, -Constants.FishingDistance, 0)
        local v4 = RaycastUtility:getFilteredTargets(LocalPlayer)
        local v5 = RaycastParams.new()
        v5.IgnoreWater = true
        v5.RespectCanCollide = false
        v5.FilterType = Enum.RaycastFilterType.Exclude
        v5.FilterDescendantsInstances = v4
        local v6 = workspace:Raycast(v2, v3, v5)
        if not v6 then
            return false, "Failed rod cast!"
        end
        if not v6.Instance then
            return false, "Unable to cast from this far!"
        end
        if AreaUtility:ValidateFishingArea(v6.Instance, u211) ~= true then
            return false, "You do not have this area unlocked!"
        end
        local ServerTimeNow = workspace:GetServerTimeNow()
        v3, v1 = u251:InvokeServer(v6.Position.Y, p3, ServerTimeNow)
        return v3, v1
    end,
}
function u457.RequestFishingMinigameClick(p1) -- Line: 524 -- upvalues: u400 (ref), u403 (ref), u405 (ref), Constants (val), u404 (ref), Players (val), Soundbook (val), u386 (val), u457 (val), spr (val), TopTop (val), Device (val), UserInputService (val), u398 (val), u406 (ref)
    local Progress, v1
    if u400 or not u403 then
        return
    end
    local v2 = tick() - u405
    if v2 < Constants.ClickDelay then
        return
    end
    u405 = tick()
    v2 = u404
    if v2 then
        v2 = u404.Progress < 1
    end
    if v2 and not (Players.LocalPlayer:GetAttribute("InCutscene")) then
        Soundbook.Sounds.Click:Play()
    end
    if u386 then
        v1 = u386
        v1.Value = v1.Value + 1
    end
    u457:ConfirmClick()
    if v2 then
        spr.stop(TopTop.UIScale)
        TopTop.UIScale.Scale = 1.5
        spr.target(TopTop.UIScale, 5, 15, {Scale = 1})
        v1 = Device:_getDevice()
        if v1 == "Console" then
            local MouseLocation = UserInputService:GetMouseLocation()
            u398:Activate(MouseLocation)
        elseif v1 ~= "PC" then
        end
    end
    if u406 then
        if not u404 then
            Progress = 0
        else
            Progress = u404.Progress
            if not Progress then
                Progress = 0
            end
        end
        spr.stop(u406)
        spr.target(u406, 50, 100, {PlaybackSpeed = math.sqrt(Progress * 0.05) + 1})
    end
end
function u457.FishingMinigameChanged(p1, p2, p3) -- Line: 585 -- upvalues: u404 (ref), u313 (val), animateBobber (val), LocalPlayer (val), u403 (ref), u365 (ref), destroyFirstCastHint (ref), placeFirstCastHint (val), Main (val), spr (val), CanvasGroup (val), u406 (ref), u315 (val)
    if not u404 then
        local CosmeticTemplate = p3.CosmeticTemplate
        if CosmeticTemplate and CosmeticTemplate:HasTag("IgnoreWaterBobbing") == nil then
            local v1 = u313:Extend()
            animateBobber(CosmeticTemplate, function() -- Line: 590 -- upvalues: LocalPlayer (upval)
                local Character = LocalPlayer.Character
                local Torso = Character
                if Torso then
                    Torso = Character:FindFirstChild("Torso")
                end
                if Torso then
                    return Torso.CFrame
                end
                return CFrame.identity
            end, v1)
        end
    end
    if p2 ~= "Stop" then
        u403 = p3.UUID
        u404 = p3
    end
    if p2 == "Stop" then
        u365 = u365 + 1
        destroyFirstCastHint()
    elseif p2 == "Activated" then
        placeFirstCastHint(false)
    elseif p2 ~= "Clicked" then
    end
    if p2 == "Clicked" then
        local v2 = math.random(6, 12)
        if math.random() < 0.5 then
            v2 = v2 * -1
        end
        local v3 = 1 + math.random() * 0.5
        Main.Display.Minigame.Mover.Size = UDim2.fromScale(v3, v3)
        spr.stop(Main.Display.Minigame.Mover)
        spr.target(Main.Display.Minigame.Mover, 50, 350, {Rotation = v2, Size = UDim2.fromScale(1, 1)})
        spr.stop(CanvasGroup.Left.Bar.Point)
        spr.stop(CanvasGroup.Right.Bar.Point)
        CanvasGroup.Left.Bar.Point.BackgroundTransparency = 0.1
        CanvasGroup.Right.Bar.Point.BackgroundTransparency = 0.1
        spr.target(CanvasGroup.Left.Bar.Point, 1, 3, {BackgroundTransparency = 1})
        spr.target(CanvasGroup.Right.Bar.Point, 1, 3, {BackgroundTransparency = 1})
        if u406 then
            local Progress
            if not u404 then
                Progress = 0
            else
                Progress = u404.Progress
                if not Progress then
                    Progress = 0
                end
            end
            spr.stop(u406)
            spr.target(u406, 50, 100, {PlaybackSpeed = math.sqrt(Progress * 0.05) + 1})
        end
    end
    u315:Fire(p3)
end
function u457.Hide(p1, p2) -- Line: 657 -- upvalues: u378 (ref), spr (val), Main (val), u320 (ref), Fishing (val), u309 (val), u313 (val), u386 (val)
    local v1 = tick()
    local v2 = v1 - u378
    if v2 < 0.8 then
        return
    end
    u378 = v1
    spr.stop(Main.Display.Minigame.Mover)
    Main.Display.Minigame.Mover.Size = UDim2.fromScale(1, 1)
    Main.Display.Minigame.Mover.Rotation = 0
    if p2 ~= 1 then
        Main.Display.AnimationBG.UIGradient.Offset = Vector2.new(1.5, 0)
    else
        spr.stop(Main.Display.AnimationBG.UIGradient)
        Main.Display.AnimationBG.UIGradient.Offset = Vector2.new(-1.5, 0)
        spr.target(Main.Display.AnimationBG.UIGradient, 200, 325, {Offset = Vector2.new(1.5, 0)})
        task.wait(0.2 * u320)
    end
    if not p2 then
        Fishing.Main.Position = UDim2.fromScale(0.5, 1.5)
    else
        spr.stop(Fishing.Main)
        spr.target(Fishing.Main, 100, 150, {Position = UDim2.fromScale(0.5, 0.9)})
        task.delay(0.15, function() -- Line: 689 -- upvalues: spr (upval), Fishing (upval)
            spr.stop(Fishing.Main)
            spr.target(Fishing.Main, 50, 100, {Position = UDim2.fromScale(0.5, 1.5)})
        end)
        task.wait(0.6 * u320)
    end
    u309:Clean()
    u313:Clean()
    u386.Value = 0
end
function u457.FishingStopped(p1, p2, p3, p4) -- Line: 707 -- upvalues: u400 (ref), u401 (ref), u404 (ref), AnimationController (val), u311 (val), u318 (ref), u403 (ref), u405 (ref), LocalPlayer (val), HUDController (val), u320 (ref), u457 (val), GuiControl (val), u349 (ref), u350 (ref), u365 (ref), destroyFirstCastHint (ref)
    if u400 then
        return
    end
    u400 = true
    u401 = true
    local Progress = u404
    if Progress then
        Progress = u404.Progress
    end
    if not Progress then
        if p2 then
            AnimationController:DestroyActiveAnimationTracks({"EquipIdle"})
            RefreshIdle()
        end
    elseif Progress <= 0 then
        AnimationController:DestroyActiveAnimationTracks()
        AnimationController:PlayAnimation("FishingFailure")
    end
    u311:Clean()
    u318 = nil
    u403 = nil
    u404 = nil
    u405 = 0
    local v1 = not not LocalPlayer:GetAttribute("IgnoreFOV")
    if not v1 and not (not not LocalPlayer:GetAttribute("InCutscene")) then
        HUDController.SetCameraFOV(65)
    end
    if p4 and 0 < p4 then
        task.wait(p4 * u320)
    end
    if not p3 then
        u457:Hide(1)
    end
    if not GuiControl.Gui then
        GuiControl:SetHUDVisibility(true)
    end
    if Progress and Progress <= 0 then
        RefreshIdle()
    end
    u400 = false
    u401 = false
    u349 = false
    u350 = false
    u365 = u365 + 1
    destroyFirstCastHint()
end
function u457.FishingRodStarted(p1, p2) -- Line: 768 -- upvalues: AnimationController (val), u457 (val), placeFirstCastHint (val), u363 (ref), u365 (ref), destroyFirstCastHint (ref), isNearFishingHint (val), u403 (ref), Soundbook (val), u406 (ref), spr (val), Players (val), u311 (val), CanvasGroup (val), Fishing (val), GuiControl (val), LocalPlayer (val)
    local Volume
    if not (AnimationController:IsDisabled("ReelIntermission")) and not (AnimationController:IsDisabled("AnimationOverride")) then
        AnimationController:StopAnimation("ReelingIdle")
        AnimationController:StopAnimation("ReelStart")
        AnimationController:PlayAnimation("ReelIntermission")
    end
    u457:FishingMinigameChanged("Activated", p2)
    placeFirstCastHint(false)
    u363 = u363 + 1
    u365 = u365 + 1
    destroyFirstCastHint()
    task.defer(function() -- Line: 781 -- upvalues: placeFirstCastHint (upval)
        placeFirstCastHint(false)
    end)
    u365 = u365 + 1
    destroyFirstCastHint()
    u365 = u365 + 1
    local u52 = u365
    local u55 = false
    task.delay(0, function() -- Line: 327 -- upvalues: u52 (val), u365 (upval), isNearFishingHint (upval), u55 (val), u403 (upval), placeFirstCastHint (upval), destroyFirstCastHint (upval)
        if u52 ~= u365 then
            return
        end
        while u52 == u365 do
            if not (isNearFishingHint()) then
                task.wait(0.25)
            elseif u55 then
                placeFirstCastHint(u55)
                local u17 = u365
                task.delay(1, function() -- Line: 346 -- upvalues: u17 (val), u365 (upval), destroyFirstCastHint (upval)
                    if u17 == u365 then
                        destroyFirstCastHint()
                    end
                end)
                task.wait(0.75)
            elseif not u403 then
                task.wait(0.25)
            end
        end
    end)
    local u67 = Soundbook.Sounds.Reel:Play()
    u67.Name = "REEL_SOUND"
    u406 = u67
    u67.Volume = 0
    local v1 = {}
    if not (Players.LocalPlayer:GetAttribute("InCutscene")) then
        Volume = Soundbook.Sounds.Reel.Volume
    else
        Volume = 0
    end
    v1.Volume = Volume
    spr.target(u67, 5, 10, v1)
    u311:Add(function() -- Line: 798 -- upvalues: spr (upval), u67 (val)
        spr.stop(u67)
        spr.target(u67, 5, 10, {Volume = 0})
        task.wait(0.25)
        u67:Stop()
        u67:Destroy()
    end)
    local AttributeChangedSignal = Players.LocalPlayer:GetAttributeChangedSignal("InCutscene")
    u311:Add(AttributeChangedSignal:Connect(function() -- Line: 809 -- upvalues: spr (upval), u67 (val), Players (upval), Soundbook (upval)
        local Volume
        spr.stop(u67)
        if not (Players.LocalPlayer:GetAttribute("InCutscene")) then
            Volume = Soundbook.Sounds.Reel.Volume
        else
            Volume = 0
        end
        u67.Volume = Volume
    end))
    spr.stop(CanvasGroup.Left.Bar)
    spr.stop(CanvasGroup.Right.Bar)
    CanvasGroup.Left.Bar.Size = UDim2.fromScale(0, 1)
    CanvasGroup.Right.Bar.Size = UDim2.fromScale(0, 1)
    spr.stop(Fishing.Main)
    spr.target(Fishing.Main, 50, 250, {Position = UDim2.fromScale(0.5, 0.95)})
    GuiControl:SetHUDVisibility(false)
    if not (LocalPlayer:GetAttribute("InCutscene")) then
        Fishing.Enabled = true
    end
end
function u457.NoInventorySpace(p1) -- Line: 838 -- upvalues: u348 (ref), Net (val), Soundbook (val), TextNotificationController (val)
    if u348 then
        return false
    end
    u348 = true
    local v1 = Net:RemoteFunction("SellAllItems")
    if not v1 then
        u348 = false
        return false
    end
    local v2 = v1:InvokeServer()
    if not v2 then
        TextNotificationController:DeliverNotification({
            Type = "Text",
            Text = "Failed to auto sell items!",
            CustomDuration = 3,
            TextColor = {R = 255, G = 0, B = 0},
        })
    else
        local v3 = Soundbook.Sounds.CoinsChanged:Play()
        v3.Volume = 0.5
        v3.PlaybackSpeed = 1 + math.random() * 0.5
        TextNotificationController:DeliverNotification({
            Type = "Text",
            Text = "Auto sold items! You had no space left.",
            CustomDuration = 5,
            TextColor = {R = 0, G = 255, B = 255},
        })
    end
    u348 = false
    return v2
end
function u457.Log(p1) end
function u457.RequestChargeFishingRod(p1, p2, p3) -- Line: 881 -- upvalues: LocalPlayer (val), u346 (ref), u457 (val), u365 (ref), destroyFirstCastHint (ref), u347 (ref), AnimationController (val), u318 (ref), u269 (val), u399 (ref), Trove (val), u317 (val), u400 (ref), u211 (ref), Constants (val), InventoryUtility (val), RodEffectCallbacks (val), Soundbook (val), UserInputService (val), CurrentCamera (val), GuiControl (val), HUDController (val), HapticService (val), u320 (ref), u410 (val), u414 (val), InputStates (val), TextNotificationController (val), u402 (ref), u247 (val), u309 (val)
    if LocalPlayer:GetAttribute("Loading") == nil then
        return
    end
    local Attribute = LocalPlayer:GetAttribute("IsTrading")
    if not Attribute then
        Attribute = LocalPlayer:GetAttribute("SellAll")
    end
    if Attribute then
        return
    end
    os.clock()
    local ServerTimeNow = workspace:GetServerTimeNow()
    if not (ServerTimeNow >= LocalPlayer:GetAttribute("FishingCooldownTime") or 0) then
        return
    end
    if u346 then
        u457.Log("Input locked")
        return
    end
    u365 = u365 + 1
    destroyFirstCastHint()
    u347 = true
    u346 = true
    local u159 = false
    local u43 = nil
    local u44 = nil
    local u45 = false
    local u46 = nil
    local function destroyClientFishingRequest(p1) -- Line: 916 -- upvalues: u45 (ref), AnimationController (upval), u43 (ref), u318 (upval), u46 (ref), u269 (upval), u44 (ref), u457 (upval), u399 (upval), u347 (upval), u346 (upval)
        if u45 then
            return
        end
        u45 = true
        if not p1 then
            AnimationController:StopAnimation("StartRodCharge")
            AnimationController:StopAnimation("LoopedRodCharge")
        end
        u43:Destroy()
        u318 = nil
        if u46 then
            u46:Disconnect()
        end
        if u269 then
            u269:DisconnectAll()
        end
        if not u44 then
            u457:FishingStopped(true)
        end
        if not p1 then
            RefreshIdle()
        end
        u457:UpdateChargeState(nil)
        u399 = false
        u347 = false
        u346 = false
    end
    u43 = Trove.new()
    function u318(p1, p2) -- Line: 961 -- upvalues: u159 (ref), u269 (upval)
        if p2 or u159 then
            return
        end
        if u269 then
            u159 = true
            u269:Fire(true)
        end
    end
    u317:Fire()
    u43:Add(function() -- Line: 977 -- upvalues: destroyClientFishingRequest (val), u346 (upval), u347 (upval), u318 (upval)
        destroyClientFishingRequest()
        u346 = false
        u347 = false
        u318 = nil
    end)
    if u400 then
        u43:Destroy()
        u457:RequestClientStopFishing(true)
        u457.Log("Fishing still locked")
        return
    end
    if u399 then
        u43:Destroy()
        u457:RequestClientStopFishing(true)
        u457.Log("Charging still locked")
        return
    end
    if u457:OnCooldown() then
        u43:Destroy()
        u457:RequestClientStopFishing(true)
        u457.Log("Fishing still cooling down")
        return
    end
    if not u211 then
        u43:Destroy()
        u457:RequestClientStopFishing(true)
        return
    end
    local v1 = Constants:CountInventorySize(u211)
    if Constants.MaxInventorySize <= v1 then
        u457:NoInventorySpace()
        u43:Destroy()
        u457:RequestClientStopFishing(true)
        return
    end
    local Expect = u211:GetExpect("EquippedId")
    local ItemDataFromEquippedItem = InventoryUtility:GetItemDataFromEquippedItem(u211, Expect)
    if not ItemDataFromEquippedItem then
        u43:Destroy()
        u457:RequestClientStopFishing(true)
        return
    elseif not ItemDataFromEquippedItem then
        local v2, v3
        u399 = true
        u211:GetExpect("AutoFishing")
        task.spawn(function() -- Line: 1037 -- upvalues: AnimationController (upval), RodEffectCallbacks (upval), LocalPlayer (upval)
            AnimationController:DestroyActiveAnimationTracks()
            AnimationController:PlayAnimation("StartRodCharge")
            RodEffectCallbacks.FireAndReplicate("StartRodCharge", LocalPlayer.Character)
        end)
        if u159 then
            destroyClientFishingRequest()
            return
        end
        if p3 then
            u159 = true
        end
        local u160 = false
        local function u162(p1) -- Line: 1059 -- upvalues: u160 (ref), u457 (upval), u43 (ref), p3 (val), AnimationController (upval), RodEffectCallbacks (upval), LocalPlayer (upval), Soundbook (upval), UserInputService (upval), CurrentCamera (upval), GuiControl (upval), u44 (ref), u318 (upval), HUDController (upval), HapticService (upval), u320 (upval), u410 (upval), u414 (upval), InputStates (upval), TextNotificationController (upval), u211 (upval), u45 (ref), u46 (ref), u269 (upval), u399 (upval), u347 (upval), u346 (upval)
            local u85, v1, v2, v3
            if u160 then
                return
            end
            if u457:OnCooldown() or not p1 then
                u43:Destroy()
                u457:RequestClientStopFishing(true)
                return
            end
            u160 = true
            local v4 = if p3 then 0.5 else u457:_getPower()
            u457:UpdateChargeState(nil)
            AnimationController:DestroyActiveAnimationTracks()
            _, _, v1 = AnimationController:PlayAnimation("RodThrow")
            RodEffectCallbacks.FireAndReplicate("RodThrow", LocalPlayer.Character)
            if not v1 then
                task.spawn(function() -- Line: 1096 -- upvalues: Soundbook (upval)
                    local v1 = Soundbook.Sounds.ThrowCast:Play()
                    v1.Volume = 0.5 + math.random() * 0.75
                end)
            end
            if not UserInputService.MouseEnabled then
                v2 = Vector2.new(CurrentCamera.ViewportSize.X / 2, CurrentCamera.ViewportSize.Y / 2)
            else
                v2 = UserInputService:GetMouseLocation()
            end
            v3, u85 = u457:SendFishingRequestToServer(v2, v4)
            if not v3 then
                local u189 = true
                task.spawn(function() -- Line: 1166 -- upvalues: u410 (upval), UserInputService (upval), u414 (upval), InputStates (upval), u189 (ref), u318 (upval), u85 (val), TextNotificationController (upval), u211 (upval), GuiControl (upval)
                    u410:Add(UserInputService.JumpRequest:Connect(function() -- Line: 1167 -- upvalues: u414 (upval)
                        u414:Fire()
                    end))
                    u410:Add(UserInputService.InputBegan:Connect(function(p1, p2) -- Line: 1171 -- upvalues: InputStates (upval), u414 (upval)
                        if p2 then
                            return
                        end
                        if table.find(InputStates, p1.UserInputType) then
                            u414:Fire()
                        end
                    end))
                    u410:Add(function() -- Line: 1181 -- upvalues: u189 (upval), u414 (upval), u318 (upval)
                        if u189 then
                            u414:Fire()
                        end
                        u318 = nil
                    end)
                    if u85 ~= "No fishing power!" and typeof(u85) == "string" then
                        TextNotificationController:DeliverNotification({
                            Type = "Text",
                            CustomDuration = 3.5,
                            Text = u85,
                            TextColor = {R = 255, G = 0, B = 0},
                        })
                    end
                    if u211:GetExpect("AutoFishing") then
                        task.delay(0.5, function() -- Line: 1202 -- upvalues: u414 (upval)
                            u414:Fire()
                        end)
                        return
                    end
                    if not GuiControl.Gui then
                        GuiControl:SetHUDVisibility(true)
                    end
                    local u57 = u211:OnChange("AutoFishing", function(p1) -- Line: 1210 -- upvalues: u414 (upval)
                        if p1 then
                            u414:Fire()
                        end
                    end)
                    u410:Add(function() -- Line: 1216 -- upvalues: u57 (val)
                        u57:Disconnect()
                    end)
                end)
                u414:Wait()
                u410:Clean()
                u457:RequestClientStopFishing(true, function() -- Line: 1226 -- upvalues: u45 (upval), u43 (upval), u318 (upval), u46 (upval), u269 (upval), u44 (upval), u457 (upval), u399 (upval), u347 (upval), u346 (upval), u160 (upval)
                    if not u45 then
                        u45 = true
                        u43:Destroy()
                        u318 = nil
                        if u46 then
                            u46:Disconnect()
                        end
                        if u269 then
                            u269:DisconnectAll()
                        end
                        if not u44 then
                            u457:FishingStopped(true)
                        end
                        u457:UpdateChargeState(nil)
                        u399 = false
                        u347 = false
                        u346 = false
                    end
                    u160 = false
                end)
                return
            end
            GuiControl:SetHUDVisibility(false)
            u44 = true
            u318 = nil
            if not (AnimationController:IsDisabled("ReelStart")) then
                AnimationController:StopAnimation("RodThrow")
                AnimationController:StopAnimation("ReelIntermission")
                AnimationController:PlayAnimation("ReelStart")
            end
            HUDController.SetCameraFOV(55)
            local LastInputType = UserInputService:GetLastInputType()
            local Large = nil
            if u85.SelectedRarity > 0.01 then
                Soundbook.Sounds.Exclaim:Play()
                if HapticService:IsVibrationSupported(LastInputType) then
                    Large = Enum.VibrationMotor.Small
                    HapticService:SetMotor(LastInputType, Enum.VibrationMotor.Small, 0.1)
                end
            else
                Soundbook.Sounds.RareExclaim:Play()
                if HapticService:IsVibrationSupported(LastInputType) then
                    Large = Enum.VibrationMotor.Large
                    HapticService:SetMotor(LastInputType, Enum.VibrationMotor.Large, 0.15)
                end
            end
            task.wait(0.5 * u320)
            if HapticService:IsVibrationSupported(LastInputType) and Large then
                HapticService:SetMotor(LastInputType, Large, 0)
            end
            u457:FishingRodStarted(u85)
        end
        local ServerTimeNow_2 = workspace:GetServerTimeNow()
        u402 = ServerTimeNow_2
        u457:UpdateChargeState(ServerTimeNow_2)
        v2, v3 = u247:InvokeServer()
        if not v2 then
            destroyClientFishingRequest()
            u457:RequestClientStopFishing(true)
            return
        end
        if v3 ~= ServerTimeNow_2 then
            u402 = v3
            u457:UpdateChargeState(v3)
        end
        if not false then
            u309:Add(function() -- Line: 1258 -- upvalues: u45 (ref), u43 (ref), u318 (upval), u46 (ref), u269 (upval), u44 (ref), u457 (upval), u399 (upval), u347 (upval), u346 (upval)
                if u45 then
                    return
                end
                u45 = true
                u43:Destroy()
                u318 = nil
                if u46 then
                    u46:Disconnect()
                end
                if u269 then
                    u269:DisconnectAll()
                end
                if not u44 then
                    u457:FishingStopped(true)
                end
                u457:UpdateChargeState(nil)
                u399 = false
                u347 = false
                u346 = false
            end)
            u309:Add(function() -- Line: 1262 -- upvalues: u399 (upval)
                u399 = false
            end)
        end
        if u159 then
            u162(true)
        end
        return
    elseif ItemDataFromEquippedItem.Data.Type ~= "Fishing Rods" then
        u43:Destroy()
        u457:RequestClientStopFishing(true)
        return
    end
end
function u457.UpdateChargeState(p1, p2) -- Line: 1277 -- upvalues: u309 (val), u457 (val), RunService (val), Charge (val)
    if p2 then
        u309:Clean()
        u457:_updateChargeFrame()
        u309:Add(RunService.Heartbeat:Connect(function(p1) -- Line: 1283 -- upvalues: u457 (upval)
            u457:_updateChargeFrame()
        end))
    end
    local v1 = typeof(p2) == "number"
    Charge.Enabled = v1
end
function u457._getPower(p1) -- Line: 1291 -- upvalues: u402 (ref), Constants (val)
    local v1 = u402
    if not v1 then
        return 0
    end
    return Constants:GetPower(v1)
end
function u457._updateChargeFrame(p1) -- Line: 1300 -- upvalues: Charge (val), u457 (val)
    if not Charge.Enabled then
        return
    end
    local v1 = u457:_getPower()
    local v2 = UDim2.fromScale(1, v1)
    local v3 = math.round(v1 * 10) / 10 + 1
    local v4 = 255 - 255 * v1
    local v5 = Color3.fromRGB(v4, 255, v4)
    Charge.Main.Frame.Top.BaseLuck.TextColor3 = v5
    Charge.Main.Frame.Top.UIScale.Scale = 1 + 0.2 * v1
    Charge.Main.Frame.Top.BaseLuck.Text = ("x%* Luck"):format(v3)
    Charge.Main.CanvasGroup.Bar.Size = v2
end
function u457._OnBaitSpawned(p1, p2, p3, p4) -- Line: 1323 -- upvalues: VFXUtility (val), LocalPlayer (val), u211 (ref), PlayEffect (val), TierUtility (val), Soundbook (val), PlayVFX (val)
    local v1, v2, v3
    if VFXUtility:IsSpecialVFX(p2) then
        v2 = if p1 == LocalPlayer then u211:Get({"Settings", "Self Rod VFX"}) else false
        v3 = if p1 ~= LocalPlayer then u211:Get({"Settings", "Others Rod VFX"}) else false
        if v2 then
            PlayEffect:Fire(p2, p3)
        elseif v3 then
            PlayEffect:Fire(p2, p3)
        end
        return
    end
    v2 = "Bait Dive"
    v3 = "Water Impact"
    local v4 = "Splash"
    local v5 = ("%* Impact"):format(p2)
    if VFXUtility:Contains(v5) then
        v3 = v5
    end
    local v6 = ("%* Dive"):format(p2)
    if p4 and p4.Metadata and p4.Metadata.TridentLevel then
        v1 = math.clamp(p4.Metadata.TridentLevel, 1, 7)
        local Tier = TierUtility:GetTier(v1)
        if Tier then
            v6 = ("%* Trident Dive"):format(Tier.Name)
        end
    end
    if VFXUtility:Contains(v6) then
        v2 = v6
    end
    v1 = ("%* Splash"):format(p2)
    if Soundbook:HasSound(v1) then
        v4 = v1
    end
    local v7 = u211:Get({"Settings", "Self Rod VFX"})
    local v8 = u211:Get({"Settings", "Others Rod VFX"})
    if p1 ~= LocalPlayer then
        if p1 ~= LocalPlayer and v8 then
            PlayVFX:Fire(v2, CFrame.new(p3 + Vector3.new(0, 0.5, 0)))
            PlayVFX:Fire(v3, CFrame.new(p3))
            Soundbook:RenderAt(v4, p3)
        end
    elseif v7 then
        PlayVFX:Fire(v2, CFrame.new(p3 + Vector3.new(0, 0.5, 0)))
        PlayVFX:Fire(v3, CFrame.new(p3))
        Soundbook:RenderAt(v4, p3)
    elseif p1 ~= LocalPlayer and v8 then
        PlayVFX:Fire(v2, CFrame.new(p3 + Vector3.new(0, 0.5, 0)))
        PlayVFX:Fire(v3, CFrame.new(p3))
        Soundbook:RenderAt(v4, p3)
    end
end
function u457._OnFishCaught(p1, p2, p3, p4, p5) -- Line: 1376 -- upvalues: u311 (val), FishCaughtVisual (val), LocalPlayer (val), ItemUtility (val), Soundbook (val), AnimationController (val), RodEffectCallbacks (val), u457 (val), u351 (ref), u365 (ref), destroyFirstCastHint (ref)
    u311:Clean()
    if p5 and p5.origin then
        task.delay(p5.delayTime, function() -- Line: 1391 -- upvalues: FishCaughtVisual (upval), LocalPlayer (upval), p5 (val), p1 (val), p2 (val)
            FishCaughtVisual.playCaughtFishVisual(LocalPlayer, p5.origin, p1, p2)
        end)
    end
    task.spawn(function() -- Line: 1396 -- upvalues: ItemUtility (upval), p1 (val), Soundbook (upval)
        local v1
        local ItemData = ItemUtility:GetItemData(p1)
        if not ItemData then
            return
        end
        local Probability = ItemData.Probability
        if not Probability then
            Probability = ItemData.ForcedProbability
        end
        if not Probability then
            return
        end
        if Probability.Chance <= 0.0005 then
            v1 = "SuperRareCatch"
        elseif Probability.Chance > 0.004 then
            v1 = "Catch"
        else
            v1 = "RareCatch"
        end
        local v2 = Soundbook.Sounds[v1]
        if v2 then
            v2:Play()
        end
    end)
    local v1 = 0
    AnimationController:DestroyActiveAnimationTracks()
    local function ResetFishCaughtState() -- Line: 1421 -- upvalues: AnimationController (upval)
        AnimationController:DestroyActiveAnimationTracks({"EquipIdle"})
        RefreshIdle()
    end
    if not (AnimationController:IsDisabled("FishCaught")) then
        local v2 = AnimationController:PlayAnimation("FishCaught")
        RodEffectCallbacks.FireAndReplicate("FishCaught", LocalPlayer.Character)
        if not v2 then
            local AnimationData = AnimationController:GetAnimationData("FishCaught")
            local v3 = nil
            if AnimationData and AnimationData.Length then
                v3 = (AnimationData.Length or 0.1) * (AnimationData.PlaybackSpeed or 1)
                local v4 = math.min(AnimationData.Length * 0.5, 1)
            end
            if not v3 then
                task.spawn(ResetFishCaughtState)
            else
                task.delay(v3 * 0.8, ResetFishCaughtState)
            end
        else
            if 0 < v2.Length then
                local v5 = v2.Length * 0.5
            end
            v2.Stopped:Once(ResetFishCaughtState)
        end
    else
        AnimationController:DestroyActiveAnimationTracks({"EquipIdle"})
        RefreshIdle()
    end
    u457:Hide(1)
    local v6 = 0
    if p4 then
        v6 = v6 + p4
    end
    u457:FishingStopped(false, true, v6)
    u351 = true
    u365 = u365 + 1
    destroyFirstCastHint()
end
function u457.GetCurrentGUID(p1) -- Line: 1502 -- upvalues: u403 (ref)
    return u403
end
function u457.GetFishingInput(p1) -- Line: 1506 -- upvalues: u318 (ref)
    return u318
end
function u457.Init(p1) -- Line: 1514 -- upvalues: u315 (val), spr (val), CanvasGroup (val), u255 (val), u457 (val), u259 (val), u243 (val), u231 (val), u235 (val), u219 (val), FishCaughtVisual (val), u403 (ref), u404 (ref), LocalPlayer (val), u211 (ref), TextNotificationController (val)
    u315:Connect(function(p1) -- Line: 1515 -- upvalues: spr (upval), CanvasGroup (upval)
        spr.stop(CanvasGroup.Left.Bar)
        spr.stop(CanvasGroup.Right.Bar)
        local v1 = UDim2.fromScale(p1.Progress, 1)
        spr.target(CanvasGroup.Left.Bar, 1, 3, {Size = v1})
        spr.target(CanvasGroup.Right.Bar, 1, 3, {Size = v1})
    end)
    u255.OnClientEvent:Connect(function(...) -- Line: 1528 -- upvalues: u457 (upval)
        u457:FishingMinigameChanged(...)
    end)
    u259.OnClientEvent:Connect(function() -- Line: 1531 -- upvalues: u457 (upval)
        u457:FishingStopped(true)
    end)
    u243.OnClientEvent:Connect(function(...) -- Line: 1536 -- upvalues: u457 (upval)
        u457:UpdateChargeState(...)
    end)
    u231.OnClientEvent:Connect(u457._OnBaitSpawned)
    u235.OnClientEvent:Connect(u457._OnFishCaught)
    u219.OnClientEvent:Connect(FishCaughtVisual.playCaughtFishVisual)
    task.spawn(function() -- Line: 1547 -- upvalues: u403 (upval), u404 (upval), LocalPlayer (upval), u211 (upval), u457 (upval), TextNotificationController (upval), u315 (upval)
        local Attribute, Expect, Progress, ServerTimeNow, v1, v2, v3, v4, v5, v6, v7, v8
        while true do
            task.wait(0.03333333333333333)
            if u403 then
                v1 = u404
                if v1 ~= nil then
                    Attribute = LocalPlayer:GetAttribute("ServerCutsceneBlocker")
                    Expect = u211:GetExpect("AutoFishing")
                    v5 = if v1.CaughtFish <= 100 then 0.02 else 0
                    ServerTimeNow = workspace:GetServerTimeNow()
                    v1.Progress = math.clamp(v1.Progress, v5, 1)
                    v6 = nil
                    if v1.LastShift > ServerTimeNow then
                        if 0 < v1.Inputs and v1.LastShift == 0 then
                            v6 = true
                        end
                        if 1 <= v1.Progress then
                            v6 = false
                        end
                        if v6 then
                            if v1.Progress == 0 and not Expect and not Attribute then
                                u457:RequestClientStopFishing(true, function() -- Line: 1581 -- upvalues: TextNotificationController (upval)
                                    TextNotificationController:DeliverNotification({
                                        Type = "Text",
                                        Text = "The fish got away!",
                                        CustomDuration = 4,
                                        TextColor = {R = 255, G = 92, B = 72},
                                    })
                                end)
                                task.wait(0.1)
                            end
                            v7 = if v1.CaughtFish < 5 then 0.05 else 0.2
                            v8 = 6 - v1.FishStrength
                            Progress = v1.Progress
                            v4 = math.random() * 0.15
                            v2 = v7 * (v4 * v1.FishStrength) * v1.FishingResilience
                            if not Attribute then
                                v3 = math.clamp(Progress - v2, v5, 1)
                                if u404 then
                                    u404.LastShift = ServerTimeNow + 0.314 * (0.1 + math.random() * 0.9) * v8
                                    u404.Progress = v3
                                    u315:Fire(u404)
                                end
                            else
                                v3 = Progress
                            end
                        end
                    end
                end
            end
        end
    end)
end
function u457.Start(p1) -- Line: 1631 -- upvalues: u211 (ref), Replion (val), u351 (ref), destroyFirstCastHint (ref), GuiControl (val), MobileFishingButton (val), InventoryUtility (val), u403 (ref), u457 (val), u318 (ref), CurrentCamera (val), UserInputService (val), Device (val), TopTop (val), Exit (val), u363 (ref), showIdleRodHint (val), u365 (ref), isNearFishingHint (val), placeFirstCastHint (val)
    local Expect
    u211 = Replion.Client:WaitReplion("Data")
    local v1 = {"Statistics", "FishCaught"}
    local v2 = u211:Get(v1)
    if v2 and 0 < v2 then
        u351 = true
    end
    destroyFirstCastHint()
    GuiControl:Hook("Hold Button", MobileFishingButton).Clicked:Connect(function() -- Line: 1640 -- upvalues: u211 (upval), InventoryUtility (upval), u403 (upval), u457 (upval), u318 (upval), CurrentCamera (upval)
        local Expect = u211:GetExpect("EquippedId")
        if not (InventoryUtility:FishingRodEquipped(u211, Expect)) then
            return
        end
        if u403 then
            u457:RequestFishingMinigameClick()
            return
        end
        local v1 = u318
        if v1 then
            v1(nil, false)
            return
        end
        local v2 = Vector2.new(CurrentCamera.ViewportSize.X / 2, CurrentCamera.ViewportSize.Y / 2)
        u457:RequestChargeFishingRod(v2)
    end)
    u211:OnChange("EquippedId", RefreshMobileFishing)
    u211:OnChange("EquippedId", RefreshEquippedId)
    local PropertyChangedSignal = CurrentCamera:GetPropertyChangedSignal("ViewportSize")
    PropertyChangedSignal:Connect(RefreshMobileFishing)
    UserInputService.InputChanged:Connect(RefreshMobileFishing)
    task.defer(function() -- Line: 1668 -- upvalues: u211 (upval)
        RefreshEquippedId(u211:GetExpect("EquippedId"))
        RefreshMobileFishing()
    end)
    if Device:IsMobile() then
        local Top = TopTop.Top
        Top.Size = UDim2.fromScale(1.2, 1.2)
    end
    u211:OnChange("EquippedType", RefreshIdle)
    u211:OnChange("EquippedSkinUUID", RefreshIdle)
    GuiControl:Hook("Hold Button", Exit).Clicked:Connect(function() -- Line: 1743 -- upvalues: u403 (upval), u457 (upval)
        if not u403 then
            return
        end
        u457:RequestClientStopFishing(true, nil, true)
    end)
    Expect = u211:GetExpect("EquippedId")
    u363 = u363 + 1
    local u99 = u363
    task.delay(2, function() -- Line: 381 -- upvalues: u363 (upval), u99 (val), showIdleRodHint (upval), Expect (val)
        if u363 ~= u99 then
            return
        end
        showIdleRodHint(Expect)
    end)
    u365 = u365 + 1
    local u106 = u365
    local u109 = true
    task.delay(2, function() -- Line: 327 -- upvalues: u106 (val), u365 (upval), isNearFishingHint (upval), u109 (val), u403 (upval), placeFirstCastHint (upval), destroyFirstCastHint (upval)
        if u106 ~= u365 then
            return
        end
        while u106 == u365 do
            if not (isNearFishingHint()) then
                task.wait(0.25)
            elseif u109 then
                placeFirstCastHint(u109)
                local u17 = u365
                task.delay(1, function() -- Line: 346 -- upvalues: u17 (val), u365 (upval), destroyFirstCastHint (upval)
                    if u17 == u365 then
                        destroyFirstCastHint()
                    end
                end)
                task.wait(0.75)
            elseif not u403 then
                task.wait(0.25)
            end
        end
    end)
    u211:OnChange("EquippedId", function(p1) -- Line: 1755 -- upvalues: u365 (upval), destroyFirstCastHint (upval), u363 (upval), showIdleRodHint (upval), isNearFishingHint (upval), u403 (upval), placeFirstCastHint (upval)
        u365 = u365 + 1
        destroyFirstCastHint()
        u363 = u363 + 1
        local u7 = u363
        task.delay(2, function() -- Line: 381 -- upvalues: u363 (upval), u7 (val), showIdleRodHint (upval), p1 (val)
            if u363 ~= u7 then
                return
            end
            showIdleRodHint(p1)
        end)
        u365 = u365 + 1
        local u14 = u365
        local u17 = true
        task.delay(2, function() -- Line: 327 -- upvalues: u14 (val), u365 (upval), isNearFishingHint (upval), u17 (val), u403 (upval), placeFirstCastHint (upval), destroyFirstCastHint (upval)
            if u14 ~= u365 then
                return
            end
            while u14 == u365 do
                if not (isNearFishingHint()) then
                    task.wait(0.25)
                elseif u17 then
                    placeFirstCastHint(u17)
                    local u17 = u365
                    task.delay(1, function() -- Line: 346 -- upvalues: u17 (val), u365 (upval), destroyFirstCastHint (upval)
                        if u17 == u365 then
                            destroyFirstCastHint()
                        end
                    end)
                    task.wait(0.75)
                elseif not u403 then
                    task.wait(0.25)
                end
            end
        end)
    end)
end
function RefreshMobileFishing() -- Line: 1763 -- upvalues: UserInputService (val), CurrentCamera (val), u211 (ref), InventoryUtility (val), MobileFishingButton (val)
    local EquippedInventoryItem_2
    local v1 = false
    if UserInputService.TouchEnabled then
        v1 = true
    elseif CurrentCamera.ViewportSize.Y > 500 then
        local LastInputType = UserInputService:GetLastInputType()
        if LastInputType ~= Enum.UserInputType.Touch then end
    end
    local Expect = u211:GetExpect("EquippedId")
    local v2 = InventoryUtility:FishingRodEquipped(u211, Expect)
    _, EquippedInventoryItem_2 = InventoryUtility:GetEquippedInventoryItem(u211, Expect)
    local v3 = EquippedInventoryItem_2
    if v3 then
        v3 = EquippedInventoryItem_2.Category == "Totems"
    end
    if not v2 then
        MobileFishingButton.Visible = false
        return
    end
    if not v3 then
        MobileFishingButton.Visible = v1
        return
    end
    MobileFishingButton.Visible = false
end
function RefreshEquippedId(p1) -- Line: 1789 -- upvalues: InventoryUtility (val), u211 (ref), Soundbook (val), u363 (ref), showIdleRodHint (val)
    local ItemDataFromEquippedItem = InventoryUtility:GetItemDataFromEquippedItem(u211, p1)
    if ItemDataFromEquippedItem and ItemDataFromEquippedItem.Data.Type == "Fishing Rods" then
        local v1 = "Equip - Starter Rod"
        local v2 = ("Custom Equip - %*"):format(ItemDataFromEquippedItem.Data.Name)
        if Soundbook:HasSound(v2) then
            v1 = v2
        end
        local v3 = Soundbook.Sounds[v1]:Play()
        v3.PlaybackSpeed = 0.95 + math.random() * 0.35
    end
    if InventoryUtility:FishingRodEquipped(u211, p1) then
        u363 = u363 + 1
        local u44 = u363
        task.delay(2, function() -- Line: 381 -- upvalues: u363 (upval), u44 (val), showIdleRodHint (upval), p1 (val)
            if u363 ~= u44 then
                return
            end
            showIdleRodHint(p1)
        end)
    end
    RefreshIdle()
end
function RefreshIdle() -- Line: 1816 -- upvalues: u211 (ref), Replion (val), AnimationController (val), InventoryUtility (val), ItemUtility (val), RodEffectCallbacks (val), LocalPlayer (val), WeightRanges (val)
    local Category, EquippedInventoryItem, EquippedInventoryItem_2
    if not u211 then
        u211 = Replion.Client:WaitReplion("Data")
    end
    AnimationController:DestroyActiveAnimationTracks()
    local Expect = u211:GetExpect("EquippedId")
    EquippedInventoryItem, EquippedInventoryItem_2 = InventoryUtility:GetEquippedInventoryItem(u211, Expect)
    if not EquippedInventoryItem_2 then
        Category = "Items"
    else
        Category = EquippedInventoryItem_2.Category
    end
    local v1 = EquippedInventoryItem
    if v1 then
        v1 = ItemUtility.GetItemDataFromItemType(Category, EquippedInventoryItem.Id)
    end
    if not Expect then
        if not EquippedInventoryItem then
            return
        else
            if not v1 then
                return
            end
            if v1.Data.Type == "Totems" then
                AnimationController:PlayAnimation("EquipIdleFake")
                return
            end
            if v1.Data.Type == "Fishing Rods" then
                AnimationController:PlayAnimation("EquipIdle")
                RodEffectCallbacks.FireAndReplicate("EquipIdle", LocalPlayer.Character)
                return
            end
            if not v1.GripVersion then
                local Metadata = EquippedInventoryItem.Metadata
                local Weight = Metadata
                if Weight then
                    Weight = Metadata.Weight
                end
                if not Weight then
                    AnimationController:PlayAnimation("HoldFish1")
                    return
                end
                local v2 = 1
                for i, v in ipairs(WeightRanges) do
                    if v <= Weight then
                        v2 = i
                    end
                end
                local v3 = ("HoldFish%*"):format(v2)
                AnimationController:PlayAnimation(v3)
                return
            elseif 1 <= v1.GripVersion and v1.GripVersion <= 3 then
                AnimationController:PlayAnimation((("HoldFish%*"):format(v1.GripVersion)))
                return
            end
        end
    elseif string.len(Expect) == 0 then
        return
    end
end
function u457.RequestClientStopFishing(p1, p2, p3, p4) -- Line: 1873 -- upvalues: u239 (val), u457 (val), GuiControl (val)
    if u239:InvokeServer(p4) then
        u457:UpdateChargeState(nil)
        u457:FishingStopped(true)
        if p3 then
            p3()
        end
        if not GuiControl.Gui then
            GuiControl:SetHUDVisibility(true)
        end
    end
end
return u457
