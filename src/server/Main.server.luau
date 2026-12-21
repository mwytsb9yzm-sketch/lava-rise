-- Lava Rise — server. Round-based survival: climb before the lava gets you.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Debris = game:GetService("Debris")

local Server = ServerScriptService.Server
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local DataService = require(Server.DataService)
local Monetization = require(Server.MonetizationService)
local Rewards = require(Server.RewardsService)
local Launch = require(Server.LaunchService)
local MapKit = require(Server.MapKit)
local LightingKit = require(Server.LightingKit)
local Arena = require(Server.Arena)

-- Volcanic dusk: deep violet sky (cool fill) against orange lava (warm key from
-- below), with ash in the air for depth. Orange/purple is a complementary
-- pair, so both read strongly.
LightingKit.apply({
	ClockTime = 18.6,
	GeographicLatitude = 20,
	Brightness = 1.4,
	Ambient = Color3.fromRGB(60, 35, 70),
	OutdoorAmbient = Color3.fromRGB(100, 60, 110),
	ColorShift_Bottom = Color3.fromRGB(255, 110, 40),
	ColorShift_Top = Color3.fromRGB(255, 150, 90),
	EnvironmentDiffuseScale = 0.5,
	EnvironmentSpecularScale = 0.8,
	Atmosphere = { Density = 0.4, Offset = 0.25, Color = Color3.fromRGB(255, 140, 110), Decay = Color3.fromRGB(90, 40, 110), Glare = 0.5, Haze = 2.4 },
	Bloom = { Intensity = 1, Size = 28, Threshold = 1.4 },
	Grade = { Brightness = 0.02, Contrast = 0.16, Saturation = 0.25, TintColor = Color3.fromRGB(255, 238, 230) },
	SunRays = { Intensity = 0.06, Spread = 0.5 },
	Sky = { StarCount = 2500, SunAngularSize = 20 },
})

-- Lobby: an obsidian ledge overlooking the arena, lit by lava falls.
local function buildLobby()
	local lobby = MapKit.folder("Lobby", MapKit.root())
	MapKit.part({ Size = Vector3.new(70, 4, 50), Position = Vector3.new(0, 38, -120), Color = Color3.fromRGB(30, 25, 35), Material = Enum.Material.Basalt, Parent = lobby })
	MapKit.part({ Shape = Enum.PartType.Ball, Size = Vector3.new(90, 70, 70), Position = Vector3.new(0, 0, -125), Color = Color3.fromRGB(45, 35, 40), Material = Enum.Material.Basalt, CanCollide = false, Parent = lobby })
	for side = -1, 1, 2 do
		local fall = MapKit.neon({ Size = Vector3.new(8, 80, 3), Position = Vector3.new(side * 42, 30, -140), Color = Color3.fromRGB(255, 110, 30), Parent = lobby }, 4, 50)
		MapKit.particles(fall, Color3.fromRGB(255, 160, 60), 30, { EmissionDirection = Enum.NormalId.Bottom, Speed = NumberRange.new(10, 20) })
	end
	for _, x in { -30, 30 } do
		MapKit.part({ Size = Vector3.new(4, 8, 50), Position = Vector3.new(x + (x > 0 and 4 or -4), 44, -120), Transparency = 1, Parent = lobby })
	end
	MapKit.part({ Size = Vector3.new(70, 8, 4), Position = Vector3.new(0, 44, -147), Transparency = 1, Parent = lobby })
	MapKit.part({ Size = Vector3.new(70, 4, 1), Position = Vector3.new(0, 42, -95), Color = Color3.fromRGB(60, 50, 55), Material = Enum.Material.Basalt, Parent = lobby })
	local board = MapKit.part({ Size = Vector3.new(30, 10, 1), Position = Vector3.new(0, 48, -144), Color = Color3.fromRGB(20, 15, 20), Parent = lobby })
	local label = MapKit.sign(board, "LAVA RISE", Color3.fromRGB(255, 150, 60), Enum.NormalId.Front)
	local spawn = MapKit.part({ ClassName = "SpawnLocation", Size = Vector3.new(12, 1, 12), Position = Vector3.new(0, 40.5, -125), Color = Color3.fromRGB(60, 40, 45), Material = Enum.Material.Basalt, Parent = lobby }) :: SpawnLocation
	spawn.Duration = 0
	local decal = spawn:FindFirstChildOfClass("Decal")
	if decal then
		decal:Destroy()
	end
	-- ash
	local ash = MapKit.part({ Size = Vector3.new(260, 1, 260), Position = Vector3.new(0, 170, -40), Transparency = 1, CanCollide = false, Parent = lobby })
	MapKit.particles(ash, Color3.fromRGB(120, 100, 100), 60, { LightEmission = 0, EmissionDirection = Enum.NormalId.Bottom, Speed = NumberRange.new(4, 7), Lifetime = NumberRange.new(20, 30), Size = NumberSequence.new(0.3), Transparency = NumberSequence.new(0.3, 1) })
	return label
