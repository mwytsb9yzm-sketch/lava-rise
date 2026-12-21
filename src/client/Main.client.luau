-- Lava Rise — client: HUD, lava meter, event banners, heat haze, shops.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Format = require(ReplicatedStorage.Shared.Format)
local UIKit = require(script.Parent.UIKit)
local ClientState = require(script.Parent.ClientState)
local Cinematic = require(script.Parent.Cinematic)
local Animator = require(script.Parent.Animator)
local RewardsUI = require(script.Parent.RewardsUI)
local Guide = require(script.Parent.Guide)
local SettingsUI = require(script.Parent.SettingsUI)

local player = Players.LocalPlayer
Animator.start()
local status = ReplicatedStorage:WaitForChild("RoundStatus")
local stateValue = status:WaitForChild("State") :: StringValue
local timeValue = status:WaitForChild("TimeLeft") :: IntValue
local lavaValue = status:WaitForChild("LavaHeight") :: NumberValue
local mapValue = status:WaitForChild("Map") :: StringValue
local graceValue = status:WaitForChild("Grace") :: IntValue

UIKit.setTheme({
	Primary = Color3.fromRGB(255, 120, 40),
	Accent = Color3.fromRGB(170, 120, 255),
	Dark = Color3.fromRGB(26, 16, 24),
	Panel = Color3.fromRGB(46, 28, 40),
})

local hud = UIKit.screen("HUD", 5)
local menu = UIKit.screen("Menus", 10)
local store -- forward-declared for the "+" button

local stateChip = UIKit.frame(hud, { Size = UDim2.fromOffset(320, 60), Position = UDim2.new(0.5, 0, 0, 16), AnchorPoint = Vector2.new(0.5, 0), BackgroundColor3 = UIKit.Theme.Dark, BackgroundTransparency = 0.1 })
UIKit.corner(stateChip, 18)
UIKit.stroke(stateChip, UIKit.Theme.Primary, 3)
UIKit.gradient(stateChip, Color3.fromRGB(70, 36, 40), Color3.fromRGB(30, 18, 26))
local stateLabel = UIKit.label(stateChip, "", { Size = UDim2.new(1, -20, 1, -10), Position = UDim2.fromOffset(10, 5), MaxText = 36 }, 2)
local subLabel = UIKit.label(hud, "", { Size = UDim2.fromOffset(320, 26), Position = UDim2.new(0.5, 0, 0, 82), AnchorPoint = Vector2.new(0.5, 0), Font = UIKit.Theme.BodyFont, MaxText = 20 }, 2)

local _, coinsCounter = UIKit.currency(hud, "\u{1FA99}", "gold", UDim2.fromOffset(34, 30), function()
	store.open()
end, 230)
local _, streakCounter = UIKit.currency(hud, "\u{1F525}", "primary", UDim2.fromOffset(34, 94), nil, 150)

