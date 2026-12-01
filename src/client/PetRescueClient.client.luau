-- Pet Rescue Obby: player script
-- Shows the HUD (stage, pets, coins, timer), pop-up messages and confetti, the "Play again"
-- button, the pet shop, the Hard Mode switch, the box for naming a rescued pet, sounds and
-- music, spinning coins and rainbow pets. It also runs things that happen on your own
-- computer: jump pads, the Golden Puppy's double jump, low gravity in the Moon zone and
-- the torch in the Dark cave.
-- Goes in StarterPlayer > StarterPlayerScripts (the place file already has it there).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("ObbyEvent")
local course = workspace:WaitForChild("Course")
local stats = player:WaitForChild("leaderstats")

local TOTAL = course:GetAttribute("TotalStages") or 13
local PET_COUNT = course:GetAttribute("PetCount") or 12
local DOUBLE_JUMP_PET = course:GetAttribute("DoubleJumpPet") or PET_COUNT
local NAME_LIMIT = 20
local SKINS = HttpService:JSONDecode(remote:GetAttribute("Skins") or "[]")

---------------------------------------------------------------------------------------------
-- Sounds (Roblox audio asset ids; leave one empty to turn that sound off)
---------------------------------------------------------------------------------------------
local SOUNDS = {
	coin = "rbxassetid://113730061669739", -- Coin Pickup
	checkpoint = "rbxassetid://90618709727045", -- RevealSmall
	rescue = "rbxassetid://77566342592571", -- magical UI
	finish = "rbxassetid://1840076509", -- Through the Roof (sting), APM Music
	boing = "rbxassetid://2772396665", -- Cartoon Jump Sound - BOING
	buy = "rbxassetid://134810204798705", -- Cash Register
	click = "rbxassetid://88442833509532", -- ui-simple-button-click
}
local MUSIC = "rbxassetid://1847696190" -- Happy Travelling, APM Music
local SOUND_VOLUME = { coin = 0.5, checkpoint = 0.6, rescue = 0.7, finish = 0.7, boing = 0.6, buy = 0.6, click = 0.4 }

local muted = false
local soundObjects = {}

local function play(name)
	local id = SOUNDS[name]
	if muted or not id or id == "" then
		return
	end
	local sound = soundObjects[name]
	if not sound then
		sound = Instance.new("Sound")
		sound.Name = "Sfx_" .. name
		sound.SoundId = id
		sound.Volume = SOUND_VOLUME[name] or 0.5
		sound.Parent = SoundService
		soundObjects[name] = sound
	end
	SoundService:PlayLocalSound(sound)
end

local music = nil
if MUSIC ~= "" then
	music = Instance.new("Sound")
	music.Name = "Music"
	music.SoundId = MUSIC
	music.Looped = true
	music.Volume = 0.25
	music.Parent = SoundService
	music:Play()
end

---------------------------------------------------------------------------------------------
-- HUD
---------------------------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "PetRescueHUD"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.Parent = player:WaitForChild("PlayerGui")

local function corner(parent, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 12)
	c.Parent = parent
end

local function text(parent, props)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextScaled = true
	for key, value in pairs(props) do
		t[key] = value
	end
	t.Parent = parent
	return t
end

local function button(parent, props)
	local b = Instance.new("TextButton")
	b.Font = Enum.Font.FredokaOne
	b.TextScaled = true
	b.TextColor3 = Color3.new(1, 1, 1)
	b.AutoButtonColor = true
	for key, value in pairs(props) do
		b[key] = value
	end
	b.Parent = parent
	corner(b, 12)
	return b
end

local bar = Instance.new("Frame")
bar.AnchorPoint = Vector2.new(0.5, 0)
bar.Position = UDim2.new(0.5, 0, 0, 8)
bar.Size = UDim2.fromOffset(560, 54)
bar.BackgroundColor3 = Color3.fromRGB(40, 30, 70)
bar.BackgroundTransparency = 0.15
bar.Parent = gui
corner(bar, 16)