end
local boardLabel = buildLobby()

local status = Instance.new("Folder")
status.Name = "RoundStatus"
status.Parent = ReplicatedStorage
local function value(className: string, name: string, initial: any)
	local v = Instance.new(className)
	v.Name = name
	;(v :: any).Value = initial
	v.Parent = status
	return v
end
local stateValue = value("StringValue", "State", "Intermission")
local timeValue = value("IntValue", "TimeLeft", Config.Intermission)
local lavaValue = value("NumberValue", "LavaHeight", -3)
local graceValue = value("IntValue", "Grace", 0)
local mapValue = value("StringValue", "Map", "")

local template = Launch.ExtendTemplate(Rewards.ExtendTemplate(Monetization.ExtendTemplate({
	Coins = 0,
	Wins = 0,
	Rounds = 0,
	Streak = 0,
	OwnedTrails = { Smoke = true },
	EquippedTrail = "Smoke",
	ReviveTokens = 0,
})))
DataService.Init(Config.DataStore, template, { "Coins", "Wins" })

local toast = Net.event("Toast")
local eventRemote = Net.event("RoundEvent")

local function coinMult(player: Player): number
	local m = 1
	if Monetization.HasPass(player, "VIP") then
		m *= 2
	end
	if Monetization.HasPass(player, "DoubleCoins") then
		m *= 2
	end
	return m
end

-- Trails & gear (same system players know from obbies) --------------------------
local function trailColors(player: Player, name: string): ColorSequence?
	if name == "VIP Gold" and Monetization.HasPass(player, "VIP") then
		return ColorSequence.new(Color3.fromRGB(255, 240, 150), Color3.fromRGB(255, 170, 40))
	end
	for _, t in Config.Trails do
		if t.Name == name then
			return ColorSequence.new(t.A, t.B)
		end
	end
	return nil
end

local function applyTrail(player: Player)
	local data = DataService.Get(player)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not data or not root then
		return
	end
	local old = root:FindFirstChild("PlayerTrail")
	if old then
		old:Destroy()
	end
	local colors = trailColors(player, data.EquippedTrail)
	if not colors then
		return
	end
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.9, 0)
	a0.Parent = root
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.9, 0)
	a1.Parent = root
	local trail = Instance.new("Trail")
	trail.Name = "PlayerTrail"
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = colors
	trail.LightEmission = 0.8
	trail.Lifetime = 0.6
	trail.Transparency = NumberSequence.new(0.1, 1)
	trail.Parent = root
end

local function makeCoil(name: string, color: Color3, onEquip: (Humanoid) -> (), onUnequip: (Humanoid) -> ()): Tool
	local tool = Instance.new("Tool")
	tool.Name = name
	tool.CanBeDropped = false
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(1, 2.2, 1)
	handle.Color = color
	handle.Material = Enum.Material.Neon
	handle.CanCollide = false
	handle.Parent = tool
	local owner: Humanoid? = nil
	tool.Equipped:Connect(function()
		owner = tool.Parent and tool.Parent:FindFirstChildOfClass("Humanoid")
		if owner then
			onEquip(owner)
		end
	end)
	tool.Unequipped:Connect(function()
		if owner then
			onUnequip(owner)
		end
	end)
	return tool
end

