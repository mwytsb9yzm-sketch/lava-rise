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

local player = Players.LocalPlayer
local status = ReplicatedStorage:WaitForChild("RoundStatus")
local stateValue = status:WaitForChild("State") :: StringValue
local timeValue = status:WaitForChild("TimeLeft") :: IntValue
local lavaValue = status:WaitForChild("LavaHeight") :: NumberValue
local mapValue = status:WaitForChild("Map") :: StringValue

UIKit.setTheme({
	Primary = Color3.fromRGB(255, 120, 40),
	Accent = Color3.fromRGB(170, 120, 255),
	Dark = Color3.fromRGB(26, 16, 24),
	Panel = Color3.fromRGB(46, 28, 40),
})

local hud = UIKit.screen("HUD", 5)
local stateLabel = UIKit.label(hud, "", { Size = UDim2.fromOffset(440, 40), Position = UDim2.new(0.5, 0, 0, 10), AnchorPoint = Vector2.new(0.5, 0) })
local subLabel = UIKit.label(hud, "", { Size = UDim2.fromOffset(400, 26), Position = UDim2.new(0.5, 0, 0, 50), AnchorPoint = Vector2.new(0.5, 0), Font = UIKit.Theme.BodyFont })
local coinsLabel = UIKit.pill(hud, "$", "gold", UDim2.fromOffset(20, 70), 180)
local streakLabel = UIKit.pill(hud, "*", "primary", UDim2.fromOffset(20, 124), 140)

ClientState.watch("Coins", function(v)
	coinsLabel.Text = Format.short(v or 0)
end)
ClientState.watch("Streak", function(v)
	streakLabel.Text = "x" .. tostring(v or 0)
end)

local function refresh()
	local s = stateValue.Value
	if s == "Intermission" then
		stateLabel.Text = "Next round in " .. timeValue.Value
		subLabel.Text = ""
	elseif s == "Playing" then
		stateLabel.Text = Format.time(timeValue.Value)
		local names = { SpiralTower = "Spiral Tower", SkyIslands = "Sky Islands", PillarCity = "Pillar City" }
		subLabel.Text = names[mapValue.Value] or mapValue.Value
	else
		stateLabel.Text = "Round over"
		subLabel.Text = ""
	end
end
stateValue.Changed:Connect(refresh)
timeValue.Changed:Connect(refresh)
refresh()

-- lava distance meter (right side)
local meter = UIKit.frame(hud, { Size = UDim2.fromOffset(34, 240), Position = UDim2.new(1, -54, 0.5, -120), BackgroundColor3 = UIKit.Theme.Dark, BackgroundTransparency = 0.2 })
UIKit.corner(meter, 10)
UIKit.stroke(meter, UIKit.Theme.Primary, 2)
local meterFill = UIKit.frame(meter, { Size = UDim2.fromScale(1, 0), Position = UDim2.fromScale(0, 1), AnchorPoint = Vector2.new(0, 1), BackgroundColor3 = Color3.fromRGB(255, 100, 30) })
UIKit.corner(meterFill, 10)
UIKit.gradient(meterFill, Color3.fromRGB(255, 200, 80), Color3.fromRGB(255, 60, 20))
local meterText = UIKit.label(hud, "", { Size = UDim2.fromOffset(120, 26), Position = UDim2.new(1, -150, 0.5, 126), Font = UIKit.Theme.BodyFont })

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
local banner = UIKit.label(hud, "", { Size = UDim2.new(0.7, 0, 0.1, 0), Position = UDim2.new(0.15, 0, 0.3, 0), TextTransparency = 1 })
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
local reviveButton = UIKit.button(hud, "Revive", "good", function()
	if (ClientState.get("ReviveTokens") or 0) > 0 then
		local ok, msg = Net.func("UseRevive"):InvokeServer()
		UIKit.toast(msg, ok and "good" or "bad")
	else
		UIKit.promptProduct("Revive")
	end
end, { Size = UDim2.fromOffset(200, 56), Position = UDim2.new(0.5, -100, 1, -90), Visible = false })
local function refreshRevive()
	local show = stateValue.Value == "Playing" and not player:GetAttribute("InRound")
	reviveButton.Visible = show
	local tokens = ClientState.get("ReviveTokens") or 0
	reviveButton.Text = tokens > 0 and ("Revive (" .. tokens .. ")") or ("Revive " .. UIKit.robux(Config.ProductInfo.Revive.Price))