local stageLabel = text(bar, { Position = UDim2.fromScale(0.02, 0.15), Size = UDim2.fromScale(0.23, 0.7), Text = "Stage 1" })
local petsLabel = text(bar, { Position = UDim2.fromScale(0.26, 0.15), Size = UDim2.fromScale(0.22, 0.7), Text = "🐾 0/" .. PET_COUNT })
local coinsLabel = text(bar, { Position = UDim2.fromScale(0.49, 0.15), Size = UDim2.fromScale(0.22, 0.7), Text = "💰 0", TextColor3 = Color3.fromRGB(255, 220, 90) })
local timerLabel = text(bar, { Position = UDim2.fromScale(0.73, 0.15), Size = UDim2.fromScale(0.25, 0.7), Text = "⏱ 0:00.00" })

local toast = text(gui, {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 74),
	Size = UDim2.fromOffset(520, 56),
	Text = "",
	TextTransparency = 1,
	TextStrokeTransparency = 1,
	TextColor3 = Color3.fromRGB(255, 230, 120),
})

-- Side buttons: shop and sound on/off
local shopButton = button(gui, {
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 12, 0.45, 0),
	Size = UDim2.fromOffset(120, 46),
	BackgroundColor3 = Color3.fromRGB(255, 150, 60),
	Text = "🛒 Shop",
})
local muteButton = button(gui, {
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 12, 0.45, 56),
	Size = UDim2.fromOffset(120, 46),
	BackgroundColor3 = Color3.fromRGB(90, 110, 200),
	Text = "🔊 Sound",
})
local hardButton = button(gui, {
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 12, 0.45, 112),
	Size = UDim2.fromOffset(120, 46),
	BackgroundColor3 = Color3.fromRGB(70, 70, 80),
	Text = "💀 Hard: OFF",
	Visible = false, -- appears after your first finish
})

-- Finish panel
local panel = Instance.new("Frame")
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromOffset(380, 230)
panel.BackgroundColor3 = Color3.fromRGB(255, 245, 230)
panel.Visible = false
panel.Parent = gui
corner(panel, 20)

text(panel, {
	Position = UDim2.fromScale(0.05, 0.06),
	Size = UDim2.fromScale(0.9, 0.28),
	Text = "🏆 You did it!",
	TextColor3 = Color3.fromRGB(90, 50, 160),
})
local panelInfo = text(panel, {
	Position = UDim2.fromScale(0.05, 0.36),
	Size = UDim2.fromScale(0.9, 0.22),
	Text = "",
	TextColor3 = Color3.fromRGB(60, 60, 80),
})
local playAgain = button(panel, {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0.66),
	Size = UDim2.fromScale(0.6, 0.24),
	BackgroundColor3 = Color3.fromRGB(80, 200, 120),
	Text = "Play again",
})

-- Shop panel
local shop = Instance.new("Frame")
shop.AnchorPoint = Vector2.new(0.5, 0.5)
shop.Position = UDim2.fromScale(0.5, 0.5)
shop.Size = UDim2.fromOffset(420, 360)
shop.BackgroundColor3 = Color3.fromRGB(255, 245, 230)
shop.Visible = false
shop.Parent = gui
corner(shop, 20)

text(shop, {
	Position = UDim2.new(0, 16, 0, 10),
	Size = UDim2.new(1, -80, 0, 44),
	Text = "🛒 Pet Shop",
	TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = Color3.fromRGB(90, 50, 160),
})
local shopClose = button(shop, {
	Position = UDim2.new(1, -54, 0, 12),
	Size = UDim2.fromOffset(40, 40),
	BackgroundColor3 = Color3.fromRGB(230, 90, 90),
	Text = "X",
})
local shopCoins = text(shop, {
	Position = UDim2.new(0, 16, 0, 56),
	Size = UDim2.new(1, -32, 0, 26),
	Text = "",
	TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = Color3.fromRGB(200, 140, 0),
})
local shopList = Instance.new("Frame")
shopList.BackgroundTransparency = 1
shopList.Position = UDim2.new(0, 16, 0, 90)
shopList.Size = UDim2.new(1, -32, 1, -104)
shopList.Parent = shop
local listLayout = Instance.new("UIListLayout")
listLayout.Padding = UDim.new(0, 8)
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Parent = shopList

