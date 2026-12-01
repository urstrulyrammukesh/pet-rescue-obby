-- Pet Rescue Obby: player script
-- Shows the HUD (stage, pets, timer), pop-up messages and confetti, the "Play again"
-- button, and makes jump pads launch your character.
-- Goes in StarterPlayer > StarterPlayerScripts (the place file already has it there).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("ObbyEvent")
local course = workspace:WaitForChild("Course")
local stats = player:WaitForChild("leaderstats")

local TOTAL = course:GetAttribute("TotalStages") or 9
local PET_COUNT = course:GetAttribute("PetCount") or 8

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

local bar = Instance.new("Frame")
bar.AnchorPoint = Vector2.new(0.5, 0)
bar.Position = UDim2.new(0.5, 0, 0, 8)
bar.Size = UDim2.fromOffset(440, 54)
bar.BackgroundColor3 = Color3.fromRGB(40, 30, 70)
bar.BackgroundTransparency = 0.15
bar.Parent = gui
corner(bar, 16)

local stageLabel = text(bar, { Position = UDim2.fromScale(0.03, 0.15), Size = UDim2.fromScale(0.3, 0.7), Text = "Stage 1" })
local petsLabel = text(bar, { Position = UDim2.fromScale(0.35, 0.15), Size = UDim2.fromScale(0.3, 0.7), Text = "🐾 0/" .. PET_COUNT })
local timerLabel = text(bar, { Position = UDim2.fromScale(0.67, 0.15), Size = UDim2.fromScale(0.3, 0.7), Text = "⏱ 0:00.00" })

local toast = text(gui, {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 74),
	Size = UDim2.fromOffset(520, 56),
	Text = "",
	TextTransparency = 1,
	TextStrokeTransparency = 1,
	TextColor3 = Color3.fromRGB(255, 230, 120),
})

local panel = Instance.new("Frame")
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromOffset(380, 230)
panel.BackgroundColor3 = Color3.fromRGB(255, 245, 230)
panel.Visible = false
panel.Parent = gui
corner(panel, 20)

local panelTitle = text(panel, {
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

local playAgain = Instance.new("TextButton")
playAgain.AnchorPoint = Vector2.new(0.5, 0)
playAgain.Position = UDim2.fromScale(0.5, 0.66)
playAgain.Size = UDim2.fromScale(0.6, 0.24)
playAgain.BackgroundColor3 = Color3.fromRGB(80, 200, 120)
playAgain.Font = Enum.Font.FredokaOne
playAgain.TextScaled = true
playAgain.TextColor3 = Color3.new(1, 1, 1)
playAgain.Text = "Play again"
playAgain.Parent = panel
corner(playAgain, 14)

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

local function refreshStats()
	local stage = stats:FindFirstChild("Stage")
	local pets = stats:FindFirstChild("Pets")
	if stage then
		stageLabel.Text = stage.Value >= TOTAL and "🏆 Finish" or ("Stage " .. stage.Value)
	end
	if pets then
		petsLabel.Text = "🐾 " .. pets.Value .. "/" .. PET_COUNT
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

---------------------------------------------------------------------------------------------
-- Messages from the server
---------------------------------------------------------------------------------------------
local frozenTime = nil -- shows the final time after finishing

remote.OnClientEvent:Connect(function(kind, a, b)
	if kind == "start" then
		frozenTime = nil
		showToast("Go go go! Rescue all the pets! 🐾")
	elseif kind == "rescued" then
		showToast("You rescued the " .. a .. "! " .. b)
		confetti()
	elseif kind == "checkpoint" then
		showToast("Checkpoint " .. a .. " ✅")
	elseif kind == "finish" then
		-- show the server's official time, so the timer matches the panel
		frozenTime = nil
		if a then
			timerLabel.Text = "⏱ " .. a
		end
		confetti()
		panelInfo.Text = (a and ("Your time: " .. a .. "   Best: " .. b)) or ("Best time: " .. b)
		panel.Visible = true
	end
end)

playAgain.MouseButton1Click:Connect(function()
	panel.Visible = false
	frozenTime = nil
	timerLabel.Text = "⏱ 0:00.00"
	remote:FireServer("restart")
end)

RunService.RenderStepped:Connect(function()
	local start = player:GetAttribute("RunStart")
	if start then
		local elapsed = workspace:GetServerTimeNow() - start
		frozenTime = elapsed
		timerLabel.Text = "⏱ " .. formatTime(elapsed)
	elseif frozenTime then
		timerLabel.Text = "⏱ " .. formatTime(frozenTime)
	end
end)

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
