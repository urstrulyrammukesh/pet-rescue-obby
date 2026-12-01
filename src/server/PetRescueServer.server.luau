-- Pet Rescue Obby: server script
-- Builds the whole course when the server starts, handles checkpoints, rescued pets that
-- follow you, the speedrun timer and saving progress.
-- Goes in ServerScriptService (the place file already has it there).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local TextService = game:GetService("TextService")

local BASE_Y = 30 -- height of the start platform's top surface

---------------------------------------------------------------------------------------------
-- Folders and the remote event the HUD listens to
---------------------------------------------------------------------------------------------
local course = Instance.new("Folder")
course.Name = "Course"

local petFolder = Instance.new("Folder")
petFolder.Name = "Pets"
petFolder.Parent = workspace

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
}
local STAGE_COLORS = {
	Color3.fromRGB(255, 99, 132), Color3.fromRGB(255, 159, 64), Color3.fromRGB(255, 205, 86),
	Color3.fromRGB(75, 192, 192), Color3.fromRGB(54, 162, 235), Color3.fromRGB(153, 102, 255),
	Color3.fromRGB(255, 120, 200), Color3.fromRGB(120, 220, 120), Color3.fromRGB(255, 215, 0),
}

---------------------------------------------------------------------------------------------
-- The eight pets you rescue (one at the end of each stage)
---------------------------------------------------------------------------------------------
local PETS = {
	{ name = "Puppy", emoji = "🐶", kind = "dog", body = Color3.fromRGB(176, 122, 74), extra = Color3.fromRGB(110, 70, 40) },
	{ name = "Kitten", emoji = "🐱", kind = "cat", body = Color3.fromRGB(255, 160, 70), extra = Color3.fromRGB(230, 120, 40) },
	{ name = "Bunny", emoji = "🐰", kind = "bunny", body = Color3.fromRGB(250, 250, 250), extra = Color3.fromRGB(255, 180, 200) },
	{ name = "Panda", emoji = "🐼", kind = "panda", body = Color3.fromRGB(250, 250, 250), extra = Color3.fromRGB(30, 30, 30) },
	{ name = "Duckling", emoji = "🐥", kind = "duck", body = Color3.fromRGB(255, 225, 60), extra = Color3.fromRGB(255, 140, 0) },
	{ name = "Piglet", emoji = "🐷", kind = "pig", body = Color3.fromRGB(255, 175, 190), extra = Color3.fromRGB(240, 130, 150) },
	{ name = "Penguin", emoji = "🐧", kind = "penguin", body = Color3.fromRGB(35, 35, 45), extra = Color3.fromRGB(255, 150, 0) },
	{ name = "Golden Puppy", emoji = "🌟", kind = "dog", body = C.gold, extra = Color3.fromRGB(200, 150, 20), golden = true },
}
local TOTAL = #PETS + 1 -- checkpoints 1..9; checkpoint 9 is the finish

course:SetAttribute("TotalStages", TOTAL)
course:SetAttribute("PetCount", #PETS)

---------------------------------------------------------------------------------------------
-- Pet skins you can buy with coins, and the daily reward for each day of a streak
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

local function killer(part)
	part:SetAttribute("Kill", true)
	part.Touched:Connect(function(hit)
		local _, hum = characterFrom(hit)
		if hum and hum.Health > 0 then
			hum.Health = 0
		end
	end)
end

local function label(part, text, height)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(220, 60)
	gui.StudsOffset = Vector3.new(0, height or 6, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 120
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
		label(stand, "Help! " .. def.emoji, 6)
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
	killer(bar)
	table.insert(spinners, { part = bar, center = center + Vector3.new(0, 0.9, 0), speed = 1.1 })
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
		CFrame = CFrame.new(0, 0, 250),
		Color = C.slime,
		Material = Enum.Material.Neon,
		Transparency = 0.3,
	})
	killer(sea)

	floor(-14, 10, BASE_Y, 24, C.grass) -- start island around the SpawnLocation

	local stages = { stageStones, stageSlime, stageMovers, stageTiles, stageSpinner, stageJumpPad, stageTruss, stageStairs }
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

---------------------------------------------------------------------------------------------
-- Player data: stage, pets rescued, best time, coins, skins, pet names, daily streak
---------------------------------------------------------------------------------------------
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