end
stateValue.Changed:Connect(refreshRevive)
player:GetAttributeChangedSignal("InRound"):Connect(refreshRevive)
ClientState.watch("ReviveTokens", refreshRevive)

-- Menus --------------------------------------------------------------------------------
local menu = UIKit.screen("Menus", 10)
local function clear(frame: Instance)
	for _, c in frame:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

local trails = UIKit.panel(menu, "Trails", UDim2.fromOffset(640, 420), Vector2.new(180, 190))
local function rebuildTrails()
	clear(trails.Content)
	local owned = ClientState.get("OwnedTrails") or {}
	local equipped = ClientState.get("EquippedTrail")
	for i, t in Config.Trails do
		local isOwned = owned[t.Name] == true
		UIKit.card(trails.Content, {
			Title = t.Name,
			Desc = isOwned and "Owned" or "Coins",
			Price = equipped == t.Name and "EQUIPPED" or (isOwned and "Equip" or Format.short(t.Cost)),
			Color = t.A,
			Order = i,
			OnBuy = function()
				local ok, msg = Net.func("BuyTrail"):InvokeServer(t.Name)
				UIKit.toast(msg, ok and "good" or "bad")
			end,
		})
	end
	local hasVIP = player:GetAttribute("Pass_VIP")
	UIKit.card(trails.Content, {
		Title = "VIP Gold",
		Desc = "VIP only",
		Price = equipped == "VIP Gold" and "EQUIPPED" or (hasVIP and "Equip" or UIKit.robux(Config.PassInfo.VIP.Price)),
		Color = Color3.fromRGB(255, 205, 70),
		Order = 99,
		OnBuy = function()
			if hasVIP then
				local ok, msg = Net.func("BuyTrail"):InvokeServer("VIP Gold")
				UIKit.toast(msg, ok and "good" or "bad")
			else
				UIKit.promptPass("VIP")
			end
		end,
	})
end
ClientState.watch("OwnedTrails", rebuildTrails)
ClientState.watch("EquippedTrail", rebuildTrails)

local store = UIKit.panel(menu, "Store", UDim2.fromOffset(700, 460), Vector2.new(200, 210))
local function rebuildStore()
	clear(store.Content)
	local order = 0
	local function add(name: string, info, isPass: boolean)
		order += 1
		local owned = isPass and player:GetAttribute("Pass_" .. name)
		UIKit.card(store.Content, {
			Title = info.Title,
			Desc = info.Desc,
			Price = owned and "OWNED" or UIKit.robux(info.Price),
			Color = info.Color,
			Order = order,
			OnBuy = function()
				if isPass then
					UIKit.promptPass(name)
				else
					UIKit.promptProduct(name)
				end
			end,
		})
	end
	add("MeteorShower", Config.ProductInfo.MeteorShower, false)
	add("LowGravity", Config.ProductInfo.LowGravity, false)
	for _, name in { "VIP", "DoubleCoins", "LavaWalker", "GravityCoil", "SpeedCoil" } do
		add(name, Config.PassInfo[name], true)
	end
	for _, name in { "Revive", "CoinsSmall", "CoinsLarge" } do
		add(name, Config.ProductInfo[name], false)
	end
end
rebuildStore()
player.AttributeChanged:Connect(function(attr)
	if attr:sub(1, 5) == "Pass_" then
		rebuildStore()
		rebuildTrails()
	end
end)

UIKit.menuButton(menu, "Store", "gold", UDim2.new(0, 20, 0.42, 0), store.toggle)
UIKit.menuButton(menu, "Trails", "accent", UDim2.new(0, 20, 0.42, 60), trails.toggle)

task.spawn(function()
	ClientState.waitLoaded()
	if (ClientState.get("Rounds") or 0) == 0 then
		Cinematic.playIntro("LAVA RISE", "Climb. Survive. Repeat.")
	end
end)
