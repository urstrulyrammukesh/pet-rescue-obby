-- Pet Rescue Obby: server script
-- Builds the whole course when the server starts, handles checkpoints, rescued pets that
-- follow you (and their powers), coins, the pet shop, daily rewards, Hard Mode, the
-- leaderboards, badges, the speedrun timer and saving progress.
-- Goes in ServerScriptService (the place file already has it there).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local TextService = game:GetService("TextService")
local BadgeService = game:GetService("BadgeService")
local Debris = game:GetService("Debris")

local BASE_Y = 30 -- height of the start platform's top surface

---------------------------------------------------------------------------------------------
-- Folders and the remote event the HUD listens to
---------------------------------------------------------------------------------------------
local course = Instance.new("Folder")
course.Name = "Course"

local petFolder = Instance.new("Folder")
petFolder.Name = "Pets"
petFolder.Parent = workspace

local snowFolder = Instance.new("Folder")
snowFolder.Name = "Snowballs"
snowFolder.Parent = workspace

local remote = Instance.new("RemoteEvent")
remote.Name = "ObbyEvent"
remote.Parent = ReplicatedStorage

---------------------------------------------------------------------------------------------
-- Colours
---------------------------------------------------------------------------------------------
local C = {
	grass = Color3.fromRGB(126, 211, 122),
	stone = Color3.fromRGB(255, 214, 102),
	path = Color3.fromRGB(255, 159, 196),
	mover = Color3.fromRGB(108, 182, 255),
	tile = Color3.fromRGB(189, 147, 249),
	spinner = Color3.fromRGB(255, 92, 92),
	pad = Color3.fromRGB(0, 200, 255),
	truss = Color3.fromRGB(255, 170, 60),
	stair = Color3.fromRGB(129, 230, 217),
	slime = Color3.fromRGB(110, 255, 90),
	white = Color3.fromRGB(245, 245, 250),
	gold = Color3.fromRGB(255, 205, 60),
	snow = Color3.fromRGB(235, 245, 255),
	rock = Color3.fromRGB(110, 80, 70),
	lava = Color3.fromRGB(255, 90, 20),
	moon = Color3.fromRGB(150, 160, 200),
	moonPit = Color3.fromRGB(120, 60, 200),
	cave = Color3.fromRGB(110, 90, 160),
	caveSlime = Color3.fromRGB(30, 80, 40),
	caveDot = Color3.fromRGB(190, 140, 255),
}
local STAGE_COLORS = {
	Color3.fromRGB(255, 99, 132), Color3.fromRGB(255, 159, 64), Color3.fromRGB(255, 205, 86),
	Color3.fromRGB(75, 192, 192), Color3.fromRGB(54, 162, 235), Color3.fromRGB(153, 102, 255),
	Color3.fromRGB(255, 120, 200), Color3.fromRGB(120, 220, 120), Color3.fromRGB(120, 220, 255),
	Color3.fromRGB(255, 120, 50), Color3.fromRGB(190, 190, 255), Color3.fromRGB(150, 100, 255),
	Color3.fromRGB(255, 215, 0),
}

---------------------------------------------------------------------------------------------
-- The pets you rescue (one at the end of each stage); the Golden Puppy is always last
---------------------------------------------------------------------------------------------
local PETS = {
	{ name = "Puppy", emoji = "🐶", kind = "dog", body = Color3.fromRGB(176, 122, 74), extra = Color3.fromRGB(110, 70, 40) },
	{ name = "Kitten", emoji = "🐱", kind = "cat", body = Color3.fromRGB(255, 160, 70), extra = Color3.fromRGB(230, 120, 40) },
	{ name = "Bunny", emoji = "🐰", kind = "bunny", body = Color3.fromRGB(250, 250, 250), extra = Color3.fromRGB(255, 180, 200) },
	{ name = "Panda", emoji = "🐼", kind = "panda", body = Color3.fromRGB(250, 250, 250), extra = Color3.fromRGB(30, 30, 30) },
	{ name = "Duckling", emoji = "🐥", kind = "duck", body = Color3.fromRGB(255, 225, 60), extra = Color3.fromRGB(255, 140, 0) },
	{ name = "Piglet", emoji = "🐷", kind = "pig", body = Color3.fromRGB(255, 175, 190), extra = Color3.fromRGB(240, 130, 150) },
	{ name = "Penguin", emoji = "🐧", kind = "penguin", body = Color3.fromRGB(35, 35, 45), extra = Color3.fromRGB(255, 150, 0) },
	{ name = "Polar Bear", emoji = "🐻", kind = "bear", body = Color3.fromRGB(245, 248, 255), extra = Color3.fromRGB(215, 225, 240) },
	{ name = "Baby Dragon", emoji = "🐉", kind = "dragon", body = Color3.fromRGB(90, 200, 110), extra = Color3.fromRGB(255, 120, 60) },
	{ name = "Alien Pup", emoji = "👽", kind = "alien", body = Color3.fromRGB(140, 255, 150), extra = Color3.fromRGB(90, 200, 255) },
	{ name = "Owl", emoji = "🦉", kind = "owl", body = Color3.fromRGB(150, 110, 70), extra = Color3.fromRGB(255, 170, 40) },
	{ name = "Golden Puppy", emoji = "🌟", kind = "dog", body = Color3.fromRGB(255, 205, 60), extra = Color3.fromRGB(200, 150, 20), golden = true },
}
local TOTAL = #PETS + 1 -- checkpoints 1..13; the last one is the finish

-- Pet powers: which pet (by rescue order) gives which power
local POWER = {
	jump = 3, -- Bunny: jump higher
	shield = 5, -- Duckling: once per life, saves you from slime, lava, snowballs and the spinner
	doubleJump = #PETS, -- Golden Puppy: jump again in the air
}
local POWER_TEXT = {
	[POWER.jump] = "🐰 Bunny power: you jump higher now!",
	[POWER.shield] = "🐥 Duckling power: it saves you once every life!",
	[POWER.doubleJump] = "🌟 Golden Puppy power: press jump again in the air!",
}
local NORMAL_JUMP = 7.2
local BUNNY_JUMP = 9.5

-- Hard Mode: you only restart at these checkpoints, and coins count double
local HARD_CHECKPOINTS = { 1, 4, 7, 10, TOTAL }

