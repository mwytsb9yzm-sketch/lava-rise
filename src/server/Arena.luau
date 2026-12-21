-- Arena: builds one of three maps each round and runs the rising lava.
-- Lighting: the lava is the key light. A huge surface light on its top edge
-- lights every platform from below, and it gets brighter as it rises, so
-- the light itself tells you the danger is closing in.
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local MapKit = require(script.Parent.MapKit)

local Arena = {}

local ROCK = Color3.fromRGB(60, 50, 55)
local BASALT = Color3.fromRGB(40, 34, 40)
local EMBER = Color3.fromRGB(255, 110, 40)

local folder: Folder? = nil
local current: Folder

local function rockPart(props)
	props.Parent = current
	props.Material = props.Material or Enum.Material.Basalt
	props.Color = props.Color or ROCK
	return MapKit.part(props)
end

local function glowEdge(cf: CFrame, size: Vector3)
	local e = MapKit.neon({ Size = Vector3.new(size.X + 0.2, 0.2, size.Z + 0.2), CFrame = cf * CFrame.new(0, size.Y / 2, 0), Color = EMBER, Transparency = 0.3, CanCollide = false, Parent = current }, 0)
	e.CastShadow = false
end

local Maps = {}

function Maps.SpiralTower(rng: Random): Vector3
	rockPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(150, 12, 12), CFrame = CFrame.new(0, 70, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = BASALT })
	local angle = 0
	local y = 4
	local top = Vector3.new(0, 4, 0)
	for i = 1, 44 do
		local radius = 14 + math.sin(i * 0.7) * 2
		local cf = CFrame.Angles(0, angle, 0) * CFrame.new(0, y, -radius)
		local size = Vector3.new(7, 1.2, 6)
		rockPart({ Size = size, CFrame = cf })
		if i % 3 == 0 then
			glowEdge(cf, size)
		end
		top = cf.Position
		angle += math.rad(24 + rng:NextNumber(-4, 4))
		y += 3.1
	end
	rockPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(2, 16, 16), CFrame = CFrame.new(0, y + 1, 0) * CFrame.Angles(0, 0, math.rad(90)) })
	return Vector3.new(0, y + 3, 0)
end

function Maps.SkyIslands(rng: Random): Vector3
	local pos = Vector3.new(0, 3, 0)
	local best = pos
	for i = 1, 55 do
		local r = rng:NextNumber(5, 9)
		local cf = CFrame.new(pos)
		rockPart({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(2, r * 2, r * 2), CFrame = cf * CFrame.Angles(0, 0, math.rad(90)) })
		rockPart({ Shape = Enum.PartType.Ball, Size = Vector3.new(r * 1.6, r * 1.4, r * 1.6), CFrame = cf * CFrame.new(0, -r * 0.6, 0), Color = BASALT, CanCollide = false })
		if i % 4 == 0 then
			local crystal = MapKit.neon({ Size = Vector3.new(1, 4, 1), CFrame = cf * CFrame.new(rng:NextNumber(-r / 2, r / 2), 3, rng:NextNumber(-r / 2, r / 2)) * CFrame.Angles(0.2, rng:NextNumber(0, 6), 0.2), Color = Color3.fromRGB(255, 160, 60), CanCollide = false, Parent = current }, 1.5, 14)
			crystal.CastShadow = false
		end
		best = pos
		-- random walk upward, staying inside the arena
		local dir = rng:NextNumber(0, math.pi * 2)
		local step = rng:NextNumber(9, 13)
		local nextPos = pos + Vector3.new(math.cos(dir) * step, rng:NextNumber(1.5, 3.2), math.sin(dir) * step)
		if Vector3.new(nextPos.X, 0, nextPos.Z).Magnitude > 50 then
			nextPos = Vector3.new(nextPos.X * 0.4, nextPos.Y, nextPos.Z * 0.4)
		end
		pos = nextPos
	end
	return best + Vector3.new(0, 4, 0)
end