local data = {} -- [player] = { stage, pets, best, runStart, loadFailed, coins, owned, skin, names, lastDaily, streak, collected }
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
	local names = {} -- keys are "1".."8" (data stores don't like gaps in lists)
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
	if stage >= TOTAL then
		stage = 1 -- finished last time: start a new run
	end
	local owned = cleanOwned(saved.owned)
	return {
		stage = stage,
		pets = math.clamp(tonumber(saved.pets) or 0, 0, #PETS),
		best = tonumber(saved.best),
		runStart = nil,
		loadFailed = loadFailed,
		coins = math.max(0, math.floor(tonumber(saved.coins) or 0)),
		owned = owned,
		skin = (typeof(saved.skin) == "string" and owned[saved.skin]) and saved.skin or "normal",
		names = cleanNames(saved.names),
		lastDaily = tonumber(saved.lastDaily),
		streak = math.clamp(tonumber(saved.streak) or 0, 0, #DAILY_REWARDS),
		collected = {}, -- coins picked up this run (not saved)
	}
end

local function saveData(player)
	local d = data[player]
	if not d or not store or d.loadFailed then
		return
	end
	pcall(function()
		store:SetAsync("p_" .. player.UserId, {
			stage = d.stage,
			pets = d.pets,
			best = d.best,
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
	-- the shop on the player's screen reads these
	player:SetAttribute("Skin", d.skin)
	player:SetAttribute("OwnedSkins", HttpService:JSONEncode(d.owned))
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

local function sendToCheckpoint(player)
	local d = data[player]
	local char = player.Character
	if not d or not char or d.stage <= 1 then
		return
	end
	local pad = checkpoints[d.stage]
	if pad then
		char:PivotTo(pad.CFrame + Vector3.new(0, 4, 0))
	end
end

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
		player:SetAttribute("RunStart", d.runStart)
		remote:FireClient(player, "start")
	end

	if n <= d.stage then
		return
	end
	d.stage = n

	local rescuedIndex = n - 1
	if rescuedIndex > d.pets then
		d.pets = rescuedIndex
		refreshFollowers(player)
		remote:FireClient(player, "rescued", PETS[rescuedIndex].name, PETS[rescuedIndex].emoji, rescuedIndex)
	else
		remote:FireClient(player, "checkpoint", n)
	end

	if n == TOTAL then
		local time = nil
		if d.runStart then
			time = workspace:GetServerTimeNow() - d.runStart
			if not d.best or time < d.best then
				d.best = time
			end
		end
		d.runStart = nil
		player:SetAttribute("RunStart", nil)
		remote:FireClient(player, "finish", time and formatTime(time) or nil, formatTime(d.best))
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
	d.coins += 1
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

	player.CharacterAdded:Connect(function(char)
		char:WaitForChild("HumanoidRootPart", 10)
		task.wait() -- let the normal spawn finish first
		sendToCheckpoint(player)
		refreshFollowers(player)
	end)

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
		sendToCheckpoint(player)
		refreshFollowers(player)
	end
end

local function trim(text)
	text = string.gsub(text, "^%s+", "")
	text = string.gsub(text, "%s+$", "")
	return text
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
		d.stage = 1
		d.runStart = nil
		d.collected = {}
		player:SetAttribute("RunStart", nil)
		updateStats(player)
		remote:FireClient(player, "coinsReset")
		player:LoadCharacter()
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

---------------------------------------------------------------------------------------------
-- Every frame: move platforms, spin bars, walk the pets
---------------------------------------------------------------------------------------------
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
overlap.FilterDescendantsInstances = { course, petFolder }

RunService.Heartbeat:Connect(function(dt)
	local t = os.clock()

	for _, m in ipairs(movers) do
		m.align.Position = m.base + m.offset * math.sin(2 * math.pi * t / m.period + m.phase)
	end

	for _, s in ipairs(spinners) do
		s.part.CFrame = CFrame.new(s.center) * CFrame.Angles(0, t * s.speed, 0)
		for _, hit in ipairs(workspace:GetPartsInPart(s.part, overlap)) do
			local _, hum = characterFrom(hit)
			if hum and hum.Health > 0 then
				hum.Health = 0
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
