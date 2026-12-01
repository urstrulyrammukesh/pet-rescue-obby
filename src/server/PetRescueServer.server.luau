-- Pet Rescue Obby: server script
-- Builds the whole course when the server starts, handles checkpoints, rescued pets that
-- follow you, the speedrun timer and saving progress.
-- Goes in ServerScriptService (the place file already has it there).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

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

	local function piece(size, offset, color, shape)
		local p = Instance.new("Part")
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

	local block = Enum.PartType.Block
	local black = Color3.fromRGB(20, 20, 20)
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

---------------------------------------------------------------------------------------------
-- Course pieces
---------------------------------------------------------------------------------------------
local checkpoints = {} -- [n] = pad part
local movers = {} -- moving platforms
local spinners = {} -- spinning bars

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
	return z + 30, y + 18
end

-- Stage 7: climb the ladder (a truss)
local function stageTruss(z, y)
	floor(z, z + 4, y, 18, C.grass)
	makePart({ Class = "TrussPart", Name = "Ladder", Size = Vector3.new(2, 24, 2), CFrame = CFrame.new(0, y + 12, z + 5), Color = C.truss })
	return z + 6, y + 24
end

-- Stage 8: stairs in the sky
local function stageStairs(z, y)
	for i = 1, 7 do
		local x = (i % 2 == 0) and 5 or -5
		makePart({ Name = "Step", Size = Vector3.new(5, 1, 5), CFrame = CFrame.new(x, y + i * 2.5 - 0.5, z + 3.5 + (i - 1) * 7), Color = C.stair })
	end
	return z + 50, y + 17.5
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
-- Player data: stage, pets rescued, best time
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

local data = {} -- [player] = { stage, pets, best, runStart, loadFailed }
local followers = {} -- [player] = { pet models }

local function formatTime(seconds)
	if not seconds then
		return "--"
	end
	return string.format("%d:%05.2f", math.floor(seconds / 60), seconds % 60)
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
	return {
		stage = stage,
		pets = math.clamp(tonumber(saved.pets) or 0, 0, #PETS),
		best = tonumber(saved.best),
		runStart = nil,
		loadFailed = loadFailed,
	}
end

local function saveData(player)
	local d = data[player]
	if not d or not store or d.loadFailed then
		return
	end
	pcall(function()
		store:SetAsync("p_" .. player.UserId, { stage = d.stage, pets = d.pets, best = d.best })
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
	stats.Best.Value = formatTime(d.best)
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
		remote:FireClient(player, "rescued", PETS[rescuedIndex].name, PETS[rescuedIndex].emoji)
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
	updateStats(player)
	if player.Character then
		sendToCheckpoint(player)
		refreshFollowers(player)
	end
end

remote.OnServerEvent:Connect(function(player, action)
	local d = data[player]
	if not d then
		return
	end
	if action == "restart" then
		d.stage = 1
		d.runStart = nil
		player:SetAttribute("RunStart", nil)
		updateStats(player)
		player:LoadCharacter()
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