function Maps.PillarCity(rng: Random): Vector3
	local tallest = Vector3.new(0, 10, 0)
	local heights = {}
	for gx = -2, 2 do
		for gz = -2, 2 do
			local h = 10 + (math.abs(gx) + math.abs(gz)) * -4 + 60 + rng:NextNumber(-12, 12) + ((gx == 0 and gz == 0) and 50 or 0)
			h = math.max(12, h)
			local pos = Vector3.new(gx * 20, h / 2, gz * 20)
			rockPart({ Size = Vector3.new(11, h, 11), Position = pos, Color = Color3.fromRGB(55, 48, 60), Material = Enum.Material.Slate })
			-- glowing windows
			for k = 1, math.floor(h / 10) do
				local w = MapKit.neon({ Size = Vector3.new(11.2, 0.6, 4), Position = Vector3.new(pos.X, k * 9, pos.Z), Color = Color3.fromRGB(255, 170, 90), Transparency = 0.4, CanCollide = false, Parent = current }, 0)
				w.CastShadow = false
			end
			local truss = Instance.new("TrussPart")
			truss.Anchored = true
			truss.Size = Vector3.new(2, h, 2)
			truss.CFrame = CFrame.new(pos.X + 6.5, h / 2, pos.Z)
			truss.Color = Color3.fromRGB(80, 70, 70)
			truss.Parent = current
			heights[gx .. "," .. gz] = h
			if h > tallest.Y then
				tallest = Vector3.new(pos.X, h + 3, pos.Z)
			end
		end
	end
	-- planks between neighbouring rooftops
	for gx = -2, 1 do
		for gz = -2, 2 do
			local h = math.min(heights[gx .. "," .. gz], heights[(gx + 1) .. "," .. gz])
			if rng:NextNumber() < 0.6 then
				rockPart({ Size = Vector3.new(10, 0.8, 3), Position = Vector3.new(gx * 20 + 10, h, gz * 20), Color = Color3.fromRGB(110, 80, 60), Material = Enum.Material.WoodPlanks })
			end
		end
	end
	return tallest
end

local MAP_NAMES = { "SpiralTower", "SkyIslands", "PillarCity" }
Arena.MapNames = MAP_NAMES

function Arena.build(seed: number)
	if folder then
		folder:Destroy()
	end
	local f = MapKit.folder("Arena", workspace)
	folder = f
	current = f
	local rng = Random.new(seed)
	local name = MAP_NAMES[rng:NextInteger(1, #MAP_NAMES)]
	-- arena floor & invisible walls
	rockPart({ Size = Vector3.new(130, 2, 130), Position = Vector3.new(0, -1, 0), Color = BASALT })
	for _, w in { { 0, 66, 130, 2 }, { 0, -66, 130, 2 }, { 66, 0, 2, 130 }, { -66, 0, 2, 130 } } do
		MapKit.part({ Size = Vector3.new(w[3], 300, w[4]), Position = Vector3.new(w[1], 150, w[2]), Transparency = 1, Parent = f })
	end
	local top = Maps[name](rng)
	local spawns = {}
	for i = 1, 12 do
		local a = i / 12 * math.pi * 2
		table.insert(spawns, Vector3.new(math.cos(a) * 40, 4, math.sin(a) * 40))
	end

	local lava = MapKit.part({
		Name = "Lava",
		Size = Vector3.new(136, 4, 136),
		Position = Vector3.new(0, -4, 0),
		Color = Color3.fromRGB(255, 90, 20),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = f,
	})
	local crust = MapKit.part({ Size = Vector3.new(136, 0.4, 136), Position = Vector3.new(0, -1.9, 0), Color = Color3.fromRGB(255, 160, 60), Material = Enum.Material.CrackedLava, Transparency = 0.2, CanCollide = false, Parent = f })
	local light = MapKit.light(lava, "Surface", Color3.fromRGB(255, 120, 40), 3, 60, { Face = Enum.NormalId.Top, Angle = 90 })
	MapKit.particles(crust, Color3.fromRGB(255, 170, 60), 60, { EmissionDirection = Enum.NormalId.Top, Speed = NumberRange.new(4, 10), SpreadAngle = Vector2.new(20, 20), Lifetime = NumberRange.new(1, 2.5) })
	return {
		Name = name,
		Lava = lava,
		Crust = crust,
		Light = light,
		Top = top,
		Spawns = spawns,
		Folder = f,
	}
end

-- Set lava surface height (y of its top).
function Arena.setLava(arena, height: number)
	arena.Lava.Position = Vector3.new(0, height - 2, 0)
	arena.Crust.Position = Vector3.new(0, height + 0.1, 0)
	arena.Light.Brightness = 2 + height / Config.LavaTop * 4
end

return Arena