local shopRows = {} -- [skin id] = buy button
for i, skin in ipairs(SKINS) do
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 44)
	row.BackgroundColor3 = Color3.fromRGB(240, 228, 210)
	row.LayoutOrder = i
	row.Parent = shopList
	corner(row, 10)
	text(row, {
		Position = UDim2.new(0, 12, 0, 6),
		Size = UDim2.new(0.55, 0, 1, -12),
		Text = skin.name,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.fromRGB(60, 60, 80),
	})
	local buy = button(row, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
		Size = UDim2.new(0.38, 0, 1, -10),
		BackgroundColor3 = Color3.fromRGB(80, 170, 240),
		Text = "",
	})
	buy.MouseButton1Click:Connect(function()
		play("click")
		remote:FireServer("buy", skin.id)
	end)
	shopRows[skin.id] = buy
end

-- "Name your pet" box
local namer = Instance.new("Frame")
namer.AnchorPoint = Vector2.new(0.5, 0.5)
namer.Position = UDim2.fromScale(0.5, 0.62)
namer.Size = UDim2.fromOffset(400, 190)
namer.BackgroundColor3 = Color3.fromRGB(255, 245, 230)
namer.Visible = false
namer.Parent = gui
corner(namer, 20)

local namerTitle = text(namer, {
	Position = UDim2.new(0, 16, 0, 10),
	Size = UDim2.new(1, -32, 0, 40),
	Text = "",
	TextColor3 = Color3.fromRGB(90, 50, 160),
})
local nameBox = Instance.new("TextBox")
nameBox.Position = UDim2.new(0, 20, 0, 62)
nameBox.Size = UDim2.new(1, -40, 0, 48)
nameBox.BackgroundColor3 = Color3.new(1, 1, 1)
nameBox.Font = Enum.Font.FredokaOne
nameBox.TextScaled = true
nameBox.TextColor3 = Color3.fromRGB(40, 40, 60)
nameBox.PlaceholderText = "Type a name..."
nameBox.ClearTextOnFocus = false
nameBox.Text = ""
nameBox.Parent = namer
corner(nameBox, 10)
local nameSave = button(namer, {
	Position = UDim2.new(0, 20, 1, -64),
	Size = UDim2.new(0.5, -26, 0, 48),
	BackgroundColor3 = Color3.fromRGB(80, 200, 120),
	Text = "Save name",
})
local nameSkip = button(namer, {
	Position = UDim2.new(0.5, 6, 1, -64),
	Size = UDim2.new(0.5, -26, 0, 48),
	BackgroundColor3 = Color3.fromRGB(160, 160, 175),
	Text = "Skip",
})

---------------------------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------------------------
local toastToken = 0
local function showToast(message)
	toastToken += 1
	local mine = toastToken
	toast.Text = message
	toast.TextTransparency = 0
	toast.TextStrokeTransparency = 0.3
	task.delay(2.5, function()
		if mine == toastToken then
			TweenService:Create(toast, TweenInfo.new(0.6), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

local function confetti()
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return
	end
	local emitter = Instance.new("ParticleEmitter")
	emitter.Rate = 0
	emitter.Lifetime = NumberRange.new(1.5, 2.5)
	emitter.Speed = NumberRange.new(18, 30)
	emitter.SpreadAngle = Vector2.new(60, 60)
	emitter.Acceleration = Vector3.new(0, -30, 0)
	emitter.Size = NumberSequence.new(0.4)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-200, 200)
	emitter.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 90, 120)),
		ColorSequenceKeypoint.new(0.33, Color3.fromRGB(255, 220, 80)),
		ColorSequenceKeypoint.new(0.66, Color3.fromRGB(90, 200, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 255, 120)),
	})
	emitter.Parent = hrp
	emitter:Emit(120)
	task.delay(3, function()
		emitter:Destroy()
	end)