course:SetAttribute("TotalStages", TOTAL)
course:SetAttribute("PetCount", #PETS)
course:SetAttribute("DoubleJumpPet", POWER.doubleJump)

---------------------------------------------------------------------------------------------
-- Pet skins you can buy with coins, the daily reward, and badges
---------------------------------------------------------------------------------------------
local SKINS = {
	{ id = "normal", name = "Normal", price = 0 },
	{ id = "rainbow", name = "Rainbow 🌈", price = 50 },
	{ id = "neon", name = "Neon ⚡", price = 100 },
	{ id = "galaxy", name = "Galaxy 🌌", price = 200 },
	{ id = "gold", name = "All Gold ✨", price = 400 },
}
local SKIN_BY_ID = {}
for _, skin in ipairs(SKINS) do
	SKIN_BY_ID[skin.id] = skin
end
remote:SetAttribute("Skins", HttpService:JSONEncode(SKINS)) -- the shop on each player's screen reads this

local DAILY_REWARDS = { 10, 15, 20, 25, 30, 40, 100 } -- coins for day 1..7 of a streak
local NAME_LIMIT = 20 -- longest pet name, in letters

-- Badge ids from the Creator Dashboard (0 = that badge is not set up yet)
local BADGES = {
	firstPet = 0, -- rescue your first pet
	allPets = 0, -- finish the obby with every pet
	speedy = 0, -- finish in under 3 minutes
	noDeath = 0, -- finish without falling once
	hardMode = 0, -- finish in Hard Mode
}
local SPEEDY_SECONDS = 180

---------------------------------------------------------------------------------------------
-- Building helpers
---------------------------------------------------------------------------------------------
local function makePart(props, parent)
	local p = Instance.new(props.Class or "Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for key, value in pairs(props) do
		if key ~= "Class" and key ~= "Attrs" then
			p[key] = value
		end
	end
	if props.Attrs then
		for key, value in pairs(props.Attrs) do
			p:SetAttribute(key, value)
		end
	end
	p.Parent = parent or course
	return p
end

-- A floor from z1 to z2 whose top surface is at height y
local function floor(z1, z2, y, width, color)
	return makePart({
		Name = "Floor",
		Size = Vector3.new(width or 18, 2, z2 - z1),
		CFrame = CFrame.new(0, y - 1, (z1 + z2) / 2),
		Color = color or C.grass,
	})
end

-- An invisible box; the player's screen changes things while you are inside it
local function zone(kind, cf, size)
	return makePart({
		Name = "Zone_" .. kind,
		Size = size,
		CFrame = cf,
		Transparency = 1,
		CanCollide = false,
		CanTouch = false,
		CanQuery = false,
		Attrs = { Zone = kind },
	})
end

local function characterFrom(hit)
	local model = hit and hit.Parent
	if not model then
		return nil, nil
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not hum then
		return nil, nil
	end
	return model, hum
end

local hurt -- set further down: kills, unless the Duckling's shield saves you

local function killer(part)
	part:SetAttribute("Kill", true)
	part.Touched:Connect(function(hit)
		local _, hum = characterFrom(hit)
		if hum then
			hurt(hum)
		end
	end)
end

local function label(part, text, height)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(220, 60)
	gui.StudsOffset = Vector3.new(0, height or 6, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 70
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = text
	t.TextScaled = true
	t.Font = Enum.Font.FredokaOne
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0.2
	t.Parent = gui
	gui.Parent = part
	return gui
end

---------------------------------------------------------------------------------------------
-- Pet models, built from simple parts. Front of the pet = -Z of the given CFrame.
---------------------------------------------------------------------------------------------
local function buildPet(def, cf, parent)
	local model = Instance.new("Model")
	model.Name = def.name

	local block = Enum.PartType.Block
	local black = Color3.fromRGB(20, 20, 20)

	local function piece(size, offset, color, shape)
		local p = Instance.new("Part")
		if color == black then
			p.Name = "Dark" -- eyes and noses keep their colour when a skin is applied
		end
		p.Shape = shape or Enum.PartType.Ball
		p.Size = size
		p.Color = color
		p.Material = def.golden and Enum.Material.Foil or Enum.Material.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.CFrame = cf * offset
		p.Parent = model
		return p
	end

	local body = piece(Vector3.new(2, 2, 2), CFrame.new(0, 1, 0), def.body)
	body.Name = "Body"
	piece(Vector3.new(1.6, 1.6, 1.6), CFrame.new(0, 2.1, -0.9), def.body) -- head
	piece(Vector3.new(0.3, 0.3, 0.3), CFrame.new(0.35, 2.35, -1.6), black) -- eyes
	piece(Vector3.new(0.3, 0.3, 0.3), CFrame.new(-0.35, 2.35, -1.6), black)

	local kind = def.kind
	if kind == "dog" then
		piece(Vector3.new(0.4, 0.9, 0.5), CFrame.new(0.7, 2.4, -0.8), def.extra, block)
		piece(Vector3.new(0.4, 0.9, 0.5), CFrame.new(-0.7, 2.4, -0.8), def.extra, block)
		piece(Vector3.new(0.35, 0.35, 0.35), CFrame.new(0, 2.0, -1.7), black) -- nose
		piece(Vector3.new(0.25, 0.25, 1), CFrame.new(0, 1.5, 1.2) * CFrame.Angles(math.rad(-35), 0, 0), def.extra, block)
	elseif kind == "cat" then
		piece(Vector3.new(0.45, 0.6, 0.2), CFrame.new(0.5, 2.95, -0.9), def.extra, block)
		piece(Vector3.new(0.45, 0.6, 0.2), CFrame.new(-0.5, 2.95, -0.9), def.extra, block)
		piece(Vector3.new(0.25, 0.25, 0.25), CFrame.new(0, 2.05, -1.7), Color3.fromRGB(255, 120, 150))
		piece(Vector3.new(0.25, 0.25, 1.3), CFrame.new(0, 1.8, 1.2) * CFrame.Angles(math.rad(-55), 0, 0), def.extra, block)
	elseif kind == "bunny" then
		piece(Vector3.new(0.35, 1.5, 0.25), CFrame.new(0.35, 3.4, -0.8), def.body, block)
		piece(Vector3.new(0.35, 1.5, 0.25), CFrame.new(-0.35, 3.4, -0.8), def.body, block)
		piece(Vector3.new(0.25, 0.25, 0.25), CFrame.new(0, 2.05, -1.7), def.extra)
		piece(Vector3.new(0.7, 0.7, 0.7), CFrame.new(0, 1.2, 1.05), def.body) -- fluffy tail
	elseif kind == "panda" then
		piece(Vector3.new(0.6, 0.6, 0.6), CFrame.new(0.65, 2.8, -0.8), def.extra)
		piece(Vector3.new(0.6, 0.6, 0.6), CFrame.new(-0.65, 2.8, -0.8), def.extra)
		piece(Vector3.new(0.55, 0.55, 0.55), CFrame.new(0.35, 2.3, -1.4), def.extra) -- eye patches
		piece(Vector3.new(0.55, 0.55, 0.55), CFrame.new(-0.35, 2.3, -1.4), def.extra)
		piece(Vector3.new(0.3, 0.3, 0.3), CFrame.new(0, 2.0, -1.7), black)
	elseif kind == "duck" then
		piece(Vector3.new(0.7, 0.25, 0.6), CFrame.new(0, 2.0, -1.8), def.extra, block) -- beak
		piece(Vector3.new(0.3, 0.6, 1.0), CFrame.new(1.0, 1.1, 0.1), def.body, block) -- wings
		piece(Vector3.new(0.3, 0.6, 1.0), CFrame.new(-1.0, 1.1, 0.1), def.body, block)
	elseif kind == "pig" then
		piece(Vector3.new(0.7, 0.5, 0.3), CFrame.new(0, 2.0, -1.75), def.extra, block) -- snout
		piece(Vector3.new(0.4, 0.4, 0.2), CFrame.new(0.55, 2.85, -0.9), def.extra, block)
		piece(Vector3.new(0.4, 0.4, 0.2), CFrame.new(-0.55, 2.85, -0.9), def.extra, block)
	elseif kind == "penguin" then
		piece(Vector3.new(1.6, 1.6, 1.6), CFrame.new(0, 1, -0.35), C.white) -- belly
		piece(Vector3.new(0.6, 0.25, 0.5), CFrame.new(0, 2.0, -1.8), def.extra, block) -- beak
		piece(Vector3.new(0.6, 0.2, 0.8), CFrame.new(0.5, 0.1, -0.5), def.extra, block) -- feet
		piece(Vector3.new(0.6, 0.2, 0.8), CFrame.new(-0.5, 0.1, -0.5), def.extra, block)
	elseif kind == "bear" then
		piece(Vector3.new(0.55, 0.55, 0.55), CFrame.new(0.6, 2.85, -0.8), def.body) -- round ears
		piece(Vector3.new(0.55, 0.55, 0.55), CFrame.new(-0.6, 2.85, -0.8), def.body)
		piece(Vector3.new(0.8, 0.6, 0.5), CFrame.new(0, 1.95, -1.55), def.extra) -- muzzle
		piece(Vector3.new(0.3, 0.3, 0.3), CFrame.new(0, 2.05, -1.8), black) -- nose
	elseif kind == "dragon" then
		piece(Vector3.new(0.2, 0.5, 0.2), CFrame.new(0.35, 3.0, -0.8), def.extra, block) -- horns
		piece(Vector3.new(0.2, 0.5, 0.2), CFrame.new(-0.35, 3.0, -0.8), def.extra, block)
		piece(Vector3.new(0.2, 1.1, 1.3), CFrame.new(1.1, 1.7, 0.2) * CFrame.Angles(0, 0, math.rad(-30)), def.extra, block) -- wings
		piece(Vector3.new(0.2, 1.1, 1.3), CFrame.new(-1.1, 1.7, 0.2) * CFrame.Angles(0, 0, math.rad(30)), def.extra, block)
		piece(Vector3.new(0.4, 0.4, 1.4), CFrame.new(0, 0.8, 1.4) * CFrame.Angles(math.rad(20), 0, 0), def.body, block) -- tail
	elseif kind == "alien" then
		piece(Vector3.new(0.12, 0.8, 0.12), CFrame.new(0.4, 3.1, -0.9), def.body, block) -- antennae
		piece(Vector3.new(0.12, 0.8, 0.12), CFrame.new(-0.4, 3.1, -0.9), def.body, block)
		piece(Vector3.new(0.35, 0.35, 0.35), CFrame.new(0.4, 3.55, -0.9), def.extra)
		piece(Vector3.new(0.35, 0.35, 0.35), CFrame.new(-0.4, 3.55, -0.9), def.extra)
	elseif kind == "owl" then
		piece(Vector3.new(0.55, 0.55, 0.3), CFrame.new(0.35, 2.3, -1.5), C.white) -- big eye rings
		piece(Vector3.new(0.55, 0.55, 0.3), CFrame.new(-0.35, 2.3, -1.5), C.white)
		piece(Vector3.new(0.25, 0.5, 0.2), CFrame.new(0.5, 3.0, -0.8), def.body, block) -- ear tufts
		piece(Vector3.new(0.25, 0.5, 0.2), CFrame.new(-0.5, 3.0, -0.8), def.body, block)
		piece(Vector3.new(0.3, 0.3, 0.4), CFrame.new(0, 1.95, -1.7), def.extra, block) -- beak
	end

	if def.golden then
		local sparkles = Instance.new("Sparkles")
		sparkles.SparkleColor = C.gold
		sparkles.Parent = body
	end

	model.PrimaryPart = body
	model.Parent = parent
	return model
end

-- Paint a follower pet with a shop skin (eyes and noses stay dark)
local function applySkin(model, skinId)
	if skinId == "normal" or not SKIN_BY_ID[skinId] then
		return
	end
	for _, p in ipairs(model:GetChildren()) do
		if p:IsA("BasePart") and p.Name ~= "Dark" then
			if skinId == "neon" then
				p.Material = Enum.Material.Neon
			elseif skinId == "galaxy" then
				p.Material = Enum.Material.Neon
				p.Color = Color3.fromRGB(90, 40, 170):Lerp(Color3.fromRGB(40, 90, 220), math.random())
			elseif skinId == "gold" then
				p.Material = Enum.Material.Foil
				p.Color = C.gold
			end
		end
	end
	local body = model.PrimaryPart
	if skinId == "rainbow" then
		model:SetAttribute("Rainbow", true) -- each player's computer cycles the colours
	elseif (skinId == "galaxy" or skinId == "gold") and body and not body:FindFirstChildOfClass("Sparkles") then
		local sparkles = Instance.new("Sparkles")
		sparkles.SparkleColor = skinId == "gold" and C.gold or Color3.fromRGB(180, 140, 255)
		sparkles.Parent = body
	end
end

---------------------------------------------------------------------------------------------
-- Course pieces
---------------------------------------------------------------------------------------------
local checkpoints = {} -- [n] = pad part
local movers = {} -- moving platforms
local spinners = {} -- spinning bars
local coins = {} -- coin parts; each player collects each coin once per run
local dangers = {} -- parts moved by code that hurt you when you overlap them (spinner, lava)
local lavaPools = {} -- lava that rises and falls
local snowSlopes = {} -- where snowballs start rolling

-- A gold coin floating at (x, y, z); y is the coin's centre
local function coin(x, y, z)
	local c = makePart({
		Name = "Coin",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.4, 2.2, 2.2),
		CFrame = CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(90), 0),
		Color = C.gold,
		Material = Enum.Material.Neon,
		CanCollide = false,
		CastShadow = false,
		Attrs = { CoinId = #coins + 1 },
	})
	table.insert(coins, c)
	return c
end

local function checkpoint(n, z, y)
	floor(z, z + 16, y, 18, C.white)
	local pad = makePart({
		Name = "Checkpoint" .. n,
		Size = Vector3.new(10, 0.4, 10),
		CFrame = CFrame.new(0, y + 0.2, z + 8),
		Color = STAGE_COLORS[n],
		Material = Enum.Material.Neon,
		Attrs = { Stage = n },
	})
	checkpoints[n] = pad
	if n == TOTAL then
		label(pad, "🏆 FINISH!", 7)
	else
		label(pad, "Stage " .. n, 7)
	end
	if n >= 2 then
		-- the pet waiting to be rescued at the end of the previous stage
		local def = PETS[n - 1]
		local stand = makePart({ Name = "PetStand", Size = Vector3.new(4, 1, 4), CFrame = CFrame.new(7, y + 0.5, z + 8), Color = C.stone })
		local pet = buildPet(def, CFrame.new(7, y + 1, z + 8), course)
		label(stand, "Help! " .. def.emoji, 4) -- lower than the "Stage" sign, so they don't overlap
		pet.Name = "Waiting" .. def.name
	end
	return z + 16
end

local function mover(cf, size, offset, period, phase, color)
	local p = makePart({
		Name = "MovingPlatform",
		Size = size,
		CFrame = cf,
		Color = color,
		Anchored = false,
		CustomPhysicalProperties = PhysicalProperties.new(5, 1, 0),
	})
	local att = Instance.new("Attachment")
	att.Parent = p
	local ap = Instance.new("AlignPosition")
	ap.Mode = Enum.PositionAlignmentMode.OneAttachment
	ap.Attachment0 = att
	ap.MaxForce = math.huge
	ap.MaxVelocity = math.huge
	ap.Responsiveness = 35
	ap.Position = cf.Position
	ap.Parent = p
	local ao = Instance.new("AlignOrientation")
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.Attachment0 = att
	ao.RigidityEnabled = true
	ao.CFrame = cf.Rotation
	ao.Parent = p
	table.insert(movers, { align = ap, base = cf.Position, offset = offset, period = period, phase = phase })
	return p
end

local function vanisher(p)
	local busy = false
	p.Touched:Connect(function(hit)
		if busy then
			return
		end
		local _, hum = characterFrom(hit)
		if not hum then
			return
		end
		busy = true
		local fade = TweenService:Create(p, TweenInfo.new(0.7), { Transparency = 0.85 })
		fade:Play()
		fade.Completed:Wait()
		p.CanCollide = false
		task.wait(2.5)
		p.CanCollide = true
		p.Transparency = 0
		busy = false
	end)
end

-- Stage 1: stepping stones
local function stageStones(z, y)
	for i = 1, 6 do
		local x = (i % 2 == 0) and 4 or -4
		makePart({ Name = "Stone", Size = Vector3.new(6, 2, 6), CFrame = CFrame.new(x, y - 1, z + 3 + (i - 1) * 9), Color = C.stone })
		coin(x, y + 2.5, z + 3 + (i - 1) * 9)
	end
	return z + 54, y
end

-- Stage 2: a zig-zag path over green slime
local function stageSlime(z, y)
	local slime = makePart({
		Name = "Slime",
		Size = Vector3.new(34, 1, 60),
		CFrame = CFrame.new(0, y - 1.5, z + 30),
		Color = C.slime,
		Material = Enum.Material.Neon,
		Transparency = 0.15,
	})
	killer(slime)
	local function beam(x, zc, sx, sz)
		makePart({ Name = "Path", Size = Vector3.new(sx, 1, sz), CFrame = CFrame.new(x, y - 0.5, zc), Color = C.path })
		coin(x, y + 2.5, zc)
	end
	beam(0, z + 7.5, 4, 15)
	beam(4, z + 17, 12, 4)
	beam(8, z + 28, 4, 18)
	beam(1, z + 39, 18, 4)
	beam(-6, z + 50.5, 4, 19)
	return z + 60, y
end

-- Stage 3: platforms that slide from side to side
local function stageMovers(z, y)
	for i = 1, 4 do
		mover(CFrame.new(0, y - 0.5, z + 6 + (i - 1) * 12), Vector3.new(8, 1, 8), Vector3.new(8, 0, 0), 4, i * 0.9, C.mover)
		coin(0, y + 2.5, z + 6 + (i - 1) * 12)
	end
	return z + 48, y
end

-- Stage 4: tiles that fade away after you touch them
local function stageTiles(z, y)
	for row = 1, 5 do
		for col = -1, 1 do
			local tile = makePart({
				Name = "FadeTile",
				Size = Vector3.new(5, 1, 5),
				CFrame = CFrame.new(col * 7, y - 0.5, z + 4.5 + (row - 1) * 7),
				Color = C.tile,
			})
			vanisher(tile)
		end
		coin(0, y + 2.5, z + 4.5 + (row - 1) * 7)
	end
	return z + 37, y
end

-- Stage 5: jump over the spinning bar
local function stageSpinner(z, y)
	floor(z, z + 32, y, 32, C.grass)
	local center = Vector3.new(0, y, z + 16)
	makePart({ Name = "Pillar", Size = Vector3.new(3, 3, 3), CFrame = CFrame.new(center + Vector3.new(0, 1.5, 0)), Color = C.white })
	local bar = makePart({
		Name = "SpinBar",
		Size = Vector3.new(44, 1, 1.2),
		CFrame = CFrame.new(center + Vector3.new(0, 0.9, 0)),
		Color = C.spinner,
		Material = Enum.Material.Neon,
		CanCollide = false,
	})
	bar:SetAttribute("Kill", true)
	table.insert(spinners, { part = bar, center = center + Vector3.new(0, 0.9, 0), speed = 1.1 })
	table.insert(dangers, bar)
	for _, spot in ipairs({ Vector3.new(-11, 0, -8), Vector3.new(11, 0, -8), Vector3.new(-11, 0, 8), Vector3.new(11, 0, 8) }) do
		coin(spot.X, y + 2.5, center.Z + spot.Z)
	end
	return z + 32, y
end

-- Stage 6: a jump pad that throws you up to a higher ledge
local function stageJumpPad(z, y)
	floor(z, z + 12, y, 18, C.grass)
	local pad = makePart({
		Name = "JumpPad",
		Size = Vector3.new(8, 0.6, 8),
		CFrame = CFrame.new(0, y + 0.3, z + 6),
		Color = C.pad,
		Material = Enum.Material.Neon,
		Attrs = { JumpPad = Vector3.new(0, 95, 28) },
	})
	label(pad, "Step on me! ⬆️", 5)
	floor(z + 18, z + 30, y + 18, 18, C.grass)
	coin(0, y + 14, z + 11)
	coin(0, y + 20.5, z + 25)
	return z + 30, y + 18
end

-- Stage 7: climb the ladder (a truss)
local function stageTruss(z, y)
	floor(z, z + 4, y, 18, C.grass)
	makePart({ Class = "TrussPart", Name = "Ladder", Size = Vector3.new(2, 24, 2), CFrame = CFrame.new(0, y + 12, z + 5), Color = C.truss })
	for _, h in ipairs({ 8, 14, 20 }) do
		coin(0, y + h, z + 3.2)
	end
	return z + 6, y + 24
end

-- Stage 8: stairs in the sky (big steps close together, so every jump is easy to make)
local function stageStairs(z, y)
	for i = 1, 7 do
		local x = (i % 2 == 0) and 3.5 or -3.5
		local zc = z + 3.5 + (i - 1) * 6
		makePart({ Name = "Step", Size = Vector3.new(6, 1, 6), CFrame = CFrame.new(x, y + i * 2.5 - 0.5, zc), Color = C.stair })
		coin(x, y + i * 2.5 + 2.5, zc)
	end
	return z + 44, y + 17.5
end

-- Stage 9: walk up a snowy slope while snowballs roll down at you
local function stageSnow(z, y)
	local len, rise = 60, 12
	local angle = math.atan(rise / len)
	local slopeLength = math.sqrt(len * len + rise * rise)
	local up = Vector3.new(0, math.cos(angle), -math.sin(angle))
	local cf = CFrame.new(Vector3.new(0, y + rise / 2, z + len / 2) - up) * CFrame.Angles(-angle, 0, 0)
	local slope = makePart({ Name = "SnowSlope", Size = Vector3.new(16, 2, slopeLength), CFrame = cf, Color = C.snow, Material = Enum.Material.Snow })
	for _, side in ipairs({ -1, 1 }) do
		makePart({
			Name = "SnowRail",
			Size = Vector3.new(1, 3, slopeLength),
			CFrame = cf * CFrame.new(side * 8.5, 2.5, 0),
			Color = C.white,
			Material = Enum.Material.Ice,
			Transparency = 0.3,
		})
	end
	label(slope, "❄️ Dodge the snowballs!", 6)
	for i = 1, 4 do
		local f = i / 5
		coin((i % 2 == 0) and 4.5 or -4.5, y + rise * f + 2.5, z + len * f)
	end
	table.insert(snowSlopes, { top = Vector3.new(0, y + rise + 3, z + len - 4), bottomZ = z + 2, lowY = y - 10 })
	return z + len, y + rise
end

-- Stage 10: cross the bridges while the lava is low
local function stageLava(z, y)
	local bridgeX = { 0, 5, -5 }
	for i = 1, 3 do
		local z0 = z + (i - 1) * 20
		makePart({ Name = "Bridge", Size = Vector3.new(4, 1, 12), CFrame = CFrame.new(bridgeX[i], y - 0.5, z0 + 6), Color = C.rock, Material = Enum.Material.Basalt })
		local lava = makePart({
			Name = "Lava",
			Size = Vector3.new(18, 4, 12),
			CFrame = CFrame.new(0, y - 4.5, z0 + 6),
			Color = C.lava,
			Material = Enum.Material.Neon,
			CanCollide = false,
		})
		lava:SetAttribute("Kill", true)
		table.insert(dangers, lava)
		table.insert(lavaPools, { part = lava, z = z0 + 6, low = y - 4.5, high = y - 1.4, phase = i * 1.9 })
		coin(bridgeX[i], y + 2.5, z0 + 6)
		if i < 3 then
			floor(z0 + 12, z0 + 20, y, 18, C.rock)
			coin(0, y + 2.5, z0 + 16)
		end
	end
	local sign = makePart({ Name = "LavaSign", Size = Vector3.new(1, 1, 1), CFrame = CFrame.new(0, y + 1, z), Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false })
	label(sign, "🌋 Cross when the lava is low!", 6)
	return z + 52, y
end

-- Stage 11: low gravity! Big jumps between floating moon rocks
local function stageMoon(z, y)
	zone("moon", CFrame.new(0, y + 25, z + 41), Vector3.new(60, 90, 86))
	local pit = makePart({
		Name = "MoonPit",
		Size = Vector3.new(60, 1, 86),
		CFrame = CFrame.new(0, y - 12, z + 41),
		Color = C.moonPit,
		Material = Enum.Material.Neon,
		Transparency = 0.4,
	})
	killer(pit) -- so a fall doesn't take ages in low gravity
	local first = nil
	for i = 1, 5 do
		local x = (i % 2 == 0) and 5 or -5
		local zc = z + 10 + (i - 1) * 16
		local top = y + i * 4
		local rock = makePart({ Name = "MoonRock", Size = Vector3.new(8, 2, 8), CFrame = CFrame.new(x, top - 1, zc), Color = C.moon, Material = Enum.Material.Slate })
		first = first or rock
		coin(x, top + 7, zc) -- up high: only a moon jump reaches it
	end
	label(first, "🌙 Low gravity! Jump far!", 6)
	return z + 82, y + 20
end

-- Stage 12: a dark cave; your torch lights the narrow path
local function stageDark(z, y)
	zone("dark", CFrame.new(0, y + 20, z + 36), Vector3.new(70, 70, 76))
	-- nothing here glows except small guide dots and the coins: your torch shows the way
	local slime = makePart({
		Name = "CaveSlime",
		Size = Vector3.new(36, 1, 72),
		CFrame = CFrame.new(0, y - 1.5, z + 36),
		Color = C.caveSlime,
		Material = Enum.Material.Mud,
	})
	killer(slime)
	local first = nil
	local function beam(x, zc, sx, sz)
		local p = makePart({ Name = "CavePath", Size = Vector3.new(sx, 1, sz), CFrame = CFrame.new(x, y - 0.5, zc), Color = C.cave, Material = Enum.Material.Slate })
		first = first or p
		coin(x, y + 2.5, zc)
		-- glowing dots at both ends of each piece of path
		local long = sx > sz and Vector3.new(sx / 2 - 0.5, 0, 0) or Vector3.new(0, 0, sz / 2 - 0.5)
		for _, sign in ipairs({ -1, 1 }) do
			makePart({
				Name = "CaveDot",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(0.5, 0.5, 0.5),
				CFrame = CFrame.new(Vector3.new(x, y + 0.25, zc) + long * sign),
				Color = C.caveDot,
				Material = Enum.Material.Neon,
				CanCollide = false,
				CanQuery = false,
				CanTouch = false,
			})
		end
	end
	beam(0, z + 6, 4, 12)
	beam(5, z + 14, 14, 4)
	beam(10, z + 24, 4, 16)
	beam(10, z + 38, 4, 8) -- small gap before this one
	beam(3, z + 44, 18, 4)
	beam(-4, z + 52, 4, 12)
	beam(-4, z + 64, 4, 8) -- and before this one
	beam(0, z + 70, 12, 4)
	label(first, "🔦 Dark cave! Stay on the path", 6)
	return z + 72, y
end

---------------------------------------------------------------------------------------------
-- Build the course
---------------------------------------------------------------------------------------------
local function prepareStart()
	-- If the place came from Studio's "Baseplate" template, remove the grey floor
	-- (the slime sea replaces it) and move the spawn up onto the start island.
	local baseplate = workspace:FindFirstChild("Baseplate")
	if baseplate and baseplate:IsA("BasePart") then
		baseplate:Destroy()
	end
	local spawn = nil
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("SpawnLocation") then
			if spawn then
				d:Destroy() -- keep only one spawn
			else
				spawn = d
			end
		end
	end
	if not spawn then
		spawn = Instance.new("SpawnLocation")
		spawn.Parent = workspace
	end
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Size = Vector3.new(12, 1, 12)
	spawn.CFrame = CFrame.new(0, BASE_Y + 0.5, 0)
	spawn.Color = Color3.fromRGB(255, 140, 200)
end

local function buildCourse()
	prepareStart()
	-- a big slime sea far below: falling in sends you back to your checkpoint
	local sea = makePart({
		Name = "SlimeSea",
		Size = Vector3.new(2048, 2, 2048),
		CFrame = CFrame.new(0, 0, 400),
		Color = C.slime,
		Material = Enum.Material.Neon,
		Transparency = 0.3,
	})
	killer(sea)

	floor(-14, 10, BASE_Y, 24, C.grass) -- start island around the SpawnLocation

	local stages = {
		stageStones, stageSlime, stageMovers, stageTiles, stageSpinner, stageJumpPad,
		stageTruss, stageStairs, stageSnow, stageLava, stageMoon, stageDark,
	}
	local z, y = 10, BASE_Y
	for n, build in ipairs(stages) do
		z = checkpoint(n, z, y)
		z, y = build(z, y)
	end
	checkpoint(TOTAL, z, y)

	course.Parent = workspace
	-- physics platforms can only be given to the server once they are in the workspace;
	-- the server then moves them, so everyone sees the same thing
	for _, m in ipairs(movers) do
		m.align.Parent:SetNetworkOwner(nil)
	end
end

-- Snowballs roll down one of three lanes, so you can always step into another lane
local SNOW_LANES = { -5, 0, 5 }
local SNOW_SPEED = 12
local SNOW_EVERY = 3.2 -- seconds between snowballs

local function spawnSnowball(slope)
	local ball = Instance.new("Part")
	ball.Name = "Snowball"
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.new(4, 4, 4)
	ball.Color = C.snow
	ball.Material = Enum.Material.Snow
	ball.CFrame = CFrame.new(slope.top + Vector3.new(SNOW_LANES[math.random(#SNOW_LANES)], 0, 0))
	ball.CustomPhysicalProperties = PhysicalProperties.new(0.5, 0.3, 0.2)
	ball.Parent = snowFolder
	ball:SetNetworkOwner(nil)
	ball.AssemblyLinearVelocity = Vector3.new(0, 0, -6)
	killer(ball)
	Debris:AddItem(ball, 15)
end

---------------------------------------------------------------------------------------------
-- Player data: stage, pets, best times, coins, skins, pet names, daily streak, Hard Mode
---------------------------------------------------------------------------------------------
local DATA_VERSION = 2 -- 2 = twelve pets (version 1 had eight)
local store = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore("PetRescueObby_v1")
	end)
	if ok then
		store = result
	else
		warn("Progress will not be saved (publish the game and turn on API access to save): " .. tostring(result))
	end
end

local data = {} -- [player] = progress table, see loadData
local followers = {} -- [player] = { pet models }
local lastRequest = {} -- [player] = os.clock() of the last button press, to ignore spam

local function formatTime(seconds)
	if not seconds then
		return "--"
	end
	return string.format("%d:%05.2f", math.floor(seconds / 60), seconds % 60)
end

-- Saved data comes back as plain tables; keep only values that make sense
local function cleanOwned(saved)
	local owned = { normal = true }
	if typeof(saved) == "table" then
		for id, has in pairs(saved) do
			if has == true and SKIN_BY_ID[id] then
				owned[id] = true
			end
		end
	end
	return owned
end

local function cleanNames(saved)
	local names = {} -- keys are "1".."12" (data stores don't like gaps in lists)
	if typeof(saved) == "table" then
		for i = 1, #PETS do
			local name = saved[tostring(i)]
			if typeof(name) == "string" and #name <= 100 then
				names[tostring(i)] = name
			end
		end
	end
	return names
end

local function loadData(player)
	local saved = nil
	local loadFailed = false
	if store then
		local ok, result = pcall(function()
			return store:GetAsync("p_" .. player.UserId)
		end)
		if ok then
			saved = result
		elseif string.find(tostring(result), "Studio access to APIs", 1, true) then
			-- Studio test of a published game with API access turned off: stop trying
			store = nil
			warn("Progress is not saved in Studio tests. To test saving, turn on Game Settings > Security > Enable Studio Access to API Services.")
		else
			-- the data could not be read; don't save over it later with empty progress
			loadFailed = true
			warn("Could not load data: " .. tostring(result))
		end
	end
	if typeof(saved) ~= "table" then
		saved = {}
	end
	local stage = math.clamp(tonumber(saved.stage) or 1, 1, TOTAL)
	local pets = math.clamp(tonumber(saved.pets) or 0, 0, #PETS)
	local names = cleanNames(saved.names)
	if saved.v ~= DATA_VERSION and next(saved) ~= nil then
		-- saved with the old 8-pet course: the 8th pet was the Golden Puppy, which is now the 12th
		if pets >= 8 then
			pets = 7
		end
		stage = math.min(stage, 8)
		if names["8"] then
			names["12"] = names["8"]
			names["8"] = nil
		end
	end
	if stage >= TOTAL then
		stage = 1 -- finished last time: start a new run
	end
	local owned = cleanOwned(saved.owned)
	local best = tonumber(saved.best)
	return {
		stage = stage,
		pets = pets,
		best = best,
		bestHard = tonumber(saved.bestHard),
		finishedOnce = saved.finishedOnce == true or best ~= nil,
		runStart = nil,
		loadFailed = loadFailed,
		coins = math.max(0, math.floor(tonumber(saved.coins) or 0)),
		owned = owned,
		skin = (typeof(saved.skin) == "string" and owned[saved.skin]) and saved.skin or "normal",
		names = names,
		lastDaily = tonumber(saved.lastDaily),
		streak = math.clamp(tonumber(saved.streak) or 0, 0, #DAILY_REWARDS),
		-- not saved:
		collected = {}, -- coins picked up this run
		hard = false, -- playing Hard Mode right now
		deaths = 0, -- falls during this run
		shieldReady = false, -- the Duckling can save you once
		lastSafe = nil, -- last solid ground you stood on
		safeUntil = 0, -- can't be hurt until this time (just after the shield saved you)
	}
end

local function saveData(player)
	local d = data[player]
	if not d or not store or d.loadFailed then
		return
	end
	pcall(function()
		store:SetAsync("p_" .. player.UserId, {
			v = DATA_VERSION,
			stage = d.stage,
			pets = d.pets,
			best = d.best,
			bestHard = d.bestHard,
			finishedOnce = d.finishedOnce,
			coins = d.coins,
			owned = d.owned,
			skin = d.skin,
			names = d.names,
			lastDaily = d.lastDaily,
			streak = d.streak,
		})
	end)
end

local function updateStats(player)
	local d = data[player]
	local stats = player:FindFirstChild("leaderstats")
	if not d or not stats then
		return
	end
	stats.Stage.Value = d.stage
	stats.Pets.Value = d.pets
	stats.Coins.Value = d.coins
	stats.Best.Value = formatTime(d.best)
	-- the player's screen reads these
	player:SetAttribute("Skin", d.skin)
	player:SetAttribute("OwnedSkins", HttpService:JSONEncode(d.owned))
	player:SetAttribute("HardUnlocked", d.finishedOnce)
	player:SetAttribute("Hard", d.hard)
end

local function awardBadge(player, key)
	local id = BADGES[key]
	if not id or id == 0 then
		return
	end
	task.spawn(function()
		pcall(function()
			BadgeService:AwardBadge(player.UserId, id)
		end)
	end)
end

-- Bunny: jump higher. (The Duckling's shield is in hurt(); the Golden Puppy's double jump
-- happens on the player's own computer.)
local function applyPowers(player)
	local d = data[player]
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not d or not hum then
		return
	end
	hum.UseJumpPower = false
	hum.JumpHeight = d.pets >= POWER.jump and BUNNY_JUMP or NORMAL_JUMP
end

hurt = function(hum)
	if hum.Health <= 0 then
		return
	end
	local char = hum.Parent
	local player = Players:GetPlayerFromCharacter(char)
	local d = player and data[player]
	if d then
		if os.clock() < d.safeUntil then
			return
		end
		local hrp = char:FindFirstChild("HumanoidRootPart")
		if d.shieldReady and d.lastSafe and hrp then
			d.shieldReady = false
			d.safeUntil = os.clock() + 1.5
			char:PivotTo(CFrame.new(d.lastSafe + Vector3.new(0, 3, 0)) * hrp.CFrame.Rotation)
			hrp.AssemblyLinearVelocity = Vector3.zero
			remote:FireClient(player, "toast", "🐥 Your Duckling saved you!")
			return
		end
	end
	hum.Health = 0
end

local function refreshFollowers(player)
	local list = followers[player]
	if list then
		for _, model in ipairs(list) do
			model:Destroy()
		end
	end
	list = {}
	followers[player] = list
	local d = data[player]
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not d or not hrp then
		return
	end
	for i = 1, d.pets do
		local model = buildPet(PETS[i], hrp.CFrame * CFrame.new(0, -3, 4 + i), petFolder)
		model.Name = player.Name .. "_" .. PETS[i].name
		applySkin(model, d.skin)
		local name = d.names[tostring(i)]
		if name then
			-- only pets you named get a tag; sized in studs so tags shrink with distance
			local tag = label(model.PrimaryPart, name, 3)
			tag.Size = UDim2.new(4, 0, 0.9, 0)
			tag.MaxDistance = 50
		end
		table.insert(list, model)
	end
end

-- Where you come back after falling: your checkpoint, or in Hard Mode the last big one
local function respawnStage(d)
	if not d.hard then
		return d.stage
	end
	local stage = 1
	for _, n in ipairs(HARD_CHECKPOINTS) do
		if n <= d.stage then
			stage = n
		end
	end
	return stage
end

local function sendToCheckpoint(player)
	local d = data[player]
	local char = player.Character
	if not d or not char then
		return
	end
	local stage = respawnStage(d)
	if stage <= 1 then
		return
	end
	local pad = checkpoints[stage]
	if pad then
		char:PivotTo(pad.CFrame + Vector3.new(0, 4, 0))
	end
end

---------------------------------------------------------------------------------------------
-- Leaderboards: the 10 fastest finishes, one board for normal and one for Hard Mode
---------------------------------------------------------------------------------------------
local function orderedStore(name)
	local ok, result = pcall(function()
		return DataStoreService:GetOrderedDataStore(name)
	end)
	return ok and result or nil
end

local boards = {
	normal = { title = "🏆 Fastest Rescuers", store = orderedStore("PetRescueTimes_v1"), x = -6.2, rows = {} },
	hard = { title = "💀 Hard Mode Heroes", store = orderedStore("PetRescueTimesHard_v1"), x = 6.2, rows = {} },
}
local nameCache = {}

local function nameOf(userId)
	if nameCache[userId] then
		return nameCache[userId]
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	name = ok and name or "Player"
	nameCache[userId] = name
	return name
end

local function buildBoard(board)
	local part = makePart({
		Name = "Leaderboard",
		Size = Vector3.new(11, 13, 0.6),
		CFrame = CFrame.new(board.x, BASE_Y + 6.5, -12.5),
		Color = Color3.fromRGB(40, 30, 70),
	})
	local surface = Instance.new("SurfaceGui")
	surface.Face = Enum.NormalId.Back -- faces the spawn
	surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	surface.PixelsPerStud = 40
	surface.Parent = part
	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, -20, 0, 70)
	title.Position = UDim2.fromOffset(10, 10)
	title.Font = Enum.Font.FredokaOne
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(255, 220, 90)
	title.Text = board.title
	title.Parent = surface
	for i = 1, 10 do
		local row = Instance.new("TextLabel")
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, -40, 0, 38)
		row.Position = UDim2.fromOffset(20, 90 + (i - 1) * 42)
		row.Font = Enum.Font.FredokaOne
		row.TextScaled = true
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextColor3 = Color3.new(1, 1, 1)
		row.Text = ""
		row.Parent = surface
		board.rows[i] = row
	end
end

local function refreshBoard(board)
	local rows = board.rows
	local function message(text)
		for i, row in ipairs(rows) do
			row.Text = i == 1 and text or ""
		end
	end
	if not board.store then
		message("Shows in the live game")
		return
	end
	local ok, pages = pcall(function()
		return board.store:GetSortedAsync(true, 10)
	end)
	if not ok then
		if string.find(tostring(pages), "Studio access to APIs", 1, true) then
			board.store = nil -- Studio test with API access off: don't keep asking
		end
		message("Shows in the live game")
		return
	end
	local entries = pages:GetCurrentPage()
	if #entries == 0 then
		message("No times yet. Be the first!")
		return
	end
	for i, row in ipairs(rows) do
		local entry = entries[i]
		if entry then
			row.Text = i .. ". " .. nameOf(tonumber(entry.key)) .. "  " .. formatTime(entry.value / 100)
		else
			row.Text = ""
		end
	end
end

local function submitTime(player, board, seconds)
	if not board.store then
		return
	end
	task.spawn(function()
		local ok = pcall(function()
			board.store:SetAsync(tostring(player.UserId), math.floor(seconds * 100))
		end)
		if ok then
			task.wait(2)
			refreshBoard(board)
		end
	end)
end

---------------------------------------------------------------------------------------------
-- Checkpoints, coins, daily reward, joining
---------------------------------------------------------------------------------------------
local function onCheckpoint(n, hit)
	local char, hum = characterFrom(hit)
	if not hum or hum.Health <= 0 then
		return
	end
	local player = Players:GetPlayerFromCharacter(char)
	local d = player and data[player]
	if not d then
		return
	end

	if n == 1 and d.stage <= 1 and not d.runStart then
		d.runStart = workspace:GetServerTimeNow()
		d.deaths = 0
		player:SetAttribute("RunStart", d.runStart)
		remote:FireClient(player, "start", d.hard)
	end

	if n <= d.stage then
		return
	end
	d.stage = n
	d.shieldReady = d.pets >= POWER.shield -- the Duckling rests at every checkpoint

	local rescuedIndex = n - 1
	if rescuedIndex > d.pets then
		d.pets = rescuedIndex
		d.shieldReady = d.pets >= POWER.shield
		refreshFollowers(player)
		applyPowers(player)
		remote:FireClient(player, "rescued", PETS[rescuedIndex].name, PETS[rescuedIndex].emoji, rescuedIndex, POWER_TEXT[rescuedIndex])
		if rescuedIndex == 1 then
			awardBadge(player, "firstPet")
		end
	else
		remote:FireClient(player, "checkpoint", n)
	end

	if n == TOTAL then
		local time = nil
		local newBest = false
		if d.runStart then
			time = workspace:GetServerTimeNow() - d.runStart
			if d.hard then
				if not d.bestHard or time < d.bestHard then
					d.bestHard = time
					newBest = true
				end
			elseif not d.best or time < d.best then
				d.best = time
				newBest = true
			end
		end
		d.runStart = nil
		player:SetAttribute("RunStart", nil)
		local shownBest = d.hard and d.bestHard or d.best
		remote:FireClient(player, "finish", time and formatTime(time) or nil, formatTime(shownBest), d.hard, not d.finishedOnce)
		d.finishedOnce = true
		if time then
			awardBadge(player, "allPets")
			if time < SPEEDY_SECONDS then
				awardBadge(player, "speedy")
			end
			if d.deaths == 0 then
				awardBadge(player, "noDeath")
			end
			if d.hard then
				awardBadge(player, "hardMode")
			end
			if newBest then
				submitTime(player, d.hard and boards.hard or boards.normal, time)
			end
		end
		saveData(player)
	end
	updateStats(player)
end

local function onCoin(id, hit)
	local char, hum = characterFrom(hit)
	if not hum or hum.Health <= 0 then
		return
	end
	local player = Players:GetPlayerFromCharacter(char)
	local d = player and data[player]
	if not d or d.collected[id] then
		return
	end
	d.collected[id] = true
	d.coins += d.hard and 2 or 1
	updateStats(player)
	remote:FireClient(player, "coin", id)
end

-- Coins for coming back on a new day: a longer streak gives more, up to day 7
local function giveDailyReward(player, d)
	local today = math.floor(os.time() / 86400)
	if d.lastDaily == today then
		return
	end
	if d.lastDaily == today - 1 and d.streak < #DAILY_REWARDS then
		d.streak += 1
	else
		d.streak = 1 -- missed a day, or finished a 7-day streak: start again
	end
	d.lastDaily = today
	local reward = DAILY_REWARDS[d.streak]
	d.coins += reward
	remote:FireClient(player, "daily", d.streak, reward)
end

local function onPlayerAdded(player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local stage = Instance.new("IntValue")
	stage.Name = "Stage"
	stage.Value = 1
	stage.Parent = stats
	local pets = Instance.new("IntValue")
	pets.Name = "Pets"
	pets.Parent = stats
	local coinValue = Instance.new("IntValue")
	coinValue.Name = "Coins"
	coinValue.Parent = stats
	local best = Instance.new("StringValue")
	best.Name = "Best"
	best.Value = "--"
	best.Parent = stats
	stats.Parent = player

	local function setUpCharacter(char)
		local hum = char:WaitForChild("Humanoid", 10)
		char:WaitForChild("HumanoidRootPart", 10)
		task.wait() -- let the normal spawn finish first
		local d = data[player]
		if d then
			d.shieldReady = d.pets >= POWER.shield
			d.lastSafe = nil
			if hum then
				hum.Died:Connect(function()
					if d.runStart then
						d.deaths += 1
					end
				end)
			end
		end
		sendToCheckpoint(player)
		refreshFollowers(player)
		applyPowers(player)
	end
	player.CharacterAdded:Connect(setUpCharacter)

	local loaded = loadData(player)
	if not player.Parent then
		return -- left while loading
	end
	data[player] = loaded
	if not loaded.loadFailed then
		giveDailyReward(player, loaded)
	end
	updateStats(player)
	if player.Character then
		task.spawn(setUpCharacter, player.Character)
	end
	if loaded.best then
		submitTime(player, boards.normal, loaded.best) -- make sure older best times are on the board
	end
end

local function trim(text)
	text = string.gsub(text, "^%s+", "")
	text = string.gsub(text, "%s+$", "")
	return text
end

local function restartRun(player, d)
	d.stage = 1
	d.runStart = nil
	d.collected = {}
	d.deaths = 0
	player:SetAttribute("RunStart", nil)
	updateStats(player)
	remote:FireClient(player, "coinsReset")
	player:LoadCharacter()
end

remote.OnServerEvent:Connect(function(player, action, a, b)
	local d = data[player]
	if not d then
		return
	end
	local now = os.clock()
	if lastRequest[player] and now - lastRequest[player] < 0.4 then
		return -- ignore button spam
	end
	lastRequest[player] = now

	if action == "restart" then
		restartRun(player, d)
	elseif action == "hardMode" then
		-- switch Hard Mode on or off (only after finishing once); starts a new run
		if typeof(a) ~= "boolean" or not d.finishedOnce or a == d.hard then
			return
		end
		d.hard = a
		restartRun(player, d)
		remote:FireClient(player, "toast", a and "💀 Hard Mode: fewer checkpoints, double coins!" or "Normal mode")
	elseif action == "buy" then
		-- buy a skin (or just wear it if you already own it)
		local skin = typeof(a) == "string" and SKIN_BY_ID[a]
		if not skin then
			return
		end
		if not d.owned[skin.id] then
			if d.coins < skin.price then
				remote:FireClient(player, "toast", "You need " .. (skin.price - d.coins) .. " more coins 💰")
				return
			end
			d.coins -= skin.price
			d.owned[skin.id] = true
			remote:FireClient(player, "bought", skin.name)
		end
		d.skin = skin.id
		updateStats(player)
		refreshFollowers(player)
	elseif action == "namePet" then
		-- give a rescued pet a name; Roblox's filter checks it before anyone sees it
		local index = tonumber(a)
		if not index or index ~= math.floor(index) or index < 1 or index > d.pets or typeof(b) ~= "string" then
			return
		end
		local text = trim(b)
		local length = utf8.len(text)
		if not length or length < 1 or length > NAME_LIMIT then
			return
		end
		local ok, filtered = pcall(function()
			local result = TextService:FilterStringAsync(text, player.UserId)
			return result:GetNonChatStringForBroadcastAsync()
		end)
		if not ok then
			remote:FireClient(player, "toast", "Couldn't check that name, please try again")
			return
		end
		if data[player] ~= d then
			return -- left while the name was being checked
		end
		d.names[tostring(index)] = filtered
		refreshFollowers(player)
		remote:FireClient(player, "toast", PETS[index].emoji .. " Say hi to " .. filtered .. "!")
	end
end)

---------------------------------------------------------------------------------------------
-- Start everything
---------------------------------------------------------------------------------------------
buildCourse()
buildBoard(boards.normal)
buildBoard(boards.hard)

for n, pad in ipairs(checkpoints) do
	pad.Touched:Connect(function(hit)
		onCheckpoint(n, hit)
	end)
end

for id, c in ipairs(coins) do
	c.Touched:Connect(function(hit)
		onCoin(id, hit)
	end)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	saveData(player)
	local list = followers[player]
	if list then
		for _, model in ipairs(list) do
			model:Destroy()
		end
	end
	followers[player] = nil
	data[player] = nil
	lastRequest[player] = nil
end)

game:BindToClose(function()
	for _, player in ipairs(Players:GetPlayers()) do
		saveData(player)
	end
end)

-- snowballs keep rolling, and the leaderboards refresh every minute
task.spawn(function()
	while true do
		for _, slope in ipairs(snowSlopes) do
			spawnSnowball(slope)
		end
		task.wait(SNOW_EVERY)
	end
end)
task.spawn(function()
	while true do
		refreshBoard(boards.normal)
		refreshBoard(boards.hard)
		task.wait(60)
	end
end)

---------------------------------------------------------------------------------------------
-- Every frame: move platforms, spin bars, move lava, check dangers, walk the pets
---------------------------------------------------------------------------------------------
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
overlap.FilterDescendantsInstances = { course, petFolder, snowFolder }

local groundRay = RaycastParams.new()
groundRay.FilterType = Enum.RaycastFilterType.Exclude
groundRay.RespectCanCollide = true
local UNSAFE = { FadeTile = true, MovingPlatform = true, Snowball = true, Bridge = true } -- never a place to be saved back to
local lastSafeCheck = 0

RunService.Heartbeat:Connect(function(dt)
	local t = os.clock()

	for _, m in ipairs(movers) do
		m.align.Position = m.base + m.offset * math.sin(2 * math.pi * t / m.period + m.phase)
	end

	for _, s in ipairs(spinners) do
		s.part.CFrame = CFrame.new(s.center) * CFrame.Angles(0, t * s.speed, 0)
	end

	-- lava stays low most of the time, then rises over the bridges for a bit
	for _, pool in ipairs(lavaPools) do
		local wave = (math.sin(2 * math.pi * t / 5 + pool.phase) - 0.2) / 0.8
		local h = math.clamp(wave, 0, 1)
		pool.part.CFrame = CFrame.new(0, pool.low + (pool.high - pool.low) * h, pool.z)
	end

	for _, part in ipairs(dangers) do
		for _, hit in ipairs(workspace:GetPartsInPart(part, overlap)) do
			local _, hum = characterFrom(hit)
			if hum then
				hurt(hum)
			end
		end
	end

	-- snowballs: keep them from getting too fast, and remove them at the bottom
	for _, ball in ipairs(snowFolder:GetChildren()) do
		local v = ball.AssemblyLinearVelocity
		if v.Magnitude > SNOW_SPEED then
			ball.AssemblyLinearVelocity = v.Unit * SNOW_SPEED
		end
		for _, slope in ipairs(snowSlopes) do
			if ball.Position.Z < slope.bottomZ or ball.Position.Y < slope.lowY then
				ball:Destroy()
				break
			end
		end
	end

	-- remember the last solid, safe ground each player stood on (for the Duckling's save)
	if t - lastSafeCheck > 0.3 then
		lastSafeCheck = t
		for player, d in pairs(data) do
			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if hrp and hum and hum.Health > 0 and t > d.safeUntil then
				groundRay.FilterDescendantsInstances = { char, petFolder, snowFolder }
				local result = workspace:Raycast(hrp.Position, Vector3.new(0, -5, 0), groundRay)
				local part = result and result.Instance
				if part and not part:GetAttribute("Kill") and not UNSAFE[part.Name] then
					d.lastSafe = result.Position
				end
			end
		end
	end

	local alpha = math.min(1, dt * 8)
	for player, list in pairs(followers) do
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if hrp then
			for i, model in ipairs(list) do
				local row = math.ceil(i / 2)
				local side = (i % 2 == 1) and -2.5 or 2.5
				local spot = hrp.CFrame * CFrame.new(side, -3, 2 + row * 3.2)
				local hop = math.abs(math.sin(t * 6 + i)) * 0.6
				local goal = CFrame.new(spot.Position + Vector3.new(0, hop, 0)) * hrp.CFrame.Rotation
				model:PivotTo(model:GetPivot():Lerp(goal, alpha))
			end
		end
	end
end)