local function giveGear(player: Player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then
		return
	end
	if Monetization.HasPass(player, "SpeedCoil") and not backpack:FindFirstChild("Speed Coil") then
		makeCoil("Speed Coil", Color3.fromRGB(90, 200, 255), function(h)
			h.WalkSpeed = 24
		end, function(h)
			h.WalkSpeed = 16
		end).Parent = backpack
	end
	if Monetization.HasPass(player, "GravityCoil") and not backpack:FindFirstChild("Gravity Coil") then
		makeCoil("Gravity Coil", Color3.fromRGB(170, 120, 255), function(h)
			h.UseJumpPower = true
			h.JumpPower = 75
		end, function(h)
			h.UseJumpPower = true
			h.JumpPower = 50
		end).Parent = backpack
	end
end

-- Round state ----------------------------------------------------------------------
local arena = Arena.build(os.time())
local roundActive = false
local participants: { [Player]: boolean } = {}
local queuedEvents: { string } = {}
local lavaBonus = 0

local function setupPlayer(player: Player)
	player:SetAttribute("InRound", false)
	player.CharacterAdded:Connect(function(character)
		local hum = character:WaitForChild("Humanoid") :: Humanoid
		character:WaitForChild("HumanoidRootPart")
		DataService.WaitFor(player)
		applyTrail(player)
		giveGear(player)
		if Monetization.HasPass(player, "VIP") then
			local head = character:FindFirstChild("Head") :: BasePart?
			if head then
				MapKit.billboard(head, "VIP", Color3.fromRGB(255, 205, 70), Vector2.new(3, 1), 2.4)
			end
		end
		hum.Died:Connect(function()
			if player:GetAttribute("InRound") then
				player:SetAttribute("InRound", false)
				toast:FireAllClients(player.DisplayName .. " melted!", "bad")
			end
		end)
	end)
end
Players.PlayerAdded:Connect(setupPlayer)
for _, p in Players:GetPlayers() do
	setupPlayer(p)
end
Players.PlayerRemoving:Connect(function(p)
	participants[p] = nil
end)

-- Events ------------------------------------------------------------------------------
local Events = {}

function Events.MeteorShower()
	eventRemote:FireAllClients("METEOR SHOWER!", Color3.fromRGB(255, 100, 60))
	task.spawn(function()
		for _ = 1, 45 do
			if not roundActive then
				break
			end
			local meteor = MapKit.neon({
				Shape = Enum.PartType.Ball,
				Size = Vector3.one * math.random(3, 5),
				Position = Vector3.new(math.random(-55, 55), 190, math.random(-55, 55)),
				Color = Color3.fromRGB(255, 120, 40),
				Anchored = false,
				CanCollide = false,
				Parent = arena.Folder,
			}, 3, 20)
			meteor.AssemblyLinearVelocity = Vector3.new(0, -90, 0)
			MapKit.particles(meteor, Color3.fromRGB(255, 180, 80), 40, { Speed = NumberRange.new(0, 2), Lifetime = NumberRange.new(0.4, 0.8) })
			meteor.Touched:Connect(function(hit)
				local player = MapKit.playerFromHit(hit)
				if player and player:GetAttribute("InRound") then
					local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
					if hum then
						hum:TakeDamage(60)
					end
					meteor:Destroy()
				end
			end)
			Debris:AddItem(meteor, 4)
			task.wait(0.25)
		end
	end)
end

function Events.LowGravity()
	eventRemote:FireAllClients("LOW GRAVITY!", Color3.fromRGB(150, 140, 255))
	workspace.Gravity = 70
	task.delay(14, function()
		workspace.Gravity = 196.2
	end)
end

function Events.LavaSurge()
	eventRemote:FireAllClients("LAVA SURGE!", Color3.fromRGB(255, 70, 30))
	task.spawn(function()
		for _ = 1, 30 do
			lavaBonus += 0.4
			task.wait(0.2)
		end
	end)
end

function Events.SpeedRush()
	eventRemote:FireAllClients("SPEED RUSH!", Color3.fromRGB(90, 220, 255))
	for p in participants do
		local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.WalkSpeed = 26
		end
	end
	task.delay(12, function()
		for p in participants do
			local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			if hum and hum.WalkSpeed == 26 then
				hum.WalkSpeed = 16
			end
		end
	end)
end

local EVENT_NAMES = { "MeteorShower", "LowGravity", "LavaSurge", "SpeedRush" }

local function revive(player: Player): boolean
	if not roundActive or not participants[player] or player:GetAttribute("InRound") then
		return false
	end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		player:LoadCharacter()
	end
	if player.Character then
		player.Character:PivotTo(CFrame.new(arena.Top + Vector3.new(0, 3, 0)))
		local ff = Instance.new("ForceField")
		ff.Parent = player.Character
		Debris:AddItem(ff, 3)
	end
	player:SetAttribute("InRound", true)
	toast:FireClient(player, "Revived at the top!", "good")
	return true
end

local function anyoneLeft(): boolean
	for p in participants do
		if p.Parent and p:GetAttribute("InRound") then
			return true
		end
	end
	return false
end

task.spawn(function()
	while true do
		stateValue.Value = "Intermission"
		workspace.Gravity = 196.2
		for t = Config.Intermission, 1, -1 do
			timeValue.Value = t
			boardLabel.Text = "Next round in " .. t
			task.wait(1)
			while #Players:GetPlayers() == 0 do
				task.wait(1)
			end
		end

		arena = Arena.build(os.time())
		mapValue.Value = arena.Name
		lavaBonus = 0
		local lavaTarget = math.min(Config.LavaTop, arena.Top.Y - 8)
		participants = {}
		for i, p in Players:GetPlayers() do
			local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then
				participants[p] = true
				p:SetAttribute("InRound", true)
				Launch.funnel(p, 3, "Played a round")
				p:SetAttribute("LavaSaveUsed", false)
				p.Character:PivotTo(CFrame.new(arena.Spawns[(i - 1) % #arena.Spawns + 1]))
				DataService.Increment(p, "Rounds", 1)
			end
		end
		roundActive = true
		stateValue.Value = "Playing"
		boardLabel.Text = "Round in progress!"
		toast:FireAllClients("Climb! The lava is rising...", "primary")

		local start = os.clock()
		local nextEvent = Config.EventEvery
		while true do
			local elapsed = os.clock() - start
			local left = Config.RoundTime - elapsed
			timeValue.Value = math.max(0, math.ceil(left))
			if left <= 0 or not anyoneLeft() then
				break
			end
			-- Grace period: the lava sits below the floor for the first seconds
			-- so nobody dies before they can move. Then a slow start that speeds
			-- up (ease-in keeps the tension building).
			local climb = elapsed - Config.LavaGrace
			local alpha = math.clamp(climb / (Config.RoundTime - Config.LavaGrace), 0, 1)
			local height = climb < 0 and -3 or (-3 + (lavaTarget + 3) * (alpha ^ 1.25) + lavaBonus)
			graceValue.Value = math.max(0, math.ceil(-climb))
			height = math.min(height, lavaTarget + 4)
			Arena.setLava(arena, height)
			lavaValue.Value = height

			for p in participants do
				local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
				if root and hum and hum.Health > 0 and p:GetAttribute("InRound") and root.Position.Y - 2.5 < height then
					if Monetization.HasPass(p, "LavaWalker") and not p:GetAttribute("LavaSaveUsed") then
						p:SetAttribute("LavaSaveUsed", true)
						root.AssemblyLinearVelocity = Vector3.new(0, 110, 0)
						toast:FireClient(p, "Lava Walker saved you!", "gold")
					elseif not p.Character:FindFirstChildOfClass("ForceField") then
						hum.Health = 0
					end
				end
			end

			if elapsed >= nextEvent then
				nextEvent += Config.EventEvery
				local name = table.remove(queuedEvents, 1) or EVENT_NAMES[math.random(1, #EVENT_NAMES)]
				Events[name]()
			end
			task.wait(0.1)
		end

		roundActive = false
		stateValue.Value = "Results"
		workspace.Gravity = 196.2
		local survivors = {}
		for p in participants do
			if p.Parent then
				if p:GetAttribute("InRound") then
					table.insert(survivors, p.DisplayName)
					local data = DataService.Get(p)
					local streak = math.min(10, (data and data.Streak or 0) + 1)
					DataService.Set(p, "Streak", streak)
					DataService.Increment(p, "Wins", 1)
					local coins = (Config.SurviveCoins + streak * Config.StreakBonus) * coinMult(p)
					DataService.Increment(p, "Coins", coins)
					toast:FireClient(p, "You survived!  +" .. coins .. " coins (streak " .. streak .. ")", "gold")
					Launch.badge(p, "Survivor")
					Launch.funnel(p, 4, "Survived a round")
					Launch.economy(p, true, coins, "Gameplay", "Survive")
					if streak >= 5 then
						Launch.badge(p, "Streak5")
					end
				else
					DataService.Set(p, "Streak", 0)
				end
				p:SetAttribute("InRound", false)
			end
		end
		toast:FireAllClients(#survivors > 0 and ("Survivors: " .. table.concat(survivors, ", ")) or "The lava won this time...", #survivors > 0 and "good" or "bad")
		task.wait(3)
		for p in participants do
			if p.Parent then
				p:LoadCharacter()
			end
		end
		Arena.setLava(arena, -3)
		lavaValue.Value = -3
		graceValue.Value = 0
	end
end)

-- Remotes ---------------------------------------------------------------------------
Net.func("BuyTrail").OnServerInvoke = function(player, name: string)
	local data = DataService.Get(player)
	if not data then
		return false, "Not ready"
	end
	if name == "VIP Gold" then
		if Monetization.HasPass(player, "VIP") then
			DataService.Set(player, "EquippedTrail", name)
			applyTrail(player)
			return true, "Equipped VIP Gold"
		end
		return false, "VIP only"
	end
	for _, t in Config.Trails do
		if t.Name == name then
			if not data.OwnedTrails[name] then
				if data.Coins < t.Cost then
					return false, "Not enough coins"
				end
				DataService.Increment(player, "Coins", -t.Cost)
				data.OwnedTrails[name] = true
				DataService.Touch(player, "OwnedTrails")
			end
			DataService.Set(player, "EquippedTrail", name)
			applyTrail(player)
			return true, "Equipped " .. name
		end
	end
	return false, "Unknown"
end

Net.func("UseRevive").OnServerInvoke = function(player)
	local data = DataService.Get(player)
	if not data or data.ReviveTokens <= 0 then
		return false, "No revives left"
	end
	if revive(player) then
		DataService.Increment(player, "ReviveTokens", -1)
		return true, "Revived!"
	end
	return false, "Revive works during a round you joined"
end

-- Passes & products -------------------------------------------------------------------
Monetization.PassHandlers.SpeedCoil = giveGear
Monetization.PassHandlers.GravityCoil = giveGear
Monetization.PassHandlers.VIP = function(player)
	DataService.Set(player, "EquippedTrail", "VIP Gold")
	applyTrail(player)
end

local function serverEvent(player: Player, name: string)
	if roundActive then
		Events[name]()
		toast:FireAllClients(player.DisplayName .. " started " .. Config.ProductInfo[name].Title, "gold")
	else
		table.insert(queuedEvents, 1, name)
		toast:FireAllClients(player.DisplayName .. " queued " .. Config.ProductInfo[name].Title .. " for next round!", "gold")
	end
end
Monetization.ProductHandlers.MeteorShower = function(player)
	serverEvent(player, "MeteorShower")
end
Monetization.ProductHandlers.LowGravity = function(player)
	serverEvent(player, "LowGravity")
end
Monetization.ProductHandlers.Revive = function(player)
	if not revive(player) then
		DataService.Increment(player, "ReviveTokens", 1)
		toast:FireClient(player, "Revive saved for later", "good")
	end
end
Monetization.ProductHandlers.CoinsSmall = function(player)
	DataService.Increment(player, "Coins", 400)
end
Monetization.ProductHandlers.CoinsLarge = function(player)
	DataService.Increment(player, "Coins", 3000)
end

-- Establishing shots
MapKit.cameraShot(1, CFrame.lookAt(Vector3.new(-90, 20, 90), Vector3.new(0, 30, 0)), CFrame.lookAt(Vector3.new(-70, 60, 70), Vector3.new(0, 60, 0)), 5, "The volcano is waking up...")
MapKit.cameraShot(2, CFrame.lookAt(Vector3.new(0, 2, 40), Vector3.new(0, 1, 0)), CFrame.lookAt(Vector3.new(0, 30, 50), Vector3.new(0, 60, 0)), 4, "Climb higher than the lava")
MapKit.cameraShot(3, CFrame.lookAt(Vector3.new(0, 70, -110), Vector3.new(0, 60, 0)), CFrame.lookAt(Vector3.new(0, 50, -100), Vector3.new(0, 50, 0)), 3.5, "Survive to earn coins. Don't look down.")

Monetization.Init(Config)
Rewards.Init(Config)
Launch.Init(Config)
print("[LavaRise] Server ready")