end

local function formatTime(seconds)
	return string.format("%d:%05.2f", math.floor(seconds / 60), seconds % 60)
end

local function coinCount()
	local c = stats:FindFirstChild("Coins")
	return c and c.Value or 0
end

local function refreshShop()
	shopCoins.Text = "You have 💰 " .. coinCount() .. " coins"
	local owned = {}
	local ok, decoded = pcall(function()
		return HttpService:JSONDecode(player:GetAttribute("OwnedSkins") or "{}")
	end)
	if ok and typeof(decoded) == "table" then
		owned = decoded
	end
	local wearing = player:GetAttribute("Skin") or "normal"
	for _, skin in ipairs(SKINS) do
		local buy = shopRows[skin.id]
		if wearing == skin.id then
			buy.Text = "Wearing ✅"
			buy.BackgroundColor3 = Color3.fromRGB(80, 200, 120)
		elseif owned[skin.id] or skin.price == 0 then
			buy.Text = "Wear"
			buy.BackgroundColor3 = Color3.fromRGB(80, 170, 240)
		else
			buy.Text = "💰 " .. skin.price
			buy.BackgroundColor3 = coinCount() >= skin.price and Color3.fromRGB(255, 160, 40) or Color3.fromRGB(170, 170, 180)
		end
	end
end

local function refreshStats()
	local stage = stats:FindFirstChild("Stage")
	local pets = stats:FindFirstChild("Pets")
	if stage then
		stageLabel.Text = stage.Value >= TOTAL and "🏆 Finish" or ("Stage " .. stage.Value)
	end
	if pets then
		petsLabel.Text = "🐾 " .. pets.Value .. "/" .. PET_COUNT
	end
	coinsLabel.Text = "💰 " .. coinCount()
	if shop.Visible then
		refreshShop()
	end
end

for _, child in ipairs(stats:GetChildren()) do
	if child:IsA("ValueBase") then
		child.Changed:Connect(refreshStats)
	end
end
stats.ChildAdded:Connect(function(child)
	if child:IsA("ValueBase") then
		child.Changed:Connect(refreshStats)
	end
	refreshStats()
end)
refreshStats()
player:GetAttributeChangedSignal("Skin"):Connect(refreshShop)
player:GetAttributeChangedSignal("OwnedSkins"):Connect(refreshShop)

local function refreshHard()
	hardButton.Visible = player:GetAttribute("HardUnlocked") == true
	local hard = player:GetAttribute("Hard") == true
	hardButton.Text = hard and "💀 Hard: ON" or "💀 Hard: OFF"
	hardButton.BackgroundColor3 = hard and Color3.fromRGB(200, 50, 60) or Color3.fromRGB(70, 70, 80)
end
player:GetAttributeChangedSignal("HardUnlocked"):Connect(refreshHard)
player:GetAttributeChangedSignal("Hard"):Connect(refreshHard)
refreshHard()

hardButton.MouseButton1Click:Connect(function()
	play("click")
	remote:FireServer("hardMode", player:GetAttribute("Hard") ~= true)
end)

shopButton.MouseButton1Click:Connect(function()
	play("click")
	shop.Visible = not shop.Visible
	if shop.Visible then
		refreshShop()
	end
end)
shopClose.MouseButton1Click:Connect(function()
	play("click")
	shop.Visible = false
end)

muteButton.MouseButton1Click:Connect(function()
	muted = not muted
	muteButton.Text = muted and "🔇 Muted" or "🔊 Sound"
	if music then
		music.Volume = muted and 0 or 0.25
	end
end)

-- naming: only the newest rescued pet waits for a name
local namingIndex = nil
local finishWaiting = false -- the finish panel waits until the name box is closed

local function closeNamer()
	namer.Visible = false
	namingIndex = nil
	if finishWaiting then
		finishWaiting = false
		-- wait a moment, so the click that closed the name box can't also press "Play again"
		task.delay(0.6, function()
			panel.Visible = true
		end)
	end
