-- Lava Rise — configuration.
local Config = {}

Config.GameName = "Lava Rise"
Config.DataStore = "LavaRise_v1"
Config.StudioOwnsAllPasses = false

Config.Intermission = 15
Config.RoundTime = 100
Config.LavaTop = 125
Config.LavaGrace = 10 -- seconds the lava waits below the floor so everyone can start climbing
Config.EventEvery = 22

Config.SurviveCoins = 40
Config.StreakBonus = 10 -- extra coins per consecutive survival (max 10 streak)

Config.GamePasses = {
	VIP = 0,
	DoubleCoins = 0,
	GravityCoil = 0,
	SpeedCoil = 0,
	LavaWalker = 0, -- survive one lava touch per round
}

Config.PassInfo = {
	VIP = { Title = "VIP", Desc = "2x coins, VIP tag, golden trail", Price = 249, Color = Color3.fromRGB(255, 205, 70) },
	DoubleCoins = { Title = "2x Coins", Desc = "Double coins forever", Price = 199, Color = Color3.fromRGB(255, 220, 90) },
	GravityCoil = { Title = "Gravity Coil", Desc = "Jump much higher while held", Price = 149, Color = Color3.fromRGB(170, 120, 255) },
	SpeedCoil = { Title = "Speed Coil", Desc = "Run 50% faster while held", Price = 119, Color = Color3.fromRGB(90, 200, 255) },
	LavaWalker = { Title = "Lava Walker", Desc = "Survive one lava touch every round", Price = 299, Color = Color3.fromRGB(255, 120, 40) },
}

Config.Products = {
	Revive = 0,
	MeteorShower = 0, -- start a meteor shower for the whole server
	LowGravity = 0, -- start low gravity for the whole server
	CoinsSmall = 0,
	CoinsLarge = 0,
}

Config.ProductInfo = {
	Revive = { Title = "Revive", Desc = "Respawn on the highest platform", Price = 25, Color = Color3.fromRGB(120, 230, 140) },
	MeteorShower = { Title = "Meteor Shower!", Desc = "Rain meteors on everyone (next round if waiting)", Price = 39, Color = Color3.fromRGB(255, 100, 60) },
	LowGravity = { Title = "Low Gravity!", Desc = "Make the whole server float", Price = 29, Color = Color3.fromRGB(150, 140, 255) },
	CoinsSmall = { Title = "400 Coins", Desc = "Unlock trails faster", Price = 35, Color = Color3.fromRGB(255, 220, 90) },
	CoinsLarge = { Title = "3,000 Coins", Desc = "Best value", Price = 199, Color = Color3.fromRGB(255, 190, 60) },
}

Config.Trails = {
	{ Name = "Smoke", Cost = 0, A = Color3.fromRGB(200, 200, 210), B = Color3.fromRGB(80, 80, 90) },
	{ Name = "Ember", Cost = 120, A = Color3.fromRGB(255, 200, 80), B = Color3.fromRGB(255, 60, 20) },
	{ Name = "Frost", Cost = 300, A = Color3.fromRGB(220, 250, 255), B = Color3.fromRGB(80, 180, 255) },
	{ Name = "Venom", Cost = 600, A = Color3.fromRGB(190, 255, 90), B = Color3.fromRGB(40, 160, 60) },
	{ Name = "Plasma", Cost = 1000, A = Color3.fromRGB(255, 120, 255), B = Color3.fromRGB(110, 60, 255) },
	{ Name = "Obsidian", Cost = 1800, A = Color3.fromRGB(255, 90, 40), B = Color3.fromRGB(15, 10, 15) },
}

-- Free rewards (RewardsService): playtime gifts this session + 7-day login streak.
-- Keep these well below the Robux packs so paying still feels worth it.
Config.Rewards = {
	Currency = "Coins",
	Playtime = { { Minutes = 3, Amount = 30 }, { Minutes = 8, Amount = 60 }, { Minutes = 15, Amount = 100 }, { Minutes = 25, Amount = 150 }, { Minutes = 40, Amount = 250 } },
	Daily = { 30, 50, 70, 100, 130, 170, 350 },
}

-- Redeem codes (Settings > code box). Codes are case-insensitive, one use per player.
-- Add new ones for updates/milestones and post them on your group/socials.
Config.Codes = { LAUNCH = 150, HOTSTUFF = 100 }

-- Badge IDs from the Creator Dashboard (Associated Items > Badges). 0 = not created yet (skipped).
Config.Badges = { Welcome = 0, Survivor = 0, Streak5 = 0 }

return Config