-- big centre countdown during the grace period ("3... 2... 1... CLIMB!")
local graceLabel = UIKit.label(hud, "", { Size = UDim2.fromOffset(600, 120), Position = UDim2.fromScale(0.5, 0.3), AnchorPoint = Vector2.new(0.5, 0.5), TextColor3 = Color3.fromRGB(255, 220, 140), MaxText = 90, Visible = false }, 4)
local graceScale = Instance.new("UIScale")
graceScale.Parent = graceLabel
local lastGrace = 0
graceValue.Changed:Connect(function(v)
	if v == lastGrace then
		return
	end
	local was = lastGrace
	lastGrace = v
	graceLabel.Visible = v > 0 and stateValue.Value == "Playing"
	if v > 0 then
		graceLabel.Text = v <= 3 and tostring(v) or ("LAVA IN " .. v)
		graceScale.Scale = 1.4
		TweenService:Create(graceScale, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		if v <= 3 then
			UIKit.sound("click", 0.6, 0.8 + (3 - v) * 0.15)
		end
	elseif was > 0 and stateValue.Value == "Playing" then
		UIKit.toast("\u{1F30B} The lava is rising - CLIMB!", "primary")
	end
end)

ClientState.watch("Coins", function(v)
	coinsCounter.set(v or 0)
end)
ClientState.watch("Streak", function(v)
	streakCounter.set(v or 0, true)
end)

local MAP_NAMES = { SpiralTower = "\u{1F300} Spiral Tower", SkyIslands = "\u{2601}\u{FE0F} Sky Islands", PillarCity = "\u{1F3D9}\u{FE0F} Pillar City" }
local function refresh()
	local s = stateValue.Value
	if s == "Intermission" then
		stateLabel.Text = "Next round in " .. timeValue.Value
		subLabel.Text = ""
	elseif s == "Playing" then
		stateLabel.Text = "\u{23F1}\u{FE0F} " .. Format.time(timeValue.Value)
		subLabel.Text = MAP_NAMES[mapValue.Value] or mapValue.Value
	else
		stateLabel.Text = "Round over"
		subLabel.Text = ""
	end
end
stateValue.Changed:Connect(refresh)
stateValue.Changed:Connect(function(v)
	if v == "Results" and player:GetAttribute("InRound") then
		UIKit.confetti(80)
	end
end)
timeValue.Changed:Connect(refresh)
refresh()

-- lava distance meter (right side)
local meter = UIKit.frame(hud, { Size = UDim2.fromOffset(38, 260), Position = UDim2.new(1, -60, 0.5, -130), BackgroundColor3 = UIKit.Theme.Dark, BackgroundTransparency = 0.1 })
UIKit.corner(meter, 12)
UIKit.label(meter, "\u{1F30B}", { Size = UDim2.fromOffset(40, 40), Position = UDim2.new(0.5, 0, 0, -46), AnchorPoint = Vector2.new(0.5, 0), MaxText = 30 }, 0)
UIKit.stroke(meter, UIKit.Theme.Primary, 2)
local meterFill = UIKit.frame(meter, { Size = UDim2.fromScale(1, 0), Position = UDim2.fromScale(0, 1), AnchorPoint = Vector2.new(0, 1), BackgroundColor3 = Color3.fromRGB(255, 100, 30) })
UIKit.corner(meterFill, 10)
UIKit.gradient(meterFill, Color3.fromRGB(255, 200, 80), Color3.fromRGB(255, 60, 20))
local meterText = UIKit.label(hud, "", { Size = UDim2.fromOffset(140, 28), Position = UDim2.new(1, -20, 0.5, 138), AnchorPoint = Vector2.new(1, 0), TextXAlignment = Enum.TextXAlignment.Right, MaxText = 22 }, 3)

-- heat haze: the grade warms and blooms as the lava closes in
local grade = Lighting:WaitForChild("Grade") :: ColorCorrectionEffect
local baseTint = grade.TintColor
RunService.Heartbeat:Connect(function()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local inRound = player:GetAttribute("InRound") == true
	meter.Visible = inRound
	meterText.Visible = inRound
	if not root or not inRound then
		grade.TintColor = baseTint
		return
	end
	local gap = root.Position.Y - 2.5 - lavaValue.Value
	local danger = math.clamp(1 - gap / 40, 0, 1)
	meterFill.Size = UDim2.fromScale(1, danger)
	meterText.Text = math.max(0, math.floor(gap)) .. " studs"
	meterText.TextColor3 = danger > 0.7 and Color3.fromRGB(255, 80, 60) or Color3.new(1, 1, 1)
	grade.TintColor = baseTint:Lerp(Color3.fromRGB(255, 170, 130), danger * 0.6)
end)

-- event banner
local banner = UIKit.label(hud, "", { Size = UDim2.new(0.7, 0, 0.1, 0), Position = UDim2.new(0.15, 0, 0.3, 0), TextTransparency = 1, MaxText = 70 }, 4)
local bannerScale = Instance.new("UIScale")
bannerScale.Parent = banner
Net.event("RoundEvent").OnClientEvent:Connect(function(text: string, color: Color3)
	banner.Text = text
	banner.TextColor3 = color
	banner.TextTransparency = 0
	bannerScale.Scale = 0.4
	TweenService:Create(bannerScale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	UIKit.sound("swoosh", 0.6, 0.7)
	task.delay(2.2, function()
		TweenService:Create(banner, TweenInfo.new(0.6), { TextTransparency = 1 }):Play()
	end)
end)

-- revive while dead in a round
local reviveButton = UIKit.button(hud, "\u{2764}\u{FE0F} Revive", "good", function()
	if (ClientState.get("ReviveTokens") or 0) > 0 then
		local ok, msg = Net.func("UseRevive"):InvokeServer()
		UIKit.toast(msg, ok and "good" or "bad")
	else
		UIKit.promptProduct("Revive")
	end
end, { Size = UDim2.fromOffset(260, 70), Position = UDim2.new(0.5, -130, 1, -110), Visible = false }, 26)
local function refreshRevive()
	local show = stateValue.Value == "Playing" and not player:GetAttribute("InRound")
	reviveButton.Visible = show
	local tokens = ClientState.get("ReviveTokens") or 0
	reviveButton.Text = tokens > 0 and ("\u{2764}\u{FE0F} Revive (" .. tokens .. ")") or ("\u{2764}\u{FE0F} Revive " .. UIKit.robux(Config.ProductInfo.Revive.Price))
end
stateValue.Changed:Connect(refreshRevive)
player:GetAttributeChangedSignal("InRound"):Connect(refreshRevive)
ClientState.watch("ReviveTokens", refreshRevive)

-- Menus --------------------------------------------------------------------------------
local function clear(frame: Instance)
	for _, c in frame:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

local trails = UIKit.panel(menu, "Trails", UDim2.fromOffset(720, 480), Vector2.new(210, 250), "\u{2728}")
local function rebuildTrails()
	clear(trails.Content)
	local owned = ClientState.get("OwnedTrails") or {}
	local equipped = ClientState.get("EquippedTrail")
	local coins = ClientState.get("Coins") or 0
	for i, t in Config.Trails do
		local isOwned = owned[t.Name] == true
		local isEq = equipped == t.Name
		UIKit.card(trails.Content, {
			Title = t.Name,
			Desc = isOwned and "Owned" or "Unlock with coins",
			Price = isEq and "EQUIPPED" or (isOwned and "Equip" or ("\u{1FA99} " .. Format.short(t.Cost))),
			Color = t.A,
			Icon = "\u{2728}",
			Order = i,
			State = isEq and "equipped" or (isOwned and "owned" or (coins >= t.Cost and "buy" or "locked")),
			OnBuy = function()
				local ok, msg = Net.func("BuyTrail"):InvokeServer(t.Name)
				UIKit.toast(msg or "", ok and "good" or "bad")
			end,
		})
	end
	local hasVIP = player:GetAttribute("Pass_VIP")
	local isEq = equipped == "VIP Gold"
	UIKit.card(trails.Content, {
		Title = "VIP Gold",
		Desc = "VIP only",
		Price = isEq and "EQUIPPED" or (hasVIP and "Equip" or UIKit.robux(Config.PassInfo.VIP.Price)),
		Color = Color3.fromRGB(255, 205, 70),
		Icon = "\u{1F451}",
		Badge = (not hasVIP) and "PASS" or nil,
		Order = 99,
		State = isEq and "equipped" or (hasVIP and "owned" or "buy"),
		OnBuy = function()
			if hasVIP then
				local ok, msg = Net.func("BuyTrail"):InvokeServer("VIP Gold")
				UIKit.toast(msg or "", ok and "good" or "bad")
			else
				UIKit.promptPass("VIP")
			end
		end,
	})
end
ClientState.watch("OwnedTrails", rebuildTrails)
ClientState.watch("EquippedTrail", rebuildTrails)
local trailsDirty = false
ClientState.watch("Coins", function()
	if trailsDirty then
		return
	end
	trailsDirty = true
	task.delay(0.6, function()
		trailsDirty = false
		rebuildTrails()
	end)
end)

store = UIKit.panel(menu, "Store", UDim2.fromOffset(780, 500), Vector2.new(220, 260), "\u{1F6D2}")
local function rebuildStore()
	UIKit.storeCards(store.Content, {
		{ kind = "product", name = "Revive", icon = "\u{2764}\u{FE0F}", badge = "POPULAR" },
		{ kind = "pass", name = "LavaWalker", icon = "\u{1F97E}", badge = "BEST" },
		{ kind = "pass", name = "VIP", icon = "\u{1F451}" },
		{ kind = "pass", name = "DoubleCoins", icon = "\u{1F4B0}" },
		{ kind = "pass", name = "GravityCoil", icon = "\u{1FA90}" },
		{ kind = "pass", name = "SpeedCoil", icon = "\u{26A1}" },
		{ kind = "product", name = "MeteorShower", icon = "\u{2604}\u{FE0F}" },
		{ kind = "product", name = "LowGravity", icon = "\u{1F30C}" },
		{ kind = "product", name = "CoinsSmall", icon = "\u{1FA99}" },
		{ kind = "product", name = "CoinsLarge", icon = "\u{1F3E6}", badge = "VALUE" },
	})
end
rebuildStore()
player.AttributeChanged:Connect(function(attr)
	if attr:sub(1, 5) == "Pass_" then
		rebuildStore()
		rebuildTrails()
	end
end)

UIKit.tile(menu, "\u{1F6D2}", "Store", "gold", UDim2.new(0, 30, 0.38, 0), store.toggle)
UIKit.tile(menu, "\u{2728}", "Trails", "accent", UDim2.new(0, 128, 0.38, 0), trails.toggle)

SettingsUI.start(menu)
RewardsUI.start(menu, UDim2.new(0, 30, 0.38, 100), "\u{1FA99}")

-- Guide path to the summit for newer players during a round
task.spawn(function()
	while true do
		local target = nil
		if stateValue.Value == "Playing" and player:GetAttribute("InRound") and (ClientState.get("Rounds") or 0) <= 5 then
			local arena = workspace:FindFirstChild("Arena")
			target = arena and arena:FindFirstChild("TopMarker")
		end
		Guide.set(target, Color3.fromRGB(255, 220, 140), "\u{1F451}")
		task.wait(0.5)
	end
end)

task.spawn(function()
	ClientState.waitLoaded()
	if (ClientState.get("Rounds") or 0) == 0 then
		Cinematic.playIntro("LAVA RISE", "Climb. Survive. Repeat.")
	end
end)