end

local function askForName(index, petName, emoji)
	namingIndex = index
	namerTitle.Text = "Name your " .. petName .. "! " .. emoji
	nameBox.Text = ""
	namer.Visible = true
end

nameBox:GetPropertyChangedSignal("Text"):Connect(function()
	if utf8.len(nameBox.Text) and utf8.len(nameBox.Text) > NAME_LIMIT then
		nameBox.Text = string.sub(nameBox.Text, 1, utf8.offset(nameBox.Text, NAME_LIMIT + 1) - 1)
	end
end)

local function sendName()
	local name = nameBox.Text
	if namingIndex and string.match(name, "%S") then
		remote:FireServer("namePet", namingIndex, name)
	end
	nameBox:ReleaseFocus()
	closeNamer()
end

nameSave.MouseButton1Click:Connect(function()
	play("click")
	sendName()
end)
nameBox.FocusLost:Connect(function(enterPressed)
	if enterPressed then
		sendName()
	end
end)
nameSkip.MouseButton1Click:Connect(function()
	play("click")
	closeNamer()
end)

---------------------------------------------------------------------------------------------
-- Coins: spin them, and hide the ones you already picked up this run
---------------------------------------------------------------------------------------------
local coinParts = {} -- [coin id] = part
local coinBase = {} -- [part] = centre position

local function addCoin(d)
	if d:IsA("BasePart") and d.Name == "Coin" and d:GetAttribute("CoinId") then
		coinParts[d:GetAttribute("CoinId")] = d
		coinBase[d] = d.Position
	end
end
for _, d in ipairs(course:GetDescendants()) do
	addCoin(d)
end
course.DescendantAdded:Connect(addCoin)

---------------------------------------------------------------------------------------------
-- Messages from the server
---------------------------------------------------------------------------------------------
local frozenTime = nil -- shows the final time after finishing

remote.OnClientEvent:Connect(function(kind, a, b, c, d)
	if kind == "start" then
		frozenTime = nil
		showToast(a and "💀 Hard Mode run! Go go go!" or "Go go go! Rescue all the pets! 🐾")
	elseif kind == "rescued" then
		showToast("You rescued the " .. a .. "! " .. b)
		play("rescue")
		confetti()
		if c then
			askForName(c, a, b)
		end
		if d then
			-- this pet gives you a power: tell the player after the rescue message
			task.delay(2.8, function()
				showToast(d)
			end)
		end
	elseif kind == "checkpoint" then
		showToast("Checkpoint " .. a .. " ✅")
		play("checkpoint")
	elseif kind == "finish" then
		-- show the server's official time, so the timer matches the panel
		frozenTime = nil
		if a then
			timerLabel.Text = "⏱ " .. a
		end
		play("finish")
		confetti()
		panelInfo.Text = (a and ("Your time: " .. a .. "   Best: " .. b)) or ("Best time: " .. b)
		if c then
			panelInfo.Text = "💀 " .. panelInfo.Text
		end
		if d then
			task.delay(3, function()
				showToast("💀 Hard Mode unlocked! Find the button on the left.")
			end)
		end
		if namer.Visible then
			finishWaiting = true -- show it after the Golden Puppy gets its name
		else
			panel.Visible = true
		end
	elseif kind == "coin" then
		local part = coinParts[a]
		if part then
			part.LocalTransparencyModifier = 1
		end
		play("coin")
	elseif kind == "coinsReset" then
		for _, part in pairs(coinParts) do
			part.LocalTransparencyModifier = 0
		end
	elseif kind == "daily" then
		showToast("🎁 Daily reward, day " .. a .. ": +" .. b .. " coins!")
		play("buy")
	elseif kind == "bought" then
		showToast("You bought " .. a .. "! 🎉")
		play("buy")
	elseif kind == "toast" then
		showToast(a)
	end
end)

playAgain.MouseButton1Click:Connect(function()
	play("click")
	panel.Visible = false
	frozenTime = nil
	timerLabel.Text = "⏱ 0:00.00"
	remote:FireServer("restart")
end)

RunService.RenderStepped:Connect(function()
	local t = os.clock()

	local start = player:GetAttribute("RunStart")
	if start then
		local elapsed = workspace:GetServerTimeNow() - start
		frozenTime = elapsed
		timerLabel.Text = "⏱ " .. formatTime(elapsed)
	elseif frozenTime then
		timerLabel.Text = "⏱ " .. formatTime(frozenTime)
	end

	-- spinning coins (only on this screen; the server's coins stay still)
	for part, base in pairs(coinBase) do
		if part.LocalTransparencyModifier < 1 then
			part.CFrame = CFrame.new(base) * CFrame.Angles(0, t * 2.5, 0)
		end
	end

	-- rainbow pets
	local pets = workspace:FindFirstChild("Pets")
	if pets then
		for i, model in ipairs(pets:GetChildren()) do
			if model:GetAttribute("Rainbow") then
				for k, p in ipairs(model:GetChildren()) do
					if p:IsA("BasePart") and p.Name ~= "Dark" then
						p.Color = Color3.fromHSV((t * 0.25 + i * 0.12 + k * 0.03) % 1, 0.6, 1)
					end
				end
			end
		end
	end
end)

---------------------------------------------------------------------------------------------
-- Zones: low gravity in the Moon zone, darkness and a torch in the Dark cave
---------------------------------------------------------------------------------------------
local zones = {}
local function addZone(d)
	if d:IsA("BasePart") and d:GetAttribute("Zone") then
		table.insert(zones, d)
	end
end
for _, d in ipairs(course:GetDescendants()) do
	addZone(d)
end
course.DescendantAdded:Connect(addZone)

local function inside(part, position)
	local p = part.CFrame:PointToObjectSpace(position)
	local half = part.Size / 2
	return math.abs(p.X) <= half.X and math.abs(p.Y) <= half.Y and math.abs(p.Z) <= half.Z
end

local MOON_LIFT = 0.65 -- the Moon zone takes away this much of gravity
local moonForce = nil
local torch = nil
local darkNow = false
local savedLight = nil

local function setDark(on)
	if on == darkNow then
		return
	end
	darkNow = on
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if on then
		savedLight = {
			Brightness = Lighting.Brightness,
			ClockTime = Lighting.ClockTime,
			Ambient = Lighting.Ambient,
			OutdoorAmbient = Lighting.OutdoorAmbient,
			ExposureCompensation = Lighting.ExposureCompensation,
			atmosphere = atmosphere and { Density = atmosphere.Density, Color = atmosphere.Color, Decay = atmosphere.Decay } or nil,
		}
		local info = TweenInfo.new(0.8)
		TweenService:Create(Lighting, info, {
			Brightness = 0,
			ClockTime = 0,
			Ambient = Color3.fromRGB(20, 15, 35),
			OutdoorAmbient = Color3.fromRGB(20, 15, 35),
			ExposureCompensation = -1,
		}):Play()
		if atmosphere then
			TweenService:Create(atmosphere, info, { Density = 0.6, Color = Color3.fromRGB(10, 8, 20), Decay = Color3.fromRGB(10, 8, 20) }):Play()
		end
	elseif savedLight then
		local info = TweenInfo.new(0.8)
		TweenService:Create(Lighting, info, {
			Brightness = savedLight.Brightness,
			ClockTime = savedLight.ClockTime,
			Ambient = savedLight.Ambient,
			OutdoorAmbient = savedLight.OutdoorAmbient,
			ExposureCompensation = savedLight.ExposureCompensation,
		}):Play()
		if atmosphere and savedLight.atmosphere then
			TweenService:Create(atmosphere, info, savedLight.atmosphere):Play()
		end
	end
end

RunService.Heartbeat:Connect(function()
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local inMoon, inDark = false, false
	if hrp then
		for _, z in ipairs(zones) do
			if inside(z, hrp.Position) then
				local kind = z:GetAttribute("Zone")
				inMoon = inMoon or kind == "moon"
				inDark = inDark or kind == "dark"
			end
		end
	end

	-- low gravity: push up on the character with part of its weight
	if hrp and inMoon then
		if not moonForce or moonForce.Parent ~= hrp then
			local attachment = Instance.new("Attachment")
			attachment.Name = "MoonAttachment"
			attachment.Parent = hrp
			moonForce = Instance.new("VectorForce")
			moonForce.Name = "MoonGravity"
			moonForce.Attachment0 = attachment
			moonForce.RelativeTo = Enum.ActuatorRelativeTo.World
			moonForce.ApplyAtCenterOfMass = true
			moonForce.Parent = hrp
		end
		moonForce.Force = Vector3.new(0, hrp.AssemblyMass * workspace.Gravity * MOON_LIFT, 0)
		moonForce.Enabled = true
	elseif moonForce then
		moonForce.Enabled = false
	end

	-- dark cave: dim the world and switch on a torch
	setDark(hrp ~= nil and inDark)
	if hrp and inDark then
		if not torch or torch.Parent ~= hrp then
			torch = Instance.new("PointLight")
			torch.Name = "Torch"
			torch.Range = 22
			torch.Brightness = 5
			torch.Color = Color3.fromRGB(255, 220, 160)
			torch.Shadows = true
			torch.Parent = hrp
		end
		torch.Enabled = true
	elseif torch then
		torch.Enabled = false
	end
end)

---------------------------------------------------------------------------------------------
-- Golden Puppy power: jump again while in the air
---------------------------------------------------------------------------------------------
local usedDoubleJump = false
local lastJumpRequest = 0

local function petCount()
	local pets = stats:FindFirstChild("Pets")
	return pets and pets.Value or 0
end

UserInputService.JumpRequest:Connect(function()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or not hrp or petCount() < DOUBLE_JUMP_PET then
		return
	end
	if os.clock() - lastJumpRequest < 0.2 then
		return -- one key press fires this more than once
	end
	lastJumpRequest = os.clock()
	if hum:GetState() == Enum.HumanoidStateType.Freefall and not usedDoubleJump then
		usedDoubleJump = true
		local v = hrp.AssemblyLinearVelocity
		hrp.AssemblyLinearVelocity = Vector3.new(v.X, 50, v.Z)
		play("boing")
	end
end)

local function watchLanding(char)
	local hum = char:WaitForChild("Humanoid")
	usedDoubleJump = false
	hum.StateChanged:Connect(function(_, new)
		if new == Enum.HumanoidStateType.Landed or new == Enum.HumanoidStateType.Running then
			usedDoubleJump = false
		end
	end)
end
if player.Character then
	task.spawn(watchLanding, player.Character)
end
player.CharacterAdded:Connect(watchLanding)

---------------------------------------------------------------------------------------------
-- Jump pads: the player's own computer controls its character, so the launch happens here
---------------------------------------------------------------------------------------------
local lastLaunch = 0

local function hookJumpPad(part)
	part.Touched:Connect(function(hit)
		local char = player.Character
		if not char or not hit:IsDescendantOf(char) then
			return
		end
		if os.clock() - lastLaunch < 0.6 then
			return
		end
		local hrp = char:FindFirstChild("HumanoidRootPart")
		local velocity = part:GetAttribute("JumpPad")
		if hrp and typeof(velocity) == "Vector3" then
			lastLaunch = os.clock()
			hrp.AssemblyLinearVelocity = velocity
			play("boing")
		end
	end)
end

for _, d in ipairs(course:GetDescendants()) do
	if d:IsA("BasePart") and d:GetAttribute("JumpPad") then
		hookJumpPad(d)
	end
end
course.DescendantAdded:Connect(function(d)
	if d:IsA("BasePart") and d:GetAttribute("JumpPad") then
		hookJumpPad(d)
	end
end)
