--its fe only on just a baseplate btw and visual on other games, i used my other script "eat npc" and also lwk got some resources from the orignal Grab knife v3 

local env = getgenv()
if env.DuaKNoKnifeLoaded then return end
env.DuaKNoKnifeLoaded = true

task.spawn(function()
	local StarterGui = game:GetService("StarterGui")
	local icon = ""
	pcall(function()
		local id = game:GetService("Players"):GetUserIdFromNameAsync("DuaKNo")
		icon = "rbxthumb://type=AvatarHeadShot&id=" .. id .. "&w=150&h=150"
	end)
	for _, note in {
		{ Title = "Grab Knife", Text = "By DuaKNo", Icon = icon, Duration = 4 },
		{ Title = "Follow on Instagram", Text = "me_duakno", Icon = icon, Duration = 4 },
		{ Title = "Join our Discord server", Text = "discord.gg/empgqd5qpq", Duration = 4 },
	} do
		pcall(StarterGui.SetCore, StarterGui, "SendNotification", note)
	end
end)

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Actions = game:GetService("ContextActionService")
local TweenService = game:GetService("TweenService")
local player = Players.LocalPlayer
local lp = player

local RANGE, THROW_SPEED = 7, 120
local KNIFE_ID, BLOOD_ID = 117453812666093, 18851149506
local KNIFE_REL = CFrame.new(0.000,-1.000,-1.095,-1.000,0.000,0.000,0.000,1.000,0.000,0.000,0.000,-1.000) -- on the right arm
local BLOOD_REL = CFrame.new(0.000,-1.000,-0.605,0.996,0.087,-0.000,-0.000,-0.000,1.000,0.087,-0.996,-0.000)
local BLOOD_ROTATION = BLOOD_REL.Rotation 
local BLOOD_LIFT = 0.1 

local OFFSET_SIDE = 0
local OFFSET_FRONT = 2.5
local OFFSET_TURN = 180
local LENGTH = 4
local DOWN_TIME = 5
local BLOOD_TIME = 8
local LIMB_LENGTH = 2.4
local LIMB_STRETCH = 1.7
local STRING_COLOR = Color3.fromRGB(150, 0, 0)
local WALK_SPEED = 7
local JUMP_POWER = 50
local FLEE_SPEED = 14
local FLEE_TIME = 8
local IDLE_TIME = 6
local PANIC_TIME = 1.3
local QUIET_TIME = 20
local CATCH_DISTANCE = 4.5
local SPARE_DISTANCE = 12
local EMOTES = { "laugh", "laugh", "laugh", "laugh", "laugh", "wave", "dance", "dance2", "dance3" }
local VISIT_EMOTES = { "laugh", "laugh", "laugh", "wave", "wave", "cheer" }
local BEG_LINES = { "please don't!", "I beg you, spare me!", "not me, please!", "I'll do anything!", "please... I want to live!" }
local VISIT_RANGE = 35
local SIGHT_RANGE = 45
local FLEE_RANGE = 12
local LOOK_RANGE = 30
local WANDER_RANGE = 30
local FOLLOW_SPEED = 16
local CATCH_UP_RANGE = 150
local LIMB_KEYS = { ["Right Arm"] = "rs", ["Left Arm"] = "ls", ["Right Leg"] = "rh", ["Left Leg"] = "lh" }
local DOWN_DEPTH = 25
local RISE_TIME = 0.6


local hatNPCs = {}
local originalCollide = setmetatable({}, { __mode = "k" })
local connections = {}
local running, busyFetching = true, false
local hatKnife, knifeRoot, myTool, flying
local bloodHats = {}

local JOINTS = {
	root = "RootJoint", neck = "Neck",
	rs = "Right Shoulder", ls = "Left Shoulder",
	rh = "Right Hip", lh = "Left Hip",
}

local function getMotors(model)
	local byName, out = {}, {}
	for _, d in ipairs(model:GetDescendants()) do
		local holder = d:FindFirstAncestorOfClass("Model")
		local oldBody = holder ~= model and holder ~= nil and holder:FindFirstChildOfClass("Humanoid") ~= nil
		if d:IsA("Motor6D") and d.Part1 and not oldBody then byName[d.Name] = d end
	end
	for key, name in pairs(JOINTS) do out[key] = byName[name] end
	return out
end

local states = {} 

-- when u like cut the npc leg he is gonna jump to walk
local function legsLost(npc)
	local st = states[npc]
	if not st then return 0 end
	local count = 0
	for part in pairs(st.lost or {}) do
		if string.find(part.Name, "Leg") or string.find(part.Name, "Foot") then count += 1 end
	end
	for part in pairs(st.limp) do
		if string.find(part.Name, "Leg") or string.find(part.Name, "Foot") then count += 1 end
	end
	return math.min(count, 2)
end

local function frontOfMe(side)
	local char = lp.Character
	local mine = char and char:FindFirstChild("HumanoidRootPart")
	if not mine then return nil end
	local flat = Vector3.new(mine.CFrame.LookVector.X, 0, mine.CFrame.LookVector.Z)
	local look = flat.Magnitude > 0.01 and flat.Unit or Vector3.zAxis
	local position = mine.Position + look * 7 + look:Cross(Vector3.yAxis) * (side or 0)
	return CFrame.lookAt(position, position - look)
end

-- this is the part that when a npc sees another npc or whatever gettting killed its gonna run away
local function scareWitnesses(victim)
	local char = lp.Character
	local mine = char and char:FindFirstChild("HumanoidRootPart")
	if not mine then return end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	params.FilterDescendantsInstances = { char, victim }
	local taken = hatNPCs[victim]
	if taken then taken.beg, taken.air, taken.emote, taken.show, taken.visit = false, false, nil, nil, nil end
	for model, rec in pairs(hatNPCs) do
		if model ~= victim and rec.root and not rec.eaten then
			local offset = mine.Position - rec.root.Position
			if offset.Magnitude < SIGHT_RANGE and not workspace:Raycast(rec.root.Position, offset, params) then
				local now = os.clock()
				rec.beg = false
				rec.panicUntil = now + PANIC_TIME
				rec.fleeUntil = rec.panicUntil + FLEE_TIME
				rec.quietUntil = now + QUIET_TIME
			end
		end
	end
end


-- network ownership + SimulationRadius, to make the hats not fall btw change the math.huge to a number 
table.insert(connections, RunService.Heartbeat:Connect(function()
	pcall(function() settings().Physics.AllowSleep = false end)
	pcall(function() sethiddenproperty(lp, "SimulationRadius", math.huge) end)
	pcall(function() sethiddenproperty(lp, "MaximumSimulationRadius", math.huge) end)
end))

local setHidden = sethiddenproperty or set_hidden_property

local function runReanimator()
-- reanimator if it dosent work try Method = 0 or 2 in the settings idk

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")

local Brand = {
	Title = "Reanimator",
	Link = "discord.gg/empgqd5qpq",
	Owner = "DuaKNo",
	Text = "By DuaKNo/fixed by Scriptblabla",
	Duration = 4,
}

local function announce()
	local userId = 0
	pcall(function()
		userId = Players:GetUserIdFromNameAsync(Brand.Owner)
	end)

	local iconUrl = ""
	if userId ~= 0 then
		iconUrl = string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", userId)
	end

	local copyHandler = Instance.new("BindableFunction")
	copyHandler.OnInvoke = function(answer)
		if answer == "Copy link" and setclipboard then
			pcall(setclipboard, Brand.Link)
		end
	end

	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = Brand.Title,
			Text = Brand.Text,
			Icon = iconUrl,
			Duration = Brand.Duration,
			Button1 = "Copy link",
			Callback = copyHandler,
		})
	end)
end

task.spawn(announce)

local NET_INTERVAL = 1

local function startAutoNet()
	local env = (getgenv and getgenv()) or _G
	if env.AutoNetStop then
		env.AutoNetStop()
	end

	local running = true
	env.AutoNetStop = function()
		running = false
	end

	local storage = game:GetService("ReplicatedStorage")

	task.spawn(function()
		while running do
			-- sometimes its a RemoteFunction
			local remote = storage:FindFirstChild("01_server")
			if remote and remote:IsA("RemoteFunction") then
				task.spawn(pcall, remote.InvokeServer, remote, "cmd", "-net")
			elseif remote and remote:IsA("RemoteEvent") then
				pcall(remote.FireServer, remote, "cmd", "-net")
			end

			local nextSend = os.clock() + NET_INTERVAL
			while running and os.clock() < nextSend do
				task.wait(0.5)
			end
		end
	end)
end

startAutoNet()


local runOk, runErr = pcall(function()

local Settings = {
	NoclipEverything = false,
	MaxSimRadius = false,
	StripRagdoll = true,
	UseAnimateScript = true,
	MuteCharScripts = true,
	HatCollisions = false,
	LimbPhysicsState = true,
	CarryTools = false,
	HideHealthBar = true,
	RemoveOldHumanoid = false,
	RemoveOldHead = false,
	RespawnDelay = math.max(Players.RespawnTime, 1) + 0.5,
	Method = 3,
}

local player = Players.LocalPlayer
local stepSignal = RunService.Stepped
local beatSignal = RunService.Heartbeat
local frameSignal = RunService.RenderStepped
local zeroVector = Vector3.zero
local huge = math.huge

local char = player.Character
if not char then
	local waited = 0
	while not player.Character and waited < 10 do
		task.wait(0.25)
		waited += 0.25
	end
	char = player.Character
end
if char and not char:FindFirstChildOfClass("Humanoid") then
	char:WaitForChild("Humanoid", 5)
end

if not (char and char.Parent) then
	return
end


do
	local waited = 0
	while waited < 10 do
		local loaded = true
		pcall(function()
			loaded = player:HasAppearanceLoaded()
		end)
		if loaded then
			break
		end
		task.wait(0.25)
		waited += 0.25
	end
	if char and char.Parent then
		for _, acc in pairs(char:GetChildren()) do
			if acc:IsA("Accessory") then
				acc:WaitForChild("Handle", 5)
			end
		end
	end
	if not (char and char.Parent) then
		char = player.Character
	end
	if not (char and char.Parent) then
		return
	end
end

char.Destroying:Connect(function()
	char = nil
end)

local function findChildOf(parent, childName, className)
	if typeof(parent) ~= "Instance" then
		return nil
	end
	for _, child in pairs(parent:GetChildren()) do
		if child.Name == childName and child:IsA(className) then
			return child
		end
	end
	return nil
end

local XZ, UP = Vector3.new(8, 0, 8), Vector3.new(0.1, 25.1, 0.1)

local function defaultNetless(velocity)
	return velocity.Magnitude < 0.1 and UP or velocity * XZ + UP
end

local netlessFn = defaultNetless
if type(getNetlessVelocity) == "function" then
	netlessFn = getNetlessVelocity
end

local lost -- a part u dont own anymore

local function bindParts(source, target)
	source.CustomPhysicalProperties = PhysicalProperties.new(0, 0, 0, 0, 0)

	local isHat = source.Parent and source.Parent:IsA("Accessory")
	local isRoot = source.Name == "HumanoidRootPart"
	local lastPos = target.Position
	local wobble = math.rad(0.05)
	local links = {}

	local function stop()
		if lost == source then lost = nil end
		for _, link in links do
			link:Disconnect()
		end
	end

	table.insert(links, stepSignal:Connect(function()
		source.AssemblyAngularVelocity = isHat and zeroVector or target.AssemblyAngularVelocity
	end))

	table.insert(links, beatSignal:Connect(function(dt)
		if not (source.Parent and target.Parent) then return stop() end
		if source.Anchored then return end

		-- only move it if its acutally urs, or u just see it go back on ur screen
		if source.ReceiveAge ~= 0 then
			if source.AssemblyLinearVelocity.Magnitude < 45 then lost = source end
			return
		end
		if lost == source then lost = nil end

		local goal = target.CFrame
		local speed = (goal.Position - lastPos) / dt
		lastPos = goal.Position
		source.AssemblyLinearVelocity = netlessFn(speed)

		if isRoot and lost and lost.Parent then
			goal = lost.CFrame -- go grab it back
		elseif speed.Magnitude < 1 then
			wobble = -wobble -- tiny shake so it dosent fall 
			goal *= CFrame.Angles(0, 0, wobble)
		end

		local floor = Workspace.FallenPartsDestroyHeight + 0.1
		if goal.Y < floor then
			goal += Vector3.new(0, floor - goal.Y, 0)
		end
		source.CFrame = goal
	end))

	source.Destroying:Connect(stop)
end

local function requestRespawn()
	local camFrame = Workspace.CurrentCamera.CFrame
	local current = player.Character
	player.Character = nil
	player.Character = current
	local link = nil
	link = Workspace.CurrentCamera.Changed:Connect(function(property)
		if property ~= "Parent" and property ~= "CFrame" then
			return
		end
		Workspace.CurrentCamera.CFrame = camFrame
		link:Disconnect()
	end)
end

local method = Settings.Method
local removeHumanoid = method == 4 or method == 5
local snapJoints = method == 0 or method == 4
local blockRespawn = method == 0 or method == 2 or method == 3

local hatCollide = Settings.HatCollisions and method == 0
local carryTools = Settings.CarryTools and findChildOf(player, "Backpack", "Backpack")
local useAnimate = Settings.UseAnimateScript
local loadDelay = Settings.RespawnDelay

local env = getfenv()
local setHidden = env.sethiddenproperty or env.set_hidden_property or env.set_hidden_prop or env.sethiddenprop
local setSimRadius = env.setsimulationradius or env.set_simulation_radius or env.set_sim_radius or env.setsimradius or env.set_simulation_rad or env.setsimulationrad
local isOwner = env.isnetworkowner

local SIM_RADIUS = 1000000000 --again another ownership thingy cuz reanimator and the script was separated before and im not changing

local function applySimulation()
	if setHidden then
		pcall(setHidden, player, "SimulationRadius", SIM_RADIUS)
		pcall(setHidden, player, "MaximumSimulationRadius", SIM_RADIUS)
	elseif setSimRadius then
		pcall(setSimRadius, SIM_RADIUS)
	end
end

local function keepSimulationRadius()
	if not (setHidden or setSimRadius) then
		return
	end
	applySimulation()
	local stepLink = nil
	local beatLink = nil
	local function tick()
		if char then
			applySimulation()
		else
			stepLink:Disconnect()
			beatLink:Disconnect()
		end
	end
	stepLink = stepSignal:Connect(tick)
	beatLink = beatSignal:Connect(tick)
end

keepSimulationRadius()

local ragdollStripper = Settings.StripRagdoll and function(inst)
	if inst:IsA("HingeConstraint") or inst:IsA("BallSocketConstraint") then
		inst.Parent = nil
	end
end

if ragdollStripper then
	for _, inst in pairs(char:GetDescendants()) do
		ragdollStripper(inst)
	end
	char.DescendantAdded:Connect(ragdollStripper)
end

if blockRespawn then
	requestRespawn()
end

if method == 0 then
	task.wait(loadDelay)
	if not char then
		return
	end
end

if Settings.MuteCharScripts then
	for _, child in pairs(char:GetChildren()) do
		if child:IsA("LocalScript") then
			child.Disabled = true
		end
	end
elseif useAnimate then
	local animateScript = findChildOf(char, "Animate", "LocalScript")
	if animateScript and not animateScript.Disabled then
		animateScript.Disabled = true
	else
		useAnimate = false
	end
end

if carryTools then
	for _, item in pairs(carryTools:GetChildren()) do
		if item:IsA("Tool") then
			item.Parent = char
		end
	end
end

pcall(function()
	settings().Physics.AllowSleep = false
	settings().Physics.PhysicsEnvironmentalThrottle = Enum.EnviromentalPhysicsThrottle.Disabled
end)

local existingScripts = {}
for _, inst in pairs(char:GetDescendants()) do
	if inst.ClassName == "Script" then
		table.insert(existingScripts, inst)
	end
end

local markerNames = {}
for index, inst in pairs(char:GetDescendants()) do
	if inst:IsA("BasePart") then
		local candidate = tostring(index)
		local taken = true
		while taken do
			taken = false
			for _, old in pairs(existingScripts) do
				if old.Name == candidate then
					taken = true
				end
			end
			if taken then
				candidate = candidate .. "_"
			end
		end
		table.insert(markerNames, candidate)
		Instance.new("Script", inst).Name = candidate
	end
end

char.Archivable = true
local realHumanoid = char:FindFirstChildOfClass("Humanoid")
if realHumanoid then
	for _, track in pairs(realHumanoid:GetPlayingAnimationTracks()) do
		track:Stop()
	end
end
local copy = char:Clone()
copy.Name = player.Name
if realHumanoid and Settings.LimbPhysicsState then
	realHumanoid:ChangeState(Enum.HumanoidStateType.Physics)
	if removeHumanoid then
		task.wait(1.6)
	end
end
if realHumanoid and realHumanoid.Parent and removeHumanoid then
	realHumanoid:Destroy()
end

if not char then
	return
end

local headPart = findChildOf(char, "Head", "BasePart")
local torsoPart = findChildOf(char, "Torso", "BasePart") or findChildOf(char, "UpperTorso", "BasePart")
local rootPart = findChildOf(char, "HumanoidRootPart", "BasePart")

if hatCollide and char:FindFirstChildOfClass("Accessory") then
	local anchorItem = char:FindFirstChildOfClass("BodyColors") or findChildOf(char, "Health", "Script")
	if not (torsoPart and rootPart and anchorItem) then
		return
	end
	torsoPart:Destroy()
	rootPart:Destroy()
	if setHidden then
		for _, child in pairs(char:GetChildren()) do
			if child:IsA("Accessory") then
				setHidden(child, "BackendAccoutrementState", 0)
			end
		end
	end
	anchorItem:Destroy()
end

for _, inst in pairs(copy:GetDescendants()) do
	if inst:IsA("BasePart") then
		inst.Transparency = 1
		inst.Anchored = false
	end
end

local holder = Instance.new("Model", char)
holder.Name = holder.ClassName

holder.Destroying:Connect(function()
	holder = nil
end)

local function isHatJoint(joint)
	local handle = joint.Parent
	return handle ~= nil
		and handle:IsA("BasePart")
		and handle.Parent ~= nil
		and handle.Parent:IsA("Accessory")
end

local function waitForHatOwnership(timeout)
	if not isOwner then
		task.wait(1.5)
		return
	end
	local started = os.clock()
	while holder and os.clock() - started < timeout do
		local ready = true
		for _, acc in pairs(holder:GetChildren()) do
			if acc:IsA("Accessory") then
				local handle = acc:FindFirstChild("Handle")
				if handle and handle:IsA("BasePart") then
					local ok, owned = pcall(isOwner, handle)
					if ok and not owned then
						ready = false
						break
					end
				end
			end
		end
		if ready then
			return
		end
		task.wait(0.1)
	end
end

local function breakJointsKeepHats()
	if not holder then
		return
	end
	for _, inst in pairs(holder:GetDescendants()) do
		if inst:IsA("JointInstance") and not isHatJoint(inst) then
			inst:Destroy()
		end
	end
end


local function hideOldHealthBar()
	if not holder then
		return
	end

	for _, acc in pairs(holder:GetChildren()) do
		if acc:IsA("Accessory") then
			local handle = acc:FindFirstChild("Handle")
			if handle then
				for _, inst in pairs(handle:GetChildren()) do
					if inst:IsA("JointInstance") then
						inst:Destroy()
					end
				end
				handle.CanCollide = false
			end
		end
	end
	task.wait()

	if Settings.RemoveOldHead then
		local oldHead = findChildOf(holder, "Head", "BasePart")
		if oldHead then
			for _, att in pairs(oldHead:GetChildren()) do
				if att:IsA("JointInstance") then
					att:Destroy()
				end
			end
			oldHead:Destroy()
		end
	end

	if Settings.RemoveOldHumanoid then
		local old = holder:FindFirstChildOfClass("Humanoid")
		if old then
			old:Destroy()
		end
	end
end

for _, child in pairs(char:GetChildren()) do
	if child ~= holder then
		if carryTools and child:IsA("Tool") then
			for _, piece in pairs(child:GetDescendants()) do
				if piece and piece.Parent and piece:IsA("BasePart") then
					local hold = Instance.new("BodyVelocity", piece)
					hold.Velocity = zeroVector
					hold.MaxForce = Vector3.new(1000, 1000, 1000)
					hold.P = 1250
					hold.Name = "bv_" .. child.Name
				end
			end
		end
		child.Parent = holder
	end
end

if snapJoints then
	breakJointsKeepHats()
else
	if headPart and torsoPart then
		for _, joint in pairs(holder:GetDescendants()) do
			if joint:IsA("Weld") or joint:IsA("Snap") or joint:IsA("Glue") or joint:IsA("Motor") or joint:IsA("Motor6D") then
				local keep = false
				if joint.Part0 == torsoPart and joint.Part1 == headPart then
					keep = true
				end
				if joint.Part0 == headPart and joint.Part1 == torsoPart then
					keep = true
				end
				if isHatJoint(joint) then
					keep = true
				end
				if not keep then
					joint:Destroy()
				end
			end
		end
	end
	if method == 3 then
		task.spawn(function()
			task.wait(loadDelay)
			if holder then
				waitForHatOwnership(6)
			end
			if holder then
				holder:BreakJoints()
			end
			task.wait(0.5)
			hideOldHealthBar()
		end)
	end
end

copy.Parent = char
for _, child in pairs(copy:GetChildren()) do
	child.Parent = char
end
copy:Destroy()

local noclipTarget = (Settings.NoclipEverything and char) or holder
local noclipLink = nil
local function disableCollisions()
	if noclipTarget then
		for _, inst in pairs(noclipTarget:GetDescendants()) do
			if inst:IsA("BasePart") then
				inst.CanCollide = false
			end
		end
	else
		noclipLink:Disconnect()
	end
end
noclipLink = stepSignal:Connect(disableCollisions)
disableCollisions()

for _, marker in pairs(holder:GetDescendants()) do
	if marker.ClassName == "Script" and table.find(markerNames, marker.Name) then
		local sourcePart = marker.Parent
		if sourcePart:IsA("BasePart") then
			for _, otherMarker in pairs(char:GetDescendants()) do
				if otherMarker.ClassName == "Script" and otherMarker.Name == marker.Name and not otherMarker:IsDescendantOf(holder) then
					local targetPart = otherMarker.Parent
					if targetPart.ClassName == sourcePart.ClassName and targetPart.Name == sourcePart.Name then
						bindParts(sourcePart, targetPart)
						break
					end
				end
			end
		end
	end
end

if method ~= 3 then
	task.spawn(function()
		waitForHatOwnership(6)
		if holder then
			for _, inst in pairs(holder:GetDescendants()) do
				if inst:IsA("JointInstance") and isHatJoint(inst) then
					inst:Destroy()
				end
			end
		end
		task.wait(0.5)
		hideOldHealthBar()
	end)
end

for _, inst in pairs(char:GetDescendants()) do
	if inst and inst.Parent then
		if inst.ClassName == "Script" then
			if table.find(markerNames, inst.Name) then
				inst:Destroy()
			end
		elseif not inst:IsDescendantOf(holder) then
			if inst:IsA("Decal") then
				inst.Transparency = 1
			elseif inst:IsA("ForceField") then
				inst.Visible = false
			elseif inst:IsA("Sound") then
				inst.Playing = false
			elseif inst:IsA("BillboardGui") or inst:IsA("SurfaceGui") or inst:IsA("ParticleEmitter") or inst:IsA("Fire") or inst:IsA("Smoke") or inst:IsA("Sparkles") then
				inst.Enabled = false
			end
		end
	end
end

if useAnimate then
	local animateScript = findChildOf(char, "Animate", "LocalScript")
	if animateScript then
		animateScript.Disabled = false
	end
end

if carryTools then
	for _, child in pairs(char:GetChildren()) do
		if child:IsA("Tool") then
			child.Parent = carryTools
		end
	end
end

local fakeHumanoid = holder:FindFirstChildOfClass("Humanoid")
if fakeHumanoid then
	fakeHumanoid.Destroying:Connect(function()
		fakeHumanoid = nil
	end)
end

local mainHumanoid = char:FindFirstChildOfClass("Humanoid")
if mainHumanoid then
	mainHumanoid.Destroying:Connect(function()
		mainHumanoid = nil
	end)
end

if Settings.HideHealthBar and char then
	local function hideBar(humanoid)
		if not humanoid then
			return
		end
		local function force()
			pcall(function()
				humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
			end)
		end
		force()
		humanoid:GetPropertyChangedSignal("HealthDisplayType"):Connect(force)
	end
	hideBar(fakeHumanoid)
	hideBar(mainHumanoid)

	local function hideBillboard(inst)
		if inst:IsA("BillboardGui") and string.find(string.lower(inst.Name), "health", 1, true) then
			inst.Enabled = false
		end
	end
	for _, inst in pairs(char:GetDescendants()) do
		hideBillboard(inst)
	end
	char.DescendantAdded:Connect(hideBillboard)
end

if mainHumanoid then
	Workspace.CurrentCamera.CameraSubject = mainHumanoid
	local subjectLink = nil
	local function resetSubject()
		subjectLink:Disconnect()
		if char and mainHumanoid then
			Workspace.CurrentCamera.CameraSubject = mainHumanoid
		end
	end
	subjectLink = frameSignal:Connect(resetSubject)
	if fakeHumanoid then
		fakeHumanoid:GetPropertyChangedSignal("Jump"):Connect(function()
			if mainHumanoid then
				mainHumanoid.Jump = fakeHumanoid.Jump
			end
		end)
	else
		requestRespawn()
	end
end

local resetSignal = Instance.new("BindableEvent", char)
resetSignal.Event:Connect(function()
	resetSignal:Destroy()
	pcall(StarterGui.SetCore, StarterGui, "ResetButtonCallback", true)
	if removeHumanoid then
		char:BreakJoints()
		return
	end
	if holder then
		holder:BreakJoints()
	end
	if fakeHumanoid and fakeHumanoid.Health > 0 then
		fakeHumanoid.Health = 0
	end
	if blockRespawn then
		requestRespawn()
	end
end)
pcall(StarterGui.SetCore, StarterGui, "ResetButtonCallback", resetSignal)

task.spawn(function()
	while char do
		if fakeHumanoid and mainHumanoid then
			mainHumanoid.Jump = fakeHumanoid.Jump
		end
		task.wait()
	end
	pcall(StarterGui.SetCore, StarterGui, "ResetButtonCallback", true)
end)
end)

if not runOk then
	warn("Reanimator error: " .. tostring(runErr))
	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = "Reanimator",
			Text = "Error: " .. string.sub(tostring(runErr), 1, 90),
			Duration = 8,
		})
	end)
end
end

local function at(x, y, z) return CFrame.new(x, y, z) end
local turned = CFrame.Angles(0, math.atan2(-0.02624552, -0.99965578), 0)
local function item(id, mesh, texture, part, cf)
	return { id = id, key = "rbxassetid://" .. mesh .. "|rbxassetid://" .. texture, part = part, rel = cf }
end

local A, AM, AT = "124198429206199", "100001910189283", "117886954193043"
local B, BM, BT = "18524271676", "18523719519", "18523675423"
local LOOKS = {
	{
		item("84982196395111", "72273976972117", "82125117119759", "Torso", at(0, 0, 0)),
		item(A, AM, AT, "Left Arm", at(-1.5, 0, 0)),
		item(A, AM, AT, "Right Arm", at(1.5, 0, 0)),
		item(A, AM, AT, "Right Leg", at(0.4633, -2.0075, 0)),
		item(A, AM, AT, "Left Leg", at(-0.5367, -2.0075, 0)),
		item("95541515822773", "111364739642011", "92796158882372", "Head", at(0, 1.6185, 0)),
	},
	{
		item("13979489414", "13953102519", "13953102548", "Head", at(-0.0011, 1.5598, -0.0429) * turned),
		item("13335212998", "13335173740", "13335177071", "Head", at(-0.0153, 1.5875, -0.5831) * turned),
		item(B, BM, BT, "Left Arm", at(-1.4721, 0.0192, 0.007) * turned),
		item(B, BM, BT, "Left Leg", at(-0.496, -1.8972, -0.0268) * turned),
		item(B, BM, BT, "Right Leg", at(0.5287, -1.8958, -0.0797) * turned),
		item(B, BM, BT, "Right Arm", at(1.5429, 0.0368, 0.0599) * turned),
		item("80930922586072", "129126479374517", "88234304190590", "Torso", at(0, 0, 0) * turned),
		item("2649326901", "2649319534", "2649320047", "Head", at(-0.0015, 3.2167, -0.0572) * turned),
	},
	{
		item("17163407577", "17163395054", "17161535534", "Torso", CFrame.new(0, 0, 0, 1, -3.92265e-08, -9.27388e-07, 3.92265e-08, 1, -7.35065e-08, 1.00927e-06, 7.35064e-08, 1)),
		item("110963655994130", "92596645840359", "108102987078916", "Head", CFrame.new(0, 1.61228, 0, -0.999998, -3.92265e-08, -0.00208425, -3.93797e-08, 1, 7.34245e-08, 0.00208413, 7.35064e-08, -0.999998)),
		item("80796753015182", "136374382806327", "92551643658023", "Right Arm", CFrame.new(1.5, -4.76837e-07, -7.62939e-06, 1.00001, -3.92265e-08, -7.86394e-07, 3.92266e-08, 1, -7.35069e-08, 1.07753e-06, 7.35063e-08, 1.00001)),
		item("80796753015182", "136374382806327", "92551643658023", "Left Leg", CFrame.new(-0.493519, -2.00001, 0, 1.00002, -3.92265e-08, -3.34947e-07, 3.92271e-08, 1, -7.35081e-08, 1.52418e-06, 7.3506e-08, 1.00002)),
		item("80796753015182", "136374382806327", "92551643658023", "Right Leg", CFrame.new(0.506542, -2.00001, 0, 1.00005, -3.92266e-08, 7.58522e-07, 3.92283e-08, 1, -7.35114e-08, 2.61989e-06, 7.35053e-08, 1.00005)),
		item("80796753015182", "136374382806327", "92551643658023", "Left Arm", CFrame.new(-1.50004, 0, -7.62939e-06, 1.00001, -3.92265e-08, -7.86394e-07, 3.92266e-08, 1, -7.35069e-08, 1.07753e-06, 7.35063e-08, 1.00001)),
		item("130234081280811", "117697484211763", "103856141467592", "Torso", CFrame.new(-0.01017, 0.302934, 0.555878, -0.0335706, -4.11683e-08, -0.999451, -7.37795e-08, 1.00001, -3.87138e-08, 0.999447, 7.24368e-08, -0.0335715)),
		item("106605460903177", "119669036505452", "101998652877108", "Torso", CFrame.new(0.0237808, 0.31594, -0.494911, -0.999872, -4.11683e-08, 0.0171741, -3.99189e-08, 1.00001, 7.31351e-08, -0.0171755, 7.24368e-08, -0.999867)),
		item("125841300455620", "121542053158751", "122913044927639", "Head", CFrame.new(0.0330048, 1.93599, 0.11924, -0.982384, 0.0519908, -0.179516, 0.0109233, 0.974865, 0.222559, 0.186573, 0.216677, -0.958252)),
	},
	{
		item("73800960199184", "118266350746500", "71916487630810", "Torso", CFrame.new(0, 0, 0, 1, 0, -3.14622e-08, 0, 1, 0, 2.29873e-08, 0, 1)),
		item("73102951437195", "106480098488918", "124618253694818", "Left Arm", CFrame.new(-1.5, 0, -3.8147e-06, 1, 0, -3.14622e-08, 0, 1, 0, 2.29873e-08, 0, 1)),
		item("73102951437195", "106480098488918", "124618253694818", "Right Arm", CFrame.new(1.50001, 0, -3.8147e-06, 1, 0, -3.14622e-08, 0, 1, 0, 2.29873e-08, 0, 1)),
		item("73102951437195", "106480098488918", "124618253694818", "Left Leg", CFrame.new(-0.5, -2, 0, 1, 0, -3.14622e-08, 0, 1, 0, 2.29873e-08, 0, 1)),
		item("73102951437195", "106480098488918", "124618253694818", "Right Leg", CFrame.new(0.5, -2, 0, 1, 0, -3.14622e-08, 0, 1, 0, 2.29873e-08, 0, 1)),
		item("124925246558562", "129020941599866", "137102674206109", "Head", CFrame.new(0, 1.5, 0, 1, 0, -3.14622e-08, 0, 1, 0, 2.29873e-08, 0, 1)),
	},
	{
		item("73102951437195", "106480098488918", "124618253694818", "Left Arm", CFrame.new(-1.5, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1)),
		item("73102951437195", "106480098488918", "124618253694818", "Right Arm", CFrame.new(1.5, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1)),
		item("73102951437195", "106480098488918", "124618253694818", "Left Leg", CFrame.new(-0.5, -2, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1)),
		item("73102951437195", "106480098488918", "124618253694818", "Right Leg", CFrame.new(0.5, -2, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1)),
		item("103214812442964", "116932237869313", "90616860499309", "Head", CFrame.new(0, 1.39598, 0, -0.99989, 0, 0.01456, 0, 1, 0, -0.01456, 0, -0.99989)),
		item("133332284033027", "131242288256121", "86551137580265", "Head", CFrame.new(0, 1.5, 0, -0.9985, 0, 0.05485, 0, 1, 0, -0.05485, 0, -0.9985)),
		item("18929108981", "18919712035", "18430134193", "Torso", CFrame.new(0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1)),
	},
}

-- two NPCs, each run picks 2 different looks out of the 5
local NPC_DATA = {}
do
	local random = Random.new()
	local pool = table.clone(LOOKS)
	for i = 1, 2 do
		NPC_DATA[i] = table.remove(pool, random:NextInteger(1, #pool))
	end
end

local REST = {
	["Torso"] = Vector3.new(0, 0, 0), ["Head"] = Vector3.new(0, 1.5, 0),
	["Right Arm"] = Vector3.new(1.5, 0, 0), ["Left Arm"] = Vector3.new(-1.5, 0, 0),
	["Right Leg"] = Vector3.new(0.5, -2, 0), ["Left Leg"] = Vector3.new(-0.5, -2, 0),
}

local records, pending = {}, {}
local reanimated = false
local hatFolder = Instance.new("Folder")
hatFolder.Name = "KnifeNPCHats"
hatFolder.Parent = workspace
local spares = {}

local function detach(acc)
	acc:SetAttribute("Orbit", true)
	task.defer(function()
		if acc.Parent then acc.Parent = hatFolder end
	end)
end

local function isNpcKey(key)
	for _, items in ipairs(NPC_DATA) do
		for _, it in ipairs(items) do
			if it.key == key then return true end
		end
	end
	return false
end

local function note(text)
	pcall(function()
		game:GetService("StarterGui"):SetCore("SendNotification", { Title = "Grab Knife", Text = text, Duration = 5 })
	end)
end

local function keyOf(handle)
	if handle:IsA("MeshPart") then return handle.MeshId .. "|" .. handle.TextureID end
	local mesh = handle:FindFirstChildOfClass("SpecialMesh")
	return mesh and (mesh.MeshId .. "|" .. mesh.TextureId) or ""
end

local function release(acc, handle)
	handle.CanCollide, handle.CanTouch, handle.CanQuery, handle.Massless = false, false, false, true
	pcall(function() handle.CustomPhysicalProperties = PhysicalProperties.new(0.001, 0, 0, 0, 0) end)
	local owns = isnetworkowner
	local stop = os.clock() + 2
	while owns and handle.Parent and os.clock() < stop do
		local ok, owned = pcall(owns, handle)
		if not ok or owned then break end
		if setHidden then
			pcall(setHidden, lp, "SimulationRadius", 1000000)
			pcall(setHidden, lp, "MaximumSimulationRadius", 1000000)
		end
		task.wait()
	end
	if not handle.Parent then return false end
	local function strip()
		for _, joint in ipairs(handle:GetChildren()) do
			if joint:IsA("JointInstance") or joint:IsA("WeldConstraint") then joint:Destroy() end
		end
	end
	strip()
	if setHidden then pcall(setHidden, acc, "BackendAccoutrementState", 0) end
	table.insert(connections, handle.ChildAdded:Connect(function() task.defer(strip) end))
	return true
end

local function claim(acc)
	if not acc:IsA("Accessory") or acc:GetAttribute("Orbit") then return end
	local owner = acc.Parent
	if not owner or (owner ~= lp.Character and owner.Name ~= lp.Name) then return end
	local handle = acc:WaitForChild("Handle", 5)
	if not handle or acc:GetAttribute("Orbit") then return end
	local key = keyOf(handle)
	for _, it in ipairs(pending) do
		if not it.handle and not it.claiming and it.key == key then
			it.claiming = handle
			acc:SetAttribute("Orbit", true)
			if release(acc, handle) then
				if reanimated and not hatFolder:GetAttribute("Warned") then
					-- came after the reanimate still welded to you on the server
					hatFolder:SetAttribute("Warned", true)
					note("A hat came late. Press Reset once so others see it right")
				end
				detach(acc)
				local mesh = handle:FindFirstChildOfClass("SpecialMesh")
				it.size, it.scale = handle.Size, mesh and mesh.Scale
				it.handle = handle
			end
			it.claiming = nil
			return
		end
	end
	if isNpcKey(key) then
		acc:SetAttribute("Orbit", true)
		if release(acc, handle) then
			detach(acc)
			table.insert(spares, handle)
		end
	end
end

local function alive(it)
	return it.handle ~= nil and it.handle:IsDescendantOf(workspace)
end

local function fetch(list)
	local remote = game:GetService("ReplicatedStorage"):FindFirstChild("01_server")
	if not remote then return false end
	for _ = 1, 4 do
		pending = {}
		local ids = {}
		for _, it in ipairs(list) do
			if not alive(it) then
				it.handle = nil
				table.insert(pending, it)
				table.insert(ids, it.id)
			end
		end
		if #ids == 0 then return true end
		for i = 1, #ids, 8 do
			local command = "-gh " .. table.concat(ids, ",", i, math.min(i + 7, #ids))
			task.spawn(pcall, function()
				if remote:IsA("RemoteFunction") then
					remote:InvokeServer("cmd", command)
				else
					remote:FireServer("cmd", command)
				end
			end)
			task.wait(0.1)
		end
		local stop = os.clock() + 3
		repeat
			task.wait(0.1)
			local char = lp.Character
			for _, child in ipairs(char and char:GetChildren() or {}) do
				task.spawn(claim, child)
			end
			local left = 0
			for _, it in ipairs(pending) do
				if not it.handle then left += 1 end
			end
		until left == 0 or os.clock() > stop
	end
	for _, it in ipairs(list) do
		if not alive(it) then return false end
	end
	return true
end

local function npcRoot(model)
	local hum = model:FindFirstChildOfClass("Humanoid")
	return model:FindFirstChild("HumanoidRootPart") or (hum and hum.RootPart) or (model:IsA("Model") and model.PrimaryPart)
end

local function npcFrom(part)
	local model = part and part:FindFirstAncestorOfClass("Model")
	while model and model ~= workspace do
		local hum = model:FindFirstChildOfClass("Humanoid")
		if hum then
			if Players:GetPlayerFromCharacter(model) or model == player.Character or Players:FindFirstChild(model.Name) then return end
			if hum.Health > 0 and npcRoot(model) then return model, hum end
			return
		end
		model = model:FindFirstAncestorOfClass("Model")
	end
end

local function makeRig(position)
	local model = Instance.new("Model")
	model.Name = "HatNPC"
	local function part(name, size, offset)
		local p = Instance.new("Part")
		p.Name, p.Size, p.Transparency = name, size, 1
		p.CanCollide, p.CanTouch, p.Massless, p.CastShadow = false, false, true, false
		p.CFrame = CFrame.new(position + offset)
		p.Parent = model
		return p
	end
	local root = part("HumanoidRootPart", Vector3.new(2, 2, 1), Vector3.zero)
	root.Anchored = true
	root.CanQuery = false
	local torso = part("Torso", Vector3.new(2, 2, 1), REST.Torso)
	local flat = CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0)
	local r, l = CFrame.Angles(0, math.pi / 2, 0), CFrame.Angles(0, -math.pi / 2, 0)
	local function joint(name, p0, p1, c0, c1)
		local m = Instance.new("Motor6D")
		m.Name, m.Part0, m.Part1, m.C0, m.C1 = name, p0, p1, c0, c1
		m.Parent = p0
	end
	joint("RootJoint", root, torso, flat, flat)
	joint("Neck", torso, part("Head", Vector3.new(2, 1, 1), REST.Head), at(0, 1, 0) * flat, at(0, -0.5, 0) * flat)
	joint("Right Shoulder", torso, part("Right Arm", Vector3.new(1, 2, 1), REST["Right Arm"]), at(1, 0.5, 0) * r, at(-0.5, 0.5, 0) * r)
	joint("Left Shoulder", torso, part("Left Arm", Vector3.new(1, 2, 1), REST["Left Arm"]), at(-1, 0.5, 0) * l, at(0.5, 0.5, 0) * l)
	joint("Right Hip", torso, part("Right Leg", Vector3.new(1, 2, 1), REST["Right Leg"]), at(1, -1, 0) * r, at(0.5, 1, 0) * r)
	joint("Left Hip", torso, part("Left Leg", Vector3.new(1, 2, 1), REST["Left Leg"]), at(-1, -1, 0) * l, at(-0.5, 1, 0) * l)
	local hum = Instance.new("Humanoid")
	hum.RigType = Enum.HumanoidRigType.R6
	hum.EvaluateStateMachine = false
	hum.RequiresNeck = false
	hum.BreakJointsOnDeath = false
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.Parent = model
	local animator = Instance.new("Animator")
	animator.Parent = hum
	model.PrimaryPart = root
	model.Parent = workspace

	local tracks = {}
	for name, id in pairs({
		idle = 180435571, walk = 180426354, wave = 128777973, laugh = 129423131,
		dance = 182435998, dance2 = 182436842, dance3 = 182436935,
		jump = 125750702, fall = 180436148, cheer = 129423030,
	}) do
		local animation = Instance.new("Animation")
		animation.AnimationId = "rbxassetid://" .. id
		local ok, track = pcall(function() return animator:LoadAnimation(animation) end)
		if ok then
			track.Looped = name ~= "jump"
			tracks[name] = track
		end
	end
	return model, root, tracks
end

local function setAnim(rec, name)
	if rec.anim == name then return end
	rec.anim = name
	for key, track in pairs(rec.tracks) do
		if key == name then track:Play(0.2) else track:Stop(0.2) end
	end
end

local function spawnRig(rec)
	local char = lp.Character
	local mine = char and char:FindFirstChild("HumanoidRootPart")
	if not mine then return end
	local look = Vector3.new(mine.CFrame.LookVector.X, 0, mine.CFrame.LookVector.Z).Unit
	local position = mine.Position + look * 8 + look:Cross(Vector3.yAxis) * ((rec.index - 1.5) * 7)
	rec.rig, rec.root, rec.tracks = makeRig(position)
	rec.home, rec.goal, rec.pause, rec.anim = position, nil, 0, nil
	rec.loose, rec.eaten, rec.eating = nil, false, false
	rec.beg, rec.panicUntil, rec.fleeUntil = false, nil, nil
	rec.air, rec.floor, rec.emote, rec.show, rec.nextEmote = false, nil, nil, nil, os.clock() + math.random(5, 10)
	rec.root.CFrame = CFrame.lookAt(position, position - look)
	for _, it in ipairs(rec.items) do it.gone = false end
	hatNPCs[rec.rig] = rec
	setAnim(rec, "idle")
end

local wanderParams = RaycastParams.new()
wanderParams.FilterType = Enum.RaycastFilterType.Exclude
wanderParams.RespectCanCollide = true

local function turnHead(rec, target, dt)
	local torso = rec.rig:FindFirstChild("Torso")
	local neck = torso and torso:FindFirstChild("Neck")
	if not neck then return end
	local yaw = 0
	if target then
		local v = rec.root.CFrame:PointToObjectSpace(target)
		yaw = math.clamp(math.atan2(-v.X, -v.Z), -math.rad(70), math.rad(70))
	end
	rec.yaw = (rec.yaw or 0) + (yaw - (rec.yaw or 0)) * (1 - math.exp(-8 * dt))
	neck.C0 = CFrame.new(0, 1, 0) * CFrame.Angles(0, rec.yaw, 0) * CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0)
end

local stillSpot, stillSince = nil, os.clock()

local function rootOf(plr)
	return plr and plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
end

-- while I stand around, an NPC sometimes walks over to a player near me
local function visitTarget(rec, mine, scared, now)
	if not mine then return nil end
	if not stillSpot or (mine.Position - stillSpot).Magnitude > 3 then
		stillSpot, stillSince = mine.Position, now
	end
	if scared or now - stillSince < IDLE_TIME then
		rec.visit = nil
		return nil
	end
	local visit = rec.visit
	if visit then
		local theirs = rootOf(visit.player)
		if theirs and now < visit.untilT and (theirs.Position - mine.Position).Magnitude < VISIT_RANGE then
			return theirs
		end
		rec.visit, rec.nextVisit = nil, now + math.random(4, 10)
	elseif now > (rec.nextVisit or 0) then
		local near = {}
		for _, plr in ipairs(Players:GetPlayers()) do
			local theirs = plr ~= lp and rootOf(plr)
			if theirs and (theirs.Position - mine.Position).Magnitude < VISIT_RANGE then
				table.insert(near, plr)
			end
		end
		if #near > 0 then
			rec.visit = { player = near[math.random(#near)], untilT = now + 14 }
			rec.goal, rec.show, rec.emote = nil, nil, nil
			return rootOf(rec.visit.player)
		end
		rec.nextVisit = now + 4
	end
	return nil
end

local function say(rec, text)
	local head = rec.rig:FindFirstChild("Head")
	if head then
		pcall(function() game:GetService("TextChatService"):DisplayBubble(head, text) end)
	end
end

local function limbGoal(motor, goal)
	motor.Transform = motor.C0:Inverse() * goal * motor.C1
end

local function kneel(rec, now)
	local motors = getMotors(rec.rig)
	local shake = math.sin(now * 14) * 0.08
	local drop = legsLost(rec.rig) == 2 and 0 or 1.5
	if motors.root then limbGoal(motors.root, CFrame.new(0, -drop, 0) * CFrame.Angles(math.rad(-10), 0, 0)) end
	if motors.neck then
		limbGoal(motors.neck, CFrame.new(0, 1.5, 0) * CFrame.Angles(math.rad(22), math.sin(now * 6) * 0.15, 0))
	end
	for side, key in pairs({ [1] = "rs", [-1] = "ls" }) do
		local motor = motors[key]
		if motor then
			local pivot = Vector3.new(1.25 * side, 0.5, 0)
			local aim = Vector3.new(-0.65 * side, 0.2 + shake, -1).Unit
			local centre = pivot + aim * 0.8
			limbGoal(motor, CFrame.lookAt(centre, centre + aim) * CFrame.Angles(math.rad(90), 0, 0))
		end
	end
	for side, key in pairs({ [1] = "rh", [-1] = "lh" }) do
		local motor = motors[key]
		if motor then
			limbGoal(motor, CFrame.new(0.5 * side, -1, 0.9) * CFrame.Angles(math.rad(-90), 0, 0))
		end
	end
end

local function wander(rec, dt)
	local root = rec.root
	local pos = root.Position
	local skip = { rec.rig, hatFolder }
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr.Character then table.insert(skip, plr.Character) end
	end
	wanderParams.FilterDescendantsInstances = skip

	local char = lp.Character
	local mine = char and char:FindFirstChild("HumanoidRootPart")
	local away = mine and Vector3.new(pos.X - mine.Position.X, 0, pos.Z - mine.Position.Z)
	local distance = away and away.Magnitude or math.huge
	local scared = os.clock() < (rec.fleeUntil or 0) and away ~= nil and distance > 0.1
	local holding = myTool ~= nil and myTool.Parent == char

	local now = os.clock()
	local legs = legsLost(rec.rig)
	if distance < math.huge and distance > CATCH_UP_RANGE then
		local front = frontOfMe((rec.index - 1.5) * 7)
		if front then
			pos, distance = front.Position, 7
			away = Vector3.new(pos.X - mine.Position.X, 0, pos.Z - mine.Position.Z)
			rec.goal, rec.air, rec.show = nil, false, nil
		end
	end
	local panicking = now < (rec.panicUntil or 0)

	if scared and not panicking and not rec.beg and distance < CATCH_DISTANCE then
		rec.beg, rec.air, rec.emote, rec.show, rec.visit, rec.nextLine = true, false, nil, nil, nil, 0
		for _, track in pairs(rec.tracks) do track:Stop(0) end
		rec.anim = nil
	end
	if rec.beg then
		if distance > SPARE_DISTANCE then
			rec.beg, rec.fleeUntil, rec.nextVisit = false, 0, now + 6
			for _, motor in pairs(getMotors(rec.rig)) do motor.Transform = CFrame.new() end
			rec.emote, rec.emoteEnd = "cheer", now + 4
			say(rec, "thank you!!")
			scared = false
		else
			local below = workspace:Raycast(pos + Vector3.yAxis, Vector3.new(0, -300, 0), wanderParams)
			if below then pos = Vector3.new(pos.X, below.Position.Y + 3, pos.Z) end
			local toMe = distance > 0.1 and -away.Unit or root.CFrame.LookVector
			root.CFrame = CFrame.lookAt(pos, pos + toMe)
			turnHead(rec, nil, dt)
			kneel(rec, now)
			if now >= rec.nextLine then
				rec.nextLine = now + 2.5
				say(rec, BEG_LINES[math.random(#BEG_LINES)])
			end
			return
		end
	end

	local visiting = visitTarget(rec, mine, scared, now)
	if scared then
		rec.emote, rec.show = nil, nil
	elseif rec.emote and now > rec.emoteEnd then
		rec.emote = nil
	elseif not visiting and not rec.emote and not rec.show and now > (rec.nextEmote or 0) and distance < 40 then
		local front = frontOfMe((rec.index - 1.5) * 5)
		if front then rec.show, rec.showUntil = front.Position, now + 8 end
	end
	if rec.show then
		local gap = Vector3.new(rec.show.X - pos.X, 0, rec.show.Z - pos.Z)
		if gap.Magnitude < 1.5 or now > rec.showUntil then
			rec.emote = now < (rec.quietUntil or 0) and "wave" or EMOTES[math.random(#EMOTES)]
			rec.emoteEnd = now + (string.find(rec.emote, "dance") and 6 or 3)
			rec.nextEmote = rec.emoteEnd + math.random(8, 16)
			rec.show = nil
		end
	end

	local direction, speed = nil, WALK_SPEED
	if rec.show then
		direction = Vector3.new(rec.show.X - pos.X, 0, rec.show.Z - pos.Z).Unit
		if workspace:Raycast(pos, direction * 2, wanderParams) then
			direction, rec.showUntil = nil, 0
		end
	elseif rec.emote then
		rec.goal = nil
	elseif panicking then
		rec.goal = nil
	elseif scared then
		speed = FLEE_SPEED
		rec.goal, rec.pause = nil, 0
		for _, angle in ipairs({ 0, 50, -50, 100, -100 }) do
			local try = CFrame.Angles(0, math.rad(angle), 0):VectorToWorldSpace(away.Unit)
			if not workspace:Raycast(pos, try * 3, wanderParams) then
				direction = try
				break
			end
		end
	elseif visiting then
		local ahead = Vector3.new(visiting.CFrame.LookVector.X, 0, visiting.CFrame.LookVector.Z)
		local spot = visiting.Position + (ahead.Magnitude > 0.05 and ahead.Unit or Vector3.zAxis) * 4
			+ visiting.CFrame.RightVector * (rec.index - 1.5) * 4
		local gap = Vector3.new(spot.X - pos.X, 0, spot.Z - pos.Z)
		if gap.Magnitude > 1.5 and not workspace:Raycast(pos, gap.Unit * 2, wanderParams) then
			direction = gap.Unit
		elseif now >= (rec.visit.nextAct or 0) then
			rec.emote = now < (rec.quietUntil or 0) and "wave" or VISIT_EMOTES[math.random(#VISIT_EMOTES)]
			rec.emoteEnd = now + 3
			rec.visit.nextAct = now + 4
		end
	elseif distance > WANDER_RANGE and distance < math.huge then
		speed = FOLLOW_SPEED
		rec.goal, rec.home = nil, mine.Position
		local toMe = -away.Unit
		for _, angle in ipairs({ 0, 45, -45, 90, -90 }) do
			local try = CFrame.Angles(0, math.rad(angle), 0):VectorToWorldSpace(toMe)
			if not workspace:Raycast(pos, try * 3, wanderParams) then
				direction = try
				break
			end
		end
	elseif distance > (holding and FLEE_RANGE + 6 or 7) then
		if rec.goal then
			local flat = Vector3.new(rec.goal.X - pos.X, 0, rec.goal.Z - pos.Z)
			if flat.Magnitude < 1 then
				rec.goal, rec.pause = nil, os.clock() + math.random(1, 3)
			else
				direction = flat.Unit
			end
		elseif os.clock() > rec.pause then
			local centre = mine and mine.Position or rec.home
			local angle, reachOut = math.random() * math.pi * 2, math.sqrt(math.random()) * WANDER_RANGE
			rec.goal = centre + Vector3.new(math.cos(angle) * reachOut, 0, math.sin(angle) * reachOut)
		end
		if direction and workspace:Raycast(pos, direction * 2, wanderParams) then
			rec.goal, direction = nil, nil
		end
	end

	local moving = direction ~= nil
	local floor = workspace:Raycast(pos + Vector3.yAxis, Vector3.new(0, -300, 0), wanderParams)
	local ground = floor and floor.Position.Y + 3 or pos.Y
	if legs > 0 or panicking or rec.air then
		if not rec.air and (panicking or (legs > 0 and moving)) and now >= (rec.nextJump or 0) then
			rec.air, rec.velocityY, rec.airMove = true, JUMP_POWER, moving and direction * speed or Vector3.zero
		end
		if rec.air then
			rec.velocityY -= workspace.Gravity * dt
			local step = rec.airMove * dt
			if rec.airMove.Magnitude > 0 and not workspace:Raycast(pos, rec.airMove.Unit * 2, wanderParams) then
				pos += step
			end
			local y = pos.Y + rec.velocityY * dt
			if rec.velocityY < 0 and y <= ground then
				y = ground
				rec.air, rec.nextJump = false, now + 0.15
			end
			pos = Vector3.new(pos.X, y, pos.Z)
		else
			if moving and legs == 0 then pos += direction * speed * dt end
			pos = Vector3.new(pos.X, ground, pos.Z)
		end
	else
		rec.air = false
		if moving then pos += direction * speed * dt end
		pos = Vector3.new(pos.X, ground, pos.Z)
	end

	local current = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	local wanted = direction
	if not wanted and away and (rec.emote or distance <= (holding and 18 or 7)) and distance > 0.1 then wanted = -away.Unit end
	if visiting and not direction then
		local toThem = Vector3.new(visiting.Position.X - pos.X, 0, visiting.Position.Z - pos.Z)
		if toThem.Magnitude > 0.1 then wanted = toThem.Unit end
	end
	local look = current
	if wanted then
		look = current:Lerp(wanted, 1 - math.exp(-10 * dt))
		if look.Magnitude < 0.05 then look = wanted end
	end
	root.CFrame = CFrame.lookAt(pos, pos + look.Unit)

	if panicking then
		setAnim(rec, "cheer")
	elseif rec.air then
		setAnim(rec, rec.velocityY > 0 and "jump" or "fall")
	else
		setAnim(rec, moving and (legs > 0 and "idle" or "walk") or rec.emote or "idle")
	end
	local walk = rec.tracks.walk
	if walk and moving then walk:AdjustSpeed(speed / 8) end
	local lookAt = not scared and distance < LOOK_RANGE and mine.Position or nil
	if visiting then lookAt = visiting.Position end
	turnHead(rec, lookAt, dt)
end

-- a hat still joined to the character drags the whole body wherever it gets moved
local function freed(handle)
	for _, joint in ipairs(handle:GetJoints()) do
		joint:Destroy()
	end
	return handle.AssemblyRootPart == handle
end

local function followHats()
	for i, handle in ipairs(spares) do
		if handle:IsDescendantOf(workspace) and freed(handle) then
			handle.CFrame = CFrame.new(i * 8, 4200, 40)
			handle.AssemblyLinearVelocity = Vector3.new(0, 30, 0)
		end
	end
	for _, rec in ipairs(records) do
		for i, it in ipairs(rec.items) do
			if alive(it) and freed(it.handle) then
				local source = rec.rig and rec.rig:FindFirstChild(it.part)
				local k = 1
				if it.part == "Head" and rec.loose then
					source = rec.loose.Parent and rec.loose
				elseif rec.floor and rec.floor[it.part] then
					source = rec.floor[it.part]
				elseif source then
					local full = it.part == "Head" and 1 or 2
					k = source.Size.Y / full
					if k <= 0.06 then it.gone = true end
				end
				local handle = it.handle
				if it.gone or not source then
					handle.CFrame = CFrame.new(rec.index * 20, 4000 + i * 10, 0)
				else
					local offset = CFrame.new(-REST[it.part]) * it.rel
					handle.CFrame = source.CFrame * (CFrame.new(offset.Position * k) * offset.Rotation)
					local mesh = handle:FindFirstChildOfClass("SpecialMesh")
					if mesh and it.scale then
						mesh.Scale = it.scale * k
					else
						handle.Size = it.size * k
					end
				end
				handle.AssemblyLinearVelocity = Vector3.new(0, 30, 0)
				handle.AssemblyAngularVelocity = Vector3.zero
			end
		end
	end
end


---------------------------------------------------------------- knife + blood hats

-- asks for one hat and takes it off you
local function grabHat(id)
	local remote = game:GetService("ReplicatedStorage"):FindFirstChild("01_server")
	if not remote then return nil end
	local acc
	local waiting = workspace.DescendantAdded:Connect(function(d)
		local owner = d.Parent
		if d:IsA("Accessory") and owner and (owner == lp.Character or owner.Name == lp.Name) then
			local h = d:WaitForChild("Handle", 5)
			if not acc and h and not isNpcKey(keyOf(h)) then acc = d end -- not a npc hat
		end
	end)
	task.spawn(pcall, function()
		if remote:IsA("RemoteFunction") then
			remote:InvokeServer("cmd", "-gh " .. string.format("%.0f", id))
		else
			remote:FireServer("cmd", "-gh " .. string.format("%.0f", id))
		end
	end)
	local stop = os.clock() + 4
	while not acc and os.clock() < stop do task.wait() end
	waiting:Disconnect()
	local handle = acc and acc:WaitForChild("Handle", 5)
	if not handle then return nil end
	acc:SetAttribute("Orbit", true)
	if not release(acc, handle) then return nil end
	if reanimated and not hatFolder:GetAttribute("Warned") then
		-- came after the reanimate: still welded to you on the server
		hatFolder:SetAttribute("Warned", true)
		note("A hat came late. Press Reset once so others see it right")
	end
	detach(acc)
	return handle
end

local function dropExtras()
	if hatKnife and hatKnife.Parent then hatKnife.Parent:Destroy() end
	for _, handle in pairs(bloodHats) do
		if handle.Parent then handle.Parent:Destroy() end
	end
	hatKnife = nil
	table.clear(bloodHats)
end

local function here(handle)
	return handle ~= nil and handle:IsDescendantOf(workspace)
end

-- gets whichever of the knife / blood hats is missing
local function fetchExtras(tries)
	for _ = 1, tries or 3 do
		if not running then return end
		if not here(hatKnife) then hatKnife = grabHat(KNIFE_ID) end
		for i = 1, 2 do -- one puddle per NPC
			if not here(bloodHats[i]) then bloodHats[i] = grabHat(BLOOD_ID) end
		end
		if here(hatKnife) and here(bloodHats[1]) and here(bloodHats[2]) then return end
		task.wait(0.3)
	end
	if not here(hatKnife) then note("The knife hat did not arrive") end
	if not here(bloodHats[1]) and not here(bloodHats[2]) then note("The blood hat did not arrive") end
end

local function place(handle, cf)
	if handle and handle.Parent and freed(handle) then
		handle.CFrame = cf
		handle.AssemblyLinearVelocity = Vector3.new(0, 30, 0)
		handle.AssemblyAngularVelocity = Vector3.zero
	end
end

local slots = { { till = 0 }, { till = 0 } }

local function followExtras()
	for i = 1, 2 do
		local slot = slots[i]
		if slot.cf and os.clock() > slot.till then slot.cf = nil end
		place(bloodHats[i], slot.cf or CFrame.new(i * 8, 4200, 80))
	end
	local char = lp.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (hatKnife and root) then return end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local r15 = hum and hum.RigType == Enum.HumanoidRigType.R15
	local inHand = CFrame.fromEulerAnglesXYZ(1.55, math.rad(-90), 1.55) * CFrame.new(0, 0.95, 0)
	local grip = inHand * (r15 and CFrame.new(0, 1, 0) or CFrame.new()) * KNIFE_REL
	if flying and flying.Parent then
		place(hatKnife, CFrame.new(flying.Position) * (flying.CFrame * grip).Rotation)
	elseif knifeRoot and knifeRoot.Parent then
		place(hatKnife, knifeRoot.CFrame * grip)
	else
		place(hatKnife, root.CFrame * CFrame.new(0, 0.3, 0.9) * CFrame.Angles(0, math.pi, 0))
	end
end

--blood, i tried to make jjs blood

local STAB_DAMAGE, THROW_DAMAGE = 34, 35
local BLEED_TIME, RAGDOLL_TIME, KNOCKBACK = 2, 6, 22
local TAKE_KNOCKBACK = 60 -- how far they fly when u take it back
local CORE = { Torso = true, UpperTorso = true, LowerTorso = true, Head = true }
local TORSO = { Torso = true, UpperTorso = true, LowerTorso = true, HumanoidRootPart = true }
local BODY = { "Head", "Torso", "UpperTorso", "LowerTorso", "Right Arm", "Left Arm", "Right Leg", "Left Leg",
	"RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperArm", "LeftLowerArm", "LeftHand",
	"RightUpperLeg", "RightLowerLeg", "RightFoot", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot" }
local BLOOD_COLOR, BLOOD_DARK = Color3.fromRGB(150, 0, 0), Color3.fromRGB(70, 0, 0)

local fx = Instance.new("Folder")
fx.Name = "KnifeBlood"
fx.Parent = workspace

local flying3, stains = {}, {}
local bloodParams = RaycastParams.new()
bloodParams.FilterType = Enum.RaycastFilterType.Exclude
bloodParams.RespectCanCollide = true
local nextFilter = 0

local function refreshFilter()
	if os.clock() < nextFilter then return end
	nextFilter = os.clock() + 0.5
	local skip = { fx, hatFolder }
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("Humanoid") and d.Parent then table.insert(skip, d.Parent) end
	end
	for model in pairs(hatNPCs) do table.insert(skip, model) end
	bloodParams.FilterDescendantsInstances = skip
end

local function floorUnder(position)
	refreshFilter()
	local hit = workspace:Raycast(position + Vector3.yAxis, Vector3.new(0, -300, 0), bloodParams)
	return hit and hit.Position or position - Vector3.new(0, 3, 0)
end

local function hatBlood()
	for i = 1, 2 do
		if bloodHats[i] and bloodHats[i]:IsDescendantOf(workspace) then return true end
	end
	return false
end

-- puts a blood hat on the floor, reusing the oldest one when both are busy
local function puddle(position)
	local best
	for i = 1, 2 do
		if bloodHats[i] and bloodHats[i]:IsDescendantOf(workspace) then
			if not best or slots[i].till < slots[best].till then best = i end
		end
	end
	if not best then return nil end
	local slot = slots[best]
	slot.cf = CFrame.new(floorUnder(position) + Vector3.new(0, BLOOD_LIFT, 0)) * BLOOD_ROTATION
	slot.till = os.clock() + BLOOD_TIME
	return slot
end

local function drop(position, velocity)
	if #flying3 >= 220 then table.remove(flying3, 1).part:Destroy() end
	local size = 0.28 * (math.random(6, 11) / 10)
	local p = Instance.new("Part")
	p.Material, p.Color = Enum.Material.Plastic, BLOOD_COLOR
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Studs, Enum.SurfaceType.Inlet
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Size, p.CFrame = Vector3.one * size, CFrame.new(position)
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.new(0, size * 0.3, 0), Vector3.new(0, -size * 0.3, 0)
	a0.Parent, a1.Parent = p, p
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Color = ColorSequence.new(BLOOD_COLOR, BLOOD_DARK)
	trail.Transparency = NumberSequence.new(0.15, 1)
	trail.WidthScale = NumberSequence.new(1, 0.1)
	trail.Lifetime, trail.FaceCamera = 0.18, true
	trail.Parent = p
	p.Parent = fx
	table.insert(flying3, { part = p, trail = trail, velocity = velocity, size = size, age = 0 })
end

local function burst(position, count)
	if hatBlood() then return end
	for _ = 1, count do
		drop(position, Vector3.new(math.random(-120, 120) / 10, math.random(40, 260) / 10, math.random(-120, 120) / 10))
	end
end

local function stain(e, hit)
	local p, normal = e.part, hit.Normal
	e.trail.Enabled = false
	local wide = e.size * (math.random(16, 34) / 10)
	local side = normal:Cross(math.abs(normal.Y) > 0.9 and Vector3.xAxis or Vector3.yAxis).Unit
	p.CFrame = CFrame.fromMatrix(hit.Position + normal * (0.02 + math.random() * 0.015), side, normal)
		* CFrame.Angles(0, math.random() * math.pi * 2, 0)
	TweenService:Create(p, TweenInfo.new(0.35), { Size = Vector3.new(wide, 0.05, wide) }):Play()
	TweenService:Create(p, TweenInfo.new(6), { Color = BLOOD_DARK }):Play()
	table.insert(stains, p)
	if #stains > 160 then table.remove(stains, 1):Destroy() end
	task.delay(9, function()
		if p.Parent then
			TweenService:Create(p, TweenInfo.new(2), { Transparency = 1 }):Play()
			task.delay(2.1, p.Destroy, p)
		end
	end)
end

table.insert(connections, RunService.Heartbeat:Connect(function(dt)
	if #flying3 > 0 then refreshFilter() end
	for i = #flying3, 1, -1 do
		local e = flying3[i]
		local p = e.part
		e.age += dt
		e.velocity += Vector3.new(0, -workspace.Gravity * 0.45, 0) * dt
		local step = e.velocity * dt
		local hit = p.Parent and workspace:Raycast(p.Position, step, bloodParams)
		if hit then
			stain(e, hit)
			table.remove(flying3, i)
		elseif not p.Parent or e.age > 4 then
			p:Destroy()
			table.remove(flying3, i)
		else
			local nextPos = p.Position + step
			p.CFrame = CFrame.lookAt(nextPos, nextPos + e.velocity)
		end
	end
end))

local function bleed(part, offset, seconds, strength)
	task.spawn(function()
		local slot = hatBlood() and puddle(part.Position)
		local started = os.clock()
		while running and part.Parent and os.clock() - started < seconds do
			if slot then
				slot.cf = CFrame.new(floorUnder(part.Position) + Vector3.new(0, BLOOD_LIFT, 0)) * BLOOD_ROTATION
			else
				local from = part.CFrame:PointToWorldSpace(offset)
				local out = from - part.Position
				out = out.Magnitude > 0.05 and out.Unit or Vector3.yAxis
				for _ = 1, 2 do
					local spread = Vector3.new(math.random(-30, 30) / 100, 0, math.random(-30, 30) / 100)
					drop(from, (out + Vector3.yAxis * 0.7 + spread).Unit * strength)
				end
			end
			task.wait(0.05)
		end
	end)
end

-- ragdoll, death, respawn

local function stateOf(model)
	local st = states[model]
	if not st then
		st = { limp = {}, dead = false }
		states[model] = st
	end
	return st
end

local function goLimp(model, part, forever)
	local st = stateOf(model)
	if st.limp[part] then
		st.limp[part].till = forever and math.huge or os.clock() + RAGDOLL_TIME
		return
	end
	local motor
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("Motor6D") and d.Part1 == part then motor = d break end
	end
	if not (motor and motor.Part0) then return end
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.RequiresNeck = false
		hum.BreakJointsOnDeath = false
	end
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.CFrame, a1.CFrame = motor.C0, motor.C1
	a0.Parent, a1.Parent = motor.Part0, part
	local socket = Instance.new("BallSocketConstraint")
	socket.Attachment0, socket.Attachment1 = a0, a1
	socket.LimitsEnabled = true
	socket.UpperAngle = part.Name == "Head" and 45 or 100
	socket.Parent = part
	st.limp[part] = {
		motor = motor, socket = socket, a0 = a0, a1 = a1,
		till = forever and math.huge or os.clock() + RAGDOLL_TIME,
		collide = part.CanCollide, massless = part.Massless,
	}
	motor.Enabled = false
	part.CanCollide, part.Massless = true, false
end

local function getUp(st, part)
	local info = st.limp[part]
	st.limp[part] = nil
	info.socket:Destroy()
	info.a0:Destroy()
	info.a1:Destroy()
	if part.Parent then part.CanCollide, part.Massless = info.collide, info.massless end
	if info.motor.Parent then info.motor.Enabled = true end
end

local function sinkAndRespawn(rec, rig)
	task.delay(DOWN_TIME, function()
		if not running or rec.rig ~= rig then return end
		local sink
		for _, part in ipairs(rig:GetChildren()) do
			if part:IsA("BasePart") then
				part.Anchored, part.CanCollide = true, false
				sink = TweenService:Create(part, TweenInfo.new(RISE_TIME), { CFrame = part.CFrame - Vector3.new(0, DOWN_DEPTH, 0) })
				sink:Play()
			end
		end
		states[rig] = nil
		if sink then sink.Completed:Wait() end
		if rec.rig ~= rig then return end
		hatNPCs[rig] = nil
		rig:Destroy()
		spawnRig(rec)
		if rec.rig == rig then return end
		rec.eating = true
		local standing = rec.root.CFrame
		rec.root.CFrame = standing - Vector3.new(0, DOWN_DEPTH, 0)
		local rise = TweenService:Create(rec.root, TweenInfo.new(RISE_TIME), { CFrame = standing })
		rise:Play()
		rise.Completed:Wait()
		rec.eating, rec.eaten = false, false
	end)
end

-- so when the npc dies it sinks down and comes back up
local function kill(model, push, cutHead)
	local st = stateOf(model)
	if st.dead then return end
	st.dead, st.held = true, false
	local rec = hatNPCs[model]
	local hum = model:FindFirstChildOfClass("Humanoid")
	local root = npcRoot(model)
	local torso = model:FindFirstChild("Torso") or model:FindFirstChild("UpperTorso")
	if rec then
		rec.eating, rec.eaten = true, true
		rec.beg, rec.emote, rec.show, rec.visit, rec.anim = false, nil, nil, nil, nil
		for _, t in pairs(rec.tracks) do t:Stop(0) end
	end
	scareWitnesses(model)
	if hum then
		hum.RequiresNeck = false
		hum.BreakJointsOnDeath = false
	end
	local motors = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("Motor6D") and d.Part1 then
			d.Transform = CFrame.new()
			table.insert(motors, d)
		end
	end
	for _, d in ipairs(motors) do
		if d.Part0 ~= root and d.Part1 ~= root then goLimp(model, d.Part1, true) end
	end
	-- a hat rig keeps its root anchored, so the torso has to come off it
	if rec then
		for _, d in ipairs(motors) do
			if d.Part0 == root then d.Enabled = false end
		end
	end
	local mine = lp.Character and lp.Character:GetDescendants() or {}
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			originalCollide[part] = nil
			if part ~= root then
				part.Anchored = false
				if part.Parent == model then
					part.CanCollide, part.Massless = true, false
					for _, m in ipairs(mine) do
						if m:IsA("BasePart") then
							local skip = Instance.new("NoCollisionConstraint")
							skip.Part0, skip.Part1 = part, m
							skip.Parent = part
						end
					end
				end
			end
		end
	end
	if root then
		root.CanCollide = false
		if not rec then root.Anchored = false end
	end
	if hum then
		hum.PlatformStand = true
		hum.Health = 0
		-- a hat rig's Humanoid would turn limb collisions off, so it goes
		if rec then
			hum:Destroy()
		else
			pcall(hum.SetStateEnabled, hum, Enum.HumanoidStateType.Dead, true)
			pcall(hum.ChangeState, hum, Enum.HumanoidStateType.Dead)
		end
	end
	local head = model:FindFirstChild("Head")
	if cutHead and head and st.limp[head] then
		st.limp[head].socket:Destroy()
		-- the rip sound from the eat script, I found somewhere on roblox creator store
		local rip = Instance.new("Sound")
		rip.SoundId = "rbxassetid://116006481740892"
		rip.Volume = 2
		rip.RollOffMaxDistance = 300
		rip.Parent = head
		rip:Play()
		task.delay(3, rip.Destroy, rip)
	end
	if push then
		for _, part in ipairs(model:GetChildren()) do
			if part:IsA("BasePart") and part ~= root then part.AssemblyLinearVelocity = push end
		end
	end
	local body = torso or root
	if body then puddle(body.Position) end
	if rec then sinkAndRespawn(rec, model) end
end

-- cuts a limb clean off
local function sever(model, part, push)
	local st = stateOf(model)
	st.lost = st.lost or {}
	if st.lost[part] then return end
	if st.limp[part] then getUp(st, part) end
	local hum = model:FindFirstChildOfClass("Humanoid")
	if hum then hum.BreakJointsOnDeath = false end
	for _, d in ipairs(model:GetDescendants()) do
		if (d:IsA("JointInstance") or d:IsA("WeldConstraint")) and d.Part1 == part then d:Destroy() end
	end
	st.lost[part] = true
	originalCollide[part] = nil
	part.Anchored, part.Massless = false, false
	part.AssemblyLinearVelocity = push
	-- the Humanoid keeps turning limb collisions off, so keep them on
	local keep
	keep = game:GetService("RunService").Stepped:Connect(function()
		if not part:IsDescendantOf(workspace) then keep:Disconnect() return end
		part.CanCollide = true
	end)
end

-- the main body part on weird models
local function isCore(model, part)
	if CORE[part.Name] then return true end
	local joints = 0
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") and d.Part0 == part then joints += 1 end
	end
	return joints >= 2
end

-- true when this hit finishes them
local function hurt(model, damage, canKill)
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not hum then return false end
	if hum.Health - damage <= 0 then
		if canKill then return true end
		hum.Health = math.min(hum.Health, 1)
		return false
	end
	hum.Health -= damage
	return false
end

local FLAIL = { ["Right Shoulder"] = 0, ["Left Shoulder"] = 2, ["Right Hip"] = 4, ["Left Hip"] = 1, Neck = 3, RootJoint = 5 }
local function flail(model, power)
	local t = os.clock() * 12
	for _, d in ipairs(model:GetDescendants()) do
		local phase = d:IsA("Motor6D") and d.Enabled and FLAIL[d.Name]
		if phase then
			local small = (d.Name == "Neck" or d.Name == "RootJoint") and 0.3 or 1
			d.Transform = CFrame.Angles(math.sin(t * 0.7 + phase) * 0.4 * power * small, 0,
				math.sin(t + phase) * power * small)
		end
	end
end

table.insert(connections, RunService.Stepped:Connect(function()
	local now = os.clock()
	for model, st in pairs(states) do
		if not model.Parent then
			states[model] = nil
			continue
		end
		local any = false
		for part, info in pairs(st.limp) do
			if st.dead then
				if part.Parent and not part.Anchored then part.CanCollide = true end
			elseif now >= info.till or not part.Parent then
				getUp(st, part)
			else
				any = true
				part.CanCollide = true
				part.AssemblyAngularVelocity = part.CFrame.RightVector * math.sin(now * 6 + part.Size.Y) * 3
					+ part.CFrame.LookVector * math.cos(now * 5) * 1.5
			end
		end
		if st.held then
			flail(model, 0.12)
		elseif any and not st.dead then
			-- normal NPCs hop too when a leg is limp
			local hum = model:FindFirstChildOfClass("Humanoid")
			if hum and not hatNPCs[model] and legsLost(model) > 0 and hum.MoveDirection.Magnitude > 0.1 then
				hum.Jump = true
			end
		end
	end
end))

local frozen = {} -- npc humanoid -> old speeds
local npcList, nextScan = {}, 0

local function unfreeze()
	for hum, old in frozen do
		if hum.Parent and hum.Health > 0 then
			hum.WalkSpeed, hum.JumpPower, hum.JumpHeight = old[1], old[2], old[3]
		end
	end
	table.clear(frozen)
end

-- real npcs just stand there while u hold the knife
table.insert(connections, RunService.Stepped:Connect(function()
	if not (myTool and myTool.Parent == lp.Character) then
		if next(frozen) then unfreeze() end
		return
	end
	if os.clock() > nextScan then
		nextScan = os.clock() + 1
		table.clear(npcList)
		for _, d in workspace:GetDescendants() do
			if d:IsA("Humanoid") and d.Parent then
				local root = npcRoot(d.Parent)
				local npc = root and npcFrom(root)
				if npc and not hatNPCs[npc] then table.insert(npcList, npc) end
			end
		end
	end
	for _, npc in npcList do
		local hum = npc:FindFirstChildOfClass("Humanoid")
		local root = hum and npcRoot(npc)
		if root and hum.Health > 0 and not (states[npc] and states[npc].dead) then
			if not frozen[hum] then frozen[hum] = { hum.WalkSpeed, hum.JumpPower, hum.JumpHeight } end
			hum.WalkSpeed, hum.JumpPower, hum.JumpHeight = 0, 0, 0
			hum:Move(Vector3.zero)
			root.AssemblyLinearVelocity = Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
		end
	end
end))

-- your animations A1 - A10, i used A1 to A10 to save the animation names without forget, also I used Instance X
-- also this part has the animations of the orignal Grab knife and its comments i lwk skidded this part Buttt theres my ownnn animations too so shh


local Anims = (function()
local data = {}
data[1] = { length = 0.9167,
frames = function()
return {
	{ dt = 0, j = {
		["Right Shoulder"] = CFrame.new(4.8055,-78.3167,0,0.6743,0.3722,-0.6379,0.5545,0.3153,0.7701,0.4877,-0.873,0.0062), -- Right Arm rot -90, -40, -29
		["Left Shoulder"] = CFrame.new(-4.8055,-78.3167,0,0.8743,0.4691,-0.1247,-0.0213,0.2936,0.9557,0.4849,-0.8329,0.2667), -- Left Arm rot -74, -7, -28
		["Right Hip"] = CFrame.new(0.0322,-0.0186,0,0.9976,-0.0144,-0.0682,0.0157,0.9997,0.0183,0.0679,-0.0194,0.9975), -- Right Leg rot -1, -4, 1
		["Left Hip"] = CFrame.new(-0.5011,0.964,0,0.9911,-0.0886,0.099,0.0874,0.996,0.0161,-0.1001,-0.0073,0.995), -- Left Leg rot -1, 6, 5
		["Neck"] = CFrame.new(0,0,0,1,0,0,0,0.7552,-0.6555,0,0.6555,0.7552), -- Head rot 41, 0, 0
		["RootJoint"] = CFrame.new(0,0.3467,21.4855,1,0,0,0,0.998,-0.0638,0,0.0638,0.998), -- Torso rot 4, 0, 0
	} },
	{ dt = 0.0327, j = {
		["Right Shoulder"] = CFrame.new(2.8461,-71.3637,-0.3361,0.539,0.3794,-0.752,0.8099,0.0119,0.5865,0.2315,-0.9252,-0.3008), -- Right Arm rot -117, -49, -35
		["Left Shoulder"] = CFrame.new(-2.8253,-71.3888,0.3369,0.8416,0.5365,0.0623,0.0644,-0.2144,0.9746,0.5362,-0.8162,-0.215), -- Left Arm rot -102, 4, -33
		["Right Hip"] = CFrame.new(-0.038,-0.0442,0.018,0.9922,0.067,-0.1049,-0.065,0.9977,0.0215,0.1061,-0.0145,0.9942), -- Right Leg rot -1, -6, -4
		["Left Hip"] = CFrame.new(-0.4775,0.7161,-0.0029,0.9897,-0.1175,0.0817,0.1166,0.9931,0.0161,-0.083,-0.0064,0.9965), -- Left Leg rot -1, 5, 7
		["Neck"] = CFrame.new(0,0,0,1,0.0001,0.0002,0,0.7569,-0.6535,-0.0002,0.6535,0.7569), -- Head rot 41, 0, 0
		["RootJoint"] = CFrame.new(0,0.4483,16.6945,1,-0.0027,-0.0005,0.0027,0.9996,-0.0268,0.0006,0.0268,0.9996), -- Torso rot 2, 0, 0
	} },
	{ dt = 0.0327, j = {
		["Right Shoulder"] = CFrame.new(-0.8059,-54.5666,-0.5931,0.5114,0.2459,-0.8234,0.8582,-0.1948,0.4749,-0.0436,-0.9495,-0.3107), -- Right Arm rot -123, -55, -26
		["Left Shoulder"] = CFrame.new(0.8654,-54.6429,0.5955,0.8265,0.5116,0.235,0.0065,-0.4261,0.9047,0.5629,-0.7462,-0.3555), -- Left Arm rot -111, 14, -32
		["Right Hip"] = CFrame.new(-0.1687,-0.0604,0.0377,0.9739,0.2188,-0.0597,-0.2177,0.9757,0.0233,0.0634,-0.0097,0.9979), -- Right Leg rot -1, -3, -13
		["Left Hip"] = CFrame.new(-0.4336,0.2542,-0.0084,0.9907,-0.1216,0.0618,0.121,0.9926,0.0121,-0.0628,-0.0046,0.998), -- Left Leg rot -1, 4, 7
		["Neck"] = CFrame.new(0,0,0,1,0.0007,0.0014,0.0004,0.7684,-0.6399,-0.0015,0.6399,0.7684), -- Head rot 40, 0, 0
		["RootJoint"] = CFrame.new(0,0.4868,7.2615,0.9998,-0.0211,-0.0049,0.0213,0.9989,0.0422,0.004,-0.0423,0.9991), -- Torso rot -2, 0, 1
	} },
	{ dt = 0.0327, j = {
		["Right Shoulder"] = CFrame.new(-2.8883,-33.7854,0.3389,0.5017,0.1456,-0.8527,0.8483,-0.2755,0.4521,-0.1691,-0.9502,-0.2618), -- Right Arm rot -120, -59, -16
		["Left Shoulder"] = CFrame.new(2.9699,-33.9035,-0.3351,0.8012,0.4713,0.3686,-0.112,-0.4871,0.8661,0.5878,-0.7353,-0.3375), -- Left Arm rot -111, 22, -30
		["Right Hip"] = CFrame.new(-0.2433,-0.0663,0.0474,0.8771,0.4767,-0.0597,-0.4756,0.8791,0.0313,0.0674,0.001,0.9977), -- Right Leg rot -2, -3, -29
		["Left Hip"] = CFrame.new(-0.4086,-0.0092,-0.0116,0.9943,-0.104,0.0226,0.1039,0.9946,0.0017,-0.0226,0.0007,0.9997), -- Left Leg rot 0, 1, 6
		["Neck"] = CFrame.new(0,0,0,1,0.0022,0.0048,0.0011,0.7984,-0.6021,-0.0051,0.6021,0.7984), -- Head rot 37, 0, 0
		["RootJoint"] = CFrame.new(0,0.4931,0.4134,0.9974,-0.0704,-0.018,0.0716,0.9941,0.0809,0.0122,-0.082,0.9966), -- Torso rot -5, -1, 4
	} },
	{ dt = 0.0327, j = {
		["Right Shoulder"] = CFrame.new(9.2115,-15.1951,2.8945,0.4816,0.1146,-0.8689,0.8662,-0.2131,0.452,-0.1334,-0.9703,-0.2019), -- Right Arm rot -114, -60, -13
		["Left Shoulder"] = CFrame.new(-9.1292,-15.3212,-2.8905,0.7684,0.4425,0.4624,-0.2166,-0.5001,0.8384,0.6023,-0.7444,-0.2884), -- Left Arm rot -109, 28, -30
		["Right Hip"] = CFrame.new(-0.0351,0.331,0.1047,0.8471,0.398,-0.352,-0.3538,0.9168,0.1851,0.3964,-0.0322,0.9175), -- Right Leg rot -11, -21, -25
		["Left Hip"] = CFrame.new(-0.5329,0.9619,0.1367,0.6956,0.6753,-0.2451,-0.7183,0.6605,-0.2185,0.0144,0.3281,0.9446), -- Left Leg rot 13, -14, -44
		["Neck"] = CFrame.new(0,0,0,0.9612,0.2679,0.0658,-0.2402,0.9302,-0.2775,-0.1355,0.2509,0.9585), -- Head rot 16, 4, -16
		["RootJoint"] = CFrame.new(-0.1068,0.5007,-1.1113,0.9473,-0.271,-0.1709,0.1139,0.7835,-0.6109,0.2995,0.5592,0.773), -- Torso rot 38, -10, 16
	} },
	{ dt = 0.0327, j = {
		["Right Shoulder"] = CFrame.new(23.2693,-6.293,4.6734,0.4494,0.0389,-0.8925,0.8928,-0.0529,0.4473,-0.0298,-0.9978,-0.0585), -- Right Arm rot -97, -63, -5
		["Left Shoulder"] = CFrame.new(-23.187,-6.4134,-4.6696,0.7356,0.4319,0.5219,-0.2994,-0.4838,0.8224,0.6077,-0.7612,-0.2265), -- Left Arm rot -105, 31, -30
		["Right Hip"] = CFrame.new(0.4741,0.5291,0.0609,0.9286,-0.0605,-0.3661,0.1156,0.9847,0.1306,0.3526,-0.1636,0.9214), -- Right Leg rot -8, -21, 4
		["Left Hip"] = CFrame.new(-0.1329,1.07,0.1574,0.0815,0.9689,-0.2338,-0.9846,0.0419,-0.1697,-0.1546,0.244,0.9574), -- Left Leg rot 10, -14, -85
		["Neck"] = CFrame.new(0,0,0,0.9036,0.426,0.0457,-0.3912,0.8638,-0.3174,-0.1747,0.2689,0.9472), -- Head rot 19, 3, -25
		["RootJoint"] = CFrame.new(-0.1667,0.5589,-1.3368,0.96,-0.2647,-0.0916,-0.0263,0.2402,-0.9704,0.2789,0.9339,0.2237), -- Torso rot 77, -5, 15
	} },
	{ dt = 0.0327, j = {
		["Right Shoulder"] = CFrame.new(24.0219,-5.9014,4.7604,0.4249,-0.0555,-0.9035,0.9001,0.1322,0.4152,0.0964,-0.9897,0.1061), -- Right Arm rot -76, -65, 7
		["Left Shoulder"] = CFrame.new(-23.9396,-6.0214,-4.7566,0.707,0.4386,0.5548,-0.3666,-0.4436,0.8178,0.6048,-0.7816,-0.1528), -- Left Arm rot -101, 34, -32
		["Right Hip"] = CFrame.new(0.6634,0.5093,0.0317,0.9749,-0.0977,-0.1999,0.1087,0.9931,0.0448,0.1941,-0.0654,0.9788), -- Right Leg rot -3, -12, 6
		["Left Hip"] = CFrame.new(0.1293,1.1481,0.1466,-0.073,0.9954,-0.0618,-0.9882,-0.0805,-0.1305,-0.1349,0.0515,0.9895), -- Left Leg rot 8, -4, -94
		["Neck"] = CFrame.new(0,0,0,0.8792,0.4638,-0.1091,-0.4556,0.7515,-0.4771,-0.1393,0.4692,0.872), -- Head rot 29, -6, -28
		["RootJoint"] = CFrame.new(-0.1739,0.67,-1.425,0.9959,-0.0788,-0.0438,-0.0307,0.1601,-0.9866,0.0848,0.9839,0.1571), -- Torso rot 81, -3, 5
	} },
	{ dt = 0.0327, j = {
		["Right Shoulder"] = CFrame.new(24.0218,-5.9014,4.7604,0.4154,-0.1268,-0.9008,0.8896,0.2633,0.3732,0.1899,-0.9563,0.2222), -- Right Arm rot -59, -64, 17
		["Left Shoulder"] = CFrame.new(-23.9396,-6.0214,-4.7566,0.6839,0.4597,0.5665,-0.4228,-0.3831,0.8213,0.5945,-0.8012,-0.0677), -- Left Arm rot -95, 35, -34
		["Right Hip"] = CFrame.new(0.6641,0.5824,0.045,0.9577,-0.1796,-0.2249,0.1905,0.9813,0.0277,0.2157,-0.0694,0.974), -- Right Leg rot -2, -13, 11
		["Left Hip"] = CFrame.new(0.0936,1.1625,0.1413,-0.1389,0.9848,-0.1048,-0.9815,-0.151,-0.118,-0.132,0.0864,0.9875), -- Left Leg rot 7, -6, -98
		["Neck"] = CFrame.new(0,0,0,0.7395,0.6302,-0.2368,-0.6583,0.6032,-0.4503,-0.141,0.4889,0.8609), -- Head rot 28, -14, -40
		["RootJoint"] = CFrame.new(-0.1777,0.7534,-1.4153,0.9946,-0.0998,-0.0266,-0.0162,0.1034,-0.9945,0.102,0.9896,0.1012), -- Torso rot 84, -2, 6
	} },
	{ dt = 0.0327, j = {
		["Right Shoulder"] = CFrame.new(-2.4198,0.3934,22.5431,0.4191,-0.1767,-0.8906,0.8926,0.2594,0.3686,0.1659,-0.9495,0.2664), -- Right Arm rot -54, -63, 23
		["Left Shoulder"] = CFrame.new(-23.9396,-6.0214,-4.7566,0.6666,0.4911,0.5608,-0.4713,-0.3052,0.8275,0.5776,-0.8158,0.028), -- Left Arm rot -88, 34, -36
		["Right Hip"] = CFrame.new(0.6449,0.6829,0.0762,0.9444,-0.2129,-0.2506,0.225,0.9742,0.0202,0.2398,-0.0755,0.9679), -- Right Leg rot -1, -15, 13
		["Left Hip"] = CFrame.new(-0.0379,1.2208,0.1548,-0.1567,0.9746,-0.16,-0.9824,-0.1704,-0.0758,-0.1012,0.1453,0.9842), -- Left Leg rot 4, -9, -99
		["Neck"] = CFrame.new(0,0,0,0.6412,0.7465,-0.1779,-0.7638,0.5983,-0.2421,-0.0743,0.2911,0.9538), -- Head rot 14, -10, -49
		["RootJoint"] = CFrame.new(-0.1792,0.8026,-1.3767,0.9926,-0.1199,-0.0212,-0.0096,0.0962,-0.9953,0.1214,0.9881,0.0944), -- Torso rot 85, -1, 7
	} },
	{ dt = 0.0327, j = {
		["Right Shoulder"] = CFrame.new(-0.1781,0.0572,2.9786,0.4114,-0.3882,-0.8247,0.9005,0.0331,0.4337,-0.1411,-0.921,0.3631), -- Right Arm rot -50, -56, 43
		["Left Shoulder"] = CFrame.new(-23.9396,-6.0214,-4.7566,0.6541,0.5287,0.5409,-0.5143,-0.2136,0.8306,0.5547,-0.8215,0.1322), -- Left Arm rot -81, 33, -39
		["Right Hip"] = CFrame.new(0.5206,0.7451,0.1021,0.9332,-0.1877,-0.3066,0.2026,0.9791,0.0175,0.2969,-0.0784,0.9517), -- Right Leg rot -1, -18, 11
		["Left Hip"] = CFrame.new(-0.2013,1.3178,0.1499,-0.0847,0.9692,-0.2313,-0.9942,-0.0977,-0.0451,-0.0663,0.2261,0.9718), -- Left Leg rot 3, -13, -95
		["Neck"] = CFrame.new(0,0,0,0.6073,0.7871,-0.1083,-0.7944,0.6033,-0.0701,0.0102,0.1286,0.9916), -- Head rot 4, -6, -52
		["RootJoint"] = CFrame.new(-0.1795,0.8213,-1.2887,0.9862,-0.1656,-0.0019,0.0216,0.1396,-0.99,0.1642,0.9763,0.1412), -- Torso rot 82, 0, 10
	} },
	{ dt = 0.0327, j = {
		["Right Shoulder"] = CFrame.new(-0.209,-0.4307,-0.0085,0.3502,-0.5526,-0.7563,0.8503,-0.1512,0.5042,-0.3929,-0.8196,0.417), -- Right Arm rot -50, -49, 58
		["Left Shoulder"] = CFrame.new(-23.9396,-6.0214,-4.7566,0.6451,0.5681,0.5111,-0.5537,-0.1134,0.8249,0.5266,-0.8151,0.2414), -- Left Arm rot -74, 31, -41
		["Right Hip"] = CFrame.new(0.3891,0.7398,0.1049,0.8881,-0.2258,-0.4003,0.2294,0.9725,-0.0396,0.3983,-0.0567,0.9155), -- Right Leg rot 2, -24, 14
		["Left Hip"] = CFrame.new(-0.2617,1.3131,0.0515,0.0798,0.9559,-0.2827,-0.9839,0.0301,-0.1761,-0.1598,0.2922,0.9429), -- Left Leg rot 11, -16, -85
		["Neck"] = CFrame.new(0,0,0,0.5512,0.7691,-0.3235,-0.8037,0.5936,0.0416,0.2241,0.2371,0.9453), -- Head rot -3, -19, -54
		["RootJoint"] = CFrame.new(0.0437,0.7138,-1.1245,0.9198,-0.276,0.2788,0.3023,0.0458,-0.9521,0.25,0.9601,0.1256), -- Torso rot 82, 16, 17
	} },
	{ dt = 0.0327, j = {
		["Right Shoulder"] = CFrame.new(-0.3976,-0.3218,-0.1802,0.3621,-0.4249,-0.8297,0.9,-0.0722,0.4298,-0.2425,-0.9024,0.3562), -- Right Arm rot -50, -56, 50
		["Left Shoulder"] = CFrame.new(-23.9396,-6.0214,-4.7566,0.6375,0.6056,0.4763,-0.5915,-0.0116,0.8063,0.4938,-0.7957,0.3508), -- Left Arm rot -66, 28, -44
		["Right Hip"] = CFrame.new(0.2969,0.7107,0.1064,0.8315,-0.3043,-0.4648,0.2791,0.9522,-0.124,0.4804,-0.0266,0.8767), -- Right Leg rot 8, -28, 20
		["Left Hip"] = CFrame.new(-0.2733,1.2379,-0.0561,0.226,0.9381,-0.2624,-0.9301,0.1277,-0.3443,-0.2895,0.3219,0.9015), -- Left Leg rot 21, -15, -76
		["Neck"] = CFrame.new(0,0,0,0.6181,0.7711,-0.1526,-0.7805,0.6251,-0.0024,0.0935,0.1206,0.9883), -- Head rot 0, -9, -51
		["RootJoint"] = CFrame.new(0.2285,0.6147,-1.1477,0.9222,-0.2544,0.2912,0.32,0.0792,-0.9441,0.2171,0.9638,0.1545), -- Torso rot 81, 17, 15
	} },
	{ dt = 0.0327, j = {
		["Right Shoulder"] = CFrame.new(-0.4329,-0.1757,-0.3456,0.3033,-0.15,-0.941,0.9401,0.2082,0.2698,0.1554,-0.9665,0.2042), -- Right Arm rot -53, -70, 26
		["Left Shoulder"] = CFrame.new(-23.9396,-6.0214,-4.7566,0.6287,0.6391,0.4431,-0.6294,0.0836,0.7726,0.4566,-0.7646,0.4548), -- Left Arm rot -60, 26, -45
		["Right Hip"] = CFrame.new(0.2385,0.6732,0.1084,0.8418,-0.3233,-0.4323,0.3078,0.9453,-0.1075,0.4435,-0.0426,0.8953), -- Right Leg rot 7, -26, 21
		["Left Hip"] = CFrame.new(-0.2029,1.177,-0.0927,0.2409,0.9415,-0.2357,-0.9331,0.1579,-0.3232,-0.2671,0.2978,0.9165), -- Left Leg rot 19, -14, -76
		["Neck"] = CFrame.new(0,0,0,0.7145,0.6934,-0.093,-0.6961,0.7179,0.0049,0.0702,0.0612,0.9957), -- Head rot 0, -5, -44
		["RootJoint"] = CFrame.new(0.2666,0.535,-1.244,0.9589,-0.1833,0.2166,0.2475,0.167,-0.9544,0.1387,0.9688,0.2055), -- Torso rot 78, 13, 11
	} },
	{ dt = 0.0327, j = {
		["Right Shoulder"] = CFrame.new(-0.3816,-0.1492,-0.3033,0.191,-0.1055,-0.9759,0.8728,0.4732,0.1197,0.4492,-0.8746,0.1825), -- Right Arm rot -33, -77, 29
		["Left Shoulder"] = CFrame.new(-23.9396,-6.0214,-4.7566,0.6157,0.6679,0.4181,-0.6697,0.1639,0.7243,0.4153,-0.726,0.5482), -- Left Arm rot -53, 25, -47
		["Right Hip"] = CFrame.new(0.2072,0.6392,0.1103,0.8742,-0.3519,-0.3345,0.3606,0.932,-0.0381,0.3251,-0.0872,0.9416), -- Right Leg rot 2, -20, 22
		["Left Hip"] = CFrame.new(-0.0264,1.1508,-0.1048,0.225,0.9584,-0.1757,-0.9569,0.1834,-0.225,-0.1834,0.2187,0.9584), -- Left Leg rot 13, -10, -77
		["Neck"] = CFrame.new(0,0,0,0.8202,0.5606,-0.114,-0.5629,0.8264,0.0141,0.1021,0.0525,0.9934), -- Head rot -1, -7, -34
		["RootJoint"] = CFrame.new(0.2673,0.4624,-1.3009,0.9713,-0.1527,0.1823,0.2085,0.1783,-0.9617,0.1143,0.9721,0.205), -- Torso rot 78, 11, 9
	} },
	{ dt = 0.0327, j = {
		["Right Shoulder"] = CFrame.new(-0.2439,-0.1216,-0.1456,0.1208,-0.2165,-0.9688,0.7465,0.6631,-0.0551,0.6544,-0.7165,0.2417), -- Right Arm rot 13, -76, 61
		["Left Shoulder"] = CFrame.new(-23.9396,-6.0214,-4.7566,0.5944,0.6929,0.4082,-0.7142,0.2216,0.6639,0.3695,-0.6862,0.6266), -- Left Arm rot -47, 24, -49
		["Right Hip"] = CFrame.new(0.196,0.6206,0.1113,0.8894,-0.3759,-0.26,0.3935,0.9192,0.0172,0.2325,-0.1176,0.9655), -- Right Leg rot -1, -15, 23
		["Left Hip"] = CFrame.new(0.1049,1.1447,-0.1071,0.2136,0.9685,-0.1283,-0.9696,0.1941,-0.1493,-0.1197,0.1563,0.9804), -- Left Leg rot 9, -7, -78
		["Neck"] = CFrame.new(0,0,0,0.9202,0.361,-0.1513,-0.3631,0.9316,0.0143,0.1461,0.0418,0.9884), -- Head rot -1, -9, -21
		["RootJoint"] = CFrame.new(0.2642,0.3968,-1.3325,0.9748,-0.1558,0.1598,0.1856,0.1684,-0.9681,0.1239,0.9733,0.193), -- Torso rot 79, 9, 9
	} },
	{ dt = 0.0327, j = {
		["Right Shoulder"] = CFrame.new(-0.131,-0.097,-0.0221,0.1211,-0.3229,-0.9387,0.6474,0.7425,-0.1719,0.7525,-0.5869,0.299), -- Right Arm rot 30, -70, 69
		["Left Shoulder"] = CFrame.new(-15.1346,-1.3252,8.0534,0.5602,0.7149,0.4185,-0.7643,0.2511,0.594,0.3196,-0.6526,0.687), -- Left Arm rot -41, 25, -52
		["Right Hip"] = CFrame.new(0.1951,0.6188,0.1114,0.8906,-0.3787,-0.2517,0.3968,0.9176,0.0235,0.222,-0.1208,0.9675), -- Right Leg rot -1, -15, 23
		["Left Hip"] = CFrame.new(0.1194,1.1445,-0.1071,0.2125,0.9694,-0.1229,-0.9707,0.1949,-0.1408,-0.1125,0.1492,0.9824), -- Left Leg rot 8, -7, -78
		["Neck"] = CFrame.new(0,0,0,0.9779,0.0836,-0.1918,-0.0838,0.9965,0.007,0.1917,0.0092,0.9814), -- Head rot 0, -11, -5
		["RootJoint"] = CFrame.new(0.2548,0.3377,-1.348,0.9755,-0.1698,0.1401,0.1668,0.1545,-0.9738,0.1437,0.9733,0.179), -- Torso rot 80, 8, 10
	} },
	{ dt = 0.0327, j = {
		["Right Shoulder"] = CFrame.new(-0.1012,-0.0867,-0.0008,0.1593,-0.3508,-0.9228,0.6233,0.7606,-0.1815,0.7656,-0.5463,0.3398), -- Right Arm rot 28, -67, 66
		["Left Shoulder"] = CFrame.new(-1.2596,2.538,12.5723,0.5072,0.7334,0.4526,-0.8197,0.2482,0.5163,0.2663,-0.6328,0.7271), -- Left Arm rot -35, 27, -55
		["Right Hip"] = CFrame.new(0.1951,0.6188,0.1114,0.8906,-0.3787,-0.2517,0.3968,0.9176,0.0235,0.222,-0.1208,0.9675), -- Right Leg rot -1, -15, 23
		["Left Hip"] = CFrame.new(0.1194,1.1445,-0.1071,0.2125,0.9694,-0.1229,-0.9707,0.1949,-0.1408,-0.1125,0.1492,0.9824), -- Left Leg rot 8, -7, -78
		["Neck"] = CFrame.new(0,0,0,0.9496,-0.2236,-0.2195,0.2263,0.974,-0.0132,0.2167,-0.0372,0.9755), -- Head rot 1, -13, 13
		["RootJoint"] = CFrame.new(0.2355,0.2847,-1.3533,0.9777,-0.1738,0.1179,0.1438,0.1447,-0.979,0.1531,0.9741,0.1665), -- Torso rot 80, 7, 10
	} },
	{ dt = 0.0327, j = {
		["Right Shoulder"] = CFrame.new(-0.0845,-0.0786,0.0055,0.2126,-0.3697,-0.9045,0.6153,0.7698,-0.17,0.7591,-0.5204,0.3911), -- Right Arm rot 23, -65, 60
		["Left Shoulder"] = CFrame.new(-0.3042,-0.0137,0.0576,0.3801,0.7698,0.5128,-0.8904,0.1543,0.4283,0.2506,-0.6194,0.744), -- Left Arm rot -30, 31, -64
		["Right Hip"] = CFrame.new(0.1952,0.6146,0.1078,0.8952,-0.3806,-0.2319,0.3943,0.9189,0.0141,0.2077,-0.104,0.9726), -- Right Leg rot -1, -13, 23
		["Left Hip"] = CFrame.new(0.1368,1.1344,-0.1112,0.2217,0.9725,-0.0718,-0.9668,0.2096,-0.1459,-0.1268,0.1017,0.9867), -- Left Leg rot 8, -4, -77
		["Neck"] = CFrame.new(0,0,0,0.8612,-0.5068,-0.0391,0.4987,0.8574,-0.1272,0.098,0.09,0.9911), -- Head rot 7, -2, 30
		["RootJoint"] = CFrame.new(0.167,0.2376,-1.3415,0.9964,-0.0802,0.029,0.0428,0.1768,-0.9833,0.0737,0.981,0.1796), -- Torso rot 80, 2, 5
	} },
	{ dt = 0.0327, j = {
		["Right Shoulder"] = CFrame.new(-0.0697,-0.0706,0.0103,0.2777,-0.3893,-0.8782,0.6123,0.7762,-0.1504,0.7402,-0.496,0.454), -- Right Arm rot 18, -61, 54
		["Left Shoulder"] = CFrame.new(0.0934,-0.6686,-0.3853,-0.0881,0.8219,0.5628,-0.8883,-0.3205,0.329,0.4508,-0.4709,0.7583), -- Left Arm rot -23, 34, -96
		["Right Hip"] = CFrame.new(0.1971,0.5723,0.0701,0.9301,-0.3612,-0.0672,0.3585,0.9322,-0.0497,0.0806,0.0222,0.9965), -- Right Leg rot 3, -4, 21
		["Left Hip"] = CFrame.new(0.2617,1.0085,-0.1393,0.2674,0.9152,0.3016,-0.9326,0.3245,-0.158,-0.2424,-0.239,0.9403), -- Left Leg rot 10, 18, -74
		["Neck"] = CFrame.new(0,0,0,0.6737,-0.3929,0.6259,0.6967,0.6202,-0.3605,-0.2465,0.6789,0.6916), -- Head rot 28, 39, 30
		["RootJoint"] = CFrame.new(-0.1126,0.196,-1.2251,0.9553,0.22,-0.1976,-0.2633,0.3287,-0.907,-0.1346,0.9185,0.3719), -- Torso rot 68, -11, -13
	} },
	{ dt = 0.0327, j = {
		["Right Shoulder"] = CFrame.new(-0.0567,-0.0628,0.0138,0.3521,-0.4087,-0.842,0.6116,0.7815,-0.1236,0.7085,-0.4714,0.5251), -- Right Arm rot 13, -57, 49
		["Left Shoulder"] = CFrame.new(0.3536,-0.68,-0.4011,-0.0986,0.7887,0.6068,-0.9008,-0.3299,0.2825,0.4229,-0.5188,0.743), -- Left Arm rot -21, 37, -97
		["Right Hip"] = CFrame.new(0.2065,0.5277,0.0207,0.9655,-0.2604,0.0084,0.2553,0.9521,0.1684,-0.0518,-0.1605,0.9857), -- Right Leg rot -10, 0, 15
		["Left Hip"] = CFrame.new(0.1077,0.7064,0.0062,0.3401,0.9204,0.193,-0.8771,0.3845,-0.288,-0.3393,-0.0713,0.938), -- Left Leg rot 17, 11, -70
		["Neck"] = CFrame.new(0,0,0,0.8712,-0.4615,0.1676,0.4901,0.7971,-0.3527,0.0292,0.3894,0.9206), -- Head rot 21, 10, 28
		["RootJoint"] = CFrame.new(-0.2167,0.1596,-1.0835,0.9753,-0.0092,-0.2208,-0.1918,0.4611,-0.8664,0.1098,0.8873,0.448), -- Torso rot 63, -13, 1
	} },
	{ dt = 0.0327, j = {
		["Right Shoulder"] = CFrame.new(-0.0455,-0.0554,0.016,0.4329,-0.4266,-0.7941,0.6101,0.7871,-0.0902,0.6635,-0.4455,0.6011), -- Right Arm rot 9, -53, 45
		["Left Shoulder"] = CFrame.new(0.4595,-0.568,-0.48,0.1923,0.6479,0.7371,-0.9742,0.0353,0.2231,0.1185,-0.7609,0.6379), -- Left Arm rot -19, 47, -73
		["Right Hip"] = CFrame.new(0.2416,0.5473,0.009,0.9821,-0.1839,0.041,0.1563,0.9167,0.3677,-0.1052,-0.3547,0.929), -- Right Leg rot -22, 2, 11
		["Left Hip"] = CFrame.new(-0.0261,0.5154,0.0846,0.4542,0.8896,0.048,-0.8094,0.4346,-0.3951,-0.3724,0.1406,0.9174), -- Left Leg rot 23, 3, -63
		["Neck"] = CFrame.new(0,0,0,0.8916,-0.4441,0.0886,0.4526,0.8806,-0.1404,-0.0157,0.1653,0.9861), -- Head rot 8, 5, 26
		["RootJoint"] = CFrame.new(-0.2085,0.128,-0.9812,0.9353,-0.0916,-0.3419,-0.2374,0.5542,-0.7978,0.2625,0.8274,0.4966), -- Torso rot 58, -20, 6
	} },
	{ dt = 0.0327, j = {
		["Right Shoulder"] = CFrame.new(-0.0359,-0.0482,0.0172,0.5169,-0.4414,-0.7335,0.6052,0.7944,-0.0516,0.6054,-0.4173,0.6777), -- Right Arm rot 4, -47, 40
		["Left Shoulder"] = CFrame.new(0.4858,-0.4398,-0.5796,0.4075,0.4263,0.8076,-0.886,0.3988,0.2366,-0.2212,-0.8119,0.5402), -- Left Arm rot -24, 54, -46
		["Right Hip"] = CFrame.new(0.3231,0.6255,0.036,0.9867,-0.1496,0.0636,0.108,0.8956,0.4315,-0.1215,-0.4189,0.8999), -- Right Leg rot -26, 4, 9
		["Left Hip"] = CFrame.new(-0.0567,0.435,0.0859,0.5035,0.8636,0.0252,-0.7734,0.4635,-0.4326,-0.3852,0.1983,0.9013), -- Left Leg rot 26, 1, -60
		["Neck"] = CFrame.new(0,0,0,0.8704,-0.4324,0.2355,0.4372,0.8987,0.0341,-0.2264,0.0733,0.9713), -- Head rot -2, 14, 26
		["RootJoint"] = CFrame.new(-0.1742,0.1008,-0.9271,0.9133,-0.0494,-0.4043,-0.297,0.5987,-0.7439,0.2788,0.7994,0.5321), -- Torso rot 54, -24, 3
	} },
	{ dt = 0.0327, j = {
		["Right Shoulder"] = CFrame.new(-0.0277,-0.0413,0.0174,0.6003,-0.4515,-0.6601,0.5942,0.8042,-0.0097,0.5353,-0.3865,0.7511), -- Right Arm rot 1, -41, 37
		["Left Shoulder"] = CFrame.new(0.4796,-0.3653,-0.6571,0.4854,0.4559,0.746,-0.8398,0.4803,0.2529,-0.243,-0.7493,0.6161), -- Left Arm rot -22, 48, -43
		["Right Hip"] = CFrame.new(0.4156,0.7185,0.0771,0.988,-0.136,0.0727,0.0879,0.8839,0.4594,-0.1267,-0.4475,0.8852), -- Right Leg rot -27, 4, 8
		["Left Hip"] = CFrame.new(-0.07,0.3996,0.0865,0.5244,0.851,0.0295,-0.7505,0.4782,-0.4561,-0.4022,0.217,0.8894), -- Left Leg rot 27, 2, -58
		["Neck"] = CFrame.new(0,0,0,0.8828,-0.3725,0.2862,0.3482,0.9279,0.1336,-0.3153,-0.0183,0.9488), -- Head rot -8, 17, 23
		["RootJoint"] = CFrame.new(-0.1481,0.0778,-0.9065,0.9121,-0.0239,-0.4094,-0.3201,0.5823,-0.7473,0.2563,0.8126,0.5234), -- Torso rot 55, -24, 2
	} },
	{ dt = 0.0327, j = {
		["Right Shoulder"] = CFrame.new(-0.0208,-0.0349,0.0169,0.6797,-0.4549,-0.5754,0.575,0.8175,0.033,0.4554,-0.3533,0.8172), -- Right Arm rot -2, -35, 34
		["Left Shoulder"] = CFrame.new(0.4598,-0.3489,-0.6933,0.4915,0.6212,0.6103,-0.8647,0.4315,0.2571,-0.1036,-0.6541,0.7493), -- Left Arm rot -19, 38, -52
		["Right Hip"] = CFrame.new(0.4779,0.7822,0.1076,0.9889,-0.1254,0.0793,0.0743,0.8812,0.4669,-0.1284,-0.4558,0.8807), -- Right Leg rot -28, 5, 7
		["Left Hip"] = CFrame.new(-0.074,0.3906,0.0866,0.5474,0.8357,0.0448,-0.7282,0.502,-0.4667,-0.4125,0.2228,0.8833), -- Left Leg rot 28, 3, -57
		["Neck"] = CFrame.new(0,0,0,0.9149,-0.2663,0.3035,0.2182,0.9585,0.1833,-0.3397,-0.1015,0.935), -- Head rot -11, 18, 16
		["RootJoint"] = CFrame.new(-0.1251,0.0586,-0.8963,0.9192,-0.0112,-0.3935,-0.3193,0.5635,-0.7619,0.2303,0.826,0.5144), -- Torso rot 56, -23, 1
	} },
	{ dt = 0.0327, j = {
		["Right Shoulder"] = CFrame.new(-0.0152,-0.0289,0.0157,0.752,-0.4497,-0.482,0.5461,0.8345,0.0733,0.3693,-0.3183,0.8731), -- Right Arm rot -5, -29, 31
		["Left Shoulder"] = CFrame.new(0.4579,-0.3575,-0.6819,0.5138,0.7098,0.4819,-0.8578,0.4329,0.2769,-0.0121,-0.5556,0.8313), -- Left Arm rot -18, 29, -54
		["Right Hip"] = CFrame.new(0.4866,0.7872,0.1115,0.9916,-0.0949,0.088,0.045,0.8905,0.4528,-0.1213,-0.445,0.8873), -- Right Leg rot -27, 5, 5
		["Left Hip"] = CFrame.new(-0.0758,0.3932,0.0807,0.5993,0.7981,0.0615,-0.6938,0.5562,-0.4576,-0.3994,0.2316,0.8871), -- Left Leg rot 27, 4, -53
		["Neck"] = CFrame.new(0,0,0,0.9374,-0.1663,0.3058,0.1075,0.9738,0.2003,-0.3311,-0.1549,0.9308), -- Head rot -12, 18, 10
		["RootJoint"] = CFrame.new(-0.0922,0.0429,-0.8728,0.934,0.0048,-0.3573,-0.2952,0.5738,-0.7639,0.2013,0.819,0.5374), -- Torso rot 55, -21, 0
	} },
	{ dt = 0.0327, j = {
		["Right Shoulder"] = CFrame.new(-0.0107,-0.0233,0.014,0.8148,-0.4345,-0.3839,0.5069,0.8552,0.108,0.2814,-0.2826,0.917), -- Right Arm rot -7, -23, 28
		["Left Shoulder"] = CFrame.new(0.4676,-0.3963,-0.6042,0.5765,0.7391,0.3483,-0.8148,0.4884,0.3123,0.0607,-0.4639,0.8838), -- Left Arm rot -19, 20, -52
		["Right Hip"] = CFrame.new(0.4857,0.7633,0.1083,0.9968,-0.0228,0.077,-0.0084,0.9244,0.3814,-0.0798,-0.3809,0.9212), -- Right Leg rot -22, 4, 1
		["Left Hip"] = CFrame.new(-0.0787,0.407,0.0521,0.6808,0.7276,0.0844,-0.644,0.6495,-0.4043,-0.3489,0.2209,0.9107), -- Left Leg rot 24, 5, -47
		["Neck"] = CFrame.new(0,0,0,0.954,-0.0995,0.2829,0.0402,0.9773,0.208,-0.2972,-0.1871,0.9363), -- Head rot -13, 16, 6
		["RootJoint"] = CFrame.new(-0.0488,0.0302,-0.825,0.9554,0.0158,-0.2949,-0.2339,0.6501,-0.7229,0.1803,0.7596,0.6248), -- Torso rot 49, -17, -1
	} },
	{ dt = 0.0327, j = {
		["Right Shoulder"] = CFrame.new(-0.0072,-0.0182,0.012,0.8671,-0.4078,-0.2862,0.4576,0.879,0.1341,0.1969,-0.2472,0.9487), -- Right Arm rot -8, -17, 25
		["Left Shoulder"] = CFrame.new(0.4811,-0.4403,-0.4862,0.6563,0.7263,0.2045,-0.7428,0.5745,0.3438,0.1322,-0.3775,0.9165), -- Left Arm rot -21, 12, -48
		["Right Hip"] = CFrame.new(0.4827,0.7149,0.1016,0.9969,0.0649,0.0453,-0.0748,0.959,0.2734,-0.0257,-0.2759,0.9608), -- Right Leg rot -16, 3, -4
		["Left Hip"] = CFrame.new(-0.0817,0.4254,0.0119,0.7751,0.6236,0.1018,-0.5692,0.7591,-0.3158,-0.2742,0.1868,0.9434), -- Left Leg rot 19, 6, -39
		["Neck"] = CFrame.new(0,0,0,0.969,-0.0592,0.2397,0.0072,0.9772,0.2122,-0.2468,-0.2039,0.9474), -- Head rot -13, 14, 3
		["RootJoint"] = CFrame.new(-0.0048,0.0203,-0.753,0.9759,0.0158,-0.2177,-0.1532,0.7601,-0.6315,0.1555,0.6496,0.7442), -- Torso rot 40, -13, -1
	} },
	{ dt = 0.0327, j = {
		["Right Shoulder"] = CFrame.new(-0.0046,-0.0137,0.0097,0.909,-0.3688,-0.1941,0.3989,0.9048,0.149,0.1206,-0.2129,0.9696), -- Right Arm rot -9, -11, 22
		["Left Shoulder"] = CFrame.new(0.4931,-0.4582,-0.36,0.7324,0.6783,0.059,-0.6509,0.672,0.3533,0.2,-0.2971,0.9337), -- Left Arm rot -21, 3, -43
		["Right Hip"] = CFrame.new(0.4761,0.64,0.0912,0.9908,0.1354,0.0061,-0.1346,0.9774,0.1629,0.0161,-0.1622,0.9866), -- Right Leg rot -9, 0, -8
		["Left Hip"] = CFrame.new(-0.0842,0.4399,-0.0247,0.863,0.4947,0.1026,-0.4668,0.8584,-0.2126,-0.1933,0.1356,0.9717), -- Left Leg rot 12, 6, -30
		["Neck"] = CFrame.new(0,0,0,0.9819,-0.0374,0.1855,-0.0032,0.9769,0.2136,-0.1892,-0.2104,0.9591), -- Head rot -13, 11, 2
		["RootJoint"] = CFrame.new(0.0293,0.0129,-0.6574,0.9898,0.0073,-0.1422,-0.0779,0.8635,-0.4983,0.1191,0.5044,0.8552), -- Torso rot 30, -8, 0
	} },
	{ dt = 0.0327, j = {
		["Right Shoulder"] = CFrame.new(-0.0027,-0.0097,0.0074,0.9417,-0.3169,-0.1128,0.3315,0.9313,0.1512,0.0571,-0.1798,0.982), -- Right Arm rot -9, -6, 19
		["Left Shoulder"] = CFrame.new(0.4983,-0.4187,-0.2579,0.7894,0.6093,-0.0751,-0.5567,0.7621,0.3306,0.2587,-0.2192,0.9408), -- Left Arm rot -19, -4, -38
		["Right Hip"] = CFrame.new(0.4646,0.5365,0.0766,0.9865,0.1627,-0.016,-0.1608,0.9833,0.0855,0.0296,-0.0817,0.9962), -- Right Leg rot -5, -1, -9
		["Left Hip"] = CFrame.new(-0.0852,0.4424,-0.0426,0.9293,0.3593,0.0855,-0.3482,0.9295,-0.1217,-0.1232,0.0833,0.9889), -- Left Leg rot 7, 5, -21
		["Neck"] = CFrame.new(0,0,0,0.9911,-0.0257,0.1305,-0.0027,0.977,0.2131,-0.1329,-0.2115,0.9683), -- Head rot -12, 7, 1
		["RootJoint"] = CFrame.new(0.0431,0.0075,-0.5388,0.9966,0.003,-0.0827,-0.0321,0.9353,-0.3524,0.0763,0.3538,0.9322), -- Torso rot 21, -5, 0
	} },
}
end,
fx = function()
return {
			-- [1] SFX  "ArmsFlyIn"  (starts at 0.00s)
			{ t = 0, kind = "sfx", name = "ArmsFlyIn", dur = 2.41488, pos = true,
				props = {
					{"SoundId", "rbxassetid://82392338052024"},
					{"Volume", 1},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

}
end,
}
data[2] = { length = 2.3333,
frames = function()
return {
	{ dt = 0, j = {
		["Right Shoulder"] = CFrame.new(-0.3724,-0.0055,0.1649,-0.2001,-0.9184,-0.3413,0.4341,0.2292,-0.8712,0.8784,-0.3225,0.3528), -- Right Arm rot 68, -20, 102
		["Left Shoulder"] = CFrame.new(0.0932,-0.2269,-0.0286,0.7565,0.5725,0.316,-0.6057,0.7956,0.0088,-0.2464,-0.1981,0.9487), -- Left Arm rot -1, 18, -37
		["Right Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Right Leg rot 0, 0, 0
		["Left Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Left Leg rot 0, 0, 0
		["Neck"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Head rot 0, 0, 0
		["RootJoint"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Torso rot 0, 0, 0
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.188,-0.0911,0.0901,-0.0239,-0.9913,-0.1296,0.7016,0.0757,-0.7085,0.7121,-0.1079,0.6937), -- Right Arm rot 46, -7, 91
		["Left Shoulder"] = CFrame.new(0.0555,-0.2403,-0.0354,0.7281,0.5849,0.3576,-0.6257,0.7801,-0.002,-0.2802,-0.2222,0.9339), -- Left Arm rot 0, 21, -39
		["Right Hip"] = CFrame.new(-0.0421,0.0196,-0.0458,0.9858,-0.0006,-0.1678,-0.0088,0.9984,-0.0551,0.1675,0.0558,0.9843), -- Right Leg rot 3, -10, 0
		["Left Hip"] = CFrame.new(-0.1504,0.0847,0.0666,0.9974,0.0422,-0.0591,-0.0402,0.9986,0.0345,0.0605,-0.0321,0.9977), -- Left Leg rot -2, -3, -2
		["Neck"] = CFrame.new(0,0,0,0.9924,0.1144,-0.0463,-0.115,0.9933,-0.0122,0.0446,0.0174,0.9989), -- Head rot 1, -3, -7
		["RootJoint"] = CFrame.new(0.0129,-0.014,-0.0402,0.9899,-0.1339,0.0474,0.1357,0.9901,-0.0354,-0.0421,0.0415,0.9982), -- Torso rot 2, 3, 8
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.1996,-0.2501,-0.049,0.0466,-0.9157,0.3992,0.9989,0.0419,-0.0206,0.0021,0.3998,0.9166), -- Right Arm rot 1, 24, 87
		["Left Shoulder"] = CFrame.new(-0.0256,-0.2651,-0.0481,0.6379,0.6236,0.452,-0.6835,0.7288,-0.0408,-0.3548,-0.2829,0.8911), -- Left Arm rot 3, 27, -44
		["Right Hip"] = CFrame.new(-0.0349,0.0794,-0.0766,0.8865,-0.036,-0.4614,-0.0526,0.9827,-0.1776,0.4598,0.1817,0.8692), -- Right Leg rot 12, -27, 2
		["Left Hip"] = CFrame.new(-0.4524,0.2972,0.1163,0.9706,0.1742,-0.166,-0.1602,0.9825,0.0945,0.1796,-0.0652,0.9816), -- Left Leg rot -6, -10, -10
		["Neck"] = CFrame.new(0,0,0,0.9415,0.3013,-0.1511,-0.3056,0.9521,-0.0055,0.1422,0.0514,0.9885), -- Head rot 0, -9, -18
		["RootJoint"] = CFrame.new(0.0367,-0.0399,-0.1426,0.918,-0.3659,0.1532,0.3849,0.9151,-0.1205,-0.0961,0.1695,0.9808), -- Torso rot 7, 9, 22
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.5418,-0.3357,-0.1238,-0.0837,-0.8605,0.5026,0.8755,0.1774,0.4496,-0.476,0.4776,0.7385), -- Right Arm rot -31, 30, 96
		["Left Shoulder"] = CFrame.new(-0.1019,-0.2784,-0.0549,0.4725,0.6867,0.5524,-0.7694,0.6271,-0.1215,-0.4298,-0.3677,0.8247), -- Left Arm rot 8, 34, -55
		["Right Hip"] = CFrame.new(0.158,0.2004,0.0668,0.7932,-0.1034,-0.6001,-0.0953,0.9523,-0.29,0.6015,0.2872,0.7455), -- Right Leg rot 21, -37, 7
		["Left Hip"] = CFrame.new(-0.6176,0.5261,0.0904,0.8987,0.376,-0.2258,-0.3575,0.9262,0.1197,0.2541,-0.0268,0.9668), -- Left Leg rot -7, -13, -23
		["Neck"] = CFrame.new(0,0,0,0.9062,0.3627,-0.2172,-0.362,0.9311,0.0444,0.2184,0.0384,0.9751), -- Head rot -3, -13, -22
		["RootJoint"] = CFrame.new(0.0496,-0.0538,-0.2799,0.8498,-0.4652,0.2478,0.5211,0.8124,-0.2616,-0.0796,0.3515,0.9328), -- Torso rot 16, 14, 29
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.7083,-0.2126,-0.1024,-0.0281,-0.9612,0.2745,0.7249,0.1694,0.6677,-0.6883,0.2178,0.692), -- Right Arm rot -44, 16, 92
		["Left Shoulder"] = CFrame.new(-0.1459,-0.2625,-0.0356,0.2157,0.76,0.6131,-0.8546,0.4507,-0.2579,-0.4723,-0.4683,0.7467), -- Left Arm rot 19, 38, -74
		["Right Hip"] = CFrame.new(0.0436,0.2389,0.1237,0.7753,-0.1371,-0.6166,-0.0464,0.9612,-0.272,0.6299,0.2394,0.7388), -- Right Leg rot 20, -38, 10
		["Left Hip"] = CFrame.new(-0.6727,0.6429,0.0205,0.7362,0.6267,-0.2553,-0.6358,0.7698,0.0564,0.2319,0.1208,0.9652), -- Left Leg rot -3, -15, -40
		["Neck"] = CFrame.new(0,0,0,0.9292,0.3422,-0.1397,-0.3249,0.9364,0.1328,0.1762,-0.0781,0.9812), -- Head rot -8, -8, -20
		["RootJoint"] = CFrame.new(0,0.0866,-0.426,0.8546,-0.4578,0.2452,0.5172,0.7076,-0.4814,0.0468,0.5382,0.8415), -- Torso rot 30, 14, 28
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.7696,0.0585,-0.0424,0.1444,-0.9895,-0.0079,0.5396,0.072,0.8388,-0.8294,-0.1254,0.5444), -- Right Arm rot -57, 0, 82
		["Left Shoulder"] = CFrame.new(-0.1683,-0.2226,0.0127,-0.1151,0.7929,0.5984,-0.8758,0.2032,-0.4377,-0.4687,-0.5745,0.6711), -- Left Arm rot 33, 37, -98
		["Right Hip"] = CFrame.new(-0.3321,-0.0736,0.0171,0.7254,-0.128,-0.6764,0.0424,0.989,-0.1416,0.6871,0.074,0.7228), -- Right Leg rot 11, -43, 10
		["Left Hip"] = CFrame.new(-0.7739,0.7323,-0.1186,0.5035,0.8116,-0.2963,-0.8562,0.5146,-0.0456,0.1155,0.2767,0.954), -- Left Leg rot 3, -17, -58
		["Neck"] = CFrame.new(0,0,0,0.9391,0.343,0.0216,-0.337,0.9067,0.2535,0.0673,-0.2453,0.9671), -- Head rot -15, 1, -20
		["RootJoint"] = CFrame.new(-0.0921,0.4051,-0.5595,0.8658,-0.4678,0.1777,0.4527,0.5807,-0.6767,0.2133,0.6663,0.7145), -- Torso rot 43, 10, 28
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.7784,0.3301,0.0496,0.3394,-0.8874,-0.3122,0.4882,-0.1175,0.8648,-0.8041,-0.4459,0.3933), -- Right Arm rot -66, -18, 69
		["Left Shoulder"] = CFrame.new(-0.1777,-0.1709,0.0754,-0.448,0.7451,0.4941,-0.7866,-0.0659,-0.6139,-0.4249,-0.6637,0.6156), -- Left Arm rot 45, 30, -121
		["Right Hip"] = CFrame.new(-0.3645,-0.1548,-0.0077,0.6454,-0.0735,-0.7603,0.0879,0.9959,-0.0217,0.7588,-0.0529,0.6492), -- Right Leg rot 2, -49, 6
		["Left Hip"] = CFrame.new(-0.8312,0.9283,-0.269,0.3747,0.8859,-0.2734,-0.9268,0.3654,-0.0863,0.0235,0.2857,0.958), -- Left Leg rot 5, -16, -67
		["Neck"] = CFrame.new(0,0,0,0.9458,0.3111,0.0931,-0.324,0.8856,0.3328,0.0211,-0.3449,0.9384), -- Head rot -20, 5, -18
		["RootJoint"] = CFrame.new(-0.1417,0.7477,-0.6599,0.8822,-0.4546,0.1229,0.3791,0.5306,-0.7581,0.2795,0.7154,0.6404), -- Torso rot 50, 7, 27
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.2082,0.4851,0.1587,0.4379,-0.6681,-0.6016,0.6348,-0.244,0.7331,-0.6366,-0.7029,0.3173), -- Right Arm rot -67, -37, 57
		["Left Shoulder"] = CFrame.new(-0.1832,-0.1191,0.1381,-0.6961,0.6363,0.3325,-0.6131,-0.286,-0.7364,-0.3735,-0.7165,0.5892), -- Left Arm rot 51, 19, -138
		["Right Hip"] = CFrame.new(-0.2425,0.0745,-0.0554,0.5889,-0.0332,-0.8075,0.0971,0.9948,0.0299,0.8023,-0.096,0.5891), -- Right Leg rot -3, -54, 3
		["Left Hip"] = CFrame.new(-0.8312,1.2182,-0.2823,0.3929,0.9021,-0.1784,-0.8994,0.4174,0.1296,0.1914,0.1096,0.9754), -- Left Leg rot -8, -10, -66
		["Neck"] = CFrame.new(0,0,0,0.9874,0.1567,-0.0212,-0.1426,0.9404,0.3087,0.0683,-0.3018,0.9509), -- Head rot -18, -1, -9
		["RootJoint"] = CFrame.new(-0.113,0.9924,-0.7141,0.9472,-0.3046,0.1004,0.2788,0.6273,-0.7272,0.1585,0.7168,0.6791), -- Torso rot 47, 6, 18
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.5091,0.5289,0.2368,0.4289,-0.3647,-0.8265,0.7944,-0.2834,0.5372,-0.4301,-0.887,0.1682), -- Right Arm rot -73, -56, 40
		["Left Shoulder"] = CFrame.new(-0.1935,-0.0793,0.1863,-0.8258,0.5371,0.1718,-0.4383,-0.4196,-0.7949,-0.3549,-0.7318,0.5819), -- Left Arm rot 54, 10, -147
		["Right Hip"] = CFrame.new(-0.2488,0.1504,-0.1168,0.606,-0.0592,-0.7933,0.1353,0.9904,0.0295,0.7839,-0.1252,0.6082), -- Right Leg rot -3, -52, 6
		["Left Hip"] = CFrame.new(-0.796,1.4382,-0.1783,0.5543,0.8274,-0.0906,-0.7061,0.525,0.4752,0.4407,-0.1994,0.8752), -- Left Leg rot -28, -5, -56
		["Neck"] = CFrame.new(0,0,0,0.9676,-0.1641,-0.1921,0.1969,0.9662,0.1666,0.1582,-0.199,0.9671), -- Head rot -10, -11, 10
		["RootJoint"] = CFrame.new(-0.0539,1.1454,-0.737,0.9959,0.0194,0.088,0.0422,0.7622,-0.646,-0.0796,0.6471,0.7582), -- Torso rot 40, 5, -1
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.6808,0.3105,0.2623,0.4293,0.2257,-0.8745,0.8522,-0.4218,0.3095,-0.299,-0.8782,-0.3734), -- Right Arm rot -140, -61, -28
		["Left Shoulder"] = CFrame.new(-0.2176,-0.0633,0.2056,-0.8541,0.5171,0.0558,-0.3374,-0.4692,-0.8161,-0.3958,-0.7159,0.5753), -- Left Arm rot 55, 3, -149
		["Right Hip"] = CFrame.new(-0.2061,0.1839,-0.0631,0.6947,-0.1449,-0.7045,0.1951,0.9807,-0.0094,0.6923,-0.1309,0.7096), -- Right Leg rot 1, -45, 12
		["Left Hip"] = CFrame.new(-0.6495,1.4682,-0.049,0.7751,0.6307,0.0378,-0.5087,0.5875,0.6294,0.3747,-0.5071,0.7762), -- Left Leg rot -39, 2, -39
		["Neck"] = CFrame.new(0,0,0,0.8117,-0.523,-0.26,0.5335,0.8451,-0.0347,0.2379,-0.1106,0.965), -- Head rot 2, -15, 33
		["RootJoint"] = CFrame.new(-0.0049,1.2447,-0.751,0.9154,0.397,0.0667,-0.2905,0.7661,-0.5733,-0.2787,0.5054,0.8166), -- Torso rot 35, 4, -23
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.7053,0.0774,0.3533,0.2739,0.7467,-0.6062,0.9461,-0.3225,0.0303,-0.1729,-0.5818,-0.7947), -- Right Arm rot -178, -37, -70
		["Left Shoulder"] = CFrame.new(-0.2605,-0.0726,0.1798,-0.8272,0.5606,-0.0384,-0.305,-0.5054,-0.8072,-0.472,-0.656,0.589), -- Left Arm rot 54, -2, -146
		["Right Hip"] = CFrame.new(0.0591,0.299,0.1238,0.8075,-0.2793,-0.5196,0.2924,0.9545,-0.0586,0.5123,-0.1046,0.8524), -- Right Leg rot 4, -31, 19
		["Left Hip"] = CFrame.new(-0.3683,1.3648,0.034,0.8506,0.4252,0.3093,-0.5191,0.5854,0.6227,0.0837,-0.6903,0.7187), -- Left Leg rot -41, 18, -27
		["Neck"] = CFrame.new(0,0,0,0.6035,-0.7791,-0.1699,0.7704,0.6246,-0.1279,0.2058,-0.0537,0.9771), -- Head rot 7, -10, 52
		["RootJoint"] = CFrame.new(0.0031,1.3274,-0.777,0.7257,0.6864,-0.0472,-0.5959,0.5928,-0.5417,-0.3439,0.4212,0.8392), -- Torso rot 33, -3, -43
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.4803,0.0634,0.8361,-0.5861,0.4708,-0.6594,0.8071,0.2681,-0.526,-0.0709,-0.8405,-0.5371), -- Right Arm rot 136, -41, -141
		["Left Shoulder"] = CFrame.new(-0.3125,-0.094,0.1204,-0.7814,0.6069,-0.145,-0.3016,-0.5708,-0.7637,-0.5463,-0.553,0.6291), -- Left Arm rot 51, -8, -142
		["Right Hip"] = CFrame.new(0.4861,0.6141,0.2723,0.8619,-0.4249,-0.2768,0.4356,0.8998,-0.0245,0.2594,-0.0994,0.9606), -- Right Leg rot 1, -16, 26
		["Left Hip"] = CFrame.new(-0.0918,1.1804,0.0585,0.7629,0.2868,0.5794,-0.6087,0.6207,0.4942,-0.2179,-0.7297,0.6481), -- Left Leg rot -37, 35, -21
		["Neck"] = CFrame.new(0,0,0,0.4074,-0.9129,0.0248,0.9114,0.4047,-0.0753,0.0587,0.0533,0.9969), -- Head rot 4, 1, 66
		["RootJoint"] = CFrame.new(0.0031,1.4066,-0.8123,0.4814,0.8362,-0.2628,-0.8231,0.3282,-0.4635,-0.3013,0.4394,0.8462), -- Torso rot 29, -15, -60
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.0068,0.065,0.8723,-0.8597,-0.4377,-0.2633,0.16,0.2588,-0.9526,0.4851,-0.8611,-0.1525), -- Right Arm rot 99, -15, 153
		["Left Shoulder"] = CFrame.new(-0.3604,-0.1178,0.0542,-0.7226,0.6456,-0.247,-0.3221,-0.6306,-0.7061,-0.6116,-0.4307,0.6637), -- Left Arm rot 47, -14, -138
		["Right Hip"] = CFrame.new(0.6956,0.8805,0.2615,0.8456,-0.5071,-0.1667,0.5193,0.8538,0.0368,0.1237,-0.1177,0.9853), -- Right Leg rot -2, -10, 31
		["Left Hip"] = CFrame.new(0.0434,1.053,0.085,0.661,0.2668,0.7013,-0.6533,0.6645,0.3629,-0.3692,-0.698,0.6135), -- Left Leg rot -31, 45, -22
		["Neck"] = CFrame.new(0,0,0,0.3273,-0.9335,0.1463,0.9444,0.3282,-0.0188,-0.0305,0.1443,0.9891), -- Head rot 1, 8, 71
		["RootJoint"] = CFrame.new(0.0031,1.4715,-0.8302,0.3404,0.8525,-0.3966,-0.9069,0.1863,-0.3779,-0.2483,0.4883,0.8366), -- Torso rot 24, -23, -68
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.4292,0.1188,0.3389,-0.2706,-0.9569,-0.1059,0.3502,0.0046,-0.9367,0.8967,-0.2905,0.3339), -- Right Arm rot 70, -6, 106
		["Left Shoulder"] = CFrame.new(-0.3908,-0.1343,0.0083,-0.6606,0.6792,-0.32,-0.3529,-0.6571,-0.6661,-0.6626,-0.3271,0.6737), -- Left Arm rot 45, -19, -134
		["Right Hip"] = CFrame.new(0.6515,0.9273,0.3068,0.8382,-0.4983,-0.2217,0.5166,0.8557,0.03,0.1748,-0.1396,0.9747), -- Right Leg rot -2, -13, 31
		["Left Hip"] = CFrame.new(-0.0121,1.021,0.1073,0.6659,0.3082,0.6794,-0.6587,0.6705,0.3414,-0.3503,-0.6749,0.6495), -- Left Leg rot -28, 43, -25
		["Neck"] = CFrame.new(0,0,0,0.4019,-0.9023,0.1561,0.9157,0.3971,-0.0622,-0.0058,0.1679,0.9858), -- Head rot 4, 9, 66
		["RootJoint"] = CFrame.new(0.0034,1.5138,-0.8273,0.3738,0.8324,-0.4091,-0.905,0.2307,-0.3575,-0.2032,0.5039,0.8395), -- Torso rot 23, -24, -66
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.4813,0.318,0.015,-0.1932,-0.9713,0.1391,0.5656,-0.2261,-0.7931,0.8018,-0.0746,0.593), -- Right Arm rot 53, 8, 101
		["Left Shoulder"] = CFrame.new(-0.3952,-0.1368,0.0013,-0.6038,0.7196,-0.3429,-0.3789,-0.6376,-0.6707,-0.7013,-0.2751,0.6577), -- Left Arm rot 46, -20, -130
		["Right Hip"] = CFrame.new(0.5358,0.9161,0.3738,0.8291,-0.4629,-0.3136,0.4927,0.87,0.0186,0.2643,-0.1699,0.9494), -- Right Leg rot -1, -18, 29
		["Left Hip"] = CFrame.new(-0.1171,1.0024,0.1136,0.7011,0.3498,0.6213,-0.6464,0.6798,0.3466,-0.3011,-0.6446,0.7027), -- Left Leg rot -26, 38, -27
		["Neck"] = CFrame.new(0,0,0,0.5026,-0.8547,0.1298,0.8632,0.4879,-0.1295,0.0474,0.1771,0.983), -- Head rot 8, 7, 60
		["RootJoint"] = CFrame.new(0.0042,1.5385,-0.819,0.4444,0.8063,-0.3904,-0.8827,0.3199,-0.3442,-0.1526,0.4976,0.8539), -- Torso rot 22, -23, -61
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.3886,0.5744,-0.0624,-0.5319,-0.7902,0.3045,0.4788,-0.5772,-0.6615,0.6985,-0.206,0.6853), -- Right Arm rot 44, 18, 124
		["Left Shoulder"] = CFrame.new(-0.3952,-0.1368,0.0013,-0.5434,0.7687,-0.3373,-0.4125,-0.5945,-0.6903,-0.7311,-0.236,0.6402), -- Left Arm rot 47, -20, -125
		["Right Hip"] = CFrame.new(0.4228,0.8889,0.421,0.817,-0.4239,-0.391,0.4661,0.8846,0.0148,0.3396,-0.1943,0.9203), -- Right Leg rot -1, -23, 27
		["Left Hip"] = CFrame.new(-0.2068,0.9773,0.1102,0.7353,0.3686,0.5688,-0.6235,0.6968,0.3545,-0.2657,-0.6153,0.7422), -- Left Leg rot -26, 35, -27
		["Neck"] = CFrame.new(0,0,0,0.5738,-0.8158,0.0727,0.8117,0.5547,-0.1828,0.1088,0.1639,0.9805), -- Head rot 11, 4, 55
		["RootJoint"] = CFrame.new(0.0052,1.5543,-0.8065,0.5001,0.7859,-0.3636,-0.8588,0.3962,-0.3249,-0.1112,0.4748,0.8731), -- Torso rot 20, -21, -58
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.3327,0.6018,0.009,-0.7918,-0.596,0.1335,0.4124,-0.6829,-0.603,0.4505,-0.4224,0.7865), -- Right Arm rot 37, 8, 143
		["Left Shoulder"] = CFrame.new(-0.3952,-0.1368,0.0013,-0.4815,0.8167,-0.318,-0.4472,-0.541,-0.7122,-0.7538,-0.2008,0.6257), -- Left Arm rot 49, -19, -121
		["Right Hip"] = CFrame.new(0.3881,0.8777,0.4314,0.8156,-0.4055,-0.4127,0.4543,0.8905,0.023,0.3582,-0.2063,0.9106), -- Right Leg rot -1, -24, 26
		["Left Hip"] = CFrame.new(-0.2267,0.9339,0.1178,0.7479,0.349,0.5646,-0.5987,0.7221,0.3467,-0.2867,-0.5973,0.749), -- Left Leg rot -25, 34, -25
		["Neck"] = CFrame.new(0,0,0,0.5853,-0.8104,0.0233,0.7955,0.5685,-0.2098,0.1568,0.1413,0.9775), -- Head rot 12, 1, 54
		["RootJoint"] = CFrame.new(0.006,1.5694,-0.7906,0.5,0.7929,-0.3484,-0.8615,0.4143,-0.2935,-0.0884,0.4469,0.8902), -- Torso rot 18, -20, -58
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.3247,0.4223,0.3366,-0.7699,-0.2657,-0.5803,0.5959,-0.6248,-0.5046,-0.2285,-0.7342,0.6393), -- Right Arm rot 38, -35, 161
		["Left Shoulder"] = CFrame.new(-0.3952,-0.1368,0.0013,-0.4261,0.8546,-0.2967,-0.4739,-0.4902,-0.7315,-0.7706,-0.1711,0.6139), -- Left Arm rot 50, -17, -117
		["Right Hip"] = CFrame.new(0.4123,0.8779,0.4182,0.8224,-0.4075,-0.397,0.4572,0.8887,0.0349,0.3386,-0.2102,0.9172), -- Right Leg rot -2, -23, 26
		["Left Hip"] = CFrame.new(-0.1925,0.8768,0.1371,0.7404,0.3073,0.5978,-0.5752,0.7499,0.3268,-0.3479,-0.5858,0.732), -- Left Leg rot -24, 37, -23
		["Neck"] = CFrame.new(0,0,0,0.5584,-0.8295,-0.008,0.8071,0.5456,-0.2256,0.1915,0.1195,0.9742), -- Head rot 13, 0, 56
		["RootJoint"] = CFrame.new(0.0066,1.5873,-0.7721,0.4583,0.8196,-0.3438,-0.8856,0.3881,-0.2553,-0.0759,0.4214,0.9037), -- Torso rot 16, -20, -61
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.1696,0.0416,0.3874,-0.4632,0.0175,-0.8861,0.731,-0.5576,-0.3932,-0.501,-0.8299,0.2455), -- Right Arm rot 58, -62, -178
		["Left Shoulder"] = CFrame.new(-0.3952,-0.1368,0.0013,-0.3881,0.8761,-0.2861,-0.4857,-0.4583,-0.7443,-0.7832,-0.1499,0.6034), -- Left Arm rot 51, -17, -114
		["Right Hip"] = CFrame.new(0.4683,0.8792,0.3902,0.8307,-0.4241,-0.3607,0.4692,0.882,0.0438,0.2995,-0.2057,0.9317), -- Right Leg rot -3, -21, 27
		["Left Hip"] = CFrame.new(-0.1182,0.8097,0.157,0.7144,0.2551,0.6516,-0.5527,0.7768,0.3018,-0.4291,-0.5758,0.696), -- Left Leg rot -23, 41, -20
		["Neck"] = CFrame.new(0,0,0,0.5104,-0.8598,-0.0149,0.832,0.4981,-0.2444,0.2175,0.1123,0.9696), -- Head rot 14, -1, 59
		["RootJoint"] = CFrame.new(0.0072,1.6067,-0.7518,0.3884,0.8549,-0.3439,-0.9189,0.3315,-0.2138,-0.0688,0.399,0.9144), -- Torso rot 13, -20, -66
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.1543,-0.2277,0.3198,-0.3786,0.2363,-0.8949,0.8583,-0.2721,-0.435,-0.3463,-0.9328,-0.0998), -- Right Arm rot 103, -63, -148
		["Left Shoulder"] = CFrame.new(-0.3962,-0.1355,0.0006,-0.3765,0.8768,-0.2992,-0.4771,-0.4603,-0.7486,-0.7941,-0.1391,0.5917), -- Left Arm rot 52, -17, -113
		["Right Hip"] = CFrame.new(0.5367,0.8753,0.3507,0.8362,-0.4494,-0.3143,0.4867,0.8722,0.0479,0.2527,-0.193,0.9481), -- Right Leg rot -3, -18, 28
		["Left Hip"] = CFrame.new(-0.0148,0.7362,0.1681,0.672,0.2008,0.7128,-0.5316,0.8009,0.2756,-0.5156,-0.5641,0.6449), -- Left Leg rot -23, 45, -17
		["Neck"] = CFrame.new(0,0,0,0.4559,-0.89,0.0123,0.8579,0.4357,-0.2725,0.2371,0.1348,0.9621), -- Head rot 16, 1, 63
		["RootJoint"] = CFrame.new(0.0082,1.626,-0.7304,0.3005,0.8894,-0.3445,-0.9516,0.2552,-0.1714,-0.0645,0.3793,0.923), -- Torso rot 11, -20, -71
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.5879,-0.179,0.4895,-0.7399,-0.427,-0.5198,0.3236,0.4515,-0.8315,0.5897,-0.7835,-0.1959), -- Right Arm rot 103, -31, 150
		["Left Shoulder"] = CFrame.new(-0.4031,-0.1261,-0.004,-0.3797,0.862,-0.3359,-0.4499,-0.4893,-0.7471,-0.8083,-0.1326,0.5736), -- Left Arm rot 52, -20, -114
		["Right Hip"] = CFrame.new(0.6019,0.863,0.3053,0.8373,-0.4771,-0.2669,0.5059,0.8613,0.0475,0.2073,-0.1748,0.9625), -- Right Leg rot -3, -15, 30
		["Left Hip"] = CFrame.new(0.1003,0.6621,0.164,0.619,0.1505,0.7708,-0.5122,0.8214,0.251,-0.5954,-0.5502,0.5855), -- Left Leg rot -23, 50, -14
		["Neck"] = CFrame.new(0,0,0,0.4049,-0.9123,0.0614,0.8784,0.3695,-0.3031,0.2538,0.1766,0.951), -- Head rot 18, 4, 66
		["RootJoint"] = CFrame.new(0.0098,1.6437,-0.7086,0.2074,0.9161,-0.3431,-0.9763,0.172,-0.131,-0.061,0.3621,0.9301), -- Torso rot 8, -20, -77
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.55,0.1094,0.2765,-0.2149,-0.9588,-0.1856,0.2879,0.1194,-0.9502,0.9332,-0.2576,0.2504), -- Right Arm rot 75, -11, 103
		["Left Shoulder"] = CFrame.new(-0.4147,-0.1103,-0.0118,-0.3901,0.8353,-0.3874,-0.4097,-0.5342,-0.7394,-0.8246,-0.1297,0.5506), -- Left Arm rot 53, -23, -115
		["Right Hip"] = CFrame.new(0.6508,0.8417,0.2625,0.8342,-0.5021,-0.228,0.5239,0.8507,0.0435,0.1721,-0.1557,0.9727), -- Right Leg rot -3, -13, 31
		["Left Hip"] = CFrame.new(0.2082,0.5932,0.1455,0.565,0.1098,0.8177,-0.4957,0.8375,0.23,-0.6596,-0.5353,0.5276), -- Left Leg rot -24, 55, -11
		["Neck"] = CFrame.new(0,0,0,0.3632,-0.9253,0.109,0.8915,0.3111,-0.3294,0.2709,0.2168,0.9379), -- Head rot 19, 6, 69
		["RootJoint"] = CFrame.new(0.0122,1.6583,-0.687,0.1233,0.9329,-0.3384,-0.9907,0.0963,-0.0957,-0.0567,0.3471,0.9361), -- Torso rot 6, -20, -82
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.4295,0.2009,0.0299,-0.2577,-0.9485,0.1843,0.5717,-0.3034,-0.7623,0.7789,-0.0911,0.6204), -- Right Arm rot 51, 11, 105
		["Left Shoulder"] = CFrame.new(-0.4287,-0.0914,-0.0211,-0.4025,0.8001,-0.4448,-0.3626,-0.5854,-0.7251,-0.8406,-0.1306,0.5257), -- Left Arm rot 54, -26, -117
		["Right Hip"] = CFrame.new(0.6734,0.8125,0.2316,0.8282,-0.5208,-0.2072,0.5386,0.8417,0.0374,0.1549,-0.1425,0.9776), -- Right Leg rot -2, -12, 32
		["Left Hip"] = CFrame.new(0.2916,0.5344,0.1205,0.5217,0.0835,0.849,-0.4837,0.8487,0.2137,-0.7027,-0.5222,0.4832), -- Left Leg rot -24, 58, -9
		["Neck"] = CFrame.new(0,0,0,0.3402,-0.9285,0.1486,0.8954,0.2716,-0.3529,0.2874,0.2531,0.9238), -- Head rot 21, 9, 70
		["RootJoint"] = CFrame.new(0.0157,1.6682,-0.6664,0.0624,0.9416,-0.3309,-0.9968,0.042,-0.0684,-0.0505,0.3341,0.9412), -- Torso rot 4, -19, -86
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.3077,0.2068,-0.0227,-0.6648,-0.6848,0.2985,0.4085,-0.6678,-0.6222,0.6254,-0.2917,0.7237), -- Right Arm rot 41, 17, 134
		["Left Shoulder"] = CFrame.new(-0.4427,-0.0725,-0.0305,-0.4134,0.7616,-0.4991,-0.3154,-0.6339,-0.7061,-0.8542,-0.1345,0.5023), -- Left Arm rot 55, -30, -118
		["Right Hip"] = CFrame.new(0.6611,0.778,0.221,0.8202,-0.5306,-0.2138,0.5486,0.8355,0.0313,0.162,-0.1429,0.9764), -- Right Leg rot -2, -12, 33
		["Left Hip"] = CFrame.new(0.3359,0.4899,0.1004,0.5011,0.0759,0.8621,-0.4776,0.8549,0.2023,-0.7217,-0.5131,0.4646), -- Left Leg rot -24, 60, -9
		["Neck"] = CFrame.new(0,0,0,0.3443,-0.9227,0.1734,0.8889,0.2609,-0.3766,0.3022,0.2838,0.91), -- Head rot 22, 10, 70
		["RootJoint"] = CFrame.new(0.0206,1.6718,-0.6474,0.0378,0.9462,-0.3213,-0.9984,0.0225,-0.0512,-0.0412,0.3227,0.9456), -- Torso rot 3, -19, -88
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.2632,0.3465,0.2598,-0.8205,-0.3432,-0.4572,0.5585,-0.6521,-0.5127,-0.1222,-0.676,0.7267), -- Right Arm rot 35, -27, 157
		["Left Shoulder"] = CFrame.new(-0.4543,-0.0567,-0.0383,-0.4211,0.7271,-0.5422,-0.276,-0.6722,-0.687,-0.864,-0.1396,0.4838), -- Left Arm rot 55, -33, -120
		["Right Hip"] = CFrame.new(0.626,0.7467,0.2237,0.8125,-0.5313,-0.24,0.5536,0.8322,0.0317,0.1828,-0.1586,0.9703), -- Right Leg rot -2, -14, 33
		["Left Hip"] = CFrame.new(0.3461,0.4577,0.0902,0.5005,0.0832,0.8617,-0.4757,0.8581,0.1935,-0.7233,-0.5067,0.469), -- Left Leg rot -22, 60, -9
		["Neck"] = CFrame.new(0,0,0,0.3685,-0.9106,0.1872,0.8755,0.2722,-0.3991,0.3125,0.311,0.8976), -- Head rot 24, 11, 68
		["RootJoint"] = CFrame.new(0.0269,1.6702,-0.6305,0.0445,0.9493,-0.3111,-0.9986,0.0331,-0.0418,-0.0294,0.3125,0.9495), -- Torso rot 3, -18, -87
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.0788,0.0768,0.3351,-0.4287,0.0967,-0.8983,0.7745,-0.4725,-0.4205,-0.4652,-0.876,0.1276), -- Right Arm rot 73, -64, -167
		["Left Shoulder"] = CFrame.new(-0.4612,-0.0473,-0.0429,-0.4256,0.7052,-0.567,-0.2526,-0.6943,-0.6739,-0.8689,-0.1436,0.4737), -- Left Arm rot 55, -35, -121
		["Right Hip"] = CFrame.new(0.5903,0.7263,0.2261,0.8081,-0.5246,-0.2678,0.5544,0.831,0.0451,0.1989,-0.1849,0.9624), -- Right Leg rot -3, -16, 33
		["Left Hip"] = CFrame.new(0.3384,0.4334,0.0873,0.5078,0.0967,0.856,-0.4744,0.8608,0.1842,-0.7191,-0.4997,0.483), -- Left Leg rot -21, 59, -11
		["Neck"] = CFrame.new(0,0,0,0.396,-0.8959,0.2013,0.8626,0.2879,-0.4159,0.3146,0.3384,0.8868), -- Head rot 25, 12, 66
		["RootJoint"] = CFrame.new(0.0344,1.6659,-0.6156,0.0659,0.9512,-0.3015,-0.9977,0.0578,-0.0358,-0.0166,0.3032,0.9528), -- Torso rot 2, -18, -86
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.1558,-0.2309,0.4005,-0.6073,-0.0143,-0.7944,0.789,0.1063,-0.6051,0.0931,-0.9942,-0.0533), -- Right Arm rot 95, -53, 179
		["Left Shoulder"] = CFrame.new(-0.4622,-0.046,-0.0436,-0.4286,0.7025,-0.5681,-0.2516,-0.6967,-0.6718,-0.8678,-0.145,0.4754), -- Left Arm rot 55, -35, -121
		["Right Hip"] = CFrame.new(0.5491,0.7091,0.2302,0.8045,-0.5136,-0.2984,0.5537,0.8303,0.0639,0.2149,-0.2166,0.9523), -- Right Leg rot -4, -17, 33
		["Left Hip"] = CFrame.new(0.3164,0.4158,0.0902,0.5201,0.1139,0.8465,-0.4734,0.8634,0.1746,-0.7109,-0.4915,0.503), -- Left Leg rot -19, 58, -12
		["Neck"] = CFrame.new(0,0,0,0.4178,-0.8813,0.2208,0.8545,0.2986,-0.425,0.3086,0.3662,0.8778), -- Head rot 26, 13, 65
		["RootJoint"] = CFrame.new(0.0427,1.6593,-0.6022,0.0983,0.9512,-0.2923,-0.9952,0.0928,-0.0327,-0.004,0.2941,0.9558), -- Torso rot 2, -17, -84
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.561,0.0278,0.3292,-0.2749,-0.9306,-0.2416,0.3061,0.1535,-0.9395,0.9115,-0.3322,0.2426), -- Right Arm rot 76, -14, 106
		["Left Shoulder"] = CFrame.new(-0.4622,-0.046,-0.0436,-0.4381,0.7101,-0.5512,-0.2665,-0.6882,-0.6748,-0.8585,-0.1488,0.4907), -- Left Arm rot 54, -33, -122
		["Right Hip"] = CFrame.new(0.504,0.6927,0.2355,0.8015,-0.4991,-0.3295,0.5517,0.8297,0.0852,0.2308,-0.25,0.9403), -- Right Leg rot -5, -19, 32
		["Left Hip"] = CFrame.new(0.2843,0.4035,0.0957,0.5351,0.1325,0.8343,-0.4726,0.8656,0.1656,-0.7002,-0.4829,0.5258), -- Left Leg rot -17, 57, -14
		["Neck"] = CFrame.new(0,0,0,0.433,-0.8676,0.2445,0.8511,0.3042,-0.4279,0.2969,0.3934,0.8701), -- Head rot 26, 14, 63
		["RootJoint"] = CFrame.new(0.0511,1.6512,-0.5898,0.1377,0.949,-0.2835,-0.9905,0.1341,-0.0321,0.0076,0.2852,0.9584), -- Torso rot 2, -16, -82
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.4299,0.2003,0.0634,-0.254,-0.9497,0.183,0.5711,-0.3,-0.7641,0.7806,-0.0896,0.6186), -- Right Arm rot 51, 11, 105
		["Left Shoulder"] = CFrame.new(-0.4622,-0.046,-0.0436,-0.4531,0.7244,-0.5195,-0.2938,-0.6716,-0.6802,-0.8416,-0.1556,0.5171), -- Left Arm rot 53, -31, -122
		["Right Hip"] = CFrame.new(0.4586,0.6761,0.241,0.7997,-0.482,-0.3581,0.5481,0.8295,0.1075,0.2452,-0.2822,0.9275), -- Right Leg rot -7, -21, 31
		["Left Hip"] = CFrame.new(0.2468,0.3948,0.1011,0.5506,0.1505,0.8211,-0.4723,0.8672,0.1578,-0.6883,-0.4747,0.5486), -- Left Leg rot -16, 55, -15
		["Neck"] = CFrame.new(0,0,0,0.4423,-0.8552,0.2703,0.8515,0.3058,-0.426,0.2816,0.4186,0.8634), -- Head rot 26, 16, 63
		["RootJoint"] = CFrame.new(0.0593,1.6422,-0.5781,0.18,0.9445,-0.2747,-0.9835,0.1777,-0.0335,0.0171,0.2762,0.9609), -- Torso rot 2, -16, -79
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.3273,0.2056,0.0374,-0.6648,-0.6848,0.2985,0.4085,-0.6678,-0.6222,0.6254,-0.2917,0.7237), -- Right Arm rot 41, 17, 134
		["Left Shoulder"] = CFrame.new(-0.4622,-0.046,-0.0436,-0.4705,0.7435,-0.4753,-0.3311,-0.648,-0.6859,-0.8179,-0.1653,0.5511), -- Left Arm rot 51, -28, -122
		["Right Hip"] = CFrame.new(0.4162,0.6584,0.2463,0.7997,-0.4636,-0.3815,0.5427,0.83,0.129,0.2569,-0.3102,0.9153), -- Right Leg rot -8, -22, 30
		["Left Hip"] = CFrame.new(0.2088,0.3885,0.104,0.5644,0.1661,0.8086,-0.4731,0.8678,0.1519,-0.6765,-0.4683,0.5684), -- Left Leg rot -15, 54, -16
		["Neck"] = CFrame.new(0,0,0,0.4463,-0.8445,0.2959,0.8548,0.3045,-0.4202,0.2647,0.4405,0.8578), -- Head rot 26, 17, 62
		["RootJoint"] = CFrame.new(0.0667,1.6329,-0.5666,0.2214,0.9383,-0.2658,-0.9749,0.2196,-0.0367,0.0239,0.2672,0.9633), -- Torso rot 2, -15, -77
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.2835,0.3221,0.1904,-0.8205,-0.3432,-0.4572,0.5585,-0.6521,-0.5127,-0.1222,-0.676,0.7267), -- Right Arm rot 35, -27, 157
		["Left Shoulder"] = CFrame.new(-0.4622,-0.046,-0.0436,-0.4871,0.7651,-0.4211,-0.3759,-0.6189,-0.6897,-0.7883,-0.1777,0.5891), -- Left Arm rot 49, -25, -122
		["Right Hip"] = CFrame.new(0.3801,0.6389,0.2513,0.8021,-0.4458,-0.3974,0.5355,0.8315,0.1479,0.2644,-0.3314,0.9057), -- Right Leg rot -9, -23, 29
		["Left Hip"] = CFrame.new(0.1751,0.3831,0.1027,0.5744,0.1777,0.799,-0.4752,0.8672,0.1487,-0.6665,-0.4651,0.5826), -- Left Leg rot -14, 53, -17
		["Neck"] = CFrame.new(0,0,0,0.446,-0.8363,0.319,0.8601,0.3018,-0.4113,0.2476,0.4578,0.8539), -- Head rot 26, 19, 62
		["RootJoint"] = CFrame.new(0.0731,1.6239,-0.5549,0.258,0.9315,-0.2565,-0.9658,0.2561,-0.0414,0.0271,0.2584,0.9657), -- Torso rot 2, -15, -75
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.0708,0.0608,0.2888,-0.4287,0.0967,-0.8983,0.7745,-0.4725,-0.4205,-0.4652,-0.876,0.1276), -- Right Arm rot 73, -64, -167
		["Left Shoulder"] = CFrame.new(-0.4622,-0.046,-0.0436,-0.5002,0.7875,-0.36,-0.4252,-0.5856,-0.6901,-0.7543,-0.1921,0.6278), -- Left Arm rot 48, -21, -122
		["Right Hip"] = CFrame.new(0.3536,0.6169,0.2563,0.8072,-0.4309,-0.4034,0.5267,0.8344,0.1626,0.2665,-0.3437,0.9005), -- Right Leg rot -10, -24, 28
		["Left Hip"] = CFrame.new(0.1505,0.3773,0.0964,0.5787,0.1839,0.7945,-0.4792,0.865,0.1489,-0.6599,-0.4669,0.5887), -- Left Leg rot -14, 53, -18
		["Neck"] = CFrame.new(0,0,0,0.4424,-0.8311,0.3369,0.8664,0.2991,-0.3999,0.2316,0.4688,0.8524), -- Head rot 25, 20, 62
		["RootJoint"] = CFrame.new(0.0777,1.6159,-0.5426,0.2862,0.9259,-0.2467,-0.9578,0.2835,-0.0473,0.0261,0.2499,0.9679), -- Torso rot 3, -14, -73
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.1558,-0.2309,0.4153,-0.6073,-0.0143,-0.7944,0.789,0.1063,-0.6051,0.0931,-0.9942,-0.0533), -- Right Arm rot 95, -53, 179
		["Left Shoulder"] = CFrame.new(-0.4622,-0.046,-0.0436,-0.5077,0.809,-0.2962,-0.4758,-0.5499,-0.6864,-0.7182,-0.2076,0.6641), -- Left Arm rot 46, -17, -122
		["Right Hip"] = CFrame.new(0.34,0.5917,0.262,0.8153,-0.421,-0.3976,0.5166,0.839,0.171,0.2616,-0.3449,0.9015), -- Right Leg rot -11, -23, 27
		["Left Hip"] = CFrame.new(0.1397,0.3699,0.0845,0.5753,0.1832,0.7972,-0.4859,0.8605,0.1529,-0.658,-0.4753,0.5841), -- Left Leg rot -15, 53, -18
		["Neck"] = CFrame.new(0,0,0,0.4369,-0.8299,0.347,0.8727,0.2977,-0.3869,0.2178,0.4718,0.8543), -- Head rot 24, 20, 62
		["RootJoint"] = CFrame.new(0.0803,1.6093,-0.5293,0.3027,0.9233,-0.2364,-0.9529,0.2985,-0.0543,0.0204,0.2417,0.9701), -- Torso rot 3, -14, -72
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.5581,-0.0204,0.3549,-0.2749,-0.9306,-0.2416,0.3061,0.1535,-0.9395,0.9115,-0.3322,0.2426), -- Right Arm rot 76, -14, 106
		["Left Shoulder"] = CFrame.new(-0.4622,-0.046,-0.0436,-0.5087,0.8285,-0.2342,-0.5243,-0.5139,-0.6789,-0.6828,-0.2226,0.6958), -- Left Arm rot 44, -14, -122
		["Right Hip"] = CFrame.new(0.3385,0.5575,0.277,0.8246,-0.4212,-0.3776,0.5069,0.8464,0.1629,0.251,-0.3258,0.9115), -- Right Leg rot -10, -22, 27
		["Left Hip"] = CFrame.new(0.1406,0.3618,0.0615,0.5622,0.1737,0.8086,-0.5003,0.8499,0.1653,-0.6585,-0.4975,0.5647), -- Left Leg rot -16, 54, -17
		["Neck"] = CFrame.new(0,0,0,0.4337,-0.8344,0.3402,0.8769,0.3042,-0.3721,0.207,0.4597,0.8636), -- Head rot 23, 20, 63
		["RootJoint"] = CFrame.new(0.0804,1.605,-0.5145,0.3056,0.925,-0.226,-0.9522,0.2984,-0.0662,0.0062,0.2354,0.9719), -- Torso rot 4, -13, -72
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.4485,0.3698,-0.009,-0.254,-0.9497,0.183,0.5711,-0.3,-0.7641,0.7806,-0.0896,0.6186), -- Right Arm rot 51, 11, 105
		["Left Shoulder"] = CFrame.new(-0.4622,-0.046,-0.0436,-0.5032,0.8455,-0.1789,-0.5678,-0.4795,-0.6691,-0.6515,-0.2351,0.7214), -- Left Arm rot 43, -10, -121
		["Right Hip"] = CFrame.new(0.3323,0.4837,0.3384,0.827,-0.4469,-0.341,0.5035,0.8586,0.096,0.2499,-0.2511,0.9351), -- Right Leg rot -6, -20, 28
		["Left Hip"] = CFrame.new(0.1215,0.3633,0.0082,0.5396,0.1525,0.828,-0.5442,0.8136,0.2048,-0.6424,-0.5611,0.522), -- Left Leg rot -21, 56, -16
		["Neck"] = CFrame.new(0,0,0,0.4489,-0.8474,0.2834,0.8711,0.3444,-0.3501,0.1991,0.404,0.8928), -- Head rot 21, 16, 62
		["RootJoint"] = CFrame.new(0.0786,1.6019,-0.4986,0.3022,0.928,-0.2178,-0.9527,0.286,-0.103,-0.0333,0.2387,0.9705), -- Torso rot 6, -13, -72
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.3493,0.6225,-0.0654,-0.6648,-0.6848,0.2985,0.4085,-0.6678,-0.6222,0.6254,-0.2917,0.7237), -- Right Arm rot 41, 17, 134
		["Left Shoulder"] = CFrame.new(-0.4622,-0.046,-0.0436,-0.492,0.8601,-0.135,-0.6036,-0.4487,-0.6591,-0.6274,-0.2427,0.7399), -- Left Arm rot 42, -8, -120
		["Right Hip"] = CFrame.new(0.3346,0.365,0.4189,0.8243,-0.4865,-0.2896,0.5047,0.8632,-0.0134,0.2565,-0.1352,0.9571), -- Right Leg rot 1, -17, 31
		["Left Hip"] = CFrame.new(0.0809,0.3674,-0.0571,0.5111,0.1186,0.8513,-0.6067,0.7513,0.2596,-0.6088,-0.6492,0.456), -- Left Leg rot -30, 58, -13
		["Neck"] = CFrame.new(0,0,0,0.4774,-0.8592,0.1841,0.8557,0.4069,-0.3196,0.1997,0.3101,0.9295), -- Head rot 19, 11, 61
		["RootJoint"] = CFrame.new(0.0741,1.5981,-0.4827,0.294,0.9319,-0.2123,-0.9512,0.2634,-0.1607,-0.0939,0.2492,0.9639), -- Torso rot 9, -12, -72
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.1904,0.8382,0.1733,-0.7864,-0.3204,-0.5281,0.5926,-0.6327,-0.4985,-0.1744,-0.705,0.6874), -- Right Arm rot 36, -32, 158
		["Left Shoulder"] = CFrame.new(-0.4622,-0.046,-0.0436,-0.4765,0.8727,-0.1069,-0.6293,-0.4234,-0.6516,-0.6139,-0.2432,0.751), -- Left Arm rot 41, -6, -119
		["Right Hip"] = CFrame.new(0.3591,0.2123,0.4786,0.8199,-0.5253,-0.2278,0.5073,0.8509,-0.1364,0.2655,-0.0037,0.9641), -- Right Leg rot 8, -13, 33
		["Left Hip"] = CFrame.new(0.0264,0.3718,-0.111,0.4807,0.0723,0.8739,-0.6718,0.6708,0.3141,-0.5635,-0.7381,0.371), -- Left Leg rot -40, 61, -9
		["Neck"] = CFrame.new(0,0,0,0.508,-0.8594,0.0587,0.8342,0.4738,-0.2821,0.2146,0.1923,0.9576), -- Head rot 16, 3, 59
		["RootJoint"] = CFrame.new(0.0664,1.5913,-0.4678,0.281,0.9366,-0.2094,-0.945,0.2319,-0.2308,-0.1676,0.2628,0.9502), -- Torso rot 14, -12, -73
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.0353,0.8475,0.397,-0.5095,0.0541,-0.8588,0.6994,-0.5554,-0.4499,-0.5013,-0.8298,0.2451), -- Right Arm rot 61, -59, -174
		["Left Shoulder"] = CFrame.new(-0.5024,-0.0274,-0.0491,-0.453,0.8849,-0.1084,-0.6501,-0.4111,-0.639,-0.61,-0.219,0.7615), -- Left Arm rot 40, -6, -117
		["Right Hip"] = CFrame.new(0.4092,0.0576,0.483,0.8169,-0.5528,-0.1644,0.5094,0.8253,-0.2436,0.2703,0.1153,0.9558), -- Right Leg rot 14, -9, 34
		["Left Hip"] = CFrame.new(-0.029,0.3857,-0.1362,0.4517,0.0172,0.892,-0.7267,0.587,0.3567,-0.5175,-0.8094,0.2777), -- Left Leg rot -52, 63, -2
		["Neck"] = CFrame.new(0,0,0,0.5291,-0.8454,-0.0724,0.813,0.5296,-0.2419,0.2429,0.0691,0.9676), -- Head rot 14, -4, 58
		["RootJoint"] = CFrame.new(0.0547,1.5793,-0.455,0.2635,0.9417,-0.2095,-0.9327,0.1932,-0.3045,-0.2463,0.2756,0.9292), -- Torso rot 18, -12, -74
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.2767,0.6571,0.4686,-0.4175,0.3229,-0.8494,0.7085,-0.4697,-0.5268,-0.569,-0.8217,-0.0327), -- Right Arm rot 94, -58, -142
		["Left Shoulder"] = CFrame.new(-0.7334,0.0793,-0.0926,-0.3982,0.8971,-0.1914,-0.7006,-0.4321,-0.5679,-0.5922,-0.0921,0.8005), -- Left Arm rot 35, -11, -114
		["Right Hip"] = CFrame.new(0.4789,-0.0532,0.418,0.8189,-0.5633,-0.1098,0.5098,0.8019,-0.3117,0.2636,0.1993,0.9438), -- Right Leg rot 18, -6, 35
		["Left Hip"] = CFrame.new(-0.071,0.4445,-0.1134,0.4329,-0.0401,0.9005,-0.7559,0.5282,0.3869,-0.4912,-0.8482,0.1983), -- Left Leg rot -63, 64, 5
		["Neck"] = CFrame.new(0,0,0,0.5324,-0.8254,-0.1878,0.8004,0.5631,-0.2057,0.2755,-0.0408,0.9604), -- Head rot 12, -11, 57
		["RootJoint"] = CFrame.new(0.0383,1.5601,-0.4454,0.2418,0.9468,-0.2122,-0.9155,0.1502,-0.3733,-0.3216,0.2845,0.9031), -- Torso rot 22, -12, -76
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.4421,0.4063,0.4945,-0.379,0.5277,-0.7602,0.7289,-0.3358,-0.5966,-0.5701,-0.7802,-0.2574), -- Right Arm rot 113, -49, -126
		["Left Shoulder"] = CFrame.new(-0.9645,0.186,-0.1776,-0.3226,0.8851,-0.3355,-0.772,-0.4511,-0.4477,-0.5476,0.1146,0.8289), -- Left Arm rot 28, -20, -110
		["Right Hip"] = CFrame.new(0.5596,-0.1087,0.3291,0.8282,-0.557,-0.0617,0.5056,0.7902,-0.3464,0.2417,0.2557,0.9361), -- Right Leg rot 20, -4, 34
		["Left Hip"] = CFrame.new(-0.0998,0.6279,0.0001,0.445,-0.0976,0.8902,-0.7262,0.5423,0.4225,-0.524,-0.8345,0.1705), -- Left Leg rot -68, 63, 12
		["Neck"] = CFrame.new(0,0,0,0.5144,-0.8146,-0.2679,0.8041,0.5668,-0.1796,0.2981,-0.1231,0.9466), -- Head rot 11, -16, 58
		["RootJoint"] = CFrame.new(0.0163,1.5313,-0.4401,0.2163,0.9519,-0.2171,-0.8968,0.1057,-0.4296,-0.386,0.2876,0.8765), -- Torso rot 26, -13, -77
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.4669,0.227,0.558,-0.3485,0.6609,-0.6647,0.8122,-0.141,-0.5661,-0.4679,-0.7371,-0.4876), -- Right Arm rot 131, -42, -118
		["Left Shoulder"] = CFrame.new(-1.0042,0.1985,-0.301,-0.2454,0.8336,-0.4949,-0.8437,-0.4351,-0.3145,-0.4775,0.3403,0.8101), -- Left Arm rot 21, -30, -106
		["Right Hip"] = CFrame.new(0.6062,-0.1385,0.2485,0.8324,-0.5539,-0.0184,0.513,0.7827,-0.3524,0.2095,0.2839,0.9357), -- Right Leg rot 21, -1, 34
		["Left Hip"] = CFrame.new(-0.1014,0.8464,0.1462,0.4435,-0.1524,0.8832,-0.665,0.6047,0.4383,-0.6009,-0.7817,0.1668), -- Left Leg rot -69, 62, 19
		["Neck"] = CFrame.new(0,0,0,0.4783,-0.8258,-0.2987,0.8262,0.5384,-0.1657,0.2977,-0.1676,0.9398), -- Head rot 10, -17, 60
		["RootJoint"] = CFrame.new(-0.0116,1.4845,-0.4412,0.1868,0.9567,-0.2233,-0.8817,0.0631,-0.4676,-0.4333,0.2842,0.8553), -- Torso rot 29, -13, -79
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.4588,0.154,0.6734,-0.3288,0.7625,-0.5572,0.8959,0.0653,-0.4393,-0.2986,-0.6437,-0.7047), -- Right Arm rot 148, -34, -113
		["Left Shoulder"] = CFrame.new(-0.9928,0.1615,-0.4407,-0.1798,0.759,-0.6258,-0.8997,-0.3841,-0.2073,-0.3977,0.5258,0.7519), -- Left Arm rot 15, -39, -103
		["Right Hip"] = CFrame.new(0.5851,-0.1797,0.2113,0.8205,-0.5714,0.0174,0.5434,0.77,-0.3344,0.1777,0.2839,0.9423), -- Right Leg rot 20, 1, 35
		["Left Hip"] = CFrame.new(-0.0617,1.0033,0.2438,0.3975,-0.1957,0.8965,-0.6061,0.6775,0.4167,-0.6889,-0.709,0.1507), -- Left Leg rot -70, 64, 26
		["Neck"] = CFrame.new(0,0,0,0.4485,-0.8449,-0.2915,0.8483,0.5051,-0.1589,0.2815,-0.176,0.9433), -- Head rot 10, -17, 62
		["RootJoint"] = CFrame.new(-0.0432,1.3921,-0.4558,0.1559,0.9607,-0.2297,-0.8725,0.0249,-0.488,-0.4631,0.2765,0.8421), -- Torso rot 30, -13, -81
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.4282,0.1261,0.7854,-0.3221,0.7989,-0.508,0.9425,0.2202,-0.2513,-0.0889,-0.5597,-0.8239), -- Right Arm rot 163, -31, -112
		["Left Shoulder"] = CFrame.new(-0.9498,0.1168,-0.5554,-0.1293,0.6961,-0.7062,-0.9358,-0.3213,-0.1453,-0.3281,0.642,0.6929), -- Left Arm rot 12, -45, -101
		["Right Hip"] = CFrame.new(0.5383,-0.2128,0.207,0.8027,-0.595,0.0398,0.5775,0.7589,-0.3011,0.149,0.2646,0.9528), -- Right Leg rot 18, 2, 37
		["Left Hip"] = CFrame.new(0.0073,1.0948,0.2838,0.3341,-0.2185,0.9169,-0.5569,0.739,0.3791,-0.7604,-0.6373,0.1252), -- Left Leg rot -72, 66, 33
		["Neck"] = CFrame.new(0,0,0,0.4237,-0.8677,-0.2599,0.8692,0.4702,-0.1529,0.2549,-0.1611,0.9535), -- Head rot 9, -15, 64
		["RootJoint"] = CFrame.new(-0.0728,1.2776,-0.4843,0.1281,0.9633,-0.236,-0.8677,-0.0064,-0.497,-0.4803,0.2684,0.835), -- Torso rot 31, -14, -82
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.3601,0.0773,0.8356,-0.2871,0.7453,-0.6017,0.9489,0.3073,-0.0721,0.1312,-0.5916,-0.7955), -- Right Arm rot 175, -37, -111
		["Left Shoulder"] = CFrame.new(-0.854,0.0951,-0.603,-0.0904,0.6808,-0.7268,-0.9533,-0.2703,-0.1346,-0.2881,0.6807,0.6735), -- Left Arm rot 11, -47, -98
		["Right Hip"] = CFrame.new(0.5255,-0.1945,0.2202,0.7994,-0.5991,0.0462,0.5883,0.7647,-0.263,0.1223,0.2374,0.9637), -- Right Leg rot 15, 3, 37
		["Left Hip"] = CFrame.new(0.0831,1.1436,0.2706,0.2941,-0.2198,0.9302,-0.5233,0.7773,0.3492,-0.7998,-0.5894,0.1136), -- Left Leg rot -72, 68, 37
		["Neck"] = CFrame.new(0,0,0,0.3978,-0.8916,-0.2162,0.8904,0.432,-0.1432,0.2211,-0.1355,0.9658), -- Head rot 8, -12, 66
		["RootJoint"] = CFrame.new(-0.0947,1.172,-0.5262,0.1086,0.9642,-0.242,-0.8653,-0.0282,-0.5005,-0.4894,0.2638,0.8312), -- Torso rot 31, -14, -84
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.1318,-0.0345,0.7633,-0.0982,0.5215,-0.8476,0.9248,0.3623,0.1157,0.3674,-0.7725,-0.5179), -- Right Arm rot -167, -58, -101
		["Left Shoulder"] = CFrame.new(-0.6365,0.0973,-0.5754,-0.0463,0.752,-0.6575,-0.9414,-0.2531,-0.2231,-0.3342,0.6086,0.7196), -- Left Arm rot 17, -41, -94
		["Right Hip"] = CFrame.new(0.6078,-0.0248,0.1372,0.8462,-0.5281,-0.0716,0.4997,0.833,-0.2376,0.1851,0.1653,0.9687), -- Right Leg rot 14, -4, 32
		["Left Hip"] = CFrame.new(0.1746,1.1815,0.2251,0.4222,-0.1773,0.889,-0.4958,0.7758,0.3902,-0.7589,-0.6055,0.2396), -- Left Leg rot -58, 63, 23
		["Neck"] = CFrame.new(0,0,0,0.3653,-0.9146,-0.1732,0.9126,0.3885,-0.127,0.1834,-0.1117,0.9767), -- Head rot 7, -10, 68
		["RootJoint"] = CFrame.new(-0.1033,1.1062,-0.5809,0.1027,0.9633,-0.2481,-0.8627,-0.0379,-0.5042,-0.4951,0.2658,0.8272), -- Torso rot 31, -14, -84
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.1961,-0.157,0.6214,0.2387,0.157,-0.9583,0.8485,0.4463,0.2845,0.4724,-0.881,-0.0267), -- Right Arm rot -95, -73, -33
		["Left Shoulder"] = CFrame.new(-0.3677,0.1122,-0.3828,-0.029,0.8631,-0.5043,-0.9081,-0.2335,-0.3475,-0.4177,0.4479,0.7905), -- Left Arm rot 24, -30, -92
		["Right Hip"] = CFrame.new(0.6019,0.0929,0.1707,0.8451,-0.523,-0.111,0.5015,0.8474,-0.1744,0.1853,0.0917,0.9784), -- Right Leg rot 10, -6, 32
		["Left Hip"] = CFrame.new(0.3864,1.164,0.1837,0.3147,-0.0193,0.949,-0.5543,0.8079,0.2002,-0.7706,-0.589,0.2436), -- Left Leg rot -39, 72, 4
		["Neck"] = CFrame.new(0,0,0,0.3653,-0.9217,-0.1309,0.9217,0.3778,-0.0883,0.1308,-0.0884,0.9875), -- Head rot 5, -8, 68
		["RootJoint"] = CFrame.new(-0.102,1.0613,-0.6407,0.1533,0.9522,-0.2643,-0.8667,0.0011,-0.4988,-0.4746,0.3056,0.8254), -- Torso rot 31, -15, -81
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.3632,-0.2147,0.523,0.4347,-0.0713,-0.8977,0.7984,0.4917,0.3476,0.4166,-0.8679,0.2707), -- Right Arm rot -52, -64, 9
		["Left Shoulder"] = CFrame.new(-0.2362,0.1528,0.1401,-0.0679,0.9365,-0.3439,-0.9171,-0.1943,-0.348,-0.3927,0.2918,0.8721), -- Left Arm rot 22, -20, -94
		["Right Hip"] = CFrame.new(0.4509,0.3898,0.4504,0.8457,-0.4366,-0.3068,0.4931,0.8591,0.1367,0.2039,-0.2669,0.9419), -- Right Leg rot -8, -18, 27
		["Left Hip"] = CFrame.new(0.4137,0.7471,0.0989,0.3362,0.4055,0.85,-0.5678,0.8074,-0.1606,-0.7514,-0.4286,0.5016), -- Left Leg rot 18, 58, -50
		["Neck"] = CFrame.new(0,0,0,0.5958,-0.803,-0.0174,0.8031,0.5954,0.0233,-0.0083,-0.0278,0.9996), -- Head rot -1, -1, 53
		["RootJoint"] = CFrame.new(-0.1007,0.8178,-0.6702,0.4398,0.8252,-0.3546,-0.8604,0.2738,-0.4299,-0.2577,0.4941,0.8303), -- Torso rot 27, -21, -62
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.119,-0.0114,0.4341,0.3615,-0.176,-0.9156,0.8831,0.3797,0.2757,0.2992,-0.9082,0.2927), -- Right Arm rot -43, -66, 26
		["Left Shoulder"] = CFrame.new(-0.3185,0.361,0.7309,-0.4261,0.8564,-0.2917,-0.8061,-0.213,0.5522,0.4108,0.4704,0.781), -- Left Arm rot -35, -17, -116
		["Right Hip"] = CFrame.new(0.6634,0.7367,0.0261,0.9004,0.4344,-0.0221,-0.297,0.6512,0.6984,0.3178,-0.6223,0.7154), -- Right Leg rot -44, -1, -26
		["Left Hip"] = CFrame.new(-0.5565,0.0487,0.133,0.8333,0.5456,0.0886,-0.4503,0.763,-0.4638,-0.3207,0.3466,0.8815), -- Left Leg rot 28, 5, -33
		["Neck"] = CFrame.new(0,0,0,0.9344,-0.2726,0.2292,0.2861,0.9578,-0.0272,-0.2121,0.091,0.973), -- Head rot 2, 13, 16
		["RootJoint"] = CFrame.new(-0.1519,-0.3532,-0.5899,0.8554,0.1528,-0.4949,-0.3024,0.923,-0.2378,0.4205,0.3531,0.8358), -- Torso rot 16, -30, -10
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.5825,-0.1451,0.0193,0.3142,-0.5883,-0.7451,0.8175,0.5666,-0.1026,0.4826,-0.5769,0.659), -- Right Arm rot 9, -48, 62
		["Left Shoulder"] = CFrame.new(-0.2857,0.2775,0.4959,-0.4284,0.7283,-0.5348,-0.8258,-0.0754,0.5589,0.3668,0.6811,0.6337), -- Left Arm rot -41, -32, -120
		["Right Hip"] = CFrame.new(0.4123,0.6933,0.1161,0.8673,0.4894,-0.0915,-0.3232,0.6932,0.6442,0.3787,-0.5291,0.7594), -- Right Leg rot -40, -5, -29
		["Left Hip"] = CFrame.new(-0.2007,0.0803,0.1059,0.8002,0.3824,0.462,-0.2404,0.9103,-0.3371,-0.5494,0.1586,0.8203), -- Left Leg rot 22, 28, -26
		["Neck"] = CFrame.new(0,0,0,0.9668,-0.252,-0.0428,0.2391,0.9509,-0.1966,0.0902,0.1798,0.9796), -- Head rot 11, -2, 15
		["RootJoint"] = CFrame.new(-0.123,-0.3972,-0.5809,0.8883,0.2504,-0.385,-0.311,0.9448,-0.1028,0.338,0.2111,0.9172), -- Torso rot 6, -23, -16
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.7768,-0.159,-0.0233,0.3248,-0.6044,-0.7275,0.7665,0.6189,-0.1719,0.5541,-0.5018,0.6642), -- Right Arm rot 15, -47, 62
		["Left Shoulder"] = CFrame.new(-0.233,0.2864,0.6325,-0.3213,0.8982,-0.3,-0.7438,-0.0433,0.667,0.5861,0.4375,0.682), -- Left Arm rot -44, -17, -110
		["Right Hip"] = CFrame.new(0.2832,0.5735,0.2403,0.7011,0.6634,-0.2614,-0.4021,0.6706,0.6234,0.5889,-0.332,0.7369), -- Right Leg rot -40, -15, -43
		["Left Hip"] = CFrame.new(-0.2859,0.1311,0.0703,0.8813,0.3986,0.2538,-0.326,0.9017,-0.2841,-0.342,0.1676,0.9246), -- Left Leg rot 17, 15, -24
		["Neck"] = CFrame.new(0,0,0,0.9962,-0.0629,-0.0601,0.0503,0.9799,-0.1928,0.071,0.1891,0.9794), -- Head rot 11, -3, 4
		["RootJoint"] = CFrame.new(-0.1174,-0.4379,-0.613,0.9407,0.0645,-0.333,-0.1072,0.988,-0.1113,0.3218,0.1404,0.9363), -- Torso rot 7, -19, -4
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.8284,-0.1627,-0.0346,0.3128,-0.5721,-0.7582,0.7239,0.6603,-0.1996,0.6149,-0.4865,0.6207), -- Right Arm rot 18, -49, 61
		["Left Shoulder"] = CFrame.new(-0.1924,0.32,0.769,-0.1188,0.9916,0.0518,-0.7371,-0.123,0.6645,0.6653,0.0407,0.7455), -- Left Arm rot -42, 3, -97
		["Right Hip"] = CFrame.new(0.3911,0.4756,0.2965,0.6886,0.6919,-0.2171,-0.4853,0.6622,0.5709,0.5387,-0.2878,0.7918), -- Right Leg rot -36, -13, -45
		["Left Hip"] = CFrame.new(-0.3811,0.1379,0.1569,0.8715,0.3848,0.304,-0.2754,0.897,-0.3458,-0.4057,0.2176,0.8877), -- Left Leg rot 21, 18, -24
		["Neck"] = CFrame.new(0,0,0,0.9977,-0.0675,0.0053,0.0674,0.9823,-0.175,0.0066,0.1749,0.9846), -- Head rot 10, 0, 4
		["RootJoint"] = CFrame.new(-0.1174,-0.4379,-0.613,0.9473,0.0268,-0.3192,-0.0772,0.9862,-0.1463,0.3109,0.1632,0.9363), -- Torso rot 9, -19, -2
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.8216,0.3405,0.6379,-0.5697,-0.2926,-0.768,0.7653,0.1519,-0.6255,0.2997,-0.9441,0.1374), -- Right Arm rot 78, -50, 153
		["Left Shoulder"] = CFrame.new(-0.8951,0.5693,-0.1909,-0.5646,0.7669,-0.305,-0.721,-0.6382,-0.27,-0.4017,0.0675,0.9133), -- Left Arm rot 16, -18, -126
		["Right Hip"] = CFrame.new(-0.4614,-0.2174,0.2741,-0.0232,0.7477,-0.6637,-0.9348,0.2191,0.2795,0.3544,0.6269,0.6938), -- Right Leg rot -22, -42, -92
		["Left Hip"] = CFrame.new(-0.6964,0.3629,-0.0374,0.9238,-0.3612,-0.1271,0.3828,0.8773,0.2894,0.0069,-0.316,0.9487), -- Left Leg rot -17, -7, 21
		["Neck"] = CFrame.new(0,0,0,0.7616,0.5628,-0.3212,-0.6339,0.7499,-0.1892,0.1344,0.3477,0.9279), -- Head rot 12, -19, -36
		["RootJoint"] = CFrame.new(-0.1519,-0.6179,-0.5732,0.3368,-0.8703,-0.3594,0.9135,0.2094,0.3488,-0.2283,-0.4457,0.8656), -- Torso rot -22, -21, 69
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(1.0074,1.039,-0.4259,-0.5962,-0.801,-0.0539,0.7945,-0.5789,-0.1835,0.1158,-0.1523,0.9815), -- Right Arm rot 11, -3, 127
		["Left Shoulder"] = CFrame.new(0.0848,-0.173,-0.0658,-0.2754,0.8909,0.3613,-0.9134,-0.1253,-0.3873,-0.2998,-0.4366,0.8482), -- Left Arm rot 25, 21, -107
		["Right Hip"] = CFrame.new(-0.1488,-0.4637,-0.0063,0.5295,0.6054,-0.5943,-0.8361,0.4908,-0.245,0.1433,0.6266,0.766), -- Right Leg rot 18, -36, -49
		["Left Hip"] = CFrame.new(-0.623,0.9403,0.1042,0.9815,0.0776,0.1753,-0.1578,0.8463,0.5088,-0.1089,-0.527,0.8429), -- Left Leg rot -31, 10, -5
		["Neck"] = CFrame.new(0,0,0,0.6376,0.7121,-0.294,-0.7703,0.5893,-0.2434,-0.0001,0.3817,0.9243), -- Head rot 15, -17, -48
		["RootJoint"] = CFrame.new(-0.1045,-0.4206,-0.5553,-0.1479,-0.9722,-0.1815,0.8634,-0.2165,0.4557,-0.4824,-0.0893,0.8714), -- Torso rot -28, -10, 99
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(1.0074,1.039,-0.4259,-0.6984,-0.7153,0.0237,0.6998,-0.6757,0.2318,-0.1498,0.1784,0.9725), -- Right Arm rot -13, 1, 134
		["Left Shoulder"] = CFrame.new(0.2495,-0.1861,-0.1257,-0.3797,0.8159,0.4361,-0.8657,-0.1471,-0.4784,-0.3261,-0.5592,0.7622), -- Left Arm rot 32, 26, -115
		["Right Hip"] = CFrame.new(0.0472,-0.4135,-0.0075,0.6648,0.4817,-0.571,-0.7167,0.6269,-0.3056,0.2107,0.6124,0.762), -- Right Leg rot 22, -35, -36
		["Left Hip"] = CFrame.new(-0.5645,0.9429,-0.0615,0.8904,0.3858,0.2417,-0.4543,0.7879,0.4157,-0.03,-0.4799,0.8768), -- Left Leg rot -25, 14, -23
		["Neck"] = CFrame.new(0,0,0,0.49,0.8465,-0.2083,-0.8672,0.4491,-0.215,-0.0885,0.286,0.9541), -- Head rot 13, -12, -60
		["RootJoint"] = CFrame.new(-0.1159,-0.2349,-0.5824,-0.3339,-0.9417,-0.0412,0.8163,-0.3108,0.4868,-0.4712,0.1289,0.8725), -- Torso rot -29, -2, 110
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(1.0074,1.039,-0.4259,-0.8161,-0.573,-0.0749,0.5185,-0.7833,0.3429,-0.2552,0.241,0.9364), -- Right Arm rot -20, -4, 145
		["Left Shoulder"] = CFrame.new(0.273,-0.188,-0.1856,-0.4667,0.7635,0.4464,-0.8223,-0.1887,-0.5369,-0.3257,-0.6176,0.7159), -- Left Arm rot 37, 27, -121
		["Right Hip"] = CFrame.new(0.0537,-0.3238,0.1084,0.704,0.3402,-0.6234,-0.6292,0.7059,-0.3253,0.3294,0.6213,0.711), -- Right Leg rot 25, -39, -26
		["Left Hip"] = CFrame.new(-0.596,0.9324,-0.1537,0.791,0.5821,0.1882,-0.6083,0.7152,0.3441,0.0657,-0.3867,0.9199), -- Left Leg rot -21, 11, -36
		["Neck"] = CFrame.new(0,0,0,0.2476,0.9596,-0.1336,-0.9629,0.2285,-0.1434,-0.107,0.1642,0.9806), -- Head rot 8, -8, -76
		["RootJoint"] = CFrame.new(-0.1374,-0.1783,-0.6276,-0.4688,-0.881,0.0646,0.7875,-0.3837,0.4823,-0.4001,0.277,0.8736), -- Torso rot -29, 4, 118
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.9799,0.9752,-0.4249,-0.8979,-0.4363,-0.0591,0.3605,-0.8055,0.4703,-0.2528,0.401,0.8805), -- Right Arm rot -28, -3, 154
		["Left Shoulder"] = CFrame.new(0.273,-0.188,-0.1856,-0.466,0.7308,0.4988,-0.8012,-0.1093,-0.5884,-0.3754,-0.6738,0.6364), -- Left Arm rot 43, 30, -123
		["Right Hip"] = CFrame.new(0.1378,-0.2115,0.193,0.7569,0.2833,-0.5889,-0.5459,0.7694,-0.3317,0.3591,0.5726,0.737), -- Right Leg rot 24, -36, -21
		["Left Hip"] = CFrame.new(-0.5614,0.9234,-0.1404,0.7284,0.6565,0.196,-0.683,0.6731,0.2837,0.0543,-0.3405,0.9387), -- Left Leg rot -17, 11, -42
		["Neck"] = CFrame.new(0,0,0,0.1147,0.9866,-0.1158,-0.9909,0.1054,-0.0833,-0.07,0.1243,0.9898), -- Head rot 5, -7, -83
		["RootJoint"] = CFrame.new(-0.1538,-0.1797,-0.6563,-0.4765,-0.8663,0.1501,0.8098,-0.366,0.4586,-0.3423,0.3401,0.8759), -- Torso rot -28, 9, 119
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.9132,0.8149,-0.4198,-0.943,-0.3327,-0.0087,0.2463,-0.7152,0.6541,-0.2239,0.6146,0.7564), -- Right Arm rot -41, 0, 161
		["Left Shoulder"] = CFrame.new(0.273,-0.188,-0.1856,-0.4465,0.6803,0.5812,-0.7703,0.0382,-0.6366,-0.4553,-0.7319,0.507), -- Left Arm rot 51, 36, -123
		["Right Hip"] = CFrame.new(0.2215,-0.1107,0.2288,0.8116,0.2447,-0.5306,-0.4659,0.8189,-0.3351,0.3525,0.5191,0.7786), -- Right Leg rot 23, -32, -17
		["Left Hip"] = CFrame.new(-0.4809,0.9045,-0.0866,0.6836,0.6989,0.2101,-0.729,0.6402,0.2424,0.0349,-0.3189,0.9472), -- Left Leg rot -14, 12, -46
		["Neck"] = CFrame.new(0,0,0,0.0174,0.9904,-0.1371,-0.9998,0.0164,-0.0079,-0.0056,0.1372,0.9905), -- Head rot 0, -8, -89
		["RootJoint"] = CFrame.new(-0.1636,-0.1853,-0.6725,-0.4602,-0.8615,0.2145,0.8332,-0.3358,0.4393,-0.3065,0.3809,0.8724), -- Torso rot -27, 12, 118
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.8308,0.6046,-0.4075,-0.9666,-0.2502,0.056,0.1918,-0.5609,0.8054,-0.1701,0.7892,0.5901), -- Right Arm rot -54, 3, 165
		["Left Shoulder"] = CFrame.new(0.273,-0.188,-0.1856,-0.4197,0.6191,0.6637,-0.73,0.2044,-0.6522,-0.5395,-0.7582,0.3662), -- Left Arm rot 61, 42, -124
		["Right Hip"] = CFrame.new(0.3112,-0.0024,0.2268,0.8691,0.2098,-0.4479,-0.3775,0.8665,-0.3265,0.3196,0.4529,0.8323), -- Right Leg rot 21, -27, -14
		["Left Hip"] = CFrame.new(-0.3762,0.8794,-0.0079,0.6516,0.7216,0.2339,-0.7585,0.6156,0.2139,0.0103,-0.3168,0.9484), -- Left Leg rot -13, 14, -48
		["Neck"] = CFrame.new(0,0,0,-0.0353,0.9836,-0.1768,-0.9963,-0.0207,0.0835,0.0785,0.1791,0.9807), -- Head rot -5, -10, -92
		["RootJoint"] = CFrame.new(-0.1687,-0.1969,-0.6798,-0.4135,-0.8685,0.2733,0.8646,-0.2805,0.4168,-0.2853,0.4087,0.8669), -- Torso rot -26, 16, 115
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.7565,0.3907,-0.3848,-0.9749,-0.1836,0.1259,0.1955,-0.4353,0.8788,-0.1065,0.8814,0.4602), -- Right Arm rot -62, 7, 169
		["Left Shoulder"] = CFrame.new(0.273,-0.188,-0.1856,-0.3875,0.5719,0.723,-0.6968,0.3317,-0.6359,-0.6035,-0.7502,0.27), -- Left Arm rot 67, 46, -124
		["Right Hip"] = CFrame.new(0.404,0.1327,0.1929,0.927,0.1593,-0.3395,-0.266,0.9174,-0.2959,0.2643,0.3646,0.8928), -- Right Leg rot 18, -20, -10
		["Left Hip"] = CFrame.new(-0.2645,0.8522,0.0801,0.6241,0.733,0.2705,-0.781,0.5945,0.191,-0.0208,-0.3305,0.9436), -- Left Leg rot -11, 16, -50
		["Neck"] = CFrame.new(0,0,0,-0.0333,0.9747,-0.2211,-0.9829,0.0082,0.184,0.1812,0.2234,0.9577), -- Head rot -11, -13, -92
		["RootJoint"] = CFrame.new(-0.1711,-0.2165,-0.6817,-0.3242,-0.8825,0.3408,0.9061,-0.1863,0.3797,-0.2716,0.4319,0.86), -- Torso rot -24, 20, 110
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.7129,0.2185,-0.3487,-0.9631,-0.1616,0.2153,0.2648,-0.425,0.8656,-0.0484,0.8906,0.4521), -- Right Arm rot -62, 12, 170
		["Left Shoulder"] = CFrame.new(0.2549,-0.1875,-0.1813,-0.3454,0.5734,0.7429,-0.6893,0.3822,-0.6154,-0.6369,-0.7247,0.2632), -- Left Arm rot 67, 48, -121
		["Right Hip"] = CFrame.new(0.4605,0.3052,0.1424,0.9706,0.0715,-0.2298,-0.1244,0.9665,-0.2244,0.206,0.2464,0.947), -- Right Leg rot 13, -13, -4
		["Left Hip"] = CFrame.new(-0.1694,0.8351,0.1468,0.6156,0.7178,0.3252,-0.7856,0.5916,0.1814,-0.0621,-0.3672,0.9281), -- Left Leg rot -11, 19, -49
		["Neck"] = CFrame.new(0,0,0,0.0457,0.9658,-0.2551,-0.9554,0.1169,0.2713,0.2918,0.2313,0.9281), -- Head rot -16, -15, -87
		["RootJoint"] = CFrame.new(-0.1728,-0.2457,-0.6789,-0.167,-0.8926,0.4187,0.9529,-0.0371,0.3009,-0.253,0.4492,0.8568), -- Torso rot -19, 25, 101
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.6975,0.1051,-0.2994,-0.8741,-0.3115,0.3727,0.4846,-0.5065,0.7132,-0.0334,0.804,0.5936), -- Right Arm rot -50, 22, 160
		["Left Shoulder"] = CFrame.new(0.1396,-0.1842,-0.1532,-0.2914,0.6285,0.7212,-0.6767,0.3974,-0.6198,-0.6761,-0.6686,0.3095), -- Left Arm rot 63, 46, -115
		["Right Hip"] = CFrame.new(0.3675,0.475,0.144,0.9702,-0.0407,-0.2387,0.0154,0.9941,-0.1069,0.2417,0.1,0.9652), -- Right Leg rot 6, -14, 2
		["Left Hip"] = CFrame.new(-0.1749,0.8556,0.115,0.7324,0.5686,0.3744,-0.6702,0.6991,0.2492,-0.12,-0.4334,0.8932), -- Left Leg rot -16, 22, -38
		["Neck"] = CFrame.new(0,0,0,0.2361,0.9411,-0.2419,-0.91,0.3015,0.2846,0.3408,0.153,0.9276), -- Head rot -17, -14, -76
		["RootJoint"] = CFrame.new(-0.1746,-0.281,-0.6562,0.0977,-0.8898,0.4459,0.976,0.1733,0.132,-0.1947,0.4223,0.8853), -- Torso rot -8, 26, 84
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.6832,0.0399,-0.2402,-0.6717,-0.5741,0.4683,0.74,-0.5509,0.386,0.0364,0.6058,0.7948), -- Right Arm rot -26, 28, 139
		["Left Shoulder"] = CFrame.new(-0.0153,-0.1798,-0.1127,-0.2142,0.7047,0.6764,-0.6687,0.399,-0.6274,-0.712,-0.5867,0.3858), -- Left Arm rot 58, 43, -107
		["Right Hip"] = CFrame.new(0.2241,0.5798,0.1799,0.9354,-0.1652,-0.3125,0.1652,0.9859,-0.0266,0.3125,-0.0267,0.9495), -- Right Leg rot 2, -18, 10
		["Left Hip"] = CFrame.new(-0.3045,0.8185,0.0959,0.8837,0.3323,0.3296,-0.4368,0.8386,0.3256,-0.1682,-0.4317,0.8862), -- Left Leg rot -20, 19, -21
		["Neck"] = CFrame.new(0,0,0,0.465,0.8638,-0.194,-0.828,0.5019,0.2501,0.3134,0.0444,0.9486), -- Head rot -15, -11, -62
		["RootJoint"] = CFrame.new(-0.1761,-0.3135,-0.6116,0.3886,-0.8338,0.3921,0.915,0.3993,-0.0576,-0.1085,0.3811,0.9181), -- Torso rot 4, 23, 65
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.6417,0.0105,-0.1746,-0.4449,-0.8003,0.4019,0.8712,-0.4908,-0.0131,0.2078,0.3443,0.9156), -- Right Arm rot 1, 24, 119
		["Left Shoulder"] = CFrame.new(-0.1306,-0.1765,-0.0763,-0.1054,0.7693,0.6301,-0.6808,0.406,-0.6096,-0.7248,-0.4933,0.481), -- Left Arm rot 52, 39, -98
		["Right Hip"] = CFrame.new(0.1672,0.605,0.2385,0.8929,-0.261,-0.3668,0.2763,0.961,-0.0112,0.3554,-0.0913,0.9302), -- Right Leg rot 1, -22, 16
		["Left Hip"] = CFrame.new(-0.412,0.6644,0.1327,0.9678,0.1335,0.2133,-0.199,0.925,0.3238,-0.1541,-0.3558,0.9218), -- Left Leg rot -19, 12, -8
		["Neck"] = CFrame.new(0,0,0,0.6569,0.7421,-0.1338,-0.7141,0.6692,0.2054,0.242,-0.0394,0.9695), -- Head rot -12, -8, -48
		["RootJoint"] = CFrame.new(-0.1771,-0.3341,-0.5462,0.6201,-0.7279,0.2925,0.7838,0.5905,-0.1922,-0.0328,0.3485,0.9367), -- Torso rot 12, 17, 50
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.5445,0.0031,-0.1062,-0.3259,-0.9115,0.2509,0.8516,-0.3983,-0.3407,0.4105,0.1026,0.9061), -- Right Arm rot 21, 15, 110
		["Left Shoulder"] = CFrame.new(-0.1446,-0.1768,-0.057,0.0396,0.7989,0.6001,-0.7157,0.4418,-0.5409,-0.6973,-0.4081,0.5893), -- Left Arm rot 43, 37, -87
		["Right Hip"] = CFrame.new(0.2706,0.5766,0.2889,0.8902,-0.2831,-0.357,0.2948,0.9553,-0.0224,0.3473,-0.0853,0.9339), -- Right Leg rot 1, -21, 18
		["Left Hip"] = CFrame.new(-0.3347,0.4805,0.1931,0.992,0.0564,0.1128,-0.0842,0.962,0.2598,-0.0939,-0.2672,0.9591), -- Left Leg rot -15, 6, -3
		["Neck"] = CFrame.new(0,0,0,0.7896,0.6073,-0.0878,-0.5888,0.7902,0.1702,0.1728,-0.0827,0.9815), -- Head rot -10, -5, -38
		["RootJoint"] = CFrame.new(-0.1742,-0.3314,-0.4611,0.7719,-0.6018,0.2049,0.6357,0.7318,-0.2456,-0.0022,0.3198,0.9475), -- Torso rot 15, 12, 38
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.3849,-0.0005,-0.0383,-0.2606,-0.9611,0.0919,0.7744,-0.2649,-0.5746,0.5766,-0.0785,0.8133), -- Right Arm rot 35, 5, 105
		["Left Shoulder"] = CFrame.new(-0.116,-0.1829,-0.045,0.2142,0.7948,0.5678,-0.743,0.5099,-0.4334,-0.634,-0.3291,0.6998), -- Left Arm rot 32, 35, -75
		["Right Hip"] = CFrame.new(0.3506,0.4814,0.2493,0.9148,-0.2603,-0.3089,0.2655,0.9638,-0.0258,0.3045,-0.0584,0.9507), -- Right Leg rot 2, -18, 16
		["Left Hip"] = CFrame.new(-0.2184,0.3327,0.1752,0.9988,0.0204,0.0456,-0.0286,0.9821,0.1862,-0.041,-0.1873,0.9814), -- Left Leg rot -11, 3, -1
		["Neck"] = CFrame.new(0,0,0,0.8839,0.4646,-0.0535,-0.4547,0.8806,0.1335,0.1092,-0.0937,0.9896), -- Head rot -8, -3, -28
		["RootJoint"] = CFrame.new(-0.1532,-0.2915,-0.3619,0.8763,-0.4645,0.128,0.4818,0.8425,-0.241,0.0041,0.2729,0.962), -- Torso rot 14, 7, 28
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.1894,-0.0029,0.0252,-0.2238,-0.9732,-0.0534,0.6786,-0.1163,-0.7253,0.6996,-0.1986,0.6864), -- Right Arm rot 47, -3, 103
		["Left Shoulder"] = CFrame.new(-0.0689,-0.1928,-0.037,0.3926,0.7593,0.5189,-0.7432,0.5943,-0.3073,-0.5417,-0.265,0.7977), -- Left Arm rot 21, 31, -63
		["Right Hip"] = CFrame.new(0.3481,0.3433,0.167,0.9484,-0.2084,-0.2389,0.2099,0.9775,-0.0197,0.2376,-0.0315,0.9708), -- Right Leg rot 1, -14, 12
		["Left Hip"] = CFrame.new(-0.1266,0.224,0.117,1,0.0019,0.0077,-0.0028,0.9929,0.1186,-0.0074,-0.1187,0.9929), -- Left Leg rot -7, 0, 0
		["Neck"] = CFrame.new(0,0,0,0.9459,0.3233,-0.0283,-0.3193,0.9428,0.0961,0.0578,-0.0819,0.995), -- Head rot -6, -2, -19
		["RootJoint"] = CFrame.new(-0.1187,-0.2258,-0.2582,0.9432,-0.3253,0.0673,0.3322,0.9222,-0.1981,0.0024,0.2092,0.9779), -- Torso rot 11, 4, 19
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.013,-0.0044,0.0809,-0.2065,-0.9628,-0.174,0.5845,0.0212,-0.8111,0.7847,-0.2692,0.5584), -- Right Arm rot 55, -10, 102
		["Left Shoulder"] = CFrame.new(-0.0138,-0.2044,-0.0322,0.5482,0.702,0.4546,-0.7135,0.6761,-0.1838,-0.4364,-0.2236,0.8715), -- Left Arm rot 12, 27, -52
		["Right Hip"] = CFrame.new(0.2704,0.2025,0.0884,0.9773,-0.1404,-0.1584,0.1406,0.99,-0.0102,0.1583,-0.0124,0.9873), -- Right Leg rot 1, -9, 8
		["Left Hip"] = CFrame.new(-0.066,0.1398,0.0603,1,-0.0047,-0.0073,0.0051,0.9979,0.0646,0.007,-0.0646,0.9979), -- Left Leg rot -4, 0, 0
		["Neck"] = CFrame.new(0,0,0,0.9806,0.1954,-0.012,-0.1944,0.979,0.0608,0.0237,-0.0573,0.9981), -- Head rot -3, -1, -11
		["RootJoint"] = CFrame.new(-0.0784,-0.1491,-0.1603,0.98,-0.1972,0.0276,0.1991,0.9707,-0.1348,-0.0002,0.1376,0.9905), -- Torso rot 8, 2, 11
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.1934,-0.0052,0.1252,-0.2007,-0.9433,-0.2644,0.506,0.1313,-0.8525,0.8389,-0.3049,0.4509), -- Right Arm rot 62, -15, 102
		["Left Shoulder"] = CFrame.new(0.0386,-0.2154,-0.0297,0.6634,0.64,0.3877,-0.6666,0.7409,-0.0823,-0.3399,-0.2038,0.9181), -- Left Arm rot 5, 23, -44
		["Right Hip"] = CFrame.new(0.153,0.0908,0.0352,0.9941,-0.0723,-0.0813,0.0723,0.9974,-0.003,0.0813,-0.0028,0.9967), -- Right Leg rot 0, -5, 4
		["Left Hip"] = CFrame.new(-0.029,0.0706,0.023,1,-0.0042,-0.0081,0.0045,0.9996,0.0272,0.008,-0.0272,0.9996), -- Left Leg rot -2, 0, 0
		["Neck"] = CFrame.new(0,0,0,0.9957,0.0925,-0.0035,-0.0923,0.9953,0.0303,0.0063,-0.0299,0.9995), -- Head rot -2, 0, -5
		["RootJoint"] = CFrame.new(-0.04,-0.0761,-0.0779,0.9956,-0.0932,0.0074,0.0935,0.9932,-0.0697,-0.0009,0.07,0.9975), -- Torso rot 4, 0, 5
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.3229,-0.0054,0.1544,-0.1999,-0.9256,-0.3213,0.4532,0.2034,-0.8679,0.8687,-0.3192,0.3788), -- Right Arm rot 66, -19, 102
		["Left Shoulder"] = CFrame.new(0.0778,-0.2237,-0.0287,0.7328,0.5916,0.3361,-0.6238,0.7815,-0.0154,-0.2718,-0.1983,0.9417), -- Left Arm rot 1, 20, -39
		["Right Hip"] = CFrame.new(0.0459,0.0228,0.0083,0.9995,-0.0205,-0.0231,0.0205,0.9998,-0.0003,0.0231,-0.0002,0.9997), -- Right Leg rot 0, -1, 1
		["Left Hip"] = CFrame.new(-0.0076,0.0198,0.0051,1,-0.0015,-0.0031,0.0015,1,0.0064,0.0031,-0.0064,1), -- Left Leg rot 0, 0, 0
		["Neck"] = CFrame.new(0,0,0,0.9997,0.0245,-0.0004,-0.0245,0.9997,0.0085,0.0006,-0.0085,1), -- Head rot 0, 0, -1
		["RootJoint"] = CFrame.new(-0.0113,-0.0215,-0.0211,0.9997,-0.0246,0.0008,0.0246,0.9995,-0.0197,-0.0003,0.0197,0.9998), -- Torso rot 1, 0, 1
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.3724,-0.0055,0.1649,-0.2001,-0.9184,-0.3413,0.4341,0.2292,-0.8712,0.8784,-0.3225,0.3528), -- Right Arm rot 68, -20, 102
		["Left Shoulder"] = CFrame.new(0.0932,-0.2269,-0.0286,0.7565,0.5725,0.316,-0.6057,0.7956,0.0088,-0.2464,-0.1981,0.9487), -- Left Arm rot -1, 18, -37
		["Right Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Right Leg rot 0, 0, 0
		["Left Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Left Leg rot 0, 0, 0
		["Neck"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Head rot 0, 0, 0
		["RootJoint"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Torso rot 0, 0, 0
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.3724,-0.0055,0.1649,-0.2001,-0.9184,-0.3413,0.4341,0.2292,-0.8712,0.8784,-0.3225,0.3528), -- Right Arm rot 68, -20, 102
		["Left Shoulder"] = CFrame.new(0.0932,-0.2269,-0.0286,0.7565,0.5725,0.316,-0.6057,0.7956,0.0088,-0.2464,-0.1981,0.9487), -- Left Arm rot -1, 18, -37
		["Right Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Right Leg rot 0, 0, 0
		["Left Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Left Leg rot 0, 0, 0
		["Neck"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Head rot 0, 0, 0
		["RootJoint"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Torso rot 0, 0, 0
	} },
}
end,
fx = function()
return {
			-- [1] SFX  "Slam3"  (starts at 0.00s)
			{ t = 0, kind = "sfx", name = "Slam3", dur = 4.58381, pos = true,
				props = {
					{"SoundId", "rbxassetid://71432080097681"},
					{"Volume", 0.18},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [2] SFX  "Swing"  (starts at 0.00s)
			{ t = 0, kind = "sfx", name = "Swing", dur = 3.05921, pos = true,
				props = {
					{"SoundId", "rbxassetid://140271830296058"},
					{"Volume", 1},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [3] SFX  "FinalSlam"  (starts at 0.00s)
			{ t = 0, kind = "sfx", name = "FinalSlam", dur = 1.8981, pos = true,
				props = {
					{"SoundId", "rbxassetid://95382315559307"},
					{"Volume", 1},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [4] SFX  "Slam1"  (starts at 0.00s)
			{ t = 0, kind = "sfx", name = "Slam1", dur = 1.37478, pos = true,
				props = {
					{"SoundId", "rbxassetid://130135613366986"},
					{"Volume", 0.18},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [5] SFX  "SpinDebris"  (starts at 0.00s)
			{ t = 0, kind = "sfx", name = "SpinDebris", dur = 1.67184, pos = true,
				props = {
					{"SoundId", "rbxassetid://78542063524755"},
					{"Volume", 2.25},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [6] SFX  "Spin"  (starts at 0.00s)
			{ t = 0, kind = "sfx", name = "Spin", dur = 2.322, pos = true,
				props = {
					{"SoundId", "rbxassetid://132650528814848"},
					{"Volume", 2.25},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [7] SFX  "Slam2"  (starts at 0.00s)
			{ t = 0, kind = "sfx", name = "Slam2", dur = 3.77637, pos = true,
				props = {
					{"SoundId", "rbxassetid://130106698271019"},
					{"Volume", 0.18},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

}
end,
}
data[3] = { length = 1.0167,
frames = function()
return {
	{ dt = 0, j = {
		["Right Shoulder"] = CFrame.new(-0.2485,-0.1808,-0.0205,0.507,-0.8202,0.2651,0.3168,0.4633,0.8276,-0.8016,-0.3357,0.4947), -- Right Arm rot -59, 15, 58
		["Left Shoulder"] = CFrame.new(0.0604,0.1596,-0.0133,0.8482,0.0187,0.5294,-0.4269,0.6158,0.6622,-0.3136,-0.7877,0.5303), -- Left Arm rot -51, 32, -1
		["Right Hip"] = CFrame.new(0.588,1.0089,0.0735,0.9981,-0.0553,-0.0271,0.0568,0.9968,0.0565,0.0239,-0.0579,0.998), -- Right Leg rot -3, -2, 3
		["Left Hip"] = CFrame.new(-0.1874,0.4689,-0.0146,0.9168,0.3335,0.2197,-0.3385,0.9408,-0.0159,-0.212,-0.0598,0.9754), -- Left Leg rot 1, 13, -20
		["Neck"] = CFrame.new(0,0,0,0.9648,-0.0637,-0.255,0.0877,0.9926,0.0837,0.2478,-0.1031,0.9633), -- Head rot -5, -15, 4
		["RootJoint"] = CFrame.new(0,-0.0168,-0.4523,0.998,0.059,0.021,-0.0547,0.9848,-0.1648,-0.0304,0.1633,0.9861), -- Torso rot 9, 1, -3
	} },
	{ dt = 0.0328, j = {
		["Right Shoulder"] = CFrame.new(0.3047,0.0648,0.0408,0.0987,-0.9701,0.2217,0.3502,0.2424,0.9048,-0.9315,-0.0117,0.3637), -- Right Arm rot -68, 13, 84
		["Left Shoulder"] = CFrame.new(-0.3503,0.2896,0.1482,0.691,0.7123,0.1231,-0.5152,0.3658,0.7751,0.5071,-0.599,0.6198), -- Left Arm rot -51, 7, -46
		["Right Hip"] = CFrame.new(0.8589,0.9488,0.0953,0.7018,0.6864,0.1904,-0.694,0.5985,0.4002,0.1607,-0.413,0.8965), -- Right Leg rot -24, 11, -44
		["Left Hip"] = CFrame.new(-0.1527,0.3766,0.025,0.9779,-0.0704,0.1968,0.0758,0.9969,-0.0201,-0.1948,0.0345,0.9802), -- Left Leg rot 1, 11, 4
		["Neck"] = CFrame.new(0,0,0,0.9783,0.1429,-0.15,-0.1819,0.9388,-0.2926,0.099,0.3135,0.9444), -- Head rot 17, -9, -8
		["RootJoint"] = CFrame.new(0,0.2987,-0.85,0.9814,0.1227,-0.1477,-0.0424,0.8888,0.4563,0.1873,-0.4415,0.8775), -- Torso rot -27, -8, -7
	} },
	{ dt = 0.0328, j = {
		["Right Shoulder"] = CFrame.new(0.4271,0.2578,0.0317,0.1096,-0.9754,0.1912,0.3298,0.2171,0.9188,-0.9377,-0.0376,0.3454), -- Right Arm rot -69, 11, 84
		["Left Shoulder"] = CFrame.new(-0.431,0.2997,0.1802,0.4557,0.8898,0.0236,-0.4922,0.2298,0.8396,0.7417,-0.3942,0.5427), -- Left Arm rot -57, 1, -63
		["Right Hip"] = CFrame.new(0.4601,0.75,0.0893,0.7111,0.6326,0.3069,-0.7003,0.5983,0.3893,0.0627,-0.4917,0.8685), -- Right Leg rot -24, 18, -42
		["Left Hip"] = CFrame.new(-0.2095,0.449,0.0204,0.9637,0.1004,0.2475,-0.1489,0.9712,0.186,-0.2217,-0.2161,0.9509), -- Left Leg rot -11, 14, -6
		["Neck"] = CFrame.new(0,0,0,0.9255,0.2887,-0.245,-0.2493,0.9516,0.1794,0.2849,-0.105,0.9528), -- Head rot -11, -14, -17
		["RootJoint"] = CFrame.new(0,0.4227,-0.8318,0.9652,0.2578,-0.0436,-0.231,0.9188,0.3199,0.1226,-0.2987,0.9464), -- Torso rot -19, -2, -15
	} },
	{ dt = 0.0328, j = {
		["Right Shoulder"] = CFrame.new(-0.041,0.3145,-0.1421,0.3413,-0.9399,-0.0029,0.2143,0.0748,0.9739,-0.9152,-0.333,0.227), -- Right Arm rot -77, 0, 70
		["Left Shoulder"] = CFrame.new(-0.0287,0.309,0.0235,0.3941,0.8782,0.2709,-0.5023,-0.041,0.8637,0.7696,-0.4765,0.425), -- Left Arm rot -64, 16, -66
		["Right Hip"] = CFrame.new(0.4042,0.4789,0.0691,0.6301,0.6875,0.3609,-0.7689,0.4876,0.4136,0.1083,-0.5381,0.8359), -- Right Leg rot -26, 21, -47
		["Left Hip"] = CFrame.new(-0.1916,0.3802,-0.0091,0.9581,0.0685,0.2782,-0.1294,0.9698,0.2066,-0.2557,-0.234,0.938), -- Left Leg rot -12, 16, -4
		["Neck"] = CFrame.new(0,0,0,0.9172,0.3193,-0.2381,-0.26,0.9328,0.2494,0.3018,-0.1669,0.9386), -- Head rot -15, -14, -19
		["RootJoint"] = CFrame.new(0,0.4067,-0.7452,0.9592,0.28,-0.0392,-0.2532,0.9124,0.3216,0.1258,-0.2986,0.9461), -- Torso rot -19, -2, -16
	} },
	{ dt = 0.0328, j = {
		["Right Shoulder"] = CFrame.new(-0.3703,0.324,-0.2644,0.622,-0.7533,-0.2135,0.2286,-0.086,0.9697,-0.7489,-0.652,0.1187), -- Right Arm rot -83, -12, 50
		["Left Shoulder"] = CFrame.new(0.2543,0.3147,-0.0867,0.4106,0.7566,0.5089,-0.5741,-0.2191,0.7889,0.7084,-0.6161,0.3444), -- Left Arm rot -66, 31, -62
		["Right Hip"] = CFrame.new(0.2207,0.343,0.1859,0.3759,0.8342,0.4035,-0.8656,0.1606,0.4743,0.3308,-0.5276,0.7824), -- Right Leg rot -31, 24, -66
		["Left Hip"] = CFrame.new(-0.1875,0.1603,-0.0642,0.907,-0.2411,0.3454,0.2197,0.9704,0.1004,-0.3593,-0.0152,0.9331), -- Left Leg rot -6, 20, 15
		["Neck"] = CFrame.new(0,0,0,0.9537,0.2844,-0.0979,-0.2791,0.9581,0.0636,0.1119,-0.0333,0.9932), -- Head rot -4, -6, -17
		["RootJoint"] = CFrame.new(0,0.2766,-0.6662,0.9671,0.2079,-0.1469,-0.1049,0.8513,0.514,0.2319,-0.4817,0.8451), -- Torso rot -31, -8, -12
	} },
	{ dt = 0.0328, j = {
		["Right Shoulder"] = CFrame.new(-0.3699,0.3026,-0.2092,0.7887,-0.4306,-0.4388,0.4259,-0.1318,0.8951,-0.4433,-0.8929,0.0794), -- Right Arm rot -85, -26, 29
		["Left Shoulder"] = CFrame.new(0.263,0.2702,-0.0826,0.5453,0.5549,0.6283,-0.7224,-0.0693,0.688,0.4253,-0.8291,0.363), -- Left Arm rot -62, 39, -45
		["Right Hip"] = CFrame.new(0.1563,0.2303,0.1999,0.3001,0.872,0.3866,-0.8814,0.0985,0.4621,0.3649,-0.4794,0.7981), -- Right Leg rot -30, 23, -71
		["Left Hip"] = CFrame.new(-0.246,0.2107,0.0187,0.8423,-0.3277,0.4279,0.3029,0.9445,0.1271,-0.4458,0.0225,0.8948), -- Left Leg rot -8, 25, 21
		["Neck"] = CFrame.new(0,0,0,0.9771,0.1638,-0.136,-0.1607,0.9864,0.033,0.1396,-0.0104,0.9902), -- Head rot -2, -8, -10
		["RootJoint"] = CFrame.new(0.0015,0.1366,-0.6792,0.9774,0.1612,-0.1368,-0.0703,0.858,0.5088,0.1994,-0.4877,0.8499), -- Torso rot -31, -8, -9
	} },
	{ dt = 0.0328, j = {
		["Right Shoulder"] = CFrame.new(-0.3335,0.2437,-0.0674,0.7811,-0.0376,-0.6233,0.6201,-0.0696,0.7814,-0.0728,-0.9969,-0.031), -- Right Arm rot -92, -39, 3
		["Left Shoulder"] = CFrame.new(0.2511,0.1613,-0.0646,0.7313,0.1623,0.6625,-0.6703,0.3506,0.6541,-0.1261,-0.9224,0.3651), -- Left Arm rot -61, 41, -13
		["Right Hip"] = CFrame.new(0.074,0.174,0.1675,0.2809,0.8957,0.3447,-0.8986,0.1193,0.4223,0.3371,-0.4283,0.8384), -- Right Leg rot -27, 20, -73
		["Left Hip"] = CFrame.new(-0.2373,0.3828,0.0358,0.8704,-0.3001,0.3902,0.2465,0.9519,0.1821,-0.4261,-0.0623,0.9025), -- Left Leg rot -11, 23, 19
		["Neck"] = CFrame.new(0,0,0,0.9786,0.0329,-0.2032,-0.0302,0.9994,0.0162,0.2036,-0.0097,0.979), -- Head rot -1, -12, -2
		["RootJoint"] = CFrame.new(0.0054,0.0208,-0.7211,0.9903,0.1172,-0.0746,-0.0677,0.876,0.4775,0.1213,-0.4678,0.8755), -- Torso rot -29, -4, -7
	} },
	{ dt = 0.0328, j = {
		["Right Shoulder"] = CFrame.new(-0.2766,0.1618,0.083,0.6966,0.2698,-0.6648,0.6819,0.0389,0.7304,0.223,-0.9621,-0.1568), -- Right Arm rot -102, -42, -21
		["Left Shoulder"] = CFrame.new(0.2181,0.0383,-0.0485,0.7136,-0.2915,0.6371,-0.3471,0.6427,0.6829,-0.6085,-0.7085,0.3575), -- Left Arm rot -62, 40, 22
		["Right Hip"] = CFrame.new(0.0236,0.1385,0.118,0.2979,0.9108,0.2859,-0.9094,0.1797,0.3752,0.2903,-0.3718,0.8818), -- Right Leg rot -23, 17, -72
		["Left Hip"] = CFrame.new(-0.2421,0.5822,0.017,0.9069,-0.2485,0.3403,0.1605,0.9504,0.2663,-0.3896,-0.1869,0.9018), -- Left Leg rot -16, 20, 15
		["Neck"] = CFrame.new(0,0,0,0.978,-0.0754,-0.1944,0.0757,0.9971,-0.0059,0.1942,-0.009,0.9809), -- Head rot 0, -11, 4
		["RootJoint"] = CFrame.new(0.0107,-0.0691,-0.7753,0.9967,0.0805,0.0131,-0.0783,0.8982,0.4326,0.023,-0.4322,0.9015), -- Torso rot -26, 1, -5
	} },
	{ dt = 0.0328, j = {
		["Right Shoulder"] = CFrame.new(-0.2043,0.0722,0.1716,0.7039,0.432,-0.5639,0.564,0.1427,0.8133,0.4318,-0.8905,-0.1432), -- Right Arm rot -100, -34, -32
		["Left Shoulder"] = CFrame.new(0.153,-0.0478,-0.0446,0.5969,-0.5803,0.5541,-0.1159,0.621,0.7752,-0.7939,-0.5269,0.3034), -- Left Arm rot -69, 34, 44
		["Right Hip"] = CFrame.new(0.007,0.1044,0.0846,0.3272,0.9191,0.2195,-0.9103,0.2443,0.3341,0.2534,-0.3091,0.9166), -- Right Leg rot -20, 13, -70
		["Left Hip"] = CFrame.new(-0.2483,0.7561,-0.0291,0.9369,-0.1859,0.2961,0.0738,0.9329,0.3524,-0.3418,-0.3083,0.8878), -- Left Leg rot -22, 17, 11
		["Neck"] = CFrame.new(0,0,0,0.9836,-0.1629,-0.0774,0.1594,0.986,-0.0491,0.0843,0.036,0.9958), -- Head rot 3, -4, 9
		["RootJoint"] = CFrame.new(0.0161,-0.1317,-0.8274,0.9934,0.0557,0.1,-0.0899,0.9203,0.3807,-0.0709,-0.3871,0.9193), -- Torso rot -22, 6, -3
	} },
	{ dt = 0.0328, j = {
		["Right Shoulder"] = CFrame.new(-0.1364,-0.0017,0.198,0.7746,0.4402,-0.454,0.2456,0.4522,0.8574,0.5828,-0.7757,0.2422), -- Right Arm rot -74, -27, -30
		["Left Shoulder"] = CFrame.new(0.0583,-0.0807,-0.0454,0.5428,-0.7347,0.407,-0.1534,0.3897,0.9081,-0.8257,-0.5553,0.0988), -- Left Arm rot -84, 24, 54
		["Right Hip"] = CFrame.new(0.0213,0.0596,0.1725,0.3406,0.9317,0.1262,-0.9128,0.2956,0.2817,0.2252,-0.2112,0.9512), -- Right Leg rot -16, 7, -70
		["Left Hip"] = CFrame.new(-0.2542,0.8674,-0.0727,0.9558,-0.1263,0.2657,0.0067,0.9123,0.4096,-0.2941,-0.3897,0.8727), -- Left Leg rot -25, 15, 8
		["Neck"] = CFrame.new(0,0,0,0.9753,-0.2137,0.0554,0.219,0.9681,-0.1216,-0.0276,0.1307,0.991), -- Head rot 7, 3, 12
		["RootJoint"] = CFrame.new(0.0204,-0.166,-0.8631,0.9862,0.0435,0.1595,-0.0949,0.939,0.3306,-0.1354,-0.3412,0.9302), -- Torso rot -20, 9, -3
	} },
	{ dt = 0.0328, j = {
		["Right Shoulder"] = CFrame.new(-0.1064,-0.0328,0.201,0.8609,0.3769,-0.3419,0.0685,0.5799,0.8118,0.5042,-0.7222,0.4734), -- Right Arm rot -60, -20, -24
		["Left Shoulder"] = CFrame.new(-0.0369,-0.0884,-0.0464,0.5462,-0.7623,0.3473,-0.1827,0.2962,0.9375,-0.8175,-0.5755,0.0225), -- Left Arm rot -89, 20, 54
		["Right Hip"] = CFrame.new(0.0443,0.0428,0.2346,0.3633,0.9285,0.0776,-0.9071,0.3335,0.2568,0.2126,-0.1637,0.9633), -- Right Leg rot -15, 4, -69
		["Left Hip"] = CFrame.new(-0.2712,0.9002,-0.0762,0.9644,-0.0839,0.2509,-0.028,0.9107,0.4122,-0.2631,-0.4045,0.8759), -- Left Leg rot -25, 15, 5
		["Neck"] = CFrame.new(0,0,0,0.9663,-0.2311,0.1135,0.2523,0.9379,-0.2382,-0.0514,0.2588,0.9646), -- Head rot 14, 7, 13
		["RootJoint"] = CFrame.new(0.0227,-0.1723,-0.8712,0.9843,0.0402,0.1719,-0.0898,0.9522,0.292,-0.1519,-0.3029,0.9408), -- Torso rot -17, 10, -2
	} },
	{ dt = 0.0328, j = {
		["Right Shoulder"] = CFrame.new(-0.0976,-0.0436,0.2029,0.9313,0.2588,-0.2564,0.0519,0.6025,0.7964,0.3607,-0.755,0.5476), -- Right Arm rot -55, -15, -16
		["Left Shoulder"] = CFrame.new(-0.1134,-0.0915,-0.0472,0.5993,-0.7362,0.3144,-0.1241,0.3025,0.945,-0.7908,-0.6054,0.0899), -- Left Arm rot -85, 18, 51
		["Right Hip"] = CFrame.new(0.07,0.0464,0.2157,0.3914,0.9163,0.0848,-0.8983,0.3604,0.2514,0.1998,-0.1745,0.9642), -- Right Leg rot -15, 5, -67
		["Left Hip"] = CFrame.new(-0.3212,0.8987,-0.0269,0.9673,-0.0694,0.2438,-0.0288,0.9253,0.3781,-0.2518,-0.3728,0.8931), -- Left Leg rot -23, 14, 4
		["Neck"] = CFrame.new(0,0,0,0.9604,-0.2354,0.1492,0.2754,0.8842,-0.3772,-0.0431,0.4034,0.914), -- Head rot 22, 9, 14
		["RootJoint"] = CFrame.new(0.0241,-0.1636,-0.8652,0.9862,0.0367,0.1611,-0.0794,0.9605,0.2668,-0.145,-0.2759,0.9502), -- Torso rot -16, 9, -2
	} },
	{ dt = 0.0328, j = {
		["Right Shoulder"] = CFrame.new(-0.0947,-0.0493,0.2055,0.9741,0.1048,-0.2004,0.0949,0.615,0.7828,0.2053,-0.7815,0.5891), -- Right Arm rot -53, -12, -6
		["Left Shoulder"] = CFrame.new(-0.1713,-0.0943,-0.0483,0.6915,-0.6797,0.2445,-0.0151,0.3248,0.9457,-0.7222,-0.6576,0.2143), -- Left Arm rot -77, 14, 45
		["Right Hip"] = CFrame.new(0.0938,0.0527,0.1812,0.413,0.9037,0.1127,-0.8934,0.378,0.2427,0.1767,-0.201,0.9635), -- Right Leg rot -14, 6, -65
		["Left Hip"] = CFrame.new(-0.3871,0.8777,0.0477,0.9683,-0.0709,0.2395,-0.0116,0.9451,0.3265,-0.2495,-0.319,0.9143), -- Left Leg rot -20, 14, 4
		["Neck"] = CFrame.new(0,0,0,0.9553,-0.2268,0.1896,0.2933,0.8074,-0.512,-0.037,0.5447,0.8378), -- Head rot 31, 11, 13
		["RootJoint"] = CFrame.new(0.0252,-0.1463,-0.8535,0.9895,0.0309,0.1411,-0.0661,0.9655,0.2518,-0.1284,-0.2585,0.9574), -- Torso rot -15, 8, -2
	} },
	{ dt = 0.0328, j = {
		["Right Shoulder"] = CFrame.new(-0.0944,-0.0521,0.2085,0.9847,-0.0606,-0.1631,0.1658,0.6114,0.7738,0.0528,-0.789,0.6121), -- Right Arm rot -52, -9, 4
		["Left Shoulder"] = CFrame.new(-0.2134,-0.0989,-0.0506,0.7875,-0.6004,0.1389,0.1197,0.3701,0.9212,-0.6046,-0.7089,0.3633), -- Left Arm rot -68, 8, 37
		["Right Hip"] = CFrame.new(0.1129,0.0635,0.143,0.4287,0.8909,0.1501,-0.8904,0.3886,0.2369,0.1527,-0.2352,0.9599), -- Right Leg rot -14, 9, -64
		["Left Hip"] = CFrame.new(-0.439,0.8345,0.1131,0.9691,-0.0707,0.2365,0.0045,0.963,0.2695,-0.2468,-0.2601,0.9335), -- Left Leg rot -16, 14, 4
		["Neck"] = CFrame.new(0,0,0,0.9526,-0.205,0.2248,0.3025,0.7187,-0.6261,-0.0332,0.6644,0.7466), -- Head rot 40, 13, 12
		["RootJoint"] = CFrame.new(0.026,-0.1229,-0.8376,0.9933,0.0231,0.1135,-0.0505,0.9684,0.2441,-0.1043,-0.2482,0.9631), -- Torso rot -14, 7, -1
	} },
	{ dt = 0.0328, j = {
		["Right Shoulder"] = CFrame.new(-0.093,-0.054,0.2112,0.9689,-0.2096,-0.1317,0.2334,0.5963,0.7681,-0.0824,-0.7749,0.6266), -- Right Arm rot -51, -8, 12
		["Left Shoulder"] = CFrame.new(-0.2423,-0.1075,-0.0548,0.8569,-0.5153,0.0154,0.2471,0.4367,0.865,-0.4525,-0.7374,0.5015), -- Left Arm rot -60, 1, 31
		["Right Hip"] = CFrame.new(0.1261,0.0809,0.1129,0.4401,0.8786,0.1853,-0.8874,0.3941,0.2393,0.1372,-0.2698,0.9531), -- Right Leg rot -14, 11, -63
		["Left Hip"] = CFrame.new(-0.4353,0.7747,0.1311,0.9642,-0.0527,0.2599,-0.0061,0.9754,0.2203,-0.2651,-0.2139,0.9402), -- Left Leg rot -13, 15, 3
		["Neck"] = CFrame.new(0,0,0,0.953,-0.1744,0.2476,0.301,0.6367,-0.7099,-0.0338,0.7511,0.6593), -- Head rot 47, 14, 10
		["RootJoint"] = CFrame.new(0.0267,-0.0955,-0.819,0.9967,0.014,0.0801,-0.033,0.9701,0.2406,-0.0744,-0.2424,0.9673), -- Torso rot -14, 5, -1
	} },
	{ dt = 0.0328, j = {
		["Right Shoulder"] = CFrame.new(-0.087,-0.0572,0.213,0.9438,-0.3176,-0.0919,0.2714,0.5854,0.764,-0.1889,-0.7459,0.6387), -- Right Arm rot -50, -5, 19
		["Left Shoulder"] = CFrame.new(-0.2607,-0.1223,-0.0616,0.8899,-0.4468,-0.0922,0.3385,0.5111,0.79,-0.3058,-0.7343,0.6061), -- Left Arm rot -53, -5, 27
		["Right Hip"] = CFrame.new(0.1339,0.1071,0.1023,0.4506,0.8685,0.2067,-0.8816,0.3966,0.2558,0.1402,-0.2975,0.9444), -- Right Leg rot -15, 12, -63
		["Left Hip"] = CFrame.new(-0.3918,0.7062,0.1048,0.9489,-0.0238,0.3147,-0.0345,0.9834,0.1783,-0.3137,-0.1801,0.9323), -- Left Leg rot -11, 18, 1
		["Neck"] = CFrame.new(0,0,0,0.9566,-0.1413,0.2549,0.2886,0.582,-0.7603,-0.0409,0.8008,0.5975), -- Head rot 52, 15, 8
		["RootJoint"] = CFrame.new(0.0271,-0.0665,-0.7993,0.9991,0.0041,0.0429,-0.0142,0.9711,0.2382,-0.0406,-0.2386,0.9703), -- Torso rot -14, 2, 0
	} },
	{ dt = 0.0328, j = {
		["Right Shoulder"] = CFrame.new(-0.0711,-0.064,0.2111,0.9295,-0.3676,-0.0291,0.2603,0.5983,0.7578,-0.2612,-0.712,0.6518), -- Right Arm rot -49, -2, 22
		["Left Shoulder"] = CFrame.new(-0.2712,-0.146,-0.074,0.9012,-0.4072,-0.1486,0.3803,0.5785,0.7216,-0.2079,-0.7068,0.6762), -- Left Arm rot -47, -9, 24
		["Right Hip"] = CFrame.new(0.1379,0.1456,0.1195,0.464,0.8619,0.2046,-0.8696,0.3991,0.2909,0.169,-0.3129,0.9346), -- Right Leg rot -17, 12, -62
		["Left Hip"] = CFrame.new(-0.3936,0.637,0.0896,0.9432,-0.007,0.3321,-0.0395,0.9903,0.1332,-0.3298,-0.1388,0.9338), -- Left Leg rot -8, 19, 0
		["Neck"] = CFrame.new(0,0,0,0.963,-0.1106,0.2456,0.2639,0.5708,-0.7775,-0.0542,0.8136,0.5789), -- Head rot 53, 14, 7
		["RootJoint"] = CFrame.new(0.0274,-0.038,-0.78,1,-0.0062,0.0036,0.0052,0.9722,0.234,-0.0049,-0.234,0.9722), -- Torso rot -14, 0, 0
	} },
	{ dt = 0.0328, j = {
		["Right Shoulder"] = CFrame.new(-0.0285,-0.0749,0.1856,0.9278,-0.3686,0.0573,0.2079,0.6386,0.741,-0.3097,-0.6756,0.6691), -- Right Arm rot -48, 3, 22
		["Left Shoulder"] = CFrame.new(-0.2769,-0.185,-0.1106,0.9225,-0.3554,-0.1509,0.3586,0.6436,0.6762,-0.1431,-0.6779,0.7211), -- Left Arm rot -43, -9, 21
		["Right Hip"] = CFrame.new(0.1398,0.195,0.1514,0.4821,0.8558,0.1875,-0.8504,0.4057,0.3349,0.2106,-0.3209,0.9234), -- Right Leg rot -20, 11, -61
		["Left Hip"] = CFrame.new(-0.426,0.5713,0.0954,0.9469,0.0048,0.3216,-0.0325,0.9962,0.0808,-0.32,-0.087,0.9434), -- Left Leg rot -5, 19, 0
		["Neck"] = CFrame.new(0,0,0,0.9753,-0.0741,0.2079,0.2112,0.5875,-0.7812,-0.0643,0.8058,0.5887), -- Head rot 53, 12, 4
		["RootJoint"] = CFrame.new(0.0276,-0.0125,-0.7626,0.9992,-0.0168,-0.0356,0.0244,0.974,0.2251,0.0309,-0.2258,0.9737), -- Torso rot -13, -2, 1
	} },
	{ dt = 0.0328, j = {
		["Right Shoulder"] = CFrame.new(0.0377,-0.0884,0.1362,0.9276,-0.3379,0.1592,0.1316,0.6945,0.7074,-0.3496,-0.6352,0.6887), -- Right Arm rot -46, 9, 20
		["Left Shoulder"] = CFrame.new(-0.2809,-0.2355,-0.1706,0.9553,-0.2696,-0.1211,0.2816,0.7064,0.6494,-0.0896,-0.6545,0.7507), -- Left Arm rot -41, -7, 16
		["Right Hip"] = CFrame.new(0.1414,0.2515,0.1853,0.5056,0.8472,0.1633,-0.8247,0.419,0.3798,0.2533,-0.3267,0.9105), -- Right Leg rot -23, 9, -59
		["Left Hip"] = CFrame.new(-0.4581,0.5125,0.1069,0.9509,0.0235,0.3086,-0.0324,0.9992,0.0238,-0.3078,-0.0327,0.9509), -- Left Leg rot -1, 18, -1
		["Neck"] = CFrame.new(0,0,0,0.9888,-0.0298,0.1462,0.1333,0.617,-0.7756,-0.0671,0.7864,0.6141), -- Head rot 52, 8, 2
		["RootJoint"] = CFrame.new(0.0277,0.008,-0.7487,0.997,-0.0277,-0.0728,0.0424,0.9771,0.2086,0.0654,-0.2111,0.9753), -- Torso rot -12, -4, 2
	} },
	{ dt = 0.0328, j = {
		["Right Shoulder"] = CFrame.new(0.113,-0.1023,0.0761,0.9191,-0.288,0.2691,0.0445,0.7542,0.6552,-0.3916,-0.5902,0.7059), -- Right Arm rot -43, 16, 17
		["Left Shoulder"] = CFrame.new(-0.2865,-0.2888,-0.24,0.9848,-0.1562,-0.0762,0.1689,0.7564,0.6319,-0.041,-0.6352,0.7713), -- Left Arm rot -39, -4, 9
		["Right Hip"] = CFrame.new(0.1438,0.312,0.2163,0.5352,0.8343,0.1326,-0.7918,0.4407,0.4228,0.2943,-0.3312,0.8965), -- Right Leg rot -25, 8, -57
		["Left Hip"] = CFrame.new(-0.4902,0.4669,0.1202,0.9545,0.0515,0.2939,-0.0435,0.9985,-0.0337,-0.2951,0.0194,0.9553), -- Left Leg rot 2, 17, -3
		["Neck"] = CFrame.new(0,0,0,0.9969,0.0171,0.0762,0.0464,0.6554,-0.7539,-0.0629,0.7551,0.6526), -- Head rot 49, 4, -1
		["RootJoint"] = CFrame.new(0.0277,0.0211,-0.7398,0.9936,-0.039,-0.1058,0.0579,0.9816,0.182,0.0967,-0.187,0.9776), -- Torso rot -11, -6, 2
	} },
	{ dt = 0.0328, j = {
		["Right Shoulder"] = CFrame.new(0.1827,-0.1145,0.0186,0.8951,-0.2339,0.3796,-0.0378,0.8084,0.5874,-0.4443,-0.5402,0.7147), -- Right Arm rot -39, 22, 15
		["Left Shoulder"] = CFrame.new(-0.2969,-0.3364,-0.3049,0.9991,-0.0272,-0.034,0.0424,0.7857,0.6172,0.0099,-0.618,0.7861), -- Left Arm rot -38, -2, 2
		["Right Hip"] = CFrame.new(0.1479,0.3734,0.2408,0.5711,0.8152,0.0961,-0.7514,0.4721,0.461,0.3305,-0.3355,0.8822), -- Right Leg rot -28, 6, -55
		["Left Hip"] = CFrame.new(-0.5215,0.4423,0.1325,0.9562,0.0912,0.2781,-0.0694,0.9938,-0.0874,-0.2843,0.0643,0.9566), -- Left Leg rot 5, 16, -5
		["Neck"] = CFrame.new(0,0,0,0.9981,0.0603,0.0137,-0.0324,0.6989,-0.7145,-0.0527,0.7127,0.6995), -- Head rot 46, 1, -3
		["RootJoint"] = CFrame.new(0.0277,0.0243,-0.738,0.9899,-0.0509,-0.1325,0.0699,0.9873,0.1426,0.1236,-0.1504,0.9809), -- Torso rot -8, -8, 3
	} },
	{ dt = 0.0328, j = {
		["Right Shoulder"] = CFrame.new(0.2323,-0.1229,-0.0231,0.8528,-0.1936,0.485,-0.0981,0.8528,0.5129,-0.5129,-0.485,0.7083), -- Right Arm rot -36, 29, 13
		["Left Shoulder"] = CFrame.new(-0.3156,-0.3693,-0.3513,0.9948,0.1006,-0.0127,-0.0725,0.7932,0.6046,0.0709,-0.6005,0.7964), -- Left Arm rot -37, -1, -6
		["Right Hip"] = CFrame.new(0.1526,0.4373,0.2553,0.6117,0.7892,0.0554,-0.7044,0.5114,0.4922,0.3601,-0.3401,0.8687), -- Right Leg rot -30, 3, -52
		["Left Hip"] = CFrame.new(-0.5481,0.4498,0.1416,0.9544,0.1427,0.2621,-0.1107,0.9849,-0.1331,-0.2772,0.098,0.9558), -- Left Leg rot 8, 15, -9
		["Neck"] = CFrame.new(0,0,0,0.9953,0.0934,-0.0267,-0.0875,0.7438,-0.6627,-0.0421,0.6619,0.7484), -- Head rot 42, -2, -5
		["RootJoint"] = CFrame.new(0.0277,0.0148,-0.75,0.9864,-0.0636,-0.1517,0.0778,0.9929,0.0901,0.1449,-0.1007,0.9843), -- Torso rot -5, -9, 4
	} },
	{ dt = 0.0328, j = {
		["Right Shoulder"] = CFrame.new(0.2489,-0.1257,-0.0372,0.791,-0.1899,0.5816,-0.1159,0.8869,0.4472,-0.6008,-0.4212,0.6795), -- Right Arm rot -33, 36, 14
		["Left Shoulder"] = CFrame.new(-0.3459,-0.3764,-0.3628,0.977,0.2109,-0.0318,-0.1504,0.7871,0.5982,0.1512,-0.5796,0.8007), -- Left Arm rot -37, -2, -12
		["Right Hip"] = CFrame.new(0.1558,0.4985,0.2592,0.6512,0.7588,0.0142,-0.6549,0.5525,0.5156,0.3834,-0.345,0.8567), -- Right Leg rot -31, 1, -49
		["Left Hip"] = CFrame.new(-0.5653,0.4873,0.1412,0.9478,0.2008,0.2476,-0.1625,0.9725,-0.1668,-0.2742,0.1178,0.9544), -- Left Leg rot 10, 14, -12
		["Neck"] = CFrame.new(0,0,0,0.9931,0.1121,-0.0337,-0.1092,0.7845,-0.6105,-0.042,0.6099,0.7913), -- Head rot 38, -2, -6
		["RootJoint"] = CFrame.new(0.0277,-0.0059,-0.7747,0.9834,-0.0769,-0.1641,0.0829,0.9961,0.0298,0.1612,-0.0429,0.986), -- Torso rot -2, -9, 4
	} },
	{ dt = 0.0328, j = {
		["Right Shoulder"] = CFrame.new(0.2489,-0.1257,-0.0372,0.696,-0.295,0.6546,-0.0281,0.8998,0.4355,-0.7175,-0.3215,0.618), -- Right Arm rot -35, 41, 23
		["Left Shoulder"] = CFrame.new(-0.392,-0.3207,-0.3034,0.9462,0.3017,-0.1168,-0.1733,0.7776,0.6044,0.2732,-0.5516,0.7881), -- Left Arm rot -37, -7, -18
		["Right Hip"] = CFrame.new(0.1537,0.551,0.2505,0.687,0.7263,-0.0239,-0.606,0.5907,0.5328,0.4011,-0.3515,0.8459), -- Right Leg rot -32, -1, -47
		["Left Hip"] = CFrame.new(-0.5648,0.5469,0.1136,0.9357,0.2621,0.2363,-0.2228,0.958,-0.1805,-0.2737,0.1162,0.9548), -- Left Leg rot 11, 14, -16
		["Neck"] = CFrame.new(0,0,0,0.9922,0.122,-0.0262,-0.1156,0.8202,-0.5603,-0.0469,0.559,0.8279), -- Head rot 34, -2, -7
		["RootJoint"] = CFrame.new(0.0277,-0.0333,-0.8056,0.9811,-0.0909,-0.1706,0.0867,0.9957,-0.0319,0.1728,0.0165,0.9848), -- Torso rot 2, -10, 5
	} },
	{ dt = 0.0328, j = {
		["Right Shoulder"] = CFrame.new(0.2489,-0.1257,-0.0372,0.5582,-0.468,0.685,0.1323,0.8653,0.4834,-0.8191,-0.1792,0.545), -- Right Arm rot -42, 43, 40
		["Left Shoulder"] = CFrame.new(-0.4411,-0.2245,-0.2007,0.8975,0.3747,-0.2327,-0.1612,0.7696,0.6178,0.4106,-0.517,0.7511), -- Left Arm rot -39, -13, -23
		["Right Hip"] = CFrame.new(0.1439,0.5911,0.2328,0.7165,0.6952,-0.0576,-0.5607,0.6232,0.5452,0.4149,-0.3583,0.8363), -- Right Leg rot -33, -3, -44
		["Left Hip"] = CFrame.new(-0.5485,0.611,0.0677,0.9192,0.3202,0.2293,-0.2833,0.942,-0.1797,-0.2735,0.1002,0.9566), -- Left Leg rot 11, 13, -19
		["Neck"] = CFrame.new(0,0,0,0.9913,0.1299,-0.0222,-0.1229,0.8499,-0.5124,-0.0477,0.5106,0.8585), -- Head rot 31, -1, -7
		["RootJoint"] = CFrame.new(0.0277,-0.0635,-0.8358,0.9794,-0.1052,-0.1725,0.0909,0.9919,-0.0886,0.1805,0.0711,0.981), -- Torso rot 5, -10, 6
	} },
	{ dt = 0.0328, j = {
		["Right Shoulder"] = CFrame.new(0.2489,-0.1257,-0.0372,0.4284,-0.6023,0.6736,0.2665,0.7965,0.5427,-0.8634,-0.053,0.5017), -- Right Arm rot -47, 42, 55
		["Left Shoulder"] = CFrame.new(-0.4731,-0.1515,-0.1227,0.8459,0.4285,-0.3176,-0.1489,0.7616,0.6307,0.5122,-0.4862,0.708), -- Left Arm rot -42, -19, -27
		["Right Hip"] = CFrame.new(0.1277,0.6145,0.2131,0.7369,0.6705,-0.0862,-0.5243,0.6473,0.5533,0.4268,-0.3625,0.8285), -- Right Leg rot -34, -5, -42
		["Left Hip"] = CFrame.new(-0.5292,0.6601,0.0297,0.9031,0.3658,0.2248,-0.331,0.9267,-0.1778,-0.2734,0.0861,0.958), -- Left Leg rot 11, 13, -22
		["Neck"] = CFrame.new(0,0,0,0.9902,0.1377,-0.0222,-0.1318,0.8714,-0.4726,-0.0458,0.4709,0.881), -- Head rot 28, -1, -8
		["RootJoint"] = CFrame.new(0.0277,-0.0923,-0.8589,0.9779,-0.1197,-0.1713,0.0972,0.9862,-0.134,0.1849,0.1144,0.9761), -- Torso rot 8, -10, 7
	} },
	{ dt = 0.0328, j = {
		["Right Shoulder"] = CFrame.new(0.2489,-0.1257,-0.0372,0.3793,-0.6584,0.6501,0.3279,0.7527,0.5709,-0.8652,-0.0034,0.5014), -- Right Arm rot -49, 41, 60
		["Left Shoulder"] = CFrame.new(-0.4775,-0.1408,-0.1113,0.8154,0.4699,-0.3379,-0.1639,0.7474,0.6438,0.5551,-0.4696,0.6865), -- Left Arm rot -43, -20, -30
		["Right Hip"] = CFrame.new(0.1079,0.6182,0.1967,0.7468,0.656,-0.1092,-0.5013,0.6632,0.5558,0.4371,-0.3603,0.8241), -- Right Leg rot -34, -6, -41
		["Left Hip"] = CFrame.new(-0.5193,0.6874,0.017,0.8928,0.3934,0.2195,-0.3589,0.9156,-0.1811,-0.2723,0.0829,0.9586), -- Left Leg rot 11, 13, -24
		["Neck"] = CFrame.new(0,0,0,0.9887,0.1483,-0.0239,-0.1432,0.8824,-0.4481,-0.0454,0.4464,0.8937), -- Head rot 27, -1, -9
		["RootJoint"] = CFrame.new(0.0277,-0.1157,-0.8707,0.9769,-0.1345,-0.1661,0.1071,0.9807,-0.1639,0.1849,0.1423,0.9724), -- Torso rot 10, -10, 8
	} },
	{ dt = 0.0328, j = {
		["Right Shoulder"] = CFrame.new(0.2489,-0.1257,-0.0372,0.3589,-0.6878,0.631,0.3627,0.7256,0.5847,-0.86,0.019,0.5099), -- Right Arm rot -49, 39, 62
		["Left Shoulder"] = CFrame.new(-0.4775,-0.1408,-0.1113,0.7901,0.5129,-0.3355,-0.1909,0.7261,0.6605,0.5824,-0.4579,0.6717), -- Left Arm rot -45, -20, -33
		["Right Hip"] = CFrame.new(0.0892,0.6056,0.1819,0.7505,0.6482,-0.1283,-0.4908,0.6769,0.5486,0.4425,-0.3487,0.8262), -- Right Leg rot -34, -7, -41
		["Left Hip"] = CFrame.new(-0.515,0.7135,0.0109,0.886,0.4106,0.2154,-0.3784,0.9088,-0.1758,-0.2679,0.0742,0.9606), -- Left Leg rot 10, 12, -25
		["Neck"] = CFrame.new(0,0,0,0.986,0.1653,-0.0203,-0.1571,0.8823,-0.4436,-0.0554,0.4406,0.896), -- Head rot 26, -1, -10
		["RootJoint"] = CFrame.new(0.0277,-0.1324,-0.8776,0.9771,-0.1487,-0.1521,0.1201,0.9759,-0.1824,0.1756,0.1599,0.9714), -- Torso rot 11, -9, 9
	} },
	{ dt = 0.0656, j = {
		["Right Shoulder"] = CFrame.new(0.2489,-0.1257,-0.0372,0.3499,-0.713,0.6076,0.3954,0.7004,0.5943,-0.8493,0.0323,0.527), -- Right Arm rot -48, 37, 64
		["Left Shoulder"] = CFrame.new(-0.4775,-0.1408,-0.1113,0.7495,0.5849,-0.3101,-0.2445,0.6798,0.6914,0.6152,-0.4424,0.6525), -- Left Arm rot -47, -18, -38
		["Right Hip"] = CFrame.new(0.0622,0.5638,0.1588,0.7494,0.6441,-0.1536,-0.492,0.6969,0.5218,0.4431,-0.3154,0.8391), -- Right Leg rot -32, -9, -41
		["Left Hip"] = CFrame.new(-0.5147,0.7594,0.0035,0.8797,0.426,0.2114,-0.4013,0.9034,-0.1508,-0.2552,0.0478,0.9657), -- Left Leg rot 9, 12, -26
		["Neck"] = CFrame.new(0,0,0,0.9793,0.2022,-0.0066,-0.1818,0.8653,-0.4672,-0.0887,0.4587,0.8841), -- Head rot 28, 0, -12
		["RootJoint"] = CFrame.new(0.0277,-0.1498,-0.8832,0.9786,-0.1705,-0.1155,0.1458,0.9696,-0.1966,0.1455,0.1756,0.9737), -- Torso rot 11, -7, 10
	} },
	{ dt = 0.0656, j = {
		["Right Shoulder"] = CFrame.new(0.2489,-0.1257,-0.0372,0.3525,-0.716,0.6025,0.4002,0.6974,0.5946,-0.8459,0.0315,0.5324), -- Right Arm rot -48, 37, 64
		["Left Shoulder"] = CFrame.new(-0.4775,-0.1408,-0.1113,0.7378,0.6055,-0.2984,-0.2615,0.6639,0.7006,0.6223,-0.4388,0.6482), -- Left Arm rot -47, -17, -39
		["Right Hip"] = CFrame.new(0.0551,0.5477,0.152,0.7477,0.6445,-0.1597,-0.496,0.702,0.5111,0.4415,-0.3029,0.8446), -- Right Leg rot -31, -9, -41
		["Left Hip"] = CFrame.new(-0.516,0.7733,0.0017,0.8788,0.428,0.2108,-0.4061,0.903,-0.1403,-0.2504,0.0377,0.9674), -- Left Leg rot 8, 12, -26
		["Neck"] = CFrame.new(0,0,0,0.9767,0.2144,-0.0014,-0.1887,0.8566,-0.4802,-0.1018,0.4693,0.8771), -- Head rot 29, 0, -12
		["RootJoint"] = CFrame.new(0.0277,-0.1527,-0.8837,0.979,-0.1765,-0.1023,0.154,0.9682,-0.1974,0.1339,0.1775,0.975), -- Torso rot 11, -6, 10
	} },
}
end,
}
data[4] = { length = 1,
frames = function()
return {
	{ dt = 0, j = {
		["Right Shoulder"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Right Arm rot 0, 0, 0
		["Left Shoulder"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Left Arm rot 0, 0, 0
		["Neck"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Head rot 0, 0, 0
		["RootJoint"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Torso rot 0, 0, 0
	} },
	{ dt = 0.1, j = {
		["Right Shoulder"] = CFrame.new(0.0747,-0.3239,-0.2361,0.3484,-0.6384,0.6864,0.7177,0.6527,0.2428,-0.6029,0.408,0.6856), -- Right Arm rot -19, 43, 61
		["Left Shoulder"] = CFrame.new(-0.0962,-0.3372,-0.3206,0.7268,0.3619,-0.5838,-0.565,0.7984,-0.2084,0.3907,0.4813,0.7847), -- Left Arm rot 15, -36, -26
		["Neck"] = CFrame.new(0,0,0,1,0,0,0,0.8568,-0.5156,0,0.5156,0.8568), -- Head rot 31, 0, 0
		["RootJoint"] = CFrame.new(0,0,-0.1207,1,0,0,0,0.9915,-0.1298,0,0.1298,0.9915), -- Torso rot 7, 0, 0
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.0996,-0.4319,-0.3147,-0.0481,-0.657,0.7524,0.7846,0.4413,0.4356,-0.6182,0.6112,0.4942), -- Right Arm rot -41, 49, 94
		["Left Shoulder"] = CFrame.new(-0.1282,-0.4496,-0.4274,0.5372,0.3859,-0.75,-0.7298,0.6585,-0.1839,0.4229,0.6461,0.6353), -- Left Arm rot 16, -49, -36
		["Neck"] = CFrame.new(0,0,0,1,0,0,0,0.7503,-0.6611,0,0.6611,0.7503), -- Head rot 41, 0, 0
		["RootJoint"] = CFrame.new(0,0.0664,-0.1586,1,0,0,0,0.9868,-0.1617,0,0.1617,0.9868), -- Torso rot 9, 0, 0
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.1245,-0.5398,-0.3934,-0.4355,-0.5585,0.706,0.7332,0.2348,0.6381,-0.5222,0.7956,0.3072), -- Right Arm rot -64, 45, 128
		["Left Shoulder"] = CFrame.new(-0.1603,-0.562,-0.5343,0.321,0.3547,-0.8782,-0.8593,0.499,-0.1125,0.3983,0.7907,0.4649), -- Left Arm rot 14, -61, -48
		["Neck"] = CFrame.new(0,0,0,1,0,0,0,0.6683,-0.7439,0,0.7439,0.6683), -- Head rot 48, 0, 0
		["RootJoint"] = CFrame.new(0,0.1329,-0.1964,1,0,0,0,0.9811,-0.1934,0,0.1934,0.9811), -- Torso rot 11, 0, 0
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.1495,-0.6478,-0.4721,-0.7506,-0.359,0.5547,0.5721,0.0669,0.8174,-0.3306,0.9309,0.1552), -- Right Arm rot -79, 34, 154
		["Left Shoulder"] = CFrame.new(-0.1924,-0.6744,-0.6411,0.0956,0.271,-0.9578,-0.943,0.3327,0,0.3186,0.9033,0.2874), -- Left Arm rot 0, -73, -71
		["Neck"] = CFrame.new(0,0,0,1,0,0,0,0.6284,-0.7779,0,0.7779,0.6284), -- Head rot 51, 0, 0
		["RootJoint"] = CFrame.new(0,0.1993,-0.2343,1,0,0,0,0.9744,-0.2248,0,0.2248,0.9744), -- Torso rot 13, 0, 0
	} },
	{ dt = 0.0667, j = {
		["Right Shoulder"] = CFrame.new(0.0633,-0.3726,-0.3355,-0.5006,-0.6027,0.6214,0.6005,0.2752,0.7508,-0.6235,0.749,0.2242), -- Right Arm rot -73, 38, 130
		["Left Shoulder"] = CFrame.new(-0.0007,-0.3852,-0.4076,0.1227,0.3515,-0.9281,-0.8327,0.5453,0.0964,0.54,0.761,0.3596), -- Left Arm rot -15, -68, -71
		["Neck"] = CFrame.new(0,0,0,1,0,0,0,0.5434,-0.8395,0,0.8395,0.5434), -- Head rot 57, 0, 0
		["RootJoint"] = CFrame.new(0,0.1993,-0.1989,1,0,0,0,0.9828,-0.1844,0,0.1844,0.9828), -- Torso rot 11, 0, 0
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.0202,-0.235,-0.2673,-0.3439,-0.6859,0.6413,0.5826,0.3797,0.7186,-0.7364,0.6208,0.2691), -- Right Arm rot -69, 40, 117
		["Left Shoulder"] = CFrame.new(0.0951,-0.2406,-0.2909,0.144,0.3872,-0.9107,-0.7572,0.6356,0.1505,0.6371,0.6679,0.3847), -- Left Arm rot -21, -66, -70
		["Neck"] = CFrame.new(0,0,0,1,0,0,0,0.7197,-0.6943,0,0.6943,0.7197), -- Head rot 44, 0, 0
		["RootJoint"] = CFrame.new(0,0.1993,-0.136,1,0,0,0,0.9918,-0.1281,0,0.1281,0.9918), -- Torso rot 7, 0, 0
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.0229,-0.0974,-0.199,-0.1737,-0.7388,0.6511,0.544,0.4792,0.6888,-0.8209,0.4739,0.3187), -- Right Arm rot -65, 41, 103
		["Left Shoulder"] = CFrame.new(0.1909,-0.0959,-0.1741,0.1698,0.419,-0.892,-0.6702,0.7127,0.2073,0.7225,0.5626,0.4018), -- Left Arm rot -27, -63, -68
		["Neck"] = CFrame.new(0,0,0,1,0,0,0,0.8585,-0.5128,0,0.5128,0.8585), -- Head rot 31, 0, 0
		["RootJoint"] = CFrame.new(0,0.1993,-0.0279,1,0,0,0,0.9994,-0.0351,0,0.0351,0.9994), -- Torso rot 2, 0, 0
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.066,0.0402,-0.1307,0.0036,-0.7595,0.6505,0.486,0.5699,0.6626,-0.8739,0.3138,0.3712), -- Right Arm rot -61, 41, 90
		["Left Shoulder"] = CFrame.new(0.2867,0.0487,-0.0573,0.1997,0.4464,-0.8723,-0.573,0.7753,0.2656,0.7948,0.4468,0.4106), -- Left Arm rot -33, -61, -66
		["Neck"] = CFrame.new(0,0,0,1,0,0,0,0.9525,-0.3046,0,0.3046,0.9525), -- Head rot 18, 0, 0
		["RootJoint"] = CFrame.new(0,0.1993,0.0261,1,0,0,0,0.9988,0.0492,0,-0.0492,0.9988), -- Torso rot -3, 0, 0
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.1091,0.1778,-0.0624,0.1814,-0.7471,0.6395,0.4109,0.6484,0.6409,-0.8934,0.1465,0.4246), -- Right Arm rot -56, 40, 76
		["Left Shoulder"] = CFrame.new(0.3825,0.1933,0.0594,0.2332,0.4687,-0.852,-0.4677,0.8222,0.3243,0.8526,0.3228,0.411), -- Left Arm rot -38, -58, -64
		["Neck"] = CFrame.new(0,0,0,1,0,0,0,0.9997,-0.0261,0,0.0261,0.9997), -- Head rot 1, 0, 0
		["RootJoint"] = CFrame.new(0,0.1993,0.0261,1,0,0,0,0.9923,0.1243,0,-0.1243,0.9923), -- Torso rot -7, 0, 0
	} },
	{ dt = 0.0667, j = {
		["Right Shoulder"] = CFrame.new(-0.097,0.158,-0.0555,0.3284,-0.6976,0.6368,0.4218,0.7115,0.562,-0.8451,0.084,0.5279), -- Right Arm rot -47, 40, 65
		["Left Shoulder"] = CFrame.new(0.34,0.1718,0.0528,0.3744,0.4469,-0.8125,-0.446,0.855,0.2647,0.8129,0.2633,0.5194), -- Left Arm rot -27, -54, -50
		["Neck"] = CFrame.new(0,0,0,1,0,0,0,0.8572,0.5149,0,-0.5149,0.8572), -- Head rot -31, 0, 0
		["RootJoint"] = CFrame.new(0,0.2293,0.0261,1,0,0,0,0.9663,0.2572,0,-0.2572,0.9663), -- Torso rot -15, 0, 0
	} },
	{ dt = 0.0667, j = {
		["Right Shoulder"] = CFrame.new(-0.0849,0.1383,-0.0486,0.4686,-0.6352,0.614,0.417,0.7717,0.4802,-0.7788,0.031,0.6265), -- Right Arm rot -37, 38, 54
		["Left Shoulder"] = CFrame.new(0.2975,0.1503,0.0462,0.5074,0.4152,-0.7551,-0.4146,0.8858,0.2085,0.7554,0.2072,0.6216), -- Left Arm rot -19, -49, -39
		["Neck"] = CFrame.new(0,0,0,1,0,0,0,0.4466,0.8947,0,-0.8947,0.4466), -- Head rot -63, 0, 0
		["RootJoint"] = CFrame.new(0,0.3494,0.0261,1,0,0,0,0.9391,0.3435,0,-0.3435,0.9391), -- Torso rot -20, 0, 0
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0,0,0,0.6267,0.6274,-0.4623,-0.0158,0.6034,0.7973,0.7791,-0.4923,0.388), -- Right Arm rot -64, -28, -45
		["Left Shoulder"] = CFrame.new(0,0,0,0.4677,-0.4991,0.7295,-0.4237,0.5978,0.6806,-0.7757,-0.6274,0.0681), -- Left Arm rot -84, 47, 47
		["Neck"] = CFrame.new(0,0,0,1,0,0,0,0.9238,0.3828,0,-0.3828,0.9238), -- Head rot -23, 0, 0
		["RootJoint"] = CFrame.new(0,-1.0075,-0.0871,1,0,0,0,0.8507,-0.5256,0,0.5256,0.8507), -- Torso rot 32, 0, 0
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0,0,0,0.6755,0.5758,-0.4607,-0.0442,0.6552,0.7541,0.7361,-0.489,0.468), -- Right Arm rot -58, -27, -40
		["Left Shoulder"] = CFrame.new(0,0,0,0.5331,-0.4418,0.7215,-0.3675,0.6472,0.6679,-0.762,-0.6212,0.1827), -- Left Arm rot -75, 46, 40
		["Neck"] = CFrame.new(0,0,0,1,0,0,0,0.9825,0.1862,0,-0.1862,0.9825), -- Head rot -11, 0, 0
		["RootJoint"] = CFrame.new(0,-1.0075,-0.2613,1,0,0,0,0.8861,-0.4634,0,0.4634,0.8861), -- Torso rot 28, 0, 0
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0,0,0,0.7223,0.523,-0.4526,-0.0681,0.7049,0.706,0.6882,-0.4791,0.5448), -- Right Arm rot -52, -27, -36
		["Left Shoulder"] = CFrame.new(0,0,0,0.5972,-0.3852,0.7035,-0.313,0.6956,0.6466,-0.7385,-0.6064,0.2948), -- Left Arm rot -65, 45, 33
		["Neck"] = CFrame.new(0,0,0,1,0,0,0,0.9998,-0.0183,0,0.0183,0.9998), -- Head rot 1, 0, 0
		["RootJoint"] = CFrame.new(0,-0.9776,-0.3385,1,0,0,0,0.9158,-0.4015,0,0.4015,0.9158), -- Torso rot 24, 0, 0
	} },
	{ dt = 0.0667, j = {
		["Right Shoulder"] = CFrame.new(0,0,0,0.8081,0.4156,-0.4174,-0.1013,0.7961,0.5966,0.5803,-0.4398,0.6855), -- Right Arm rot -41, -25, -27
		["Left Shoulder"] = CFrame.new(0,0,0,0.7178,-0.2772,0.6387,-0.2121,0.7867,0.5797,-0.6632,-0.5516,0.5059), -- Left Arm rot -49, 40, 21
		["Neck"] = CFrame.new(0,0,0,1,0,0,0,0.9731,-0.2302,0,0.2302,0.9731), -- Head rot 13, 0, 0
		["RootJoint"] = CFrame.new(0,-0.8409,-0.2925,1,0,0,0,0.9559,-0.2936,0,0.2936,0.9559), -- Torso rot 17, 0, 0
	} },
	{ dt = 0.1, j = {
		["Right Shoulder"] = CFrame.new(0,0,0,0.9116,0.2577,-0.3202,-0.1129,0.9061,0.4076,0.3952,-0.3355,0.8552), -- Right Arm rot -25, -19, -16
		["Left Shoulder"] = CFrame.new(0,0,0,0.868,-0.1386,0.4768,-0.0902,0.9003,0.4259,-0.4883,-0.4127,0.7689), -- Left Arm rot -29, 28, 9
		["Neck"] = CFrame.new(0,0,0,1,0,0,0,0.9723,0.2336,0,-0.2336,0.9723), -- Head rot -14, 0, 0
		["RootJoint"] = CFrame.new(0,-0.5606,-0.195,1,0,0,0,0.9803,-0.1973,0,0.1973,0.9803), -- Torso rot 11, 0, 0
	} },
	{ dt = 0.2, j = {
		["Right Shoulder"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Right Arm rot 0, 0, 0
		["Left Shoulder"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Left Arm rot 0, 0, 0
		["Neck"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Head rot 0, 0, 0
		["RootJoint"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Torso rot 0, 0, 0
	} },
}
end,
fx = function()
return {
			-- [1] SFX  "Use"  (starts at 0.00s)
			{ t = 0, kind = "sfx", name = "Use", dur = 1.65, pos = true,
				props = {
					{"SoundId", "rbxassetid://113347338503767"},
					{"Volume", 1.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [2] SFX  "Explode"  (starts at 0.00s)
			{ t = 0, kind = "sfx", name = "Explode", dur = 1.05, pos = true,
				props = {
					{"SoundId", "rbxassetid://78710776102497"},
					{"Volume", 1.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [3] SFX  "Fire"  (starts at 0.00s)
			{ t = 0, kind = "sfx", name = "Fire", dur = 1.03333, pos = true,
				props = {
					{"SoundId", "rbxassetid://100827769870979"},
					{"Volume", 1.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [4] SFX  "Hit"  (starts at 0.00s)
			{ t = 0, kind = "sfx", name = "Hit", dur = 1.15, pos = true,
				props = {
					{"SoundId", "rbxassetid://75618749388830"},
					{"Volume", 1.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

}
end,
}
data[5] = { length = 2.6639,
frames = function()
return {
	{ dt = 0, j = {
		["Right Shoulder"] = CFrame.new(0,0,0,0.5651,-0.6621,0.4922,0,0.5966,0.8025,-0.825,-0.4535,0.3372), -- Right Arm rot -67, 29, 50
		["Left Shoulder"] = CFrame.new(0,0,0,0.6784,0.5476,-0.4898,0,0.6667,0.7453,0.7347,-0.5057,0.4523), -- Left Arm rot -59, -29, -39
		["Right Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Right Leg rot 0, 0, 0
		["Left Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Left Leg rot 0, 0, 0
		["Neck"] = CFrame.new(0,0,0,1,0,0,0,0.3873,-0.922,0,0.922,0.3873), -- Head rot 67, 0, 0
		["RootJoint"] = CFrame.new(0,-0.1295,-2.5392,1,0,0,0,0.2113,0.9774,0,-0.9774,0.2113), -- Torso rot -78, 0, 0
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0,0,0,0.5651,-0.4593,0.6853,0,0.8307,0.5567,-0.825,-0.3146,0.4694), -- Right Arm rot -50, 43, 39
		["Left Shoulder"] = CFrame.new(0,0,0,0.8572,0.1589,-0.4898,0.3172,0.5864,0.7453,0.4057,-0.7943,0.4523), -- Left Arm rot -59, -29, -11
		["Right Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Right Leg rot 0, 0, 0
		["Left Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Left Leg rot 0, 0, 0
		["Neck"] = CFrame.new(0,0,0,0.9951,0.0954,-0.0246,-0.0981,0.9818,-0.1628,0.0087,0.1644,0.9864), -- Head rot 9, -1, -5
		["RootJoint"] = CFrame.new(-0.0914,-0.1295,-2.5392,0.9421,0.3219,-0.094,0.0324,0.1919,0.9809,0.3338,-0.9271,0.1703), -- Torso rot -80, -5, -19
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0,0,0,0.5759,-0.3175,0.7533,-0.0302,0.9126,0.4077,-0.817,-0.2575,0.516), -- Right Arm rot -38, 49, 29
		["Left Shoulder"] = CFrame.new(0,0,0,0.8984,-0.0563,-0.4356,0.4048,0.4907,0.7716,0.1703,-0.8695,0.4636), -- Left Arm rot -59, -26, 4
		["Right Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Right Leg rot 0, 0, 0
		["Left Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Left Leg rot 0, 0, 0
		["Neck"] = CFrame.new(0,0,0,0.9805,0.1945,-0.0276,-0.1765,0.9341,0.3102,0.0861,-0.2993,0.9503), -- Head rot -18, -2, -11
		["RootJoint"] = CFrame.new(-0.1714,-0.1295,-2.5392,0.8842,0.4525,-0.1164,0.0577,0.1415,0.9883,0.4636,-0.8805,0.099), -- Torso rot -84, -7, -27
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0,0,0,0.5956,-0.2788,0.7533,-0.0904,0.9086,0.4077,-0.7982,-0.3109,0.516), -- Right Arm rot -38, 49, 25
		["Left Shoulder"] = CFrame.new(0,0,0,0.9449,-0.0563,-0.3225,0.3075,0.4907,0.8153,0.1123,-0.8695,0.4809), -- Left Arm rot -59, -19, 3
		["Right Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Right Leg rot 0, 0, 0
		["Left Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Left Leg rot 0, 0, 0
		["Neck"] = CFrame.new(0,0,0,0.9502,0.2994,-0.0867,-0.2676,0.9263,0.2653,0.1597,-0.2289,0.9603), -- Head rot -15, -5, -17
		["RootJoint"] = CFrame.new(-0.2401,-0.1295,-2.5392,0.9083,0.41,-0.0828,0.068,0.0507,0.9964,0.4127,-0.9107,0.0182), -- Torso rot -89, -5, -24
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0,0,0,0.6127,-0.2388,0.7533,-0.1502,0.9007,0.4077,-0.7759,-0.3629,0.516), -- Right Arm rot -38, 49, 21
		["Left Shoulder"] = CFrame.new(0,0,0,0.9772,-0.0563,-0.2045,0.2055,0.4907,0.8468,0.0527,-0.8695,0.4911), -- Left Arm rot -60, -12, 3
		["Right Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Right Leg rot 0, 0, 0
		["Left Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Left Leg rot 0, 0, 0
		["Neck"] = CFrame.new(0,0,0,0.9057,0.3964,-0.1501,-0.3591,0.9057,0.2254,0.2252,-0.1502,0.9627), -- Head rot -13, -9, -24
		["RootJoint"] = CFrame.new(-0.2744,-0.1295,-2.5647,0.9328,0.3539,-0.0676,0.0714,0.0023,0.9974,0.3532,-0.9353,-0.0231), -- Torso rot -91, -4, -21
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0,0,0,0.6272,-0.1978,0.7533,-0.2093,0.8888,0.4077,-0.7502,-0.4134,0.516), -- Right Arm rot -38, 49, 18
		["Left Shoulder"] = CFrame.new(0,0,0,0.9949,-0.0563,-0.0835,0.1004,0.4907,0.8655,-0.0077,-0.8695,0.4938), -- Left Arm rot -60, -5, 3
		["Right Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Right Leg rot 0, 0, 0
		["Left Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Left Leg rot 0, 0, 0
		["Neck"] = CFrame.new(0,0,0,0.8479,0.4839,-0.2165,-0.4492,0.8727,0.1912,0.2815,-0.0649,0.9574), -- Head rot -11, -13, -30
		["RootJoint"] = CFrame.new(-0.2744,-0.1295,-2.6157,0.9558,0.2861,-0.0676,0.0713,-0.0028,0.9974,0.2852,-0.9582,-0.0231), -- Torso rot -91, -4, -17
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0,0,0,0.6389,-0.156,0.7533,-0.2676,0.873,0.4077,-0.7213,-0.462,0.516), -- Right Arm rot -38, 49, 14
		["Left Shoulder"] = CFrame.new(0,0,0,0.9977,-0.0563,0.0388,-0.0062,0.4907,0.8713,-0.0681,-0.8695,0.4892), -- Left Arm rot -61, 2, 3
		["Right Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Right Leg rot 0, 0, 0
		["Left Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Left Leg rot 0, 0, 0
		["Neck"] = CFrame.new(0,0,0,0.8999,0.383,-0.2087,-0.3375,0.9146,0.2228,0.2762,-0.13,0.9523), -- Head rot -13, -12, -23
		["RootJoint"] = CFrame.new(-0.2744,-0.1295,-2.6668,0.9739,0.2168,-0.0676,0.071,-0.0079,0.9974,0.2157,-0.9762,-0.0231), -- Torso rot -91, -4, -13
	} },
	{ dt = 0.0667, j = {
		["Right Shoulder"] = CFrame.new(0,0,0,0.6538,-0.0704,0.7533,-0.3803,0.8302,0.4077,-0.6541,-0.5531,0.516), -- Right Arm rot -38, 49, 6
		["Left Shoulder"] = CFrame.new(0,0,0,0.9584,-0.0563,0.2798,-0.2175,0.4907,0.8438,-0.1848,-0.8695,0.458), -- Left Arm rot -62, 16, 3
		["Right Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Right Leg rot 0, 0, 0
		["Left Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Left Leg rot 0, 0, 0
		["Neck"] = CFrame.new(0,0,0,0.9648,0.1654,-0.2042,-0.1027,0.9526,0.2863,0.2419,-0.2553,0.9361), -- Head rot -17, -12, -10
		["RootJoint"] = CFrame.new(-0.2744,-0.1295,-2.6668,0.992,0.1068,-0.0676,0.0696,-0.0158,0.9974,0.1055,-0.9942,-0.0231), -- Torso rot -91, -4, -6
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0,0,0,0.6571,-0.0271,0.7533,-0.4343,0.8032,0.4077,-0.6162,-0.595,0.516), -- Right Arm rot -38, 49, 2
		["Left Shoulder"] = CFrame.new(0,0,0,0.917,-0.0563,0.3949,-0.319,0.4907,0.8108,-0.2394,-0.8695,0.432), -- Left Arm rot -62, 23, 4
		["Right Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Right Leg rot 0, 0, 0
		["Left Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Left Leg rot 0, 0, 0
		["Neck"] = CFrame.new(0,0,0,0.9832,0.0918,-0.1577,-0.0412,0.9536,0.2984,0.1777,-0.2869,0.9413), -- Head rot -18, -9, -5
		["RootJoint"] = CFrame.new(-0.2744,-0.1295,-2.6668,0.9964,0.0512,-0.0676,0.0686,-0.0196,0.9974,0.0498,-0.9985,-0.0231), -- Torso rot -91, -4, -3
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.0723,-0.0032,0.0036,0.6422,0.0312,0.7659,-0.5546,0.7086,0.4362,-0.5291,-0.7049,0.4724), -- Right Arm rot -43, 50, -3
		["Left Shoulder"] = CFrame.new(-0.0007,-0.046,0.0275,0.8911,-0.0619,0.4496,-0.3681,0.4808,0.7958,-0.2654,-0.8746,0.4057), -- Left Arm rot -63, 27, 4
		["Right Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Right Leg rot 0, 0, 0
		["Left Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Left Leg rot 0, 0, 0
		["Neck"] = CFrame.new(0,0,0,0.9965,0.0571,-0.0608,-0.0369,0.9558,0.2917,0.0748,-0.2884,0.9546), -- Head rot -17, -3, -3
		["RootJoint"] = CFrame.new(-0.2744,-0.1295,-2.6465,0.9964,0.0499,-0.0685,0.0686,-0.0004,0.9976,0.0498,-0.9988,-0.0038), -- Torso rot -90, -4, -3
	} },
	{ dt = 0.0667, j = {
		["Right Shoulder"] = CFrame.new(-0.3617,-0.0161,0.018,0.541,0.1452,0.8284,-0.824,0.2889,0.4874,-0.1686,-0.9463,0.2759), -- Right Arm rot -60, 56, -15
		["Left Shoulder"] = CFrame.new(-0.0034,-0.23,0.1373,0.8911,-0.0841,0.446,-0.3681,0.4408,0.8187,-0.2654,-0.8937,0.3618), -- Left Arm rot -66, 26, 5
		["Right Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Right Leg rot 0, 0, 0
		["Left Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Left Leg rot 0, 0, 0
		["Neck"] = CFrame.new(0,0,0,0.9908,-0.012,0.1345,-0.0263,0.9598,0.2796,-0.1324,-0.2806,0.9507), -- Head rot -16, 8, 1
		["RootJoint"] = CFrame.new(-0.2744,-0.1295,-2.6059,0.9964,0.0472,-0.0704,0.0686,0.0381,0.9969,0.0498,-0.9982,0.0347), -- Torso rot -88, -4, -3
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.434,-0.0193,0.0216,0.5078,0.1633,0.8458,-0.8592,0.1674,0.4835,-0.0626,-0.9723,0.2253), -- Right Arm rot -65, 58, -18
		["Left Shoulder"] = CFrame.new(-0.0041,-0.276,0.1647,0.8911,-0.0896,0.4449,-0.3681,0.4306,0.8241,-0.2654,-0.8981,0.3507), -- Left Arm rot -67, 26, 6
		["Right Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Right Leg rot 0, 0, 0
		["Left Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Left Leg rot 0, 0, 0
		["Neck"] = CFrame.new(0,0,0,0.9827,-0.0129,0.1847,-0.0233,0.9811,0.1922,-0.1837,-0.1931,0.9638), -- Head rot -11, 11, 1
		["RootJoint"] = CFrame.new(-0.2744,-0.1295,-2.5958,0.9968,0.0367,-0.0709,0.0691,0.047,0.9965,0.0399,-0.9982,0.0443), -- Torso rot -87, -4, -2
	} },
	{ dt = 0.1, j = {
		["Right Shoulder"] = CFrame.new(-0.434,-0.0193,0.0216,0.5078,0.1633,0.8458,-0.8592,0.1674,0.4835,-0.0626,-0.9723,0.2253), -- Right Arm rot -65, 58, -18
		["Left Shoulder"] = CFrame.new(-0.0041,-0.276,0.1647,0.8911,-0.0896,0.4449,-0.3681,0.4306,0.8241,-0.2654,-0.8981,0.3507), -- Left Arm rot -67, 26, 6
		["Right Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Right Leg rot 0, 0, 0
		["Left Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Left Leg rot 0, 0, 0
		["Neck"] = CFrame.new(0,0,0,0.9827,0.0812,0.1664,-0.0233,0.9458,-0.324,-0.1837,0.3146,0.9313), -- Head rot 19, 10, -5
		["RootJoint"] = CFrame.new(-0.2744,-0.1295,-2.5958,0.9972,-0.0223,-0.0709,0.0718,0.0429,0.9965,-0.0192,-0.9988,0.0443), -- Torso rot -87, -4, 1
	} },
	{ dt = 0.1, j = {
		["Right Shoulder"] = CFrame.new(-0.434,-0.0193,0.0216,0.5078,0.1633,0.8458,-0.8592,0.1674,0.4835,-0.0626,-0.9723,0.2253), -- Right Arm rot -65, 58, -18
		["Left Shoulder"] = CFrame.new(-0.0041,-0.276,0.1647,0.8911,-0.0896,0.4449,-0.3681,0.4306,0.8241,-0.2654,-0.8981,0.3507), -- Left Arm rot -67, 26, 6
		["Right Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Right Leg rot 0, 0, 0
		["Left Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Left Leg rot 0, 0, 0
		["Neck"] = CFrame.new(0,0,0,0.9827,0.1535,0.1035,-0.0233,0.6571,-0.7534,-0.1837,0.738,0.6493), -- Head rot 49, 6, -9
		["RootJoint"] = CFrame.new(-0.2744,-0.1295,-2.5958,0.9997,-0.0227,-0.0076,0.0085,0.0428,0.999,-0.0223,-0.9988,0.043), -- Torso rot -88, 0, 1
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.0044,-0.1708,0.2768,0.1491,-0.9046,0.3994,-0.2084,0.3661,0.9069,-0.9666,-0.2184,-0.134), -- Right Arm rot -98, 24, 81
		["Left Shoulder"] = CFrame.new(-0.0041,-0.276,0.1647,0.5522,0.8289,-0.0892,0.0538,0.0714,0.996,0.832,-0.5548,-0.0052), -- Left Arm rot -90, -5, -56
		["Right Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Right Leg rot 0, 0, 0
		["Left Hip"] = CFrame.new(-0.3692,-0.1886,0,0.8906,-0.4549,0,0.4549,0.8906,0,0,0,1), -- Left Leg rot 0, 0, 27
		["Neck"] = CFrame.new(0,0,0,0.9827,0.1787,0.0484,-0.0233,0.3787,-0.9252,-0.1837,0.9081,0.3763), -- Head rot 68, 3, -10
		["RootJoint"] = CFrame.new(-0.2744,-0.1295,-2.5958,0.9964,0.0466,-0.0709,0.0686,0.0477,0.9965,0.0498,-0.9978,0.0443), -- Torso rot -87, -4, -3
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.0044,-0.1708,0.2768,0.1491,-0.9046,0.3994,-0.2084,0.3661,0.9069,-0.9666,-0.2184,-0.134), -- Right Arm rot -98, 24, 81
		["Left Shoulder"] = CFrame.new(-0.0041,-0.276,0.1647,0.5522,0.8289,-0.0892,0.0538,0.0714,0.996,0.832,-0.5548,-0.0052), -- Left Arm rot -90, -5, -56
		["Right Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Right Leg rot 0, 0, 0
		["Left Hip"] = CFrame.new(-0.3692,-0.1886,0,0.8906,-0.4549,0,0.4549,0.8906,0,0,0,1), -- Left Leg rot 0, 0, 27
		["Neck"] = CFrame.new(0,0,0,0.9827,0.1787,0.0484,-0.0233,0.3787,-0.9252,-0.1837,0.9081,0.3763), -- Head rot 68, 3, -10
		["RootJoint"] = CFrame.new(-0.2744,-0.1295,-2.5958,0.9964,0.0466,-0.0709,0.0686,0.0477,0.9965,0.0498,-0.9978,0.0443), -- Torso rot -87, -4, -3
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.1221,-0.2952,0.2193,-0.0369,-0.867,0.497,0.0304,0.4961,0.8677,-0.9989,0.0471,0.008), -- Right Arm rot -89, 30, 92
		["Left Shoulder"] = CFrame.new(0.1759,-0.2443,0.0457,0.609,0.7569,-0.237,0.0946,0.2273,0.9692,0.7875,-0.6127,0.0668), -- Left Arm rot -86, -14, -51
		["Right Hip"] = CFrame.new(-0.0102,-0.1607,0.0191,0.9958,0.063,-0.0671,-0.0545,0.9911,0.1217,0.0742,-0.1176,0.9903), -- Right Leg rot -7, -4, -4
		["Left Hip"] = CFrame.new(-0.4105,-0.0589,-0.0574,0.9538,-0.2581,-0.154,0.2769,0.9539,0.1163,0.1169,-0.1535,0.9812), -- Left Leg rot -7, -9, 15
		["Neck"] = CFrame.new(-0.0067,0.0486,-0.0283,0.9845,-0.1294,0.1183,0.1669,0.4858,-0.858,0.0535,0.8644,0.4999), -- Head rot 60, 7, 7
		["RootJoint"] = CFrame.new(-0.4713,-0.3875,-2.5533,0.9988,-0.0175,0.0462,-0.0467,-0.0284,0.9985,-0.0161,-0.9994,-0.0292), -- Torso rot -92, 3, 1
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.1221,-0.2952,0.2193,-0.0369,-0.867,0.497,0.0304,0.4961,0.8677,-0.9989,0.0471,0.008), -- Right Arm rot -89, 30, 92
		["Left Shoulder"] = CFrame.new(0.1759,-0.2443,0.0457,0.609,0.7569,-0.237,0.0946,0.2273,0.9692,0.7875,-0.6127,0.0668), -- Left Arm rot -86, -14, -51
		["Right Hip"] = CFrame.new(-0.0102,-0.1607,0.0191,0.9958,0.063,-0.0671,-0.0545,0.9911,0.1217,0.0742,-0.1176,0.9903), -- Right Leg rot -7, -4, -4
		["Left Hip"] = CFrame.new(-0.4105,-0.0589,-0.0574,0.9538,-0.2581,-0.154,0.2769,0.9539,0.1163,0.1169,-0.1535,0.9812), -- Left Leg rot -7, -9, 15
		["Neck"] = CFrame.new(-0.0067,0.0486,-0.0283,0.9845,-0.1294,0.1183,0.1669,0.4858,-0.858,0.0535,0.8644,0.4999), -- Head rot 60, 7, 7
		["RootJoint"] = CFrame.new(-0.4713,-0.3875,-2.5533,0.9988,-0.0175,0.0462,-0.0467,-0.0284,0.9985,-0.0161,-0.9994,-0.0292), -- Torso rot -92, 3, 1
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.0404,-0.1893,0.2454,0.3216,-0.9265,0.1954,-0.0648,0.1843,0.9807,-0.9447,-0.328,-0.0008), -- Right Arm rot -90, 11, 71
		["Left Shoulder"] = CFrame.new(0.1082,-0.2737,0.103,0.476,0.8757,0.0808,0.0796,-0.1344,0.9877,0.8758,-0.4638,-0.1337), -- Left Arm rot -98, 5, -61
		["Right Hip"] = CFrame.new(0.0241,-0.1303,0.0335,0.9843,-0.1764,0,0.1709,0.9533,0.2492,-0.0439,-0.2453,0.9685), -- Right Leg rot -14, 0, 10
		["Left Hip"] = CFrame.new(-0.282,-0.3084,-0.0217,0.7676,-0.6397,0.0404,0.6399,0.761,-0.1067,0.0375,0.1078,0.9935), -- Left Leg rot 6, 2, 40
		["Neck"] = CFrame.new(-0.0067,0.112,-0.0217,0.9614,0.2687,0.0587,0.0042,0.1989,-0.98,-0.275,0.9425,0.1901), -- Head rot 79, 3, -16
		["RootJoint"] = CFrame.new(-0.5617,0.389,-2.519,0.998,-0.0602,-0.0214,0.0344,0.2249,0.9738,-0.0538,-0.9725,0.2265), -- Torso rot -77, -1, 3
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.0404,-0.1893,0.2454,0.3216,-0.9265,0.1954,-0.0648,0.1843,0.9807,-0.9447,-0.328,-0.0008), -- Right Arm rot -90, 11, 71
		["Left Shoulder"] = CFrame.new(0.1082,-0.2737,0.103,0.476,0.8757,0.0808,0.0796,-0.1344,0.9877,0.8758,-0.4638,-0.1337), -- Left Arm rot -98, 5, -61
		["Right Hip"] = CFrame.new(0.0241,-0.1303,0.0335,0.9843,-0.1764,0,0.1709,0.9533,0.2492,-0.0439,-0.2453,0.9685), -- Right Leg rot -14, 0, 10
		["Left Hip"] = CFrame.new(-0.282,-0.3084,-0.0217,0.7676,-0.6397,0.0404,0.6399,0.761,-0.1067,0.0375,0.1078,0.9935), -- Left Leg rot 6, 2, 40
		["Neck"] = CFrame.new(-0.0067,0.112,-0.0217,0.9614,0.2687,0.0587,0.0042,0.1989,-0.98,-0.275,0.9425,0.1901), -- Head rot 79, 3, -16
		["RootJoint"] = CFrame.new(-0.5617,0.389,-2.519,0.998,-0.0602,-0.0214,0.0344,0.2249,0.9738,-0.0538,-0.9725,0.2265), -- Torso rot -77, -1, 3
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.1292,-0.1521,0.2283,0.1123,-0.8855,0.4509,-0.0552,0.4475,0.8926,-0.9921,-0.1251,0.0014), -- Right Arm rot -90, 27, 83
		["Left Shoulder"] = CFrame.new(-0.1931,-0.2896,0.2296,0.3677,0.9236,-0.1085,0.0754,0.0867,0.9934,0.9269,-0.3735,-0.0377), -- Left Arm rot -92, -6, -68
		["Right Hip"] = CFrame.new(-0.0039,0.034,-0.0081,0.9861,-0.1102,0.1241,0.0772,0.9666,0.2446,-0.1469,-0.2316,0.9617), -- Right Leg rot -14, 7, 6
		["Left Hip"] = CFrame.new(-0.299,-0.2978,0.1117,0.8705,-0.4528,0.1928,0.4251,0.8892,0.1689,-0.2479,-0.0651,0.9666), -- Left Leg rot -10, 11, 27
		["Neck"] = CFrame.new(-0.027,0.1153,-0.0702,0.9779,0.0712,0.1964,0.1296,0.5306,-0.8376,-0.1638,0.8446,0.5097), -- Head rot 59, 11, -4
		["RootJoint"] = CFrame.new(-0.9092,-0.2731,-2.4591,0.9809,-0.1936,0.0191,-0.0093,0.0517,0.9986,-0.1943,-0.9797,0.0489), -- Torso rot -87, 1, 11
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.1292,-0.1521,0.2283,0.1123,-0.8855,0.4509,-0.0552,0.4475,0.8926,-0.9921,-0.1251,0.0014), -- Right Arm rot -90, 27, 83
		["Left Shoulder"] = CFrame.new(-0.1931,-0.2896,0.2296,0.3677,0.9236,-0.1085,0.0754,0.0867,0.9934,0.9269,-0.3735,-0.0377), -- Left Arm rot -92, -6, -68
		["Right Hip"] = CFrame.new(-0.0039,0.034,-0.0081,0.9861,-0.1102,0.1241,0.0772,0.9666,0.2446,-0.1469,-0.2316,0.9617), -- Right Leg rot -14, 7, 6
		["Left Hip"] = CFrame.new(-0.299,-0.2978,0.1117,0.8705,-0.4528,0.1928,0.4251,0.8892,0.1689,-0.2479,-0.0651,0.9666), -- Left Leg rot -10, 11, 27
		["Neck"] = CFrame.new(-0.027,0.1153,-0.0702,0.9779,0.0712,0.1964,0.1296,0.5306,-0.8376,-0.1638,0.8446,0.5097), -- Head rot 59, 11, -4
		["RootJoint"] = CFrame.new(-0.9092,-0.2731,-2.4591,0.9809,-0.1936,0.0191,-0.0093,0.0517,0.9986,-0.1943,-0.9797,0.0489), -- Torso rot -87, 1, 11
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.07,-0.1034,0.298,0.3831,-0.8372,0.3902,-0.404,0.2279,0.8859,-0.8306,-0.4971,-0.2509), -- Right Arm rot -106, 23, 65
		["Left Shoulder"] = CFrame.new(-0.0082,-0.2362,0.2134,0.7009,0.7105,0.0624,0.1053,-0.1896,0.9762,0.7054,-0.6777,-0.2077), -- Left Arm rot -102, 4, -45
		["Right Hip"] = CFrame.new(-0.0076,0.1345,0.033,0.9985,-0.0547,0.0064,0.0547,0.9697,-0.2379,0.0068,0.2379,0.9713), -- Right Leg rot 14, 0, 3
		["Left Hip"] = CFrame.new(-0.4222,0.0026,-0.0829,0.9414,-0.2772,-0.1921,0.2604,0.9594,-0.1085,0.2143,0.0521,0.9754), -- Left Leg rot 6, -11, 16
		["Neck"] = CFrame.new(-0.0334,0.139,-0.0498,0.9431,0.2488,0.2206,0.1148,0.3789,-0.9183,-0.3121,0.8914,0.3288), -- Head rot 70, 13, -15
		["RootJoint"] = CFrame.new(-0.3026,-0.6486,-2.5155,0.958,0.0083,-0.2867,0.2857,-0.1158,0.9513,-0.0253,-0.9932,-0.1133), -- Torso rot -97, -17, 0
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.07,-0.1034,0.298,0.3831,-0.8372,0.3902,-0.404,0.2279,0.8859,-0.8306,-0.4971,-0.2509), -- Right Arm rot -106, 23, 65
		["Left Shoulder"] = CFrame.new(-0.0082,-0.2362,0.2134,0.7009,0.7105,0.0624,0.1053,-0.1896,0.9762,0.7054,-0.6777,-0.2077), -- Left Arm rot -102, 4, -45
		["Right Hip"] = CFrame.new(-0.0076,0.1345,0.033,0.9985,-0.0547,0.0064,0.0547,0.9697,-0.2379,0.0068,0.2379,0.9713), -- Right Leg rot 14, 0, 3
		["Left Hip"] = CFrame.new(-0.4222,0.0026,-0.0829,0.9414,-0.2772,-0.1921,0.2604,0.9594,-0.1085,0.2143,0.0521,0.9754), -- Left Leg rot 6, -11, 16
		["Neck"] = CFrame.new(-0.0334,0.139,-0.0498,0.9431,0.2488,0.2206,0.1148,0.3789,-0.9183,-0.3121,0.8914,0.3288), -- Head rot 70, 13, -15
		["RootJoint"] = CFrame.new(-0.3026,-0.6486,-2.5155,0.958,0.0083,-0.2867,0.2857,-0.1158,0.9513,-0.0253,-0.9932,-0.1133), -- Torso rot -97, -17, 0
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.1229,-0.1343,0.3505,0.301,-0.928,0.2197,-0.3291,0.1152,0.9372,-0.8951,-0.3544,-0.2707), -- Right Arm rot -106, 13, 72
		["Left Shoulder"] = CFrame.new(-0.045,-0.2322,0.2018,0.4273,0.8999,0.0871,0.1721,-0.1755,0.9693,0.8876,-0.3992,-0.2299), -- Left Arm rot -103, 5, -65
		["Right Hip"] = CFrame.new(-0.0342,0.1696,0.017,0.951,-0.1969,0.2383,0.2143,0.9755,-0.0492,-0.2227,0.0979,0.97), -- Right Leg rot 3, 14, 12
		["Left Hip"] = CFrame.new(-0.3562,-0.2153,0.0201,0.7987,-0.5984,0.0634,0.6002,0.7998,-0.0118,-0.0437,0.0475,0.9979), -- Left Leg rot 1, 4, 37
		["Neck"] = CFrame.new(-0.0004,0.0057,-0.0037,0.9406,0.3339,0.0622,-0.1349,0.5353,-0.8339,-0.3117,0.7759,0.5485), -- Head rot 57, 4, -20
		["RootJoint"] = CFrame.new(-0.1462,0.1124,-2.6069,0.9869,0.1112,0.1165,-0.1286,0.1089,0.9857,0.0969,-0.9878,0.1218), -- Torso rot -83, 7, -6
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.1229,-0.1343,0.3505,0.301,-0.928,0.2197,-0.3291,0.1152,0.9372,-0.8951,-0.3544,-0.2707), -- Right Arm rot -106, 13, 72
		["Left Shoulder"] = CFrame.new(-0.045,-0.2322,0.2018,0.4273,0.8999,0.0871,0.1721,-0.1755,0.9693,0.8876,-0.3992,-0.2299), -- Left Arm rot -103, 5, -65
		["Right Hip"] = CFrame.new(-0.0342,0.1696,0.017,0.951,-0.1969,0.2383,0.2143,0.9755,-0.0492,-0.2227,0.0979,0.97), -- Right Leg rot 3, 14, 12
		["Left Hip"] = CFrame.new(-0.3562,-0.2153,0.0201,0.7987,-0.5984,0.0634,0.6002,0.7998,-0.0118,-0.0437,0.0475,0.9979), -- Left Leg rot 1, 4, 37
		["Neck"] = CFrame.new(-0.0004,0.0057,-0.0037,0.9406,0.3339,0.0622,-0.1349,0.5353,-0.8339,-0.3117,0.7759,0.5485), -- Head rot 57, 4, -20
		["RootJoint"] = CFrame.new(-0.1462,0.1124,-2.6069,0.9869,0.1112,0.1165,-0.1286,0.1089,0.9857,0.0969,-0.9878,0.1218), -- Torso rot -83, 7, -6
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.0899,-0.1772,0.2339,0.4276,-0.8855,0.1818,-0.0915,0.1577,0.9832,-0.8993,-0.4371,-0.0136), -- Right Arm rot -91, 10, 64
		["Left Shoulder"] = CFrame.new(0.0128,-0.2493,0.2609,0.6258,0.7207,-0.2982,0.3031,0.1276,0.9444,0.7187,-0.6814,-0.1386), -- Left Arm rot -98, -17, -49
		["Right Hip"] = CFrame.new(0.0035,0.1567,-0.0128,0.9793,0.0224,0.2013,-0.0383,0.9964,0.0751,-0.1989,-0.0813,0.9767), -- Right Leg rot -4, 12, -1
		["Left Hip"] = CFrame.new(-0.4245,-0.0071,-0.0868,0.9207,-0.3392,-0.1929,0.3002,0.9315,-0.2052,0.2493,0.1311,0.9595), -- Left Leg rot 12, -11, 20
		["Neck"] = CFrame.new(0.0144,0.1484,-0.1104,0.9969,0.0095,-0.0777,-0.068,0.5962,-0.7999,0.0387,0.8028,0.595), -- Head rot 53, -4, -1
		["RootJoint"] = CFrame.new(-0.4881,0.7136,-2.4579,0.9972,-0.0276,0.07,-0.0583,0.3037,0.951,-0.0475,-0.9524,0.3012), -- Torso rot -72, 4, 2
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.0899,-0.1772,0.2339,0.4276,-0.8855,0.1818,-0.0915,0.1577,0.9832,-0.8993,-0.4371,-0.0136), -- Right Arm rot -91, 10, 64
		["Left Shoulder"] = CFrame.new(0.0128,-0.2493,0.2609,0.6258,0.7207,-0.2982,0.3031,0.1276,0.9444,0.7187,-0.6814,-0.1386), -- Left Arm rot -98, -17, -49
		["Right Hip"] = CFrame.new(0.0035,0.1567,-0.0128,0.9793,0.0224,0.2013,-0.0383,0.9964,0.0751,-0.1989,-0.0813,0.9767), -- Right Leg rot -4, 12, -1
		["Left Hip"] = CFrame.new(-0.4245,-0.0071,-0.0868,0.9207,-0.3392,-0.1929,0.3002,0.9315,-0.2052,0.2493,0.1311,0.9595), -- Left Leg rot 12, -11, 20
		["Neck"] = CFrame.new(0.0144,0.1484,-0.1104,0.9969,0.0095,-0.0777,-0.068,0.5962,-0.7999,0.0387,0.8028,0.595), -- Head rot 53, -4, -1
		["RootJoint"] = CFrame.new(-0.4881,0.7136,-2.4579,0.9972,-0.0276,0.07,-0.0583,0.3037,0.951,-0.0475,-0.9524,0.3012), -- Torso rot -72, 4, 2
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.0439,-0.2205,0.2606,0.1414,-0.9151,0.3776,-0.083,0.3691,0.9257,-0.9865,-0.1623,-0.0238), -- Right Arm rot -91, 22, 81
		["Left Shoulder"] = CFrame.new(0.0687,-0.275,0.1164,0.7078,0.7,-0.0954,0.0392,0.0959,0.9946,0.7054,-0.7077,0.0405), -- Left Arm rot -88, -5, -45
		["Right Hip"] = CFrame.new(-0.0001,-0.0573,0.012,0.9878,0.002,0.1555,-0.0338,0.9787,0.2023,-0.1518,-0.2051,0.9669), -- Right Leg rot -12, 9, 0
		["Left Hip"] = CFrame.new(-0.3017,-0.2659,-0.1138,0.8004,-0.572,-0.1793,0.5374,0.8172,-0.2082,0.2656,0.0703,0.9615), -- Left Leg rot 12, -10, 36
		["Neck"] = CFrame.new(-0.0077,-0.1817,0.0765,0.9991,0.0174,-0.0389,-0.0426,0.3873,-0.921,-0.0009,0.9218,0.3877), -- Head rot 67, -2, -1
		["RootJoint"] = CFrame.new(-0.1516,0.3567,-2.5752,0.9949,0.1,-0.0141,-0.0016,0.155,0.9879,0.101,-0.9828,0.1544), -- Torso rot -81, -1, -6
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.0439,-0.2205,0.2606,0.1414,-0.9151,0.3776,-0.083,0.3691,0.9257,-0.9865,-0.1623,-0.0238), -- Right Arm rot -91, 22, 81
		["Left Shoulder"] = CFrame.new(0.0687,-0.275,0.1164,0.7078,0.7,-0.0954,0.0392,0.0959,0.9946,0.7054,-0.7077,0.0405), -- Left Arm rot -88, -5, -45
		["Right Hip"] = CFrame.new(-0.0001,-0.0573,0.012,0.9878,0.002,0.1555,-0.0338,0.9787,0.2023,-0.1518,-0.2051,0.9669), -- Right Leg rot -12, 9, 0
		["Left Hip"] = CFrame.new(-0.3017,-0.2659,-0.1138,0.8004,-0.572,-0.1793,0.5374,0.8172,-0.2082,0.2656,0.0703,0.9615), -- Left Leg rot 12, -10, 36
		["Neck"] = CFrame.new(-0.0077,-0.1817,0.0765,0.9991,0.0174,-0.0389,-0.0426,0.3873,-0.921,-0.0009,0.9218,0.3877), -- Head rot 67, -2, -1
		["RootJoint"] = CFrame.new(-0.1516,0.3567,-2.5752,0.9949,0.1,-0.0141,-0.0016,0.155,0.9879,0.101,-0.9828,0.1544), -- Torso rot -81, -1, -6
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.2091,-0.2514,0.2686,-0.1142,-0.897,0.427,-0.208,0.4419,0.8726,-0.9714,0.0109,-0.237), -- Right Arm rot -105, 25, 97
		["Left Shoulder"] = CFrame.new(-0.0536,-0.2888,0.1814,0.6991,0.7126,0.059,-0.1006,0.0163,0.9948,0.7079,-0.7014,0.0831), -- Left Arm rot -85, 3, -46
		["Right Hip"] = CFrame.new(-0.0109,0.1172,0.0108,0.9674,-0.0924,0.2357,0.111,0.9915,-0.0672,-0.2275,0.0912,0.9695), -- Right Leg rot 4, 14, 5
		["Left Hip"] = CFrame.new(-0.4315,-0.1178,-0.1,0.761,-0.5938,-0.2614,0.6395,0.7544,0.1479,0.1094,-0.2797,0.9538), -- Left Leg rot -9, -15, 38
		["Neck"] = CFrame.new(-0.0075,-0.0534,0.0089,0.9887,0.0598,-0.1378,-0.1456,0.1564,-0.9769,-0.0368,0.9859,0.1634), -- Head rot 81, -8, -3
		["RootJoint"] = CFrame.new(-0.6424,0.6672,-2.4348,0.9766,-0.0874,0.1964,-0.1676,0.2623,0.9503,-0.1346,-0.961,0.2415), -- Torso rot -76, 11, 5
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.2091,-0.2514,0.2686,-0.1142,-0.897,0.427,-0.208,0.4419,0.8726,-0.9714,0.0109,-0.237), -- Right Arm rot -105, 25, 97
		["Left Shoulder"] = CFrame.new(-0.0536,-0.2888,0.1814,0.6991,0.7126,0.059,-0.1006,0.0163,0.9948,0.7079,-0.7014,0.0831), -- Left Arm rot -85, 3, -46
		["Right Hip"] = CFrame.new(-0.0109,0.1172,0.0108,0.9674,-0.0924,0.2357,0.111,0.9915,-0.0672,-0.2275,0.0912,0.9695), -- Right Leg rot 4, 14, 5
		["Left Hip"] = CFrame.new(-0.4315,-0.1178,-0.1,0.761,-0.5938,-0.2614,0.6395,0.7544,0.1479,0.1094,-0.2797,0.9538), -- Left Leg rot -9, -15, 38
		["Neck"] = CFrame.new(-0.0075,-0.0534,0.0089,0.9887,0.0598,-0.1378,-0.1456,0.1564,-0.9769,-0.0368,0.9859,0.1634), -- Head rot 81, -8, -3
		["RootJoint"] = CFrame.new(-0.6424,0.6672,-2.4348,0.9766,-0.0874,0.1964,-0.1676,0.2623,0.9503,-0.1346,-0.961,0.2415), -- Torso rot -76, 11, 5
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.1138,-0.1674,0.2253,0.0229,-0.8002,0.5993,0.029,0.5998,0.7996,-0.9993,-0.0009,0.0369), -- Right Arm rot -87, 37, 88
		["Left Shoulder"] = CFrame.new(0.0992,-0.2554,0.1258,0.4685,0.8805,-0.0726,0.142,0.0061,0.9898,0.872,-0.474,-0.1222), -- Left Arm rot -97, -4, -62
		["Right Hip"] = CFrame.new(-0.0021,-0.0828,0.0055,0.9997,0.0248,-0.0052,-0.0244,0.9975,0.0665,0.0068,-0.0664,0.9978), -- Right Leg rot -4, 0, -1
		["Left Hip"] = CFrame.new(-0.4388,0.026,0.0925,0.9184,-0.3356,0.2094,0.3301,0.9419,0.0616,-0.2179,0.0126,0.9759), -- Left Leg rot -4, 12, 20
		["Neck"] = CFrame.new(0.0205,-0.0756,0.0439,0.9524,0.2018,0.2286,0.0892,0.5325,-0.8417,-0.2916,0.822,0.4891), -- Head rot 60, 13, -12
		["RootJoint"] = CFrame.new(-0.8646,-0.441,-2.4377,0.957,-0.2085,-0.2015,0.2027,-0.016,0.9791,-0.2073,-0.9779,0.027), -- Torso rot -88, -12, 12
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.1138,-0.1674,0.2253,0.0229,-0.8002,0.5993,0.029,0.5998,0.7996,-0.9993,-0.0009,0.0369), -- Right Arm rot -87, 37, 88
		["Left Shoulder"] = CFrame.new(0.0992,-0.2554,0.1258,0.4685,0.8805,-0.0726,0.142,0.0061,0.9898,0.872,-0.474,-0.1222), -- Left Arm rot -97, -4, -62
		["Right Hip"] = CFrame.new(-0.0021,-0.0828,0.0055,0.9997,0.0248,-0.0052,-0.0244,0.9975,0.0665,0.0068,-0.0664,0.9978), -- Right Leg rot -4, 0, -1
		["Left Hip"] = CFrame.new(-0.4388,0.026,0.0925,0.9184,-0.3356,0.2094,0.3301,0.9419,0.0616,-0.2179,0.0126,0.9759), -- Left Leg rot -4, 12, 20
		["Neck"] = CFrame.new(0.0205,-0.0756,0.0439,0.9524,0.2018,0.2286,0.0892,0.5325,-0.8417,-0.2916,0.822,0.4891), -- Head rot 60, 13, -12
		["RootJoint"] = CFrame.new(-0.8646,-0.441,-2.4377,0.957,-0.2085,-0.2015,0.2027,-0.016,0.9791,-0.2073,-0.9779,0.027), -- Torso rot -88, -12, 12
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.0343,-0.1502,0.2611,0.0813,-0.9825,0.1679,-0.1757,0.1517,0.9727,-0.9811,-0.1085,-0.1603), -- Right Arm rot -99, 10, 85
		["Left Shoulder"] = CFrame.new(-0.0074,-0.281,0.1273,0.5574,0.8283,0.0574,-0.0665,-0.0244,0.9975,0.8276,-0.5598,0.0415), -- Left Arm rot -88, 3, -56
		["Right Hip"] = CFrame.new(0.0207,-0.0984,-0.0038,0.9682,-0.2054,-0.1429,0.1974,0.978,-0.068,0.1537,0.0376,0.9874), -- Right Leg rot 4, -8, 12
		["Left Hip"] = CFrame.new(-0.2687,-0.3153,0.1018,0.7925,-0.5953,0.1324,0.5667,0.7991,0.2007,-0.2252,-0.084,0.9707), -- Left Leg rot -12, 8, 37
		["Neck"] = CFrame.new(0.0094,-0.1089,0.0772,0.9042,0.4213,0.0706,-0.1922,0.5487,-0.8136,-0.3815,0.7221,0.5771), -- Head rot 55, 4, -25
		["RootJoint"] = CFrame.new(-0.6386,0.3366,-2.5052,0.9956,-0.0873,0.0348,-0.0187,0.1784,0.9838,-0.0921,-0.9801,0.176), -- Torso rot -80, 2, 5
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.0343,-0.1502,0.2611,0.0813,-0.9825,0.1679,-0.1757,0.1517,0.9727,-0.9811,-0.1085,-0.1603), -- Right Arm rot -99, 10, 85
		["Left Shoulder"] = CFrame.new(-0.0074,-0.281,0.1273,0.5574,0.8283,0.0574,-0.0665,-0.0244,0.9975,0.8276,-0.5598,0.0415), -- Left Arm rot -88, 3, -56
		["Right Hip"] = CFrame.new(0.0207,-0.0984,-0.0038,0.9682,-0.2054,-0.1429,0.1974,0.978,-0.068,0.1537,0.0376,0.9874), -- Right Leg rot 4, -8, 12
		["Left Hip"] = CFrame.new(-0.2687,-0.3153,0.1018,0.7925,-0.5953,0.1324,0.5667,0.7991,0.2007,-0.2252,-0.084,0.9707), -- Left Leg rot -12, 8, 37
		["Neck"] = CFrame.new(0.0094,-0.1089,0.0772,0.9042,0.4213,0.0706,-0.1922,0.5487,-0.8136,-0.3815,0.7221,0.5771), -- Head rot 55, 4, -25
		["RootJoint"] = CFrame.new(-0.6386,0.3366,-2.5052,0.9956,-0.0873,0.0348,-0.0187,0.1784,0.9838,-0.0921,-0.9801,0.176), -- Torso rot -80, 2, 5
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.1717,-0.0782,0.2467,0.2473,-0.9351,0.2538,-0.3802,0.1473,0.9131,-0.8912,-0.3223,-0.3191), -- Right Arm rot -109, 15, 75
		["Left Shoulder"] = CFrame.new(0.0239,-0.2481,0.1678,0.5185,0.8477,0.1116,0.1373,-0.2114,0.9677,0.844,-0.4865,-0.226), -- Left Arm rot -103, 6, -59
		["Right Hip"] = CFrame.new(0.0075,0.1901,0.0285,0.9809,0.0389,0.1904,-0.0096,0.9882,-0.1527,-0.1941,0.1479,0.9698), -- Right Leg rot 9, 11, -2
		["Left Hip"] = CFrame.new(-0.2972,-0.2996,-0.07,0.8506,-0.5255,0.0174,0.5134,0.8228,-0.244,0.1139,0.2165,0.9696), -- Left Leg rot 14, 1, 32
		["Neck"] = CFrame.new(0.0203,0.1834,-0.0724,0.9806,0.1673,-0.1025,-0.1557,0.3458,-0.9253,-0.1194,0.9233,0.3651), -- Head rot 68, -6, -10
		["RootJoint"] = CFrame.new(-0.7041,-0.0908,-2.5145,0.9899,-0.1216,-0.0735,0.0814,0.0616,0.9948,-0.1165,-0.9907,0.0709), -- Torso rot -86, -4, 7
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.1717,-0.0782,0.2467,0.2473,-0.9351,0.2538,-0.3802,0.1473,0.9131,-0.8912,-0.3223,-0.3191), -- Right Arm rot -109, 15, 75
		["Left Shoulder"] = CFrame.new(0.0239,-0.2481,0.1678,0.5185,0.8477,0.1116,0.1373,-0.2114,0.9677,0.844,-0.4865,-0.226), -- Left Arm rot -103, 6, -59
		["Right Hip"] = CFrame.new(0.0075,0.1901,0.0285,0.9809,0.0389,0.1904,-0.0096,0.9882,-0.1527,-0.1941,0.1479,0.9698), -- Right Leg rot 9, 11, -2
		["Left Hip"] = CFrame.new(-0.2972,-0.2996,-0.07,0.8506,-0.5255,0.0174,0.5134,0.8228,-0.244,0.1139,0.2165,0.9696), -- Left Leg rot 14, 1, 32
		["Neck"] = CFrame.new(0.0203,0.1834,-0.0724,0.9806,0.1673,-0.1025,-0.1557,0.3458,-0.9253,-0.1194,0.9233,0.3651), -- Head rot 68, -6, -10
		["RootJoint"] = CFrame.new(-0.7041,-0.0908,-2.5145,0.9899,-0.1216,-0.0735,0.0814,0.0616,0.9948,-0.1165,-0.9907,0.0709), -- Torso rot -86, -4, 7
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.0446,-0.1073,0.3038,0.137,-0.8134,0.5653,-0.4239,0.4676,0.7757,-0.8953,-0.3459,-0.2807), -- Right Arm rot -110, 34, 80
		["Left Shoulder"] = CFrame.new(0.1868,-0.2376,0.0326,0.6061,0.7412,-0.2887,0.0801,0.3042,0.9492,0.7914,-0.5984,0.125), -- Left Arm rot -82, -17, -51
		["Right Hip"] = CFrame.new(-0.0028,0.1339,-0.0274,0.9963,-0.0207,-0.0839,0.037,0.9795,0.1978,0.078,-0.2002,0.9766), -- Right Leg rot -11, -5, 1
		["Left Hip"] = CFrame.new(-0.3407,-0.245,0.0205,0.8887,-0.4052,0.2146,0.4481,0.8668,-0.2188,-0.0974,0.2906,0.9519), -- Left Leg rot 13, 12, 25
		["Neck"] = CFrame.new(0.0086,-0.0288,0.0038,0.9151,0.2876,0.2826,0.228,0.2091,-0.951,-0.3325,0.9347,0.1257), -- Head rot 82, 16, -17
		["RootJoint"] = CFrame.new(-0.5567,-0.069,-2.5441,0.969,-0.0694,-0.2371,0.2404,0.0441,0.9697,-0.0568,-0.9966,0.0594), -- Torso rot -86, -14, 4
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.0446,-0.1073,0.3038,0.137,-0.8134,0.5653,-0.4239,0.4676,0.7757,-0.8953,-0.3459,-0.2807), -- Right Arm rot -110, 34, 80
		["Left Shoulder"] = CFrame.new(0.1868,-0.2376,0.0326,0.6061,0.7412,-0.2887,0.0801,0.3042,0.9492,0.7914,-0.5984,0.125), -- Left Arm rot -82, -17, -51
		["Right Hip"] = CFrame.new(-0.0028,0.1339,-0.0274,0.9963,-0.0207,-0.0839,0.037,0.9795,0.1978,0.078,-0.2002,0.9766), -- Right Leg rot -11, -5, 1
		["Left Hip"] = CFrame.new(-0.3407,-0.245,0.0205,0.8887,-0.4052,0.2146,0.4481,0.8668,-0.2188,-0.0974,0.2906,0.9519), -- Left Leg rot 13, 12, 25
		["Neck"] = CFrame.new(0.0086,-0.0288,0.0038,0.9151,0.2876,0.2826,0.228,0.2091,-0.951,-0.3325,0.9347,0.1257), -- Head rot 82, 16, -17
		["RootJoint"] = CFrame.new(-0.5567,-0.069,-2.5441,0.969,-0.0694,-0.2371,0.2404,0.0441,0.9697,-0.0568,-0.9966,0.0594), -- Torso rot -86, -14, 4
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.1871,-0.1697,0.3268,0.1997,-0.9614,0.1895,-0.2394,0.1396,0.9608,-0.9502,-0.2372,-0.2022), -- Right Arm rot -102, 11, 78
		["Left Shoulder"] = CFrame.new(0.1485,-0.2405,0.1069,0.5588,0.805,-0.1992,0.2036,0.0997,0.974,0.8039,-0.5848,-0.1081), -- Left Arm rot -96, -11, -55
		["Right Hip"] = CFrame.new(0.0002,-0.0058,0.0003,0.9849,-0.0398,0.1684,0.0318,0.9982,0.0504,-0.1701,-0.0443,0.9844), -- Right Leg rot -3, 10, 2
		["Left Hip"] = CFrame.new(-0.3824,-0.1482,-0.1011,0.8161,-0.5442,-0.1946,0.5215,0.8385,-0.1582,0.2492,0.0277,0.968), -- Left Leg rot 9, -11, 34
		["Neck"] = CFrame.new(0.0001,-0.0009,0.0003,0.9753,0.171,0.1399,0.082,0.3077,-0.9479,-0.2052,0.936,0.2861), -- Head rot 73, 8, -10
		["RootJoint"] = CFrame.new(0.0047,0.2118,-2.6009,0.9816,0.1511,-0.1165,0.0915,0.1628,0.9824,0.1674,-0.975,0.1459), -- Torso rot -82, -7, -9
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.1871,-0.1697,0.3268,0.1997,-0.9614,0.1895,-0.2394,0.1396,0.9608,-0.9502,-0.2372,-0.2022), -- Right Arm rot -102, 11, 78
		["Left Shoulder"] = CFrame.new(0.1485,-0.2405,0.1069,0.5588,0.805,-0.1992,0.2036,0.0997,0.974,0.8039,-0.5848,-0.1081), -- Left Arm rot -96, -11, -55
		["Right Hip"] = CFrame.new(0.0002,-0.0058,0.0003,0.9849,-0.0398,0.1684,0.0318,0.9982,0.0504,-0.1701,-0.0443,0.9844), -- Right Leg rot -3, 10, 2
		["Left Hip"] = CFrame.new(-0.3824,-0.1482,-0.1011,0.8161,-0.5442,-0.1946,0.5215,0.8385,-0.1582,0.2492,0.0277,0.968), -- Left Leg rot 9, -11, 34
		["Neck"] = CFrame.new(0.0001,-0.0009,0.0003,0.9753,0.171,0.1399,0.082,0.3077,-0.9479,-0.2052,0.936,0.2861), -- Head rot 73, 8, -10
		["RootJoint"] = CFrame.new(0.0047,0.2118,-2.6009,0.9816,0.1511,-0.1165,0.0915,0.1628,0.9824,0.1674,-0.975,0.1459), -- Torso rot -82, -7, -9
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.0339,-0.2847,0.2445,0.2221,-0.827,0.5164,0.0059,0.5308,0.8475,-0.975,-0.1852,0.1228), -- Right Arm rot -82, 31, 75
		["Left Shoulder"] = CFrame.new(-0.1442,-0.3377,0.2004,0.3302,0.9001,-0.2843,0.0628,0.2796,0.9581,0.9418,-0.3342,0.0358), -- Left Arm rot -88, -17, -70
		["Right Hip"] = CFrame.new(-0.0035,-0.0584,0.0036,0.9913,0.0591,0.1177,-0.0659,0.9963,0.0548,-0.114,-0.0621,0.9915), -- Right Leg rot -3, 7, -3
		["Left Hip"] = CFrame.new(-0.4086,-0.1321,-0.0681,0.8141,-0.5428,-0.2062,0.5735,0.8074,0.1386,0.0913,-0.2311,0.9686), -- Left Leg rot -8, -12, 34
		["Neck"] = CFrame.new(0.0089,-0.1789,0.0447,0.9468,0.3182,0.048,-0.0332,0.2447,-0.969,-0.3201,0.9159,0.2423), -- Head rot 76, 3, -19
		["RootJoint"] = CFrame.new(-0.5965,-0.0608,-2.5348,0.9966,-0.0713,0.0422,-0.0425,-0.0027,0.9991,-0.0711,-0.9974,-0.0057), -- Torso rot -90, 2, 4
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.0339,-0.2847,0.2445,0.2221,-0.827,0.5164,0.0059,0.5308,0.8475,-0.975,-0.1852,0.1228), -- Right Arm rot -82, 31, 75
		["Left Shoulder"] = CFrame.new(-0.1442,-0.3377,0.2004,0.3302,0.9001,-0.2843,0.0628,0.2796,0.9581,0.9418,-0.3342,0.0358), -- Left Arm rot -88, -17, -70
		["Right Hip"] = CFrame.new(-0.0035,-0.0584,0.0036,0.9913,0.0591,0.1177,-0.0659,0.9963,0.0548,-0.114,-0.0621,0.9915), -- Right Leg rot -3, 7, -3
		["Left Hip"] = CFrame.new(-0.4086,-0.1321,-0.0681,0.8141,-0.5428,-0.2062,0.5735,0.8074,0.1386,0.0913,-0.2311,0.9686), -- Left Leg rot -8, -12, 34
		["Neck"] = CFrame.new(0.0089,-0.1789,0.0447,0.9468,0.3182,0.048,-0.0332,0.2447,-0.969,-0.3201,0.9159,0.2423), -- Head rot 76, 3, -19
		["RootJoint"] = CFrame.new(-0.5965,-0.0608,-2.5348,0.9966,-0.0713,0.0422,-0.0425,-0.0027,0.9991,-0.0711,-0.9974,-0.0057), -- Torso rot -90, 2, 4
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.1048,-0.1083,0.263,0.0769,-0.8527,0.5167,-0.2624,0.4827,0.8356,-0.9619,-0.1999,-0.1866), -- Right Arm rot -103, 31, 85
		["Left Shoulder"] = CFrame.new(-0.1245,-0.3081,0.2012,0.5873,0.8092,-0.0158,-0.1023,0.0936,0.9903,0.8029,-0.58,0.1378), -- Left Arm rot -82, -1, -54
		["Right Hip"] = CFrame.new(0.0117,0.0691,-0.0131,0.9671,0.1635,0.195,-0.1943,0.9693,0.151,-0.1643,-0.1839,0.9691), -- Right Leg rot -9, 11, -10
		["Left Hip"] = CFrame.new(-0.4416,0.0904,-0.0729,0.9474,-0.2552,-0.1931,0.2255,0.9605,-0.1632,0.2271,0.1111,0.9675), -- Left Leg rot 10, -11, 15
		["Neck"] = CFrame.new(-0.0066,0.0222,-0.0034,0.949,0.1415,0.2818,0.2534,0.1898,-0.9486,-0.1878,0.9716,0.1442), -- Head rot 81, 16, -8
		["RootJoint"] = CFrame.new(-0.1003,-0.3161,-2.5845,0.9925,0.1187,-0.0308,0.0403,-0.0782,0.9961,0.1158,-0.9898,-0.0824), -- Torso rot -95, -2, -7
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.1048,-0.1083,0.263,0.0769,-0.8527,0.5167,-0.2624,0.4827,0.8356,-0.9619,-0.1999,-0.1866), -- Right Arm rot -103, 31, 85
		["Left Shoulder"] = CFrame.new(-0.1245,-0.3081,0.2012,0.5873,0.8092,-0.0158,-0.1023,0.0936,0.9903,0.8029,-0.58,0.1378), -- Left Arm rot -82, -1, -54
		["Right Hip"] = CFrame.new(0.0117,0.0691,-0.0131,0.9671,0.1635,0.195,-0.1943,0.9693,0.151,-0.1643,-0.1839,0.9691), -- Right Leg rot -9, 11, -10
		["Left Hip"] = CFrame.new(-0.4416,0.0904,-0.0729,0.9474,-0.2552,-0.1931,0.2255,0.9605,-0.1632,0.2271,0.1111,0.9675), -- Left Leg rot 10, -11, 15
		["Neck"] = CFrame.new(-0.0066,0.0222,-0.0034,0.949,0.1415,0.2818,0.2534,0.1898,-0.9486,-0.1878,0.9716,0.1442), -- Head rot 81, 16, -8
		["RootJoint"] = CFrame.new(-0.1003,-0.3161,-2.5845,0.9925,0.1187,-0.0308,0.0403,-0.0782,0.9961,0.1158,-0.9898,-0.0824), -- Torso rot -95, -2, -7
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.0797,-0.2383,0.3047,0.1452,-0.8429,0.5181,-0.2114,0.4851,0.8485,-0.9665,-0.2328,-0.1077), -- Right Arm rot -97, 31, 80
		["Left Shoulder"] = CFrame.new(-0.1252,-0.2188,0.3013,0.6455,0.763,0.0346,0.1208,-0.1467,0.9818,0.7542,-0.6295,-0.1868), -- Left Arm rot -101, 2, -50
		["Right Hip"] = CFrame.new(-0.0017,-0.081,0.0181,0.9688,0.0199,-0.2472,0.035,0.9758,0.2158,0.2455,-0.2178,0.9446), -- Right Leg rot -13, -14, -1
		["Left Hip"] = CFrame.new(-0.4282,-0.0029,-0.0265,0.96,-0.2735,-0.0598,0.2599,0.9502,-0.1721,0.1039,0.1497,0.9833), -- Left Leg rot 10, -3, 16
		["Neck"] = CFrame.new(-0.0053,0.0112,-0.0079,0.9128,0.1942,0.3593,0.1678,0.6237,-0.7634,-0.3723,0.7571,0.5368), -- Head rot 55, 21, -12
		["RootJoint"] = CFrame.new(-0.2744,0.1676,-2.5843,0.9985,0.0533,0.0089,-0.0132,0.0817,0.9966,0.0523,-0.9952,0.0822), -- Torso rot -85, 1, -3
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.0797,-0.2383,0.3047,0.1452,-0.8429,0.5181,-0.2114,0.4851,0.8485,-0.9665,-0.2328,-0.1077), -- Right Arm rot -97, 31, 80
		["Left Shoulder"] = CFrame.new(-0.1252,-0.2188,0.3013,0.6455,0.763,0.0346,0.1208,-0.1467,0.9818,0.7542,-0.6295,-0.1868), -- Left Arm rot -101, 2, -50
		["Right Hip"] = CFrame.new(-0.0017,-0.081,0.0181,0.9688,0.0199,-0.2472,0.035,0.9758,0.2158,0.2455,-0.2178,0.9446), -- Right Leg rot -13, -14, -1
		["Left Hip"] = CFrame.new(-0.4282,-0.0029,-0.0265,0.96,-0.2735,-0.0598,0.2599,0.9502,-0.1721,0.1039,0.1497,0.9833), -- Left Leg rot 10, -3, 16
		["Neck"] = CFrame.new(-0.0053,0.0112,-0.0079,0.9128,0.1942,0.3593,0.1678,0.6237,-0.7634,-0.3723,0.7571,0.5368), -- Head rot 55, 21, -12
		["RootJoint"] = CFrame.new(-0.2744,0.1676,-2.5843,0.9985,0.0533,0.0089,-0.0132,0.0817,0.9966,0.0523,-0.9952,0.0822), -- Torso rot -85, 1, -3
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.0501,-0.2118,0.2451,0.1425,-0.9694,0.1998,-0.0136,0.1999,0.9797,-0.9897,-0.1423,0.0153), -- Right Arm rot -89, 12, 82
		["Left Shoulder"] = CFrame.new(-0.132,-0.2724,0.2226,0.5099,0.8602,-0.0037,0.0155,-0.0049,0.9999,0.8601,-0.5099,-0.0158), -- Left Arm rot -91, 0, -59
		["Right Hip"] = CFrame.new(-0.0026,0.0173,-0.0015,0.9884,-0.1507,-0.0191,0.1518,0.9847,0.0859,0.0059,-0.0878,0.9961), -- Right Leg rot -5, -1, 9
		["Left Hip"] = CFrame.new(-0.2878,-0.32,-0.0994,0.8654,-0.4663,-0.1833,0.4471,0.8838,-0.1375,0.2261,0.0371,0.9734), -- Left Leg rot 8, -11, 28
		["Neck"] = CFrame.new(0.0181,-0.0635,0.0399,0.9479,0.2156,0.2344,0.0757,0.5623,-0.8235,-0.3093,0.7983,0.5167), -- Head rot 58, 14, -13
		["RootJoint"] = CFrame.new(-0.4051,0.0289,-2.5763,0.9939,-0.0049,-0.1104,0.1104,0.0865,0.9901,0.0047,-0.9962,0.0865), -- Torso rot -85, -6, 0
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.0501,-0.2118,0.2451,0.1425,-0.9694,0.1998,-0.0136,0.1999,0.9797,-0.9897,-0.1423,0.0153), -- Right Arm rot -89, 12, 82
		["Left Shoulder"] = CFrame.new(-0.132,-0.2724,0.2226,0.5099,0.8602,-0.0037,0.0155,-0.0049,0.9999,0.8601,-0.5099,-0.0158), -- Left Arm rot -91, 0, -59
		["Right Hip"] = CFrame.new(-0.0026,0.0173,-0.0015,0.9884,-0.1507,-0.0191,0.1518,0.9847,0.0859,0.0059,-0.0878,0.9961), -- Right Leg rot -5, -1, 9
		["Left Hip"] = CFrame.new(-0.2878,-0.32,-0.0994,0.8654,-0.4663,-0.1833,0.4471,0.8838,-0.1375,0.2261,0.0371,0.9734), -- Left Leg rot 8, -11, 28
		["Neck"] = CFrame.new(0.0181,-0.0635,0.0399,0.9479,0.2156,0.2344,0.0757,0.5623,-0.8235,-0.3093,0.7983,0.5167), -- Head rot 58, 14, -13
		["RootJoint"] = CFrame.new(-0.4051,0.0289,-2.5763,0.9939,-0.0049,-0.1104,0.1104,0.0865,0.9901,0.0047,-0.9962,0.0865), -- Torso rot -85, -6, 0
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.1877,-0.3292,0.2091,-0.0956,-0.8546,0.5105,0.0198,0.5111,0.8593,-0.9952,0.0923,-0.0319), -- Right Arm rot -92, 31, 96
		["Left Shoulder"] = CFrame.new(0.1005,-0.2726,0.0822,0.4509,0.8897,-0.0714,-0.0048,0.0824,0.9966,0.8926,-0.449,0.0414), -- Left Arm rot -88, -4, -63
		["Right Hip"] = CFrame.new(0.0001,-0.001,0,0.9651,-0.1052,0.2397,0.0907,0.9934,0.0706,-0.2455,-0.0464,0.9683), -- Right Leg rot -4, 14, 6
		["Left Hip"] = CFrame.new(-0.4378,0.0134,0.0619,0.9498,-0.2853,0.1282,0.3093,0.9177,-0.2495,-0.0464,0.2766,0.9599), -- Left Leg rot 15, 7, 17
		["Neck"] = CFrame.new(-0.0003,0.0126,-0.0093,0.9973,-0.0702,0.02,0.0577,0.5921,-0.8038,0.0446,0.8028,0.5946), -- Head rot 54, 1, 4
		["RootJoint"] = CFrame.new(0.1897,-0.6609,-2.5469,0.9337,0.1714,-0.3142,0.3267,-0.0491,0.9439,0.1463,-0.984,-0.1019), -- Torso rot -96, -18, -10
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.1877,-0.3292,0.2091,-0.0956,-0.8546,0.5105,0.0198,0.5111,0.8593,-0.9952,0.0923,-0.0319), -- Right Arm rot -92, 31, 96
		["Left Shoulder"] = CFrame.new(0.1005,-0.2726,0.0822,0.4509,0.8897,-0.0714,-0.0048,0.0824,0.9966,0.8926,-0.449,0.0414), -- Left Arm rot -88, -4, -63
		["Right Hip"] = CFrame.new(0.0001,-0.001,0,0.9651,-0.1052,0.2397,0.0907,0.9934,0.0706,-0.2455,-0.0464,0.9683), -- Right Leg rot -4, 14, 6
		["Left Hip"] = CFrame.new(-0.4378,0.0134,0.0619,0.9498,-0.2853,0.1282,0.3093,0.9177,-0.2495,-0.0464,0.2766,0.9599), -- Left Leg rot 15, 7, 17
		["Neck"] = CFrame.new(-0.0003,0.0126,-0.0093,0.9973,-0.0702,0.02,0.0577,0.5921,-0.8038,0.0446,0.8028,0.5946), -- Head rot 54, 1, 4
		["RootJoint"] = CFrame.new(0.1897,-0.6609,-2.5469,0.9337,0.1714,-0.3142,0.3267,-0.0491,0.9439,0.1463,-0.984,-0.1019), -- Torso rot -96, -18, -10
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(0.12,-0.1511,0.2986,0.0713,-0.945,0.3192,-0.3175,0.2819,0.9054,-0.9456,-0.1659,-0.2799), -- Right Arm rot -107, 19, 86
		["Left Shoulder"] = CFrame.new(-0.0916,-0.2513,0.2445,0.6211,0.7835,0.0205,0.0208,-0.0426,0.9989,0.7835,-0.6199,-0.0428), -- Left Arm rot -92, 1, -52
		["Right Hip"] = CFrame.new(0.006,0.0479,0.0017,0.9918,0.0612,0.112,-0.0584,0.9979,-0.0284,-0.1135,0.0216,0.9933), -- Right Leg rot 2, 6, -4
		["Left Hip"] = CFrame.new(-0.4083,-0.1095,0.0431,0.879,-0.4674,0.0936,0.4676,0.8837,0.0215,-0.0928,0.0249,0.9954), -- Left Leg rot -1, 5, 28
		["Neck"] = CFrame.new(0.0015,-0.0248,0.0073,0.9836,0.1726,0.0531,-0.0077,0.3337,-0.9426,-0.1805,0.9267,0.3296), -- Head rot 71, 3, -10
		["RootJoint"] = CFrame.new(-0.2964,0.0753,-2.5951,0.9959,0.035,-0.0829,0.0766,0.1539,0.9851,0.0473,-0.9875,0.1506), -- Torso rot -81, -5, -2
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.0044,-0.1708,0.2768,0.6221,-0.6734,0.3994,-0.3755,0.191,0.9069,-0.687,-0.7142,-0.134), -- Right Arm rot -98, 24, 47
		["Left Shoulder"] = CFrame.new(-0.0041,-0.276,0.1647,0.7842,0.6141,-0.0892,0.0735,0.0509,0.996,0.6162,-0.7876,-0.0052), -- Left Arm rot -90, -5, -38
		["Right Hip"] = CFrame.new(0,0,0,0.961,0.2767,0,-0.2767,0.961,0,0,0,1), -- Right Leg rot 0, 0, -16
		["Left Hip"] = CFrame.new(-0.3692,-0.1886,0,0.7934,-0.6087,0,0.6087,0.7934,0,0,0,1), -- Left Leg rot 0, 0, 37
		["Neck"] = CFrame.new(0,0,0,0.9827,0.1541,0.1027,-0.0233,0.6529,-0.7571,-0.1837,0.7416,0.6452), -- Head rot 50, 6, -9
		["RootJoint"] = CFrame.new(-0.2744,-0.1295,-2.4223,0.9964,0.0529,-0.0663,0.0686,-0.0446,0.9966,0.0498,-0.9976,-0.0481), -- Torso rot -93, -4, -3
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.0044,-0.1708,0.2768,0.8642,0.3059,0.3994,-0.3237,-0.2696,0.9069,0.3851,-0.9131,-0.134), -- Right Arm rot -98, 24, -19
		["Left Shoulder"] = CFrame.new(-0.0041,-0.276,0.1647,0.9957,0.0265,-0.0892,0.0893,-0.0028,0.996,0.0261,-0.9996,-0.0052), -- Left Arm rot -90, -5, -2
		["Right Hip"] = CFrame.new(0,0,0,0.6666,0.7454,0,-0.7454,0.6666,0,0,0,1), -- Right Leg rot 0, 0, -48
		["Left Hip"] = CFrame.new(-0.3692,-0.1886,0,0.5245,-0.8514,0,0.8514,0.5245,0,0,0,1), -- Left Leg rot 0, 0, 58
		["Neck"] = CFrame.new(0,0,0,0.9827,0.0612,0.1747,-0.0233,0.9771,-0.2113,-0.1837,0.2036,0.9617), -- Head rot 12, 10, -4
		["RootJoint"] = CFrame.new(-0.2744,-0.1296,-2.0752,0.9964,0.0642,-0.0554,0.0686,-0.2273,0.9714,0.0498,-0.9717,-0.2309), -- Torso rot -103, -3, -4
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.1005,-0.1557,0.2819,0.5534,0.7309,0.3994,-0.122,-0.4032,0.9069,0.824,-0.5506,-0.134), -- Right Arm rot -98, 24, -53
		["Left Shoulder"] = CFrame.new(0.091,-0.2571,0.1599,0.9135,-0.3969,-0.0892,0.0798,-0.0403,0.996,-0.3989,-0.917,-0.0052), -- Left Arm rot -90, -5, 23
		["Right Hip"] = CFrame.new(0,0,0,0.4967,0.8679,0,-0.8679,0.4967,0,0,0,1), -- Right Leg rot 0, 0, -60
		["Left Hip"] = CFrame.new(-0.3692,-0.1886,0,0.4409,-0.8976,0,0.8976,0.4409,0,0,0,1), -- Left Leg rot 0, 0, 64
		["Neck"] = CFrame.new(0,0,0,0.9827,-0.0224,0.1838,-0.0233,0.9699,0.2425,-0.1837,-0.2426,0.9526), -- Head rot -14, 11, 1
		["RootJoint"] = CFrame.new(-0.2782,-0.1187,-1.8393,0.9964,0.0671,-0.0518,0.0686,-0.2804,0.9574,0.0498,-0.9575,-0.284), -- Torso rot -107, -3, -4
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.2927,-0.1257,0.292,0.5534,0.7309,0.3994,-0.122,-0.4032,0.9069,0.824,-0.5506,-0.134), -- Right Arm rot -98, 24, -53
		["Left Shoulder"] = CFrame.new(0.2812,-0.2191,0.1502,0.7959,-0.5989,-0.0892,0.0682,-0.0578,0.996,-0.6016,-0.7988,-0.0052), -- Left Arm rot -90, -5, 37
		["Right Hip"] = CFrame.new(0,0,0,0.6138,0.7894,0,-0.7894,0.6138,0,0,0,1), -- Right Leg rot 0, 0, -52
		["Left Hip"] = CFrame.new(-0.3692,-0.1886,0,0.5889,-0.8082,0,0.8082,0.5889,0,0,0,1), -- Left Leg rot 0, 0, 54
		["Neck"] = CFrame.new(0,0,0,0.9827,-0.0706,0.1712,-0.0233,0.8701,0.4923,-0.1837,-0.4878,0.8534), -- Head rot -30, 10, 4
		["RootJoint"] = CFrame.new(-0.286,-0.097,-1.7145,0.9964,0.0631,-0.0567,0.0686,-0.2077,0.9758,0.0498,-0.9762,-0.2113), -- Torso rot -102, -3, -4
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.3888,-0.1106,0.2971,0.657,0.6394,0.3994,-0.1812,-0.3803,0.9069,0.7318,-0.6683,-0.134), -- Right Arm rot -98, 24, -44
		["Left Shoulder"] = CFrame.new(0.3763,-0.2002,0.1454,0.7566,-0.6478,-0.0892,0.0644,-0.062,0.996,-0.6507,-0.7593,-0.0052), -- Left Arm rot -90, -5, 41
		["Right Hip"] = CFrame.new(0,0,0,0.7974,0.6034,0,-0.6034,0.7974,0,0,0,1), -- Right Leg rot 0, 0, -37
		["Left Hip"] = CFrame.new(-0.3692,-0.1886,0,0.73,-0.6835,0,0.6835,0.73,0,0,0,1), -- Left Leg rot 0, 0, 43
		["Neck"] = CFrame.new(0,0,0,0.9827,-0.0754,0.1691,-0.0233,0.8556,0.5171,-0.1837,-0.5121,0.8391), -- Head rot -32, 10, 4
		["RootJoint"] = CFrame.new(-0.2898,-0.0862,-1.6874,0.9964,0.0571,-0.0627,0.0686,-0.1092,0.9916,0.0498,-0.9924,-0.1127), -- Torso rot -96, -4, -3
	} },
	{ dt = 0.0667, j = {
		["Right Shoulder"] = CFrame.new(-0.3888,-0.1106,0.2971,0.9039,0.153,0.3994,-0.3652,-0.21,0.9069,0.2226,-0.9657,-0.134), -- Right Arm rot -98, 24, -10
		["Left Shoulder"] = CFrame.new(0.3763,-0.2002,0.1454,0.8791,-0.4682,-0.0892,0.0763,-0.0465,0.996,-0.4705,-0.8824,-0.0052), -- Left Arm rot -90, -5, 28
		["Right Hip"] = CFrame.new(0,0,0,0.993,-0.1184,0,0.1184,0.993,0,0,0,1), -- Right Leg rot 0, 0, 7
		["Left Hip"] = CFrame.new(-0.3692,-0.1886,0,0.9412,-0.3378,0,0.3378,0.9412,0,0,0,1), -- Left Leg rot 0, 0, 20
		["Neck"] = CFrame.new(0,0,0,0.9827,0.001,0.1851,-0.0233,0.9927,0.1182,-0.1837,-0.1204,0.9756), -- Head rot -7, 11, 0
		["RootJoint"] = CFrame.new(-0.2898,-0.0862,-1.8285,0.9964,0.0398,-0.0749,0.0686,0.1396,0.9878,0.0498,-0.9894,0.1363), -- Torso rot -82, -4, -2
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.3888,-0.1106,0.2971,0.8459,-0.3534,0.3994,-0.4209,0.0175,0.9069,-0.3275,-0.9353,-0.134), -- Right Arm rot -98, 24, 23
		["Left Shoulder"] = CFrame.new(0.3763,-0.2002,0.1454,0.9947,0.0514,-0.0892,0.0894,-0.0006,0.996,0.0512,-0.9987,-0.0052), -- Left Arm rot -90, -5, -3
		["Right Hip"] = CFrame.new(0,0,0,0.9598,-0.2806,0,0.2806,0.9598,0,0,0,1), -- Right Leg rot 0, 0, 16
		["Left Hip"] = CFrame.new(-0.0206,-0.267,0,0.9995,0.0327,0,-0.0327,0.9995,0,0,0,1), -- Left Leg rot 0, 0, -2
		["Neck"] = CFrame.new(0,0,0,0.9827,0.04,0.1808,-0.0233,0.9953,-0.0939,-0.1837,0.0881,0.979), -- Head rot 5, 10, -2
		["RootJoint"] = CFrame.new(-0.2636,-0.0984,-2.3368,0.9964,0.0478,-0.0701,0.0686,0.0306,0.9972,0.0498,-0.9984,0.0272), -- Torso rot -88, -4, -3
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.3888,-0.1106,0.2971,0.7932,-0.4597,0.3994,-0.4151,0.0717,0.9069,-0.4456,-0.8852,-0.134), -- Right Arm rot -98, 24, 30
		["Left Shoulder"] = CFrame.new(0.3763,-0.2002,0.1454,0.9773,0.1919,-0.0892,0.0886,0.0121,0.996,0.1922,-0.9813,-0.0052), -- Left Arm rot -90, -5, -11
		["Right Hip"] = CFrame.new(0,0,0,0.9488,-0.316,0,0.316,0.9488,0,0,0,1), -- Right Leg rot 0, 0, 18
		["Left Hip"] = CFrame.new(0.0999,-0.2937,0,0.9853,0.1711,0,-0.1711,0.9853,0,0,0,1), -- Left Leg rot 0, 0, -10
		["Neck"] = CFrame.new(0,0,0,0.9827,0.044,0.1799,-0.0233,0.993,-0.1155,-0.1837,0.1093,0.9769), -- Head rot 7, 10, -3
		["RootJoint"] = CFrame.new(-0.2505,-0.1046,-2.5909,0.9964,0.0507,-0.068,0.0686,-0.0117,0.9976,0.0498,-0.9986,-0.0151), -- Torso rot -91, -4, -3
	} },
	{ dt = 0.0667, j = {
		["Right Shoulder"] = CFrame.new(-0.3888,-0.1106,0.2971,0.9136,0.0765,0.3994,-0.3815,-0.1786,0.9069,0.1407,-0.9809,-0.134), -- Right Arm rot -98, 24, -5
		["Left Shoulder"] = CFrame.new(0.3763,-0.2002,0.1454,0.9457,-0.3125,-0.0892,0.0831,-0.0329,0.996,-0.3141,-0.9494,-0.0052), -- Left Arm rot -90, -5, 18
		["Right Hip"] = CFrame.new(0,0,0,0.9905,-0.1378,0,0.1378,0.9905,0,0,0,1), -- Right Leg rot 0, 0, 8
		["Left Hip"] = CFrame.new(-0.1154,-0.2435,0,0.9997,-0.0256,0,0.0256,0.9997,0,0,0,1), -- Left Leg rot 0, 0, 1
		["Neck"] = CFrame.new(0,0,0,0.9827,-0.0182,0.1842,-0.0233,0.9751,0.2207,-0.1837,-0.2212,0.9578), -- Head rot -13, 11, 1
		["RootJoint"] = CFrame.new(-0.2505,-0.1046,-2.5909,0.9964,0.0472,-0.0704,0.0686,0.0379,0.9969,0.0498,-0.9982,0.0345), -- Torso rot -88, -4, -3
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.3888,-0.1106,0.2971,0.8914,0.2291,0.391,-0.35,-0.2001,0.9151,0.2879,-0.9526,-0.0982), -- Right Arm rot -96, 23, -14
		["Left Shoulder"] = CFrame.new(0.3763,-0.2002,0.1454,0.898,-0.435,-0.0657,0.0782,0.0107,0.9969,-0.433,-0.9003,0.0437), -- Left Arm rot -87, -4, 26
		["Right Hip"] = CFrame.new(0.0197,0.028,0,0.9936,-0.1126,0,0.1126,0.9936,0,0,0,1), -- Right Leg rot 0, 0, 6
		["Left Hip"] = CFrame.new(-0.1933,-0.2067,0,0.9985,-0.0546,0,0.0546,0.9985,0,0,0,1), -- Left Leg rot 0, 0, 3
		["Neck"] = CFrame.new(0,0,0,0.9827,-0.0357,0.1817,-0.0233,0.9497,0.3124,-0.1837,-0.3113,0.9324), -- Head rot -19, 10, 2
		["RootJoint"] = CFrame.new(-0.2505,-0.1046,-2.5909,0.9964,0.0447,-0.0721,0.0686,0.0742,0.9949,0.0498,-0.9962,0.0709), -- Torso rot -86, -4, -3
	} },
	{ dt = 0.1667, j = {
		["Right Shoulder"] = CFrame.new(-0.3888,-0.1106,0.2971,0.8914,0.3569,0.2793,-0.35,0.1508,0.9245,0.2879,-0.9219,0.2594), -- Right Arm rot -74, 16, -22
		["Left Shoulder"] = CFrame.new(0.3763,-0.2002,0.1454,0.898,-0.4066,0.1682,0.0782,0.5237,0.8483,-0.433,-0.7486,0.5021), -- Left Arm rot -59, 10, 24
		["Right Hip"] = CFrame.new(0.217,0.3075,0,0.9502,-0.3116,0,0.3116,0.9502,0,0,0,1), -- Right Leg rot 0, 0, 18
		["Left Hip"] = CFrame.new(-0.4344,0.036,0,0.9889,0.1489,0,-0.1489,0.9889,0,0,0,1), -- Left Leg rot 0, 0, -9
		["Neck"] = CFrame.new(0,0,0,0.9827,-0.0548,0.1768,-0.0233,0.911,0.4117,-0.1837,-0.4087,0.894), -- Head rot -25, 10, 3
		["RootJoint"] = CFrame.new(-0.2505,-0.1046,-2.5909,0.9964,0.0262,-0.0806,0.0686,0.3085,0.9487,0.0498,-0.9509,0.3056), -- Torso rot -72, -5, -2
	} },
	{ dt = 0.0333, j = {
		["Right Shoulder"] = CFrame.new(-0.3888,-0.1106,0.2971,0.8914,0.3769,0.2516,-0.35,0.22,0.9105,0.2879,-0.8997,0.3281), -- Right Arm rot -70, 15, -23
		["Left Shoulder"] = CFrame.new(0.3763,-0.2002,0.1454,0.898,-0.386,0.2112,0.0782,0.6124,0.7866,-0.433,-0.6899,0.5802), -- Left Arm rot -54, 12, 23
		["Right Hip"] = CFrame.new(0.2808,0.3509,0,0.9437,-0.3309,0,0.3309,0.9437,0,0,0,1), -- Right Leg rot 0, 0, 19
		["Left Hip"] = CFrame.new(-0.5046,0.0682,0,0.9856,0.169,0,-0.169,0.9856,0,0,0,1), -- Left Leg rot 0, 0, -10
		["Neck"] = CFrame.new(0,0,0,0.9827,-0.0451,0.1796,-0.0233,0.9321,0.3614,-0.1837,-0.3593,0.915), -- Head rot -22, 10, 3
		["RootJoint"] = CFrame.new(-0.2505,-0.1046,-2.5517,0.9964,0.0199,-0.0824,0.0686,0.3817,0.9217,0.0498,-0.9241,0.379), -- Torso rot -68, -5, -1
	} },
	{ dt = 0.1306, j = {
		["Right Shoulder"] = CFrame.new(-0.3888,-0.1106,0.2971,0.8914,0.4338,0.131,-0.35,0.4755,0.8071,0.2879,-0.7653,0.5757), -- Right Arm rot -54, 8, -26
		["Left Shoulder"] = CFrame.new(0.3763,-0.2002,0.1454,0.898,-0.2646,0.3516,0.0782,0.8823,0.4642,-0.433,-0.3894,0.813), -- Left Arm rot -30, 21, 16
		["Right Hip"] = CFrame.new(0.6262,0.472,0,0.9437,-0.3309,0,0.3309,0.9437,0,0,0,1), -- Right Leg rot 0, 0, 19
		["Left Hip"] = CFrame.new(-0.8653,0.13,0,0.9856,0.169,0,-0.169,0.9856,0,0,0,1), -- Left Leg rot 0, 0, -10
		["Neck"] = CFrame.new(0,0,0,0.9827,0.0485,0.1787,-0.0233,0.9898,-0.1409,-0.1837,0.1343,0.9738), -- Head rot 8, 10, -3
		["RootJoint"] = CFrame.new(-0.2505,-0.1046,-2.2446,0.9964,-0.0159,-0.0833,0.0686,0.728,0.6821,0.0498,-0.6854,0.7265), -- Torso rot -43, -5, 1
	} },
}
end,
}
data[6] = { length = 0.6,
frames = function()
return {
	{ dt = 0, j = {
		["Right Shoulder"] = CFrame.new(-0.0002,-0.6142,0.1691,0.6077,0.6343,-0.4778,-0.0596,0.6364,0.7691,0.7919,-0.4389,0.4245), -- Right Arm rot -61, -29, -46
		["Left Shoulder"] = CFrame.new(-0.9217,0.224,0.0589,-0.3907,0.7294,0.5616,-0.3914,-0.6838,0.6158,0.8332,0.0208,0.5526), -- Left Arm rot -48, 34, -118
		["Right Hip"] = CFrame.new(0.8871,0.7502,-0.2453,0.1173,-0.9294,0.3501,0.993,0.1153,-0.0268,-0.0154,0.3507,0.9363), -- Right Leg rot 2, 20, 83
		["Left Hip"] = CFrame.new(0.1837,-0.3375,-0.066,0.6714,-0.6596,0.338,0.7008,0.7133,0,-0.2411,0.2369,0.9412), -- Left Leg rot 0, 20, 44
		["Neck"] = CFrame.new(0,0,0,0.9266,-0.3653,-0.0894,0.3755,0.8856,0.2734,-0.0207,-0.2869,0.9577), -- Head rot -16, -5, 22
		["RootJoint"] = CFrame.new(0,0,0,0.9161,0.4009,0,-0.2665,0.609,-0.7471,-0.2995,0.6844,0.6647), -- Torso rot 48, 0, -24
	} },
	{ dt = 0.0947, j = {
		["Right Shoulder"] = CFrame.new(-0.1351,-0.5813,0.1403,0.4069,0.7475,-0.5251,-0.0331,0.5865,0.8092,0.9129,-0.3118,0.2634), -- Right Arm rot -72, -32, -61
		["Left Shoulder"] = CFrame.new(-0.6004,-0.4747,0.0031,-0.6297,0.5517,0.547,-0.3684,-0.8319,0.415,0.684,0.0598,0.7271), -- Left Arm rot -30, 33, -139
		["Right Hip"] = CFrame.new(0.6203,0.6438,-0.0129,0.7459,-0.6659,0.0175,0.666,0.7459,-0.0082,-0.0076,0.0178,0.9998), -- Right Leg rot 0, 1, 42
		["Left Hip"] = CFrame.new(-0.6955,-0.3462,-0.0035,0.3451,-0.9384,0.0179,0.9385,0.3452,0.004,-0.0099,0.0154,0.9998), -- Left Leg rot 0, 1, 70
		["Neck"] = CFrame.new(0,0,0,0.9998,-0.0188,-0.008,0.0199,0.8146,0.5797,-0.0044,-0.5797,0.8148), -- Head rot -35, 0, 1
		["RootJoint"] = CFrame.new(0,0,-0.3795,0.9998,0.0217,-0.0002,-0.0143,0.6529,-0.7573,-0.0163,0.7572,0.653), -- Torso rot 49, 0, -1
	} },
	{ dt = 0.0316, j = {
		["Right Shoulder"] = CFrame.new(-0.1822,-0.5752,0.1196,0.3361,0.7443,-0.5771,-0.0137,0.6166,0.7872,0.9417,-0.2566,0.2174), -- Right Arm rot -75, -35, -66
		["Left Shoulder"] = CFrame.new(-0.3212,-0.5317,-0.0653,-0.5798,0.738,0.3452,-0.6625,-0.6737,0.3276,0.4743,-0.0387,0.8795), -- Left Arm rot -20, 20, -128
		["Right Hip"] = CFrame.new(0.4462,0.47,0,0.8719,-0.4865,-0.0567,0.4865,0.8736,-0.0147,0.0567,-0.0147,0.9983), -- Right Leg rot 1, -3, 29
		["Left Hip"] = CFrame.new(-0.8071,0.0811,-0.0068,0.5213,-0.8534,0,0.8534,0.5213,0,0,0,1), -- Left Leg rot 0, 0, 59
		["Neck"] = CFrame.new(0,0,0,0.9959,0.0793,0.0436,-0.0903,0.8404,0.5344,0.0058,-0.5362,0.8441), -- Head rot -32, 2, -5
		["RootJoint"] = CFrame.new(0,0,-0.4006,0.9968,-0.0801,-0.0003,0.0518,0.6481,-0.7598,0.0611,0.7574,0.6501), -- Torso rot 49, 0, 5
	} },
	{ dt = 0.0632, j = {
		["Right Shoulder"] = CFrame.new(-0.2772,-0.565,0.0738,0.1868,0.7058,-0.6834,0.0174,0.6931,0.7206,0.9822,-0.1465,0.1172), -- Right Arm rot -81, -43, -75
		["Left Shoulder"] = CFrame.new(0.306,-0.5753,-0.222,-0.0836,0.9962,-0.0226,-0.9875,-0.0859,-0.132,-0.1334,0.0112,0.991), -- Left Arm rot 8, -1, -95
		["Right Hip"] = CFrame.new(0.0637,0.0671,0,0.9781,-0.0723,-0.1951,0.0723,0.9974,-0.0071,0.1951,-0.0071,0.9808), -- Right Leg rot 0, -11, 4
		["Left Hip"] = CFrame.new(-0.9578,1.1079,-0.023,0.8806,-0.4739,0,0.4739,0.8806,0,0,0,1), -- Left Leg rot 0, 0, 28
		["Neck"] = CFrame.new(0,0,0,0.9532,0.2765,0.1226,-0.3024,0.8797,0.3671,-0.0064,-0.387,0.9221), -- Head rot -22, 7, -16
		["RootJoint"] = CFrame.new(0,0,-0.4006,0.9631,-0.2693,-0.0002,0.1735,0.6209,-0.7645,0.206,0.7362,0.6447), -- Torso rot 50, 0, 16
	} },
	{ dt = 0.0316, j = {
		["Right Shoulder"] = CFrame.new(-0.3247,-0.5624,0.0421,0.11,0.6638,-0.7397,0.0322,0.7415,0.6702,0.9934,-0.0975,0.0602), -- Right Arm rot -85, -48, -81
		["Left Shoulder"] = CFrame.new(0.4455,-0.5205,-0.2449,0.2897,0.9563,0.0399,-0.9488,0.2925,-0.1194,-0.1259,-0.0032,0.992), -- Left Arm rot 7, 2, -73
		["Right Hip"] = CFrame.new(-0.0387,-0.0711,-0.0139,0.9576,0.1558,-0.2422,-0.1626,0.9867,-0.0082,0.2377,0.0472,0.9702), -- Right Leg rot 0, -14, -9
		["Left Hip"] = CFrame.new(-0.9627,1.1677,-0.072,0.998,-0.0212,-0.0598,0.0175,0.9979,-0.0629,0.061,0.0618,0.9962), -- Left Leg rot 4, -3, 1
		["Neck"] = CFrame.new(0,0,0,0.9382,0.3246,0.1205,-0.3462,0.8842,0.3137,-0.0047,-0.336,0.9418), -- Head rot -18, 7, -19
		["RootJoint"] = CFrame.new(0,0,-0.3163,0.9469,-0.3216,0.0005,0.2101,0.6176,-0.7579,0.2434,0.7177,0.6524), -- Torso rot 49, 0, 19
	} },
	{ dt = 0.0632, j = {
		["Right Shoulder"] = CFrame.new(-0.4199,-0.5599,-0.0303,-0.0469,0.5448,-0.8372,0.0491,0.8384,0.5429,0.9977,-0.0156,-0.0661), -- Right Arm rot -97, -57, -95
		["Left Shoulder"] = CFrame.new(0.5503,-0.3343,-0.2352,0.903,0.4177,0.1005,-0.4279,0.8542,0.2954,0.0376,-0.3098,0.9501), -- Left Arm rot -17, 6, -25
		["Right Hip"] = CFrame.new(-0.1547,-0.2842,-0.0556,0.7533,0.5748,-0.3197,-0.6084,0.7936,-0.0066,0.25,0.1995,0.9475), -- Right Leg rot 0, -19, -37
		["Left Hip"] = CFrame.new(-0.9023,0.8337,-0.2106,0.397,0.8665,-0.3026,-0.9159,0.3954,-0.0694,0.0595,0.3047,0.9506), -- Left Leg rot 4, -18, -65
		["Neck"] = CFrame.new(0,0,0,0.9263,0.3674,0.0836,-0.3764,0.8935,0.2448,0.0152,-0.2582,0.966), -- Head rot -14, 5, -22
		["RootJoint"] = CFrame.new(0,0,-0.0633,0.9228,-0.3852,0.0004,0.2613,0.6253,-0.7353,0.283,0.6787,0.6777), -- Torso rot 47, 0, 23
	} },
	{ dt = 0.0316, j = {
		["Right Shoulder"] = CFrame.new(-0.43,-0.5514,-0.0376,-0.047,0.5358,-0.843,0.0484,0.8442,0.5339,0.9977,-0.0157,-0.0656), -- Right Arm rot -97, -57, -95
		["Left Shoulder"] = CFrame.new(0.5583,-0.2633,-0.2197,0.9884,0.1487,0.032,-0.15,0.9166,0.3706,0.0257,-0.3711,0.9282), -- Left Arm rot -22, 2, -9
		["Right Hip"] = CFrame.new(-0.0372,-0.3389,-0.0556,0.6302,0.7216,-0.2868,-0.751,0.6602,0.0107,0.1971,0.2086,0.9579), -- Right Leg rot -1, -17, -49
		["Left Hip"] = CFrame.new(-0.8427,0.7325,-0.2065,0.2355,0.9255,-0.2967,-0.9714,0.234,-0.0411,0.0314,0.2979,0.9541), -- Left Leg rot 2, -17, -76
		["Neck"] = CFrame.new(0,0,0,0.9451,0.3191,0.0699,-0.3258,0.905,0.2736,0.0241,-0.2814,0.9593), -- Head rot -16, 4, -19
		["RootJoint"] = CFrame.new(0,0,-0.0633,0.9403,-0.3404,0.0003,0.2326,0.6417,-0.7309,0.2486,0.6873,0.6825), -- Torso rot 47, 0, 20
	} },
	{ dt = 0.0632, j = {
		["Right Shoulder"] = CFrame.new(-0.3751,-0.5201,0.0056,0.1099,0.6232,-0.7743,0.0332,0.7763,0.6295,0.9934,-0.0949,0.0646), -- Right Arm rot -84, -51, -80
		["Left Shoulder"] = CFrame.new(0.4853,-0.1658,-0.1674,0.9858,-0.1572,-0.059,0.1673,0.9494,0.2657,0.0142,-0.2718,0.9622), -- Left Arm rot -15, -3, 9
		["Right Hip"] = CFrame.new(0.549,-0.3447,-0.0139,0.4111,0.9088,-0.0719,-0.9106,0.413,0.0134,0.0419,0.06,0.9973), -- Right Leg rot -1, -4, -66
		["Left Hip"] = CFrame.new(-0.6648,0.6615,-0.0516,0.6607,0.7472,-0.0718,-0.7502,0.6606,-0.0285,0.0261,0.0726,0.997), -- Left Leg rot 2, -4, -49
		["Neck"] = CFrame.new(0,0,0,0.9965,0.0795,0.0248,-0.0822,0.8909,0.4467,0.0134,-0.4471,0.8944), -- Head rot -27, 1, -5
		["RootJoint"] = CFrame.new(0,0,-0.3163,0.9962,-0.0867,0.0004,0.059,0.6742,-0.7362,0.0636,0.7334,0.6768), -- Torso rot 47, 0, 5
	} },
	{ dt = 0.0316, j = {
		["Right Shoulder"] = CFrame.new(-0.3377,-0.5158,0.0278,0.1868,0.6522,-0.7346,0.0197,0.7452,0.6666,0.9822,-0.139,0.1264), -- Right Arm rot -79, -47, -74
		["Left Shoulder"] = CFrame.new(0.4124,-0.1192,-0.1341,0.9848,-0.1619,-0.0628,0.1729,0.9488,0.2643,0.0168,-0.2711,0.9624), -- Left Arm rot -15, -4, 9
		["Right Hip"] = CFrame.new(0.7695,-0.1756,-0.0027,0.4043,0.9146,0,-0.9146,0.4043,0,0,0,1), -- Right Leg rot 0, 0, -66
		["Left Hip"] = CFrame.new(-0.5418,0.5707,0,0.8154,0.5785,0.0224,-0.5785,0.8157,-0.0071,-0.0224,-0.0071,0.9997), -- Left Leg rot 0, 1, -35
		["Neck"] = CFrame.new(0,0,0,0.9993,-0.0337,-0.0166,0.0375,0.8742,0.4842,-0.0018,-0.4845,0.8748), -- Head rot -29, -1, 2
		["RootJoint"] = CFrame.new(0,0,-0.4006,0.9995,0.0321,-0.0001,-0.0218,0.6752,-0.7373,-0.0236,0.7369,0.6756), -- Torso rot 48, 0, -2
	} },
	{ dt = 0.0632, j = {
		["Right Shoulder"] = CFrame.new(-0.2233,-0.5524,0.0739,0.3359,0.6701,-0.6619,-0.0119,0.7057,0.7084,0.9418,-0.2301,0.2451), -- Right Arm rot -71, -41, -63
		["Left Shoulder"] = CFrame.new(0.1213,-0.0351,-0.0395,0.9076,0.4022,0.1207,-0.412,0.7975,0.4408,0.0811,-0.4497,0.8895), -- Left Arm rot -26, 7, -24
		["Right Hip"] = CFrame.new(0.9201,0.8512,-0.019,0.8104,0.5858,0,-0.5858,0.8104,0,0,0,1), -- Right Leg rot 0, 0, -36
		["Left Hip"] = CFrame.new(-0.1593,0.1679,0,0.9703,0.1801,0.1613,-0.1801,0.9835,-0.0147,-0.1613,-0.0147,0.9868), -- Left Leg rot 1, 9, -11
		["Neck"] = CFrame.new(0,0,0,0.9657,-0.2382,-0.1032,0.2596,0.8859,0.3845,-0.0002,-0.3981,0.9173), -- Head rot -23, -6, 14
		["RootJoint"] = CFrame.new(0,0,-0.4006,0.9749,0.2226,-0.0003,-0.1515,0.6625,-0.7335,-0.1632,0.7152,0.6796), -- Torso rot 47, 0, -13
	} },
	{ dt = 0.0316, j = {
		["Right Shoulder"] = CFrame.new(-0.1664,-0.5701,0.0971,0.4072,0.6718,-0.6188,-0.0289,0.6867,0.7264,0.9129,-0.2779,0.299), -- Right Arm rot -68, -38, -59
		["Left Shoulder"] = CFrame.new(-0.0485,0.0118,0.0031,0.7283,0.6463,0.2277,-0.6583,0.5676,0.4944,0.1903,-0.51,0.8389), -- Left Arm rot -31, 13, -42
		["Right Hip"] = CFrame.new(0.9779,1.2512,-0.0373,0.9525,0.3043,0.0126,-0.3041,0.9525,-0.0179,-0.0174,0.0132,0.9998), -- Right Leg rot 1, 1, -18
		["Left Hip"] = CFrame.new(0.0097,-0.0178,-0.0035,0.974,-0.0392,0.2232,0.0408,0.9992,-0.0024,-0.2229,0.0115,0.9748), -- Left Leg rot 0, 13, 2
		["Neck"] = CFrame.new(0,0,0,0.9367,-0.3251,-0.1299,0.35,0.8755,0.3332,0.0054,-0.3576,0.9339), -- Head rot -20, -7, 19
		["RootJoint"] = CFrame.new(0,0,-0.3795,0.9522,0.3054,0.0001,-0.2078,0.6479,-0.7328,-0.2239,0.6978,0.6804), -- Torso rot 47, 0, -18
	} },
	{ dt = 0.0947, j = {
		["Right Shoulder"] = CFrame.new(-0.0002,-0.6142,0.1691,0.6077,0.6343,-0.4778,-0.0596,0.6364,0.7691,0.7919,-0.4389,0.4245), -- Right Arm rot -61, -29, -46
		["Left Shoulder"] = CFrame.new(-0.9217,0.224,0.0589,-0.3907,0.7294,0.5616,-0.3914,-0.6838,0.6158,0.8332,0.0208,0.5526), -- Left Arm rot -48, 34, -118
		["Right Hip"] = CFrame.new(0.8871,0.7502,-0.2453,0.1173,-0.9294,0.3501,0.993,0.1153,-0.0268,-0.0154,0.3507,0.9363), -- Right Leg rot 2, 20, 83
		["Left Hip"] = CFrame.new(0.1837,-0.3375,-0.066,0.6714,-0.6596,0.338,0.7008,0.7133,0,-0.2411,0.2369,0.9412), -- Left Leg rot 0, 20, 44
		["Neck"] = CFrame.new(0,0,0,0.9266,-0.3653,-0.0894,0.3755,0.8856,0.2734,-0.0207,-0.2869,0.9577), -- Head rot -16, -5, 22
		["RootJoint"] = CFrame.new(0,0,0,0.9161,0.4009,0,-0.2665,0.609,-0.7471,-0.2995,0.6844,0.6647), -- Torso rot 48, 0, -24
	} },
}
end,
fx = function()
return {
			-- [1] SFX  "Water"  (starts at 0.17s)
			{ t = 0.173184, kind = "sfx", name = "Water", dur = 0.531565, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [2] SFX  "Water"  (starts at 0.77s)
			{ t = 0.773722, kind = "sfx", name = "Water", dur = 0.531565, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [3] SFX  "Water"  (starts at 1.02s)
			{ t = 1.01528, kind = "sfx", name = "Water", dur = 0.590627, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [4] SFX  "Water"  (starts at 4.44s)
			{ t = 4.44344, kind = "sfx", name = "Water", dur = 0.590627, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [5] SFX  "Water"  (starts at 4.79s)
			{ t = 4.79397, kind = "sfx", name = "Water", dur = 0.531565, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [6] SFX  "Water"  (starts at 5.06s)
			{ t = 5.05671, kind = "sfx", name = "Water", dur = 0.590627, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [7] SFX  "Water"  (starts at 5.34s)
			{ t = 5.34479, kind = "sfx", name = "Water", dur = 0.531565, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [8] SFX  "Water"  (starts at 5.66s)
			{ t = 5.65628, kind = "sfx", name = "Water", dur = 0.590627, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [9] SFX  "Water"  (starts at 5.94s)
			{ t = 5.94399, kind = "sfx", name = "Water", dur = 0.531565, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [10] SFX  "Water"  (starts at 6.36s)
			{ t = 6.3608, kind = "sfx", name = "Water", dur = 0.590627, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

}
end,
}
data[7] = { length = 0.3333,
frames = function()
return {
	{ dt = 0, j = {
		["Right Shoulder"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Right Arm rot 0, 0, 0
		["Left Shoulder"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Left Arm rot 0, 0, 0
		["Neck"] = CFrame.new(0,0,0,0.9936,0.1115,-0.0185,-0.1118,0.9936,-0.0158,0.0166,0.0178,0.9997), -- Head rot 1, -1, -6
		["RootJoint"] = CFrame.new(0,0.1913,-0.0409,0.9983,-0.0544,-0.0187,0.0526,0.9952,-0.0829,0.0231,0.0818,0.9964), -- Torso rot 5, -1, 3
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
	} },
	{ dt = 0.0303, j = {
		["Right Shoulder"] = CFrame.new(0.1604,-0.0464,-0.1784,0.7119,-0.4371,0.5497,0.3095,0.8978,0.3132,-0.6304,-0.0528,0.7745), -- Right Arm rot -22, 33, 32
		["Left Shoulder"] = CFrame.new(0.1601,-0.0881,0.0073,0.9946,0.0985,-0.0313,-0.0869,0.961,0.2627,0.056,-0.2585,0.9644), -- Left Arm rot -15, -2, -6
		["Neck"] = CFrame.new(0,0,0,0.9842,0.1748,-0.0299,-0.1755,0.9842,-0.024,0.0252,0.0288,0.9993), -- Head rot 1, -2, -10
		["RootJoint"] = CFrame.new(0,0.3008,-0.0497,0.9917,-0.1269,-0.0191,0.1243,0.987,-0.1018,0.0318,0.0986,0.9946), -- Torso rot 6, -1, 7
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
	} },
	{ dt = 0.0303, j = {
		["Right Shoulder"] = CFrame.new(0.3209,-0.0929,-0.3568,0.0249,-0.7327,0.6801,0.3009,0.6543,0.6938,-0.9533,0.1873,0.2368), -- Right Arm rot -71, 43, 88
		["Left Shoulder"] = CFrame.new(0.3202,-0.1762,0.0146,0.979,0.2007,-0.0355,-0.1552,0.847,0.5084,0.1321,-0.4922,0.8604), -- Left Arm rot -31, -2, -12
		["Neck"] = CFrame.new(0,0,0,0.944,0.325,-0.0566,-0.3273,0.9441,-0.0392,0.0407,0.0555,0.9976), -- Head rot 2, -3, -19
		["RootJoint"] = CFrame.new(0,0.4676,-0.0483,0.9422,-0.3351,-0.0059,0.3326,0.9372,-0.1048,0.0407,0.0968,0.9945), -- Torso rot 6, 0, 20
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
	} },
	{ dt = 0.0303, j = {
		["Right Shoulder"] = CFrame.new(0.4813,-0.1393,-0.5352,-0.415,-0.7589,0.5019,0.3201,0.3946,0.8613,-0.8516,0.5181,0.0791), -- Right Arm rot -85, 30, 119
		["Left Shoulder"] = CFrame.new(0.4803,-0.2642,0.0218,0.9543,0.2985,-0.0121,-0.1995,0.6672,0.7176,0.2223,-0.6825,0.6963), -- Left Arm rot -46, -1, -17
		["Neck"] = CFrame.new(0,0,0,0.8333,0.5458,-0.0875,-0.5509,0.833,-0.0512,0.045,0.0909,0.9948), -- Head rot 3, -5, -33
		["RootJoint"] = CFrame.new(0,0.6088,-0.0323,0.8221,-0.5691,0.0127,0.5673,0.8173,-0.1011,0.0471,0.0904,0.9948), -- Torso rot 6, 1, 35
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
	} },
	{ dt = 0.0303, j = {
		["Right Shoulder"] = CFrame.new(0.6417,-0.1858,-0.7136,-0.73,-0.6159,0.2962,0.2925,0.1102,0.9499,-0.6177,0.7801,0.0997), -- Right Arm rot -84, 17, 140
		["Left Shoulder"] = CFrame.new(0.5523,-0.2819,-0.0219,0.9879,0.1548,0,-0.0986,0.6296,0.7707,0.1193,-0.7614,0.6372), -- Left Arm rot -50, 0, -9
		["Neck"] = CFrame.new(0,0,0,0.6691,0.7352,-0.1085,-0.7425,0.6675,-0.0563,0.031,0.1183,0.9925), -- Head rot 3, -6, -48
		["RootJoint"] = CFrame.new(0,0.6902,0.0118,0.6642,-0.7471,0.0251,0.7455,0.6596,-0.0955,0.0548,0.0821,0.9951), -- Torso rot 5, 1, 48
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
	} },
	{ dt = 0.0303, j = {
		["Right Shoulder"] = CFrame.new(0.8017,-0.2277,-0.8795,-0.9309,-0.3513,0.1001,0.1583,-0.1411,0.9773,-0.3292,0.9256,0.1869), -- Right Arm rot -79, 6, 159
		["Left Shoulder"] = CFrame.new(0.5866,-0.2694,-0.0875,0.9953,-0.0963,0,0.0614,0.6343,0.7707,-0.0742,-0.7671,0.6372), -- Left Arm rot -50, 0, 6
		["Neck"] = CFrame.new(0,0,0,0.548,0.8335,-0.0709,-0.8364,0.5454,-0.0544,-0.0067,0.0891,0.996), -- Head rot 3, -4, -57
		["RootJoint"] = CFrame.new(0,0.6001,0.1086,0.5196,-0.854,-0.0251,0.846,0.5184,-0.1249,0.1197,0.0437,0.9919), -- Torso rot 7, -1, 59
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
	} },
	{ dt = 0.0303, j = {
		["Right Shoulder"] = CFrame.new(0.9527,-0.1851,-0.8087,-0.9454,-0.3246,0.028,0.0751,-0.1335,0.9882,-0.3171,0.9364,0.1506), -- Right Arm rot -81, 2, 161
		["Left Shoulder"] = CFrame.new(0.6209,-0.2569,-0.1532,0.9399,-0.3414,0,0.2175,0.5989,0.7707,-0.2631,-0.7244,0.6372), -- Left Arm rot -50, 0, 20
		["Neck"] = CFrame.new(0,0,0,0.7997,0.5998,0.0258,-0.5988,0.8,-0.0382,-0.0435,0.0152,0.9989), -- Head rot 2, 1, -37
		["RootJoint"] = CFrame.new(0,0.1445,0.2019,0.7128,-0.6818,-0.1646,0.6525,0.7307,-0.2008,0.2572,0.0357,0.9657), -- Torso rot 12, -9, 44
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
	} },
	{ dt = 0.0303, j = {
		["Right Shoulder"] = CFrame.new(1.6101,0.0391,-0.7936,-0.8272,-0.54,-0.1552,-0.1145,-0.1083,0.9875,-0.5501,0.8347,0.0278), -- Right Arm rot -88, -9, 147
		["Left Shoulder"] = CFrame.new(0.5234,-0.3121,-0.1535,0.9928,-0.1199,0,0.0764,0.6326,0.7707,-0.0924,-0.7651,0.6372), -- Left Arm rot -50, 0, 7
		["Neck"] = CFrame.new(0,0,0,0.9627,-0.2669,0.0452,0.2688,0.9623,-0.042,-0.0323,0.0526,0.9981), -- Head rot 2, 3, 15
		["RootJoint"] = CFrame.new(0,-0.3733,0.1183,0.9705,0.1939,-0.1435,-0.228,0.9316,-0.283,0.0788,0.3074,0.9483), -- Torso rot 17, -8, -11
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
	} },
	{ dt = 0.0303, j = {
		["Right Shoulder"] = CFrame.new(0.9374,-0.0659,-0.4352,0.1139,-0.9875,-0.1092,0.1596,-0.0903,0.9831,-0.9806,-0.1294,0.1473), -- Right Arm rot -81, -6, 83
		["Left Shoulder"] = CFrame.new(0.2817,-0.423,-0.0727,0.8399,0.5423,0.0212,-0.3574,0.5233,0.7736,0.4084,-0.6573,0.6333), -- Left Arm rot -51, 1, -33
		["Neck"] = CFrame.new(0,0,0,0.6895,-0.7237,0.0295,0.7243,0.6888,-0.0304,0.0017,0.0424,0.9991), -- Head rot 2, 2, 46
		["RootJoint"] = CFrame.new(0,-0.4671,-0.0817,0.6863,0.7063,-0.1735,-0.7204,0.6274,-0.2955,-0.0999,0.3278,0.9394), -- Torso rot 17, -10, -46
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
	} },
	{ dt = 0.0303, j = {
		["Right Shoulder"] = CFrame.new(-0.104,-0.2772,-0.0014,0.938,-0.278,-0.207,0.2812,0.2611,0.9235,-0.2027,-0.9244,0.3231), -- Right Arm rot -71, -12, 17
		["Left Shoulder"] = CFrame.new(0.1649,-0.4267,-0.0315,0.7791,0.62,0.0927,-0.4455,0.4435,0.7777,0.4411,-0.6472,0.6217), -- Left Arm rot -51, 5, -39
		["Neck"] = CFrame.new(0,0,0,0.5325,-0.8457,-0.0352,0.8461,0.533,-0.0049,0.0229,-0.0272,0.9994), -- Head rot 0, -2, 58
		["RootJoint"] = CFrame.new(0,-0.1298,-0.1918,0.5258,0.8229,-0.2151,-0.8469,0.4831,-0.222,-0.0788,0.2989,0.951), -- Torso rot 13, -12, -57
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
	} },
	{ dt = 0.0303, j = {
		["Right Shoulder"] = CFrame.new(-0.4685,-0.3511,0.1504,0.9321,0.2523,-0.26,0.1446,0.3991,0.9055,0.3322,-0.8815,0.3355), -- Right Arm rot -70, -15, -15
		["Left Shoulder"] = CFrame.new(0.0482,-0.4304,0.0097,0.7074,0.6874,0.1645,-0.5251,0.3554,0.7733,0.4731,-0.6334,0.6124), -- Left Arm rot -52, 9, -44
		["Neck"] = CFrame.new(0,0,0,0.4966,-0.868,-0.0088,0.868,0.4966,-0.0017,0.0059,-0.0068,1), -- Head rot 0, -1, 60
		["RootJoint"] = CFrame.new(0,0.0122,-0.1589,0.4684,0.8629,-0.1899,-0.8785,0.432,-0.2039,-0.0939,0.2623,0.9604), -- Torso rot 12, -11, -62
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
	} },
	{ dt = 0.0303, j = {
		["Right Shoulder"] = CFrame.new(-0.4685,-0.3511,0.1504,0.8639,0.4481,-0.2297,0.032,0.4065,0.9131,0.5026,-0.7962,0.3369), -- Right Arm rot -70, -13, -27
		["Left Shoulder"] = CFrame.new(-0.0686,-0.4341,0.0509,0.6259,0.7435,0.2355,-0.5952,0.2603,0.7602,0.5039,-0.616,0.6055), -- Left Arm rot -51, 14, -50
		["Neck"] = CFrame.new(0,0,0,0.4814,-0.8762,0.0211,0.8765,0.4812,-0.014,0.0022,0.0252,0.9997), -- Head rot 1, 1, 61
		["RootJoint"] = CFrame.new(0,0.0552,-0.1024,0.43,0.8889,-0.1581,-0.8947,0.396,-0.2068,-0.1212,0.2304,0.9655), -- Torso rot 12, -9, -64
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
	} },
}
end,
fx = function()
return {
			-- [1] VFX Trail "Trail"  (starts at 0.01s)
			{ t = 0.00926985, kind = "vfx", class = "Trail", name = "Trail", enabled = true, dur = 0.1, tp = 0,
				mount = { part = nil, cf = CFrame.new(4.5404,-0.1785,0.7097,0.1846,0.9429,-0.2772,0.98,-0.1553,0.1243,0.0741,-0.2946,-0.9527) },
				att0 = { part = nil, cf = CFrame.new(6.6674,-0.5408,-0.0874,0.1846,0.2799,0.9421,0.981,-0.1102,-0.1594,0.0592,0.9537,-0.2949) },
				path = { {0, CFrame.new(4.5404,-0.1785,0.7097,0.1846,0.9429,-0.2772,0.98,-0.1553,0.1243,0.0741,-0.2946,-0.9527)}, {0.0559726, CFrame.new(-1.7413,2.2222,0.2191,-0.219,0.0734,0.973,0.8011,0.5828,0.1363,-0.557,0.8093,-0.1864)}, {0.111926, CFrame.new(-0.2764,2.5818,-1.439,0.1701,0.3588,0.9178,0.8563,0.4071,-0.3179,-0.4876,0.84,-0.238)} },
				props = {
					{"Texture", "rbxassetid://13038979084"},
					{"TextureLength", 1},
					{"TextureMode", Enum.TextureMode.Stretch},
					{"Color", ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.new(0.654902,0.490196,0.796079)),ColorSequenceKeypoint.new(1,Color3.new(0.654902,0.490196,0.796079))})},
					{"Transparency", NumberSequence.new({NumberSequenceKeypoint.new(0,0,0),NumberSequenceKeypoint.new(1,1,0)})},
					{"LightEmission", 0},
					{"LightInfluence", 0},
					{"Lifetime", 0.08},
					{"MinLength", 0.1},
					{"MaxLength", 0},
					{"WidthScale", NumberSequence.new({NumberSequenceKeypoint.new(0,1,0),NumberSequenceKeypoint.new(1,1,0)})},
					{"FaceCamera", false},
				} },

			-- [2] SFX  "Swing1"  (starts at 0.14s)
			{ t = 0.139386, kind = "sfx", name = "Swing1", dur = 0.812698, pos = true, tp = 0.1375,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://94221495279664"},
					{"Volume", 1},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [3] VFX Trail "Trail"  (starts at 0.17s)
			{ t = 0.165337, kind = "vfx", class = "Trail", name = "Trail", enabled = true, dur = 0.433507, tp = 0,
				mount = { part = nil, cf = CFrame.new(-0.3644,2.5817,2.1734,0.0889,0.4901,0.8671,0.8563,0.4071,-0.3179,-0.5088,0.7708,-0.3834) },
				att0 = { part = nil, cf = CFrame.new(0.8675,3.4584,3.9068,0.1034,-0.8657,0.4897,0.8534,0.3302,0.4034,-0.511,0.3762,0.7729) },
				path = { {0, CFrame.new(-0.3644,2.5817,2.1734,0.0889,0.4901,0.8671,0.8563,0.4071,-0.3179,-0.5088,0.7708,-0.3834)}, {0.0675965, CFrame.new(-2.233,2.0983,-0.0478,-0.1901,-0.1715,0.9667,0.745,0.6161,0.2558,-0.6394,0.7688,0.0107)}, {0.142765, CFrame.new(-0.3013,2.6226,-1.2727,0.1908,0.3528,0.9161,0.8474,0.4118,-0.3351,-0.4954,0.8402,-0.2204)}, {0.201097, CFrame.new(1.6002,0.4916,-8.4708,0.527,-0.531,-0.6635,0.8475,0.2707,0.4565,-0.0628,-0.803,0.5927)}, {0.275894, CFrame.new(3.5814,0.2773,-1.6645,0.0068,0.9771,0.2125,0.9782,-0.0505,0.2013,0.2074,0.2065,-0.9562)}, {0.430894, CFrame.new(4.5327,0.003,-3.8473,0.0296,0.9797,0.1985,0.9517,-0.0883,0.294,0.3055,0.1802,-0.935)}, {0.488381, CFrame.new(5.3373,-0.207,-5.3512,0.155,0.969,0.1926,0.9669,-0.1888,0.1717,0.2027,0.1597,-0.9661)} },
				props = {
					{"Texture", "rbxassetid://13038979084"},
					{"TextureLength", 1},
					{"TextureMode", Enum.TextureMode.Stretch},
					{"Color", ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.new(0.654902,0.490196,0.796079)),ColorSequenceKeypoint.new(1,Color3.new(0.654902,0.490196,0.796079))})},
					{"Transparency", NumberSequence.new({NumberSequenceKeypoint.new(0,0,0),NumberSequenceKeypoint.new(1,1,0)})},
					{"LightEmission", 0},
					{"LightInfluence", 0},
					{"Lifetime", 0.08},
					{"MinLength", 0.1},
					{"MaxLength", 0},
					{"WidthScale", NumberSequence.new({NumberSequenceKeypoint.new(0,1,0),NumberSequenceKeypoint.new(1,1,0)})},
					{"FaceCamera", false},
				} },

			-- [4] SFX  "Water"  (starts at 0.19s)
			{ t = 0.18585, kind = "sfx", name = "Water", dur = 3, tp = 0.0625,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [5] SFX  "Water"  (starts at 0.19s)
			{ t = 0.186166, kind = "sfx", name = "Water", dur = 0.590627, pos = true, tp = 0.0625,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [6] SFX  "Water"  (starts at 0.23s)
			{ t = 0.226756, kind = "sfx", name = "Water", dur = 3, tp = 0.25,
				props = {
					{"SoundId", "rbxassetid://5761648082"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [7] SFX  "Water"  (starts at 0.23s)
			{ t = 0.227157, kind = "sfx", name = "Water", dur = 0.623482, pos = true, tp = 0.25,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5761648082"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [8] SFX  "Water"  (starts at 0.36s)
			{ t = 0.360152, kind = "sfx", name = "Water", dur = 3, tp = 0.2375,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [9] SFX  "Water"  (starts at 0.36s)
			{ t = 0.360449, kind = "sfx", name = "Water", dur = 0.531565, pos = true, tp = 0.2375,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [10] SFX  "Swing2"  (starts at 0.65s)
			{ t = 0.650437, kind = "sfx", name = "Swing2", dur = 0.580499, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://111701118737902"},
					{"Volume", 1},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [11] SFX  "Water"  (starts at 0.86s)
			{ t = 0.855578, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [12] SFX  "Water"  (starts at 0.86s)
			{ t = 0.855775, kind = "sfx", name = "Water", dur = 0.590627, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [13] VFX Trail "Trail"  (starts at 0.93s)
			{ t = 0.932623, kind = "vfx", class = "Trail", name = "Trail", enabled = true, dur = 0.352073,
				mount = { part = nil, cf = CFrame.new(4.3208,0.2072,1.5296,0.1,0.989,-0.1092,0.9903,-0.1095,-0.0853,-0.0963,-0.0996,-0.9904) },
				att0 = { part = nil, cf = CFrame.new(6.5764,-0.0764,1.1793,0.1026,0.1107,0.9885,0.9885,0.0995,-0.1137,-0.1109,0.9889,-0.0992) },
				path = { {0, CFrame.new(4.3208,0.2072,1.5296,0.1,0.989,-0.1092,0.9903,-0.1095,-0.0853,-0.0963,-0.0996,-0.9904)}, {0.0533473, CFrame.new(1.2485,3.2838,2.1425,-0.9386,0.3309,-0.098,0.3027,0.9257,0.2267,0.1657,0.1831,-0.969)}, {0.121102, CFrame.new(-2.0863,1.8775,1.5116,-0.5241,-0.8235,-0.2171,-0.8517,0.5075,0.131,0.0023,0.2535,-0.9673)}, {0.183417, CFrame.new(-0.0951,0.8683,0.7801,0.1394,-0.6582,-0.7398,-0.9902,-0.0907,-0.106,0.0027,0.7474,-0.6644)}, {0.261869, CFrame.new(0.3865,-1.7818,-9.0025,0.4363,0.6557,0.6162,-0.7897,-0.0492,0.6116,0.4314,-0.7534,0.4963)}, {0.350009, CFrame.new(-2.403,-2.1464,-9.4497,0.5293,-0.0705,0.8455,-0.7986,-0.3778,0.4685,0.2864,-0.9232,-0.2563)}, {0.413257, CFrame.new(-4.0419,1.3045,-9.2169,-0.1291,-0.5076,0.8519,-0.6119,0.7168,0.3344,-0.7803,-0.4781,-0.4031)} },
				props = {
					{"Texture", "rbxassetid://13038979084"},
					{"TextureLength", 1},
					{"TextureMode", Enum.TextureMode.Stretch},
					{"Color", ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.new(0.654902,0.490196,0.796079)),ColorSequenceKeypoint.new(1,Color3.new(0.654902,0.490196,0.796079))})},
					{"Transparency", NumberSequence.new({NumberSequenceKeypoint.new(0,0,0),NumberSequenceKeypoint.new(1,1,0)})},
					{"LightEmission", 0},
					{"LightInfluence", 0},
					{"Lifetime", 0.08},
					{"MinLength", 0.1},
					{"MaxLength", 0},
					{"WidthScale", NumberSequence.new({NumberSequenceKeypoint.new(0,1,0),NumberSequenceKeypoint.new(1,1,0)})},
					{"FaceCamera", false},
				} },

			-- [14] SFX  "Swing3"  (starts at 0.99s)
			{ t = 0.985026, kind = "sfx", name = "Swing3", dur = 0.534059, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://121592312107730"},
					{"Volume", 1},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [15] SFX  "Water"  (starts at 1.07s)
			{ t = 1.07495, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5761648082"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [16] SFX  "Water"  (starts at 1.08s)
			{ t = 1.07526, kind = "sfx", name = "Water", dur = 0.561134, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5761648082"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [17] SFX  "Water"  (starts at 1.28s)
			{ t = 1.2761, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [18] SFX  "Water"  (starts at 1.28s)
			{ t = 1.27635, kind = "sfx", name = "Water", dur = 0.590627, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [19] VFX Trail "Trail"  (starts at 1.32s)
			{ t = 1.32024, kind = "vfx", class = "Trail", name = "Trail", enabled = true, dur = 0.339799,
				mount = { part = nil, cf = CFrame.new(-2.3121,-2.1464,-3.2792,0.526,-0.0599,0.8484,-0.7986,-0.3778,0.4685,0.2924,-0.924,-0.2466) },
				att0 = { part = nil, cf = CFrame.new(-2.3552,-2.9383,-5.4384,0.5379,-0.8407,-0.0621,-0.7934,-0.4799,-0.3744,0.285,0.2507,-0.9252) },
				path = { {0, CFrame.new(-2.3121,-2.1464,-3.2792,0.526,-0.0599,0.8484,-0.7986,-0.3778,0.4685,0.2924,-0.924,-0.2466)}, {0.0827265, CFrame.new(-3.3546,1.8543,-1.3185,-0.6303,-0.3575,0.6891,-0.0839,0.9138,0.3974,-0.7718,0.1926,-0.606)}, {0.147378, CFrame.new(-3.5803,0.4762,-1.9653,-0.6826,-0.5386,0.4939,0.0138,0.6663,0.7456,-0.7306,0.5158,-0.4474)}, {0.202457, CFrame.new(-0.0789,0.3731,-8.2745,-0.5075,-0.6523,-0.563,0.86,-0.4237,-0.2845,-0.053,-0.6285,0.776)}, {0.279303, CFrame.new(2.7637,2.056,-2.1926,-0.2764,0.9576,0.082,0.9415,0.2869,-0.1768,-0.1928,0.0283,-0.9808)}, {0.33887, CFrame.new(3.0911,1.9549,-3.7534,-0.3048,0.951,-0.0519,0.9515,0.3017,-0.0595,-0.041,-0.0675,-0.9969)}, {0.400558, CFrame.new(2.8072,1.9006,-4.9335,-0.2209,0.9753,-0.0064,0.9588,0.2159,-0.1848,-0.1788,-0.0469,-0.9828)} },
				props = {
					{"Texture", "rbxassetid://13038979084"},
					{"TextureLength", 1},
					{"TextureMode", Enum.TextureMode.Stretch},
					{"Color", ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.new(0.654902,0.490196,0.796079)),ColorSequenceKeypoint.new(1,Color3.new(0.654902,0.490196,0.796079))})},
					{"Transparency", NumberSequence.new({NumberSequenceKeypoint.new(0,0,0),NumberSequenceKeypoint.new(1,1,0)})},
					{"LightEmission", 0},
					{"LightInfluence", 0},
					{"Lifetime", 0.08},
					{"MinLength", 0.1},
					{"MaxLength", 0},
					{"WidthScale", NumberSequence.new({NumberSequenceKeypoint.new(0,1,0),NumberSequenceKeypoint.new(1,1,0)})},
					{"FaceCamera", false},
				} },

			-- [20] SFX  "Swing4"  (starts at 1.41s)
			{ t = 1.40666, kind = "sfx", name = "Swing4", dur = 1.06812, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://117243892822517"},
					{"Volume", 1},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [21] SFX  "Water"  (starts at 1.46s)
			{ t = 1.46113, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [22] SFX  "Water"  (starts at 1.46s)
			{ t = 1.4613, kind = "sfx", name = "Water", dur = 0.531565, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [23] VFX Trail "Trail"  (starts at 1.69s)
			{ t = 1.69022, kind = "vfx", class = "Trail", name = "Trail", enabled = true, dur = 0.424557,
				mount = { part = nil, cf = CFrame.new(3.1826,1.9549,3.2874,-0.3022,0.9532,0.0007,0.9515,0.3017,-0.0595,-0.057,-0.0173,-0.9982) },
				att0 = { part = nil, cf = CFrame.new(5.3785,2.6199,3.1242,-0.2982,-0.0049,0.9545,0.9518,0.0732,0.2977,-0.0713,0.9973,-0.0171) },
				path = { {0, CFrame.new(3.1826,1.9549,3.2874,-0.3022,0.9532,0.0007,0.9515,0.3017,-0.0595,-0.057,-0.0173,-0.9982)}, {0.05304, CFrame.new(2.8528,1.7633,1.8624,-0.145,0.9894,0.0051,0.9624,0.1422,-0.2315,-0.2298,-0.0286,-0.9728)}, {0.109005, CFrame.new(2.901,0.8624,-0.3426,0.0812,0.8287,-0.5538,0.9847,-0.1527,-0.0843,-0.1544,-0.5384,-0.8284)}, {0.165434, CFrame.new(2.6612,0.8595,-2.569,0.116,0.4944,-0.8614,0.9895,-0.1328,0.0571,-0.0862,-0.859,-0.5046)}, {0.228612, CFrame.new(2.1909,0.678,-3.9359,0.2326,0.1997,-0.9518,0.9668,-0.1535,0.2041,-0.1054,-0.9678,-0.2288)}, {0.289793, CFrame.new(2.0305,0.7124,-4.3324,0.2017,0.1033,-0.974,0.9726,-0.1383,0.1867,-0.1154,-0.985,-0.1284)}, {0.360011, CFrame.new(1.8465,0.7643,-4.73,0.1667,0.0149,-0.9859,0.9776,-0.133,0.1633,-0.1287,-0.991,-0.0367)}, {0.4227, CFrame.new(2.4546,1.1622,-8.0316,0.6068,0.1294,-0.7842,0.745,0.2511,0.6179,0.2769,-0.9593,0.056)}, {0.492354, CFrame.new(0.6543,0.2634,-9.9359,0.9607,-0.0079,-0.2774,0.2769,-0.0397,0.9601,-0.0186,-0.9992,-0.036)} },
				props = {
					{"Texture", "rbxassetid://13038979084"},
					{"TextureLength", 1},
					{"TextureMode", Enum.TextureMode.Stretch},
					{"Color", ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.new(0.654902,0.490196,0.796079)),ColorSequenceKeypoint.new(1,Color3.new(0.654902,0.490196,0.796079))})},
					{"Transparency", NumberSequence.new({NumberSequenceKeypoint.new(0,0,0),NumberSequenceKeypoint.new(1,1,0)})},
					{"LightEmission", 0},
					{"LightInfluence", 0},
					{"Lifetime", 0.08},
					{"MinLength", 0.1},
					{"MaxLength", 0},
					{"WidthScale", NumberSequence.new({NumberSequenceKeypoint.new(0,1,0),NumberSequenceKeypoint.new(1,1,0)})},
					{"FaceCamera", false},
				} },

			-- [24] SFX  "Water"  (starts at 1.74s) water is just jjs footsteps, thats the actual vfx name for jjs footsteps
			{ t = 1.74421, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5761648082"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [25] SFX  "Water"  (starts at 1.74s)
			{ t = 1.74441, kind = "sfx", name = "Water", dur = 0.561134, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5761648082"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [26] SFX  "Water"  (starts at 2.01s)
			{ t = 2.00557, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [27] SFX  "Water"  (starts at 2.01s)
			{ t = 2.00585, kind = "sfx", name = "Water", dur = 0.590627, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [28] SFX  "Water"  (starts at 2.91s)
			{ t = 2.90918, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [29] SFX  "Water"  (starts at 2.91s)
			{ t = 2.90943, kind = "sfx", name = "Water", dur = 0.590627, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [30] SFX  "Water"  (starts at 3.21s)
			{ t = 3.21065, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [31] SFX  "Water"  (starts at 3.21s)
			{ t = 3.21128, kind = "sfx", name = "Water", dur = 0.531565, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [32] SFX  "Swing1"  (starts at 3.21s)
			{ t = 3.21248, kind = "sfx", name = "Swing1", dur = 0.812698, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://94221495279664"},
					{"Volume", 1},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [33] SFX  "Water"  (starts at 3.49s)
			{ t = 3.49265, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [34] SFX  "Water"  (starts at 3.49s)
			{ t = 3.49282, kind = "sfx", name = "Water", dur = 0.590627, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [35] SFX  "Water"  (starts at 3.81s)
			{ t = 3.81349, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [36] SFX  "Water"  (starts at 3.81s)
			{ t = 3.81403, kind = "sfx", name = "Water", dur = 0.531565, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [37] SFX  "Water"  (starts at 4.11s)
			{ t = 4.11326, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [38] SFX  "Water"  (starts at 4.11s)
			{ t = 4.11338, kind = "sfx", name = "Water", dur = 0.590627, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [39] SFX  "Swing2"  (starts at 4.22s)
			{ t = 4.22079, kind = "sfx", name = "Swing2", dur = 0.580499, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://111701118737902"},
					{"Volume", 1},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [40] SFX  "Water"  (starts at 4.48s)
			{ t = 4.48079, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [41] SFX  "Water"  (starts at 4.48s)
			{ t = 4.48132, kind = "sfx", name = "Water", dur = 0.531565, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [42] SFX  "Water"  (starts at 4.77s)
			{ t = 4.7678, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [43] SFX  "Water"  (starts at 4.77s)
			{ t = 4.76795, kind = "sfx", name = "Water", dur = 0.590627, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [44] SFX  "Swing3"  (starts at 4.86s)
			{ t = 4.8606, kind = "sfx", name = "Swing3", dur = 0.534059, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://121592312107730"},
					{"Volume", 1},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [45] SFX  "Water"  (starts at 5.07s)
			{ t = 5.06647, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [46] SFX  "Water"  (starts at 5.07s)
			{ t = 5.06667, kind = "sfx", name = "Water", dur = 0.531565, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [47] SFX  "Water"  (starts at 5.36s)
			{ t = 5.36359, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [48] SFX  "Water"  (starts at 5.36s)
			{ t = 5.36377, kind = "sfx", name = "Water", dur = 0.590627, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [49] SFX  "Swing4"  (starts at 5.61s)
			{ t = 5.6138, kind = "sfx", name = "Swing4", dur = 1.06812, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://117243892822517"},
					{"Volume", 1},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [50] SFX  "Water"  (starts at 5.67s)
			{ t = 5.66727, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [51] SFX  "Water"  (starts at 5.67s)
			{ t = 5.66745, kind = "sfx", name = "Water", dur = 0.531565, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [52] SFX  "Water"  (starts at 5.97s)
			{ t = 5.96679, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [53] SFX  "Water"  (starts at 5.97s)
			{ t = 5.96693, kind = "sfx", name = "Water", dur = 0.590627, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [54] SFX  "Water"  (starts at 6.28s)
			{ t = 6.28086, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [55] SFX  "Water"  (starts at 6.28s)
			{ t = 6.28099, kind = "sfx", name = "Water", dur = 0.531565, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [56] VFX Trail "Trail"  (starts at 6.38s)
			{ t = 6.38134, kind = "vfx", class = "Trail", name = "Trail", enabled = true, dur = 0.34018,
				mount = { part = nil, cf = CFrame.new(4.6323,-0.5899,0.6612,0.2521,0.9088,-0.3325,0.9182,-0.3331,-0.2142,-0.3054,-0.2513,-0.9184) },
				att0 = { part = nil, cf = CFrame.new(6.6725,-1.4015,-0.0241,0.2511,0.3362,0.9077,0.9137,0.2273,-0.337,-0.3196,0.9139,-0.2501) },
				path = { {0, CFrame.new(4.6323,-0.5899,0.6612,0.2521,0.9088,-0.3325,0.9182,-0.3331,-0.2142,-0.3054,-0.2513,-0.9184)}, {0.0613391, CFrame.new(3.3055,-2.5387,-2.7812,0.8421,0.4235,-0.334,0.5346,-0.5731,0.6211,0.0716,-0.7016,-0.709)}, {0.119477, CFrame.new(-3.1674,1.2197,-2.7916,0.0086,-0.7463,0.6656,0.5464,0.5609,0.6219,-0.8375,0.3583,0.4126)}, {0.189942, CFrame.new(-0.0733,2.5152,-1.0447,-0.0782,0.5924,0.8018,0.8654,0.4396,-0.2404,-0.4949,0.6751,-0.5471)}, {0.252082, CFrame.new(-1.9205,1.0185,-8.0393,0.2919,-0.9377,0.1882,0.9156,0.3309,0.2284,-0.2765,0.1057,0.9552)}, {0.337814, CFrame.new(3.7602,0.2991,-3.6782,0.0592,0.98,-0.1897,0.9735,-0.0147,0.2281,0.2208,-0.1982,-0.955)}, {0.398243, CFrame.new(3.2809,0.3592,-4.0551,0.0337,0.9924,0.1184,0.9823,-0.0548,0.1794,0.1845,0.1103,-0.9766)} },
				props = {
					{"Texture", "rbxassetid://13038979084"},
					{"TextureLength", 1},
					{"TextureMode", Enum.TextureMode.Stretch},
					{"Color", ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.new(0.654902,0.490196,0.796079)),ColorSequenceKeypoint.new(1,Color3.new(0.654902,0.490196,0.796079))})},
					{"Transparency", NumberSequence.new({NumberSequenceKeypoint.new(0,0,0),NumberSequenceKeypoint.new(1,1,0)})},
					{"LightEmission", 0},
					{"LightInfluence", 0},
					{"Lifetime", 0.08},
					{"MinLength", 0.1},
					{"MaxLength", 0},
					{"WidthScale", NumberSequence.new({NumberSequenceKeypoint.new(0,1,0),NumberSequenceKeypoint.new(1,1,0)})},
					{"FaceCamera", false},
				} },

			-- [57] SFX  "Water"  (starts at 6.74s)
			{ t = 6.74323, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [58] SFX  "Water"  (starts at 6.74s)
			{ t = 6.7434, kind = "sfx", name = "Water", dur = 0.590627, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [59] VFX Trail "Trail"  (starts at 6.85s)
			{ t = 6.84626, kind = "vfx", class = "Trail", name = "Trail", enabled = true, dur = 0.361455,
				mount = { part = nil, cf = CFrame.new(3.6965,0.1206,2.647,0.1006,0.9943,-0.0343,0.9678,-0.0898,0.2353,0.2309,-0.0568,-0.9713) },
				att0 = { part = nil, cf = CFrame.new(5.9737,-0.0772,2.3902,0.1043,0.0358,0.9939,0.9707,-0.2214,-0.0939,0.2167,0.9745,-0.0578) },
				path = { {0, CFrame.new(3.6965,0.1206,2.647,0.1006,0.9943,-0.0343,0.9678,-0.0898,0.2353,0.2309,-0.0568,-0.9713)}, {0.0580194, CFrame.new(1.5871,2.9812,2.291,-0.8128,0.5812,0.0397,0.575,0.7895,0.2145,0.0934,0.1972,-0.9759)}, {0.114296, CFrame.new(-0.7455,3.0674,1.6949,-0.9396,-0.2911,-0.1801,-0.3291,0.913,0.2411,0.0942,0.2858,-0.9537)}, {0.174821, CFrame.new(-0.7991,1.2973,0.9967,-0.1612,-0.7354,-0.6582,-0.9826,0.182,0.0374,0.0923,0.6527,-0.752)}, {0.236198, CFrame.new(1.9737,-0.8258,-8.6635,0.2811,0.9081,0.3104,-0.8838,0.1189,0.4525,0.374,-0.4015,0.836)}, {0.312722, CFrame.new(-2.2775,-2.1346,-8.9058,0.5224,-0.0323,0.8521,-0.8035,-0.3533,0.4791,0.2856,-0.9349,-0.2106)}, {0.380339, CFrame.new(-2.8267,-1.9372,-9.8326,0.5335,-0.1835,0.8256,-0.8307,-0.2973,0.4707,0.1591,-0.937,-0.311)} },
				props = {
					{"Texture", "rbxassetid://13038979084"},
					{"TextureLength", 1},
					{"TextureMode", Enum.TextureMode.Stretch},
					{"Color", ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.new(0.654902,0.490196,0.796079)),ColorSequenceKeypoint.new(1,Color3.new(0.654902,0.490196,0.796079))})},
					{"Transparency", NumberSequence.new({NumberSequenceKeypoint.new(0,0,0),NumberSequenceKeypoint.new(1,1,0)})},
					{"LightEmission", 0},
					{"LightInfluence", 0},
					{"Lifetime", 0.08},
					{"MinLength", 0.1},
					{"MaxLength", 0},
					{"WidthScale", NumberSequence.new({NumberSequenceKeypoint.new(0,1,0),NumberSequenceKeypoint.new(1,1,0)})},
					{"FaceCamera", false},
				} },

			-- [60] SFX  "Water"  (starts at 6.87s)
			{ t = 6.86596, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [61] SFX  "Water"  (starts at 6.87s)
			{ t = 6.86622, kind = "sfx", name = "Water", dur = 0.531565, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [62] SFX  "Water"  (starts at 7.15s)
			{ t = 7.15188, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [63] SFX  "Water"  (starts at 7.15s)
			{ t = 7.15212, kind = "sfx", name = "Water", dur = 0.590627, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [64] VFX Trail "Trail"  (starts at 7.20s)
			{ t = 7.20041, kind = "vfx", class = "Trail", name = "Trail", enabled = true, dur = 0.327041,
				mount = { part = nil, cf = CFrame.new(-2.1585,-2.1346,-3.43,0.5162,-0.0126,0.8564,-0.8035,-0.3533,0.4791,0.2966,-0.9354,-0.1925) },
				att0 = { part = nil, cf = CFrame.new(-2.0916,-2.869,-5.6088,0.5284,-0.8489,-0.0147,-0.798,-0.4907,-0.3499,0.2898,0.1967,-0.9367) },
				path = { {0, CFrame.new(-2.1585,-2.1346,-3.43,0.5162,-0.0126,0.8564,-0.8035,-0.3533,0.4791,0.2966,-0.9354,-0.1925)}, {0.0610342, CFrame.new(-3.9126,-0.0287,-4.3607,0.2209,-0.5063,0.8336,-0.8389,0.3373,0.4272,-0.4975,-0.7936,-0.3502)}, {0.125462, CFrame.new(-3.6311,1.8465,-1.8314,-0.6085,-0.3931,0.6893,-0.1442,0.909,0.3911,-0.7803,0.1386,-0.6098)}, {0.177534, CFrame.new(-3.5237,0.8358,-1.7633,-0.7658,-0.4685,0.4406,-0.0858,0.7534,0.652,-0.6374,0.4615,-0.6171)}, {0.232334, CFrame.new(-3.8046,0.5148,-6.2577,-0.0305,-0.8753,0.4827,0.7066,0.3226,0.6297,-0.7069,0.3603,0.6086)}, {0.289301, CFrame.new(1.7316,1.4078,-8.1358,-0.4114,-0.1413,-0.9005,0.9115,-0.0688,-0.4056,-0.0046,-0.9876,0.1571)}, {0.340527, CFrame.new(2.2985,2.1859,-2.7789,-0.2746,0.9439,0.1834,0.9285,0.3099,-0.2047,-0.2501,0.1141,-0.9615)} },
				props = {
					{"Texture", "rbxassetid://13038979084"},
					{"TextureLength", 1},
					{"TextureMode", Enum.TextureMode.Stretch},
					{"Color", ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.new(0.654902,0.490196,0.796079)),ColorSequenceKeypoint.new(1,Color3.new(0.654902,0.490196,0.796079))})},
					{"Transparency", NumberSequence.new({NumberSequenceKeypoint.new(0,0,0),NumberSequenceKeypoint.new(1,1,0)})},
					{"LightEmission", 0},
					{"LightInfluence", 0},
					{"Lifetime", 0.08},
					{"MinLength", 0.1},
					{"MaxLength", 0},
					{"WidthScale", NumberSequence.new({NumberSequenceKeypoint.new(0,1,0),NumberSequenceKeypoint.new(1,1,0)})},
					{"FaceCamera", false},
				} },

			-- [65] VFX Trail "Trail"  (starts at 7.67s)
			{ t = 7.66693, kind = "vfx", class = "Trail", name = "Trail", enabled = true, dur = 0.422418,
				mount = { part = nil, cf = CFrame.new(3.66,1.4088,3.1198,-0.1323,0.9912,0.0001,0.9903,0.1322,-0.0426,-0.0422,-0.0055,-0.9991) },
				att0 = { part = nil, cf = CFrame.new(5.9393,1.6857,2.9834,-0.1281,-0.0019,0.9918,0.9901,0.0568,0.128,-0.0565,0.9984,-0.0053) },
				path = { {0, CFrame.new(3.66,1.4088,3.1198,-0.1323,0.9912,0.0001,0.9903,0.1322,-0.0426,-0.0422,-0.0055,-0.9991)}, {0.0704034, CFrame.new(2.8965,0.8225,0.1123,0.095,0.8273,-0.5537,0.9866,-0.1524,-0.0585,-0.1327,-0.5407,-0.8307)}, {0.127086, CFrame.new(2.6357,0.8232,-2.9624,0.1452,0.3544,-0.9238,0.9854,-0.1358,0.1028,-0.089,-0.9252,-0.3689)}, {0.209502, CFrame.new(1.1252,-0.1328,-10.4391,0.9493,0.0458,-0.3112,0.3145,-0.1194,0.9417,0.006,-0.9918,-0.1278)}, {0.270647, CFrame.new(1.0178,-0.0486,-10.6362,0.9453,0.0393,-0.3239,0.3263,-0.0959,0.9404,0.0059,-0.9946,-0.1034)}, {0.323844, CFrame.new(0.9107,0.0966,-10.7294,0.944,0.0318,-0.3284,0.3299,-0.0715,0.9413,0.0065,-0.9969,-0.078)}, {0.442296, CFrame.new(0.6393,0.3344,-10.9373,0.9414,0.0174,-0.3369,0.3372,-0.0236,0.9411,0.0085,-0.9996,-0.0281)} },
				props = {
					{"Texture", "rbxassetid://13038979084"},
					{"TextureLength", 1},
					{"TextureMode", Enum.TextureMode.Stretch},
					{"Color", ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.new(0.654902,0.490196,0.796079)),ColorSequenceKeypoint.new(1,Color3.new(0.654902,0.490196,0.796079))})},
					{"Transparency", NumberSequence.new({NumberSequenceKeypoint.new(0,0,0),NumberSequenceKeypoint.new(1,1,0)})},
					{"LightEmission", 0},
					{"LightInfluence", 0},
					{"Lifetime", 0.08},
					{"MinLength", 0.1},
					{"MaxLength", 0},
					{"WidthScale", NumberSequence.new({NumberSequenceKeypoint.new(0,1,0),NumberSequenceKeypoint.new(1,1,0)})},
					{"FaceCamera", false},
				} },

			-- [66] SFX  "Water"  (starts at 7.68s)
			{ t = 7.67655, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [67] SFX  "Water"  (starts at 7.68s)
			{ t = 7.67689, kind = "sfx", name = "Water", dur = 0.531565, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [68] SFX  "Water"  (starts at 7.72s)
			{ t = 7.72284, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [69] SFX  "Water"  (starts at 7.72s)
			{ t = 7.72331, kind = "sfx", name = "Water", dur = 0.590627, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [70] SFX  "Water"  (starts at 8.91s)
			{ t = 8.91006, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [71] SFX  "Water"  (starts at 8.91s)
			{ t = 8.91025, kind = "sfx", name = "Water", dur = 0.590627, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [72] SFX  "Water"  (starts at 9.21s)
			{ t = 9.21258, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [73] SFX  "Water"  (starts at 9.21s)
			{ t = 9.21275, kind = "sfx", name = "Water", dur = 0.531565, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

}
end,
}
data[8] = { length = 0.3333,
frames = function()
return {
	{ dt = 0, j = {
		["Right Shoulder"] = CFrame.new(-0.4685,-0.3511,0.1504,0.8639,0.4481,-0.2297,0.032,0.4065,0.9131,0.5026,-0.7962,0.3369), -- Right Arm rot -70, -13, -27
		["Left Shoulder"] = CFrame.new(-0.0686,-0.4341,0.0509,0.6259,0.7435,0.2355,-0.5952,0.2603,0.7602,0.5039,-0.616,0.6055), -- Left Arm rot -51, 14, -50
		["Neck"] = CFrame.new(0,0,0,0.4814,-0.8762,0.0211,0.8765,0.4812,-0.014,0.0022,0.0252,0.9997), -- Head rot 1, 1, 61
		["RootJoint"] = CFrame.new(0,0.0552,-0.1024,0.43,0.8889,-0.1581,-0.8947,0.396,-0.2068,-0.1212,0.2304,0.9655), -- Torso rot 12, -9, -64
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
	} },
	{ dt = 0.0303, j = {
		["Right Shoulder"] = CFrame.new(-0.3176,-0.2317,0.2517,0.6477,0.32,-0.6915,0.5691,0.4004,0.7183,0.5067,-0.8587,0.0772), -- Right Arm rot -84, -44, -26
		["Left Shoulder"] = CFrame.new(-0.0686,-0.4341,0.0509,0.5521,0.7998,0.2355,-0.6174,0.2023,0.7602,0.5604,-0.5651,0.6055), -- Left Arm rot -51, 14, -55
		["Neck"] = CFrame.new(0,0,0,0.4425,-0.8958,0.0413,0.8962,0.4402,-0.055,0.0311,0.0613,0.9976), -- Head rot 3, 2, 64
		["RootJoint"] = CFrame.new(0,0.1649,-0.0501,0.3322,0.9331,-0.1377,-0.933,0.3036,-0.1935,-0.1387,0.1928,0.9714), -- Torso rot 11, -8, -70
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
	} },
	{ dt = 0.0303, j = {
		["Right Shoulder"] = CFrame.new(-0.1666,-0.1123,0.3529,0.2025,0.2226,-0.9537,0.9099,0.3173,0.2672,0.3621,-0.9218,-0.1383), -- Right Arm rot -117, -72, -48
		["Left Shoulder"] = CFrame.new(-0.0686,-0.4341,0.0509,0.4732,0.8489,0.2355,-0.6339,0.1424,0.7602,0.6118,-0.509,0.6055), -- Left Arm rot -51, 14, -61
		["Neck"] = CFrame.new(0,0,0,0.3653,-0.9287,0.0646,0.9279,0.3576,-0.1058,0.0751,0.0986,0.9923), -- Head rot 6, 4, 69
		["RootJoint"] = CFrame.new(0,0.2857,-0.0003,0.2193,0.9688,-0.1155,-0.9666,0.1996,-0.161,-0.1329,0.147,0.9802), -- Torso rot 9, -7, -77
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
	} },
	{ dt = 0.0303, j = {
		["Right Shoulder"] = CFrame.new(-0.0157,0.0071,0.4542,-0.3216,0.1889,-0.9279,0.9396,0.1853,-0.2879,0.1176,-0.9644,-0.237), -- Right Arm rot 129, -68, -150
		["Left Shoulder"] = CFrame.new(-0.0686,-0.4341,0.0509,0.39,0.8902,0.2355,-0.6446,0.0813,0.7602,0.6576,-0.4483,0.6055), -- Left Arm rot -51, 14, -66
		["Neck"] = CFrame.new(0,0,0,0.3058,-0.9489,0.0783,0.9436,0.2911,-0.1576,0.1268,0.1221,0.9844), -- Head rot 9, 4, 72
		["RootJoint"] = CFrame.new(0,0.3273,0.0547,0.1602,0.9841,-0.0768,-0.9821,0.1511,-0.1129,-0.0995,0.0935,0.9906), -- Torso rot 7, -4, -81
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
	} },
	{ dt = 0.0303, j = {
		["Right Shoulder"] = CFrame.new(0.0975,0.1371,0.5031,-0.659,0.0664,-0.7492,0.7495,0.1412,-0.6468,0.0629,-0.9878,-0.1428), -- Right Arm rot 102, -49, -174
		["Left Shoulder"] = CFrame.new(-0.0686,-0.4341,0.0509,0.3033,0.9233,0.2355,-0.6494,0.0194,0.7602,0.6974,-0.3835,0.6055), -- Left Arm rot -51, 14, -72
		["Neck"] = CFrame.new(0,0,0,0.2758,-0.9589,0.0662,0.9431,0.2567,-0.2115,0.1858,0.1208,0.9751), -- Head rot 12, 4, 74
		["RootJoint"] = CFrame.new(0,0.3032,0.1126,0.1432,0.9894,-0.0236,-0.9882,0.1416,-0.0585,-0.0545,0.0317,0.998), -- Torso rot 3, -1, -82
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
	} },
	{ dt = 0.0303, j = {
		["Right Shoulder"] = CFrame.new(0.1947,0.2525,0.5289,-0.8548,-0.1147,-0.5061,0.4871,0.1591,-0.8587,0.179,-0.9806,-0.0801), -- Right Arm rot 95, -30, 172
		["Left Shoulder"] = CFrame.new(-0.0686,-0.4341,0.0509,0.2138,0.9481,0.2355,-0.6483,-0.0427,0.7602,0.7308,-0.3152,0.6055), -- Left Arm rot -51, 14, -77
		["Neck"] = CFrame.new(0,0,0,0.2382,-0.9707,0.032,0.938,0.2214,-0.2668,0.2519,0.0935,0.9632), -- Head rot 15, 2, 76
		["RootJoint"] = CFrame.new(0,0.2189,0.1535,0.1382,0.9899,0.0301,-0.9898,0.1391,-0.0294,-0.0333,-0.0258,0.9991), -- Torso rot 2, 2, -82
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
	} },
	{ dt = 0.0303, j = {
		["Right Shoulder"] = CFrame.new(0.292,0.3551,0.5541,-0.9304,-0.3006,-0.2098,0.1671,0.1619,-0.9726,0.3263,-0.9399,-0.1004), -- Right Arm rot 96, -12, 162
		["Left Shoulder"] = CFrame.new(-0.0641,-0.5994,0.1205,0.0138,0.9718,0.2355,-0.6256,-0.1753,0.7602,0.7801,-0.1578,0.6055), -- Left Arm rot -51, 14, -89
		["Neck"] = CFrame.new(0,0,0,0.2674,-0.9635,-0.0137,0.9129,0.2578,-0.3165,0.3085,0.0721,0.9485), -- Head rot 18, -1, 74
		["RootJoint"] = CFrame.new(0,0.0361,0.1474,0.1436,0.9766,0.16,-0.9771,0.1656,-0.1333,-0.1567,-0.1372,0.9781), -- Torso rot 8, 9, -82
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
	} },
	{ dt = 0.0303, j = {
		["Right Shoulder"] = CFrame.new(0.3898,0.3822,0.5763,-0.8794,-0.4761,-0.0001,-0.1274,0.2356,-0.9635,0.4587,-0.8472,-0.2678), -- Right Arm rot 106, 0, 152
		["Left Shoulder"] = CFrame.new(-0.0551,-0.93,0.2597,-0.2921,0.9269,0.2355,-0.5388,-0.3629,0.7602,0.7901,0.0952,0.6055), -- Left Arm rot -51, 14, -107
		["Neck"] = CFrame.new(0,0,0,0.5019,-0.8561,-0.123,0.7884,0.5113,-0.3421,0.3558,0.0747,0.9316), -- Head rot 20, -7, 60
		["RootJoint"] = CFrame.new(0,-0.2357,0.0929,0.5281,0.8022,0.2785,-0.7618,0.5924,-0.262,-0.3752,-0.0738,0.924), -- Torso rot 16, 16, -57
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
	} },
	{ dt = 0.0303, j = {
		["Right Shoulder"] = CFrame.new(0.7461,0.3458,0.1176,-0.6498,-0.7521,0.11,-0.1367,-0.0267,-0.9903,0.7477,-0.6585,-0.0855), -- Right Arm rot 95, 6, 131
		["Left Shoulder"] = CFrame.new(0.2681,-0.9168,0.1788,-0.3362,0.9119,0.2355,-0.5208,-0.3883,0.7602,0.7847,0.1329,0.6055), -- Left Arm rot -51, 14, -110
		["Neck"] = CFrame.new(0,0,0,0.8967,0.2969,-0.3282,-0.3429,0.9349,-0.0911,0.2798,0.1943,0.9402), -- Head rot 6, -19, -18
		["RootJoint"] = CFrame.new(0,-0.44,-0.0097,0.8949,-0.2721,0.3538,0.3743,0.8893,-0.2628,-0.2431,0.3676,0.8977), -- Torso rot 16, 21, 17
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
	} },
	{ dt = 0.0303, j = {
		["Right Shoulder"] = CFrame.new(1.0557,0.3194,-0.3193,-0.2897,-0.9555,0.0549,-0.0787,-0.0334,-0.9963,0.9539,-0.2929,-0.0655), -- Right Arm rot 94, 3, 107
		["Left Shoulder"] = CFrame.new(0.4371,-0.8939,-0.0057,-0.0178,0.9653,0.2605,-0.6097,-0.217,0.7624,0.7924,-0.1452,0.5924), -- Left Arm rot -52, 15, -91
		["Neck"] = CFrame.new(0,0,0,0.6309,0.7622,-0.1448,-0.7714,0.6363,-0.0117,0.0832,0.1191,0.9894), -- Head rot 1, -8, -50
		["RootJoint"] = CFrame.new(0,-0.2208,-0.188,0.5324,-0.7133,0.4558,0.8456,0.4728,-0.2479,-0.0387,0.5174,0.8549), -- Torso rot 16, 27, 53
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
	} },
	{ dt = 0.0303, j = {
		["Right Shoulder"] = CFrame.new(0.9958,0.3748,-0.3292,0.1625,-0.9865,0.0201,-0.0625,-0.0306,-0.9976,0.9847,0.1608,-0.0666), -- Right Arm rot 94, 1, 81
		["Left Shoulder"] = CFrame.new(0.5362,-0.8879,-0.2117,0.401,0.8705,0.2852,-0.633,0.0383,0.7732,0.6622,-0.4906,0.5664), -- Left Arm rot -54, 17, -65
		["Neck"] = CFrame.new(0,0,0,0.5445,0.8319,-0.1066,-0.837,0.5471,-0.0062,0.0532,0.0926,0.9943), -- Head rot 0, -6, -57
		["RootJoint"] = CFrame.new(0,0.0809,-0.1961,0.4139,-0.7759,0.4761,0.9096,0.3737,-0.1817,-0.0369,0.5082,0.8604), -- Torso rot 12, 28, 62
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
	} },
	{ dt = 0.0303, j = {
		["Right Shoulder"] = CFrame.new(0.9359,0.4303,-0.339,0.5816,-0.8134,-0.0116,-0.0492,-0.0209,-0.9986,0.812,0.5813,-0.0522), -- Right Arm rot 93, -1, 54
		["Left Shoulder"] = CFrame.new(0.6353,-0.8819,-0.4176,0.7392,0.6049,0.296,-0.5446,0.2784,0.7912,0.3962,-0.746,0.5352), -- Left Arm rot -56, 17, -39
		["Neck"] = CFrame.new(0,0,0,0.4576,0.8612,-0.2213,-0.8732,0.4822,0.0709,0.1678,0.1608,0.9726), -- Head rot -4, -13, -62
		["RootJoint"] = CFrame.new(0,0.1427,-0.1353,0.3542,-0.8276,0.4355,0.9294,0.3632,-0.0657,-0.1038,0.428,0.8978), -- Torso rot 4, 26, 67
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
	} },
}
end,
fx = function()
return {
			-- [1] SFX  "Water"  (starts at 0.00s)
			{ t = 0, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [2] SFX  "Swing1"  (starts at 0.00s)
			{ t = 0, kind = "sfx", name = "Swing1", dur = 0.552908, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://94221495279664"},
					{"Volume", 1},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0.256},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [3] SFX  "Water"  (starts at 0.00s)
			{ t = 0, kind = "sfx", name = "Water", dur = 0.590627, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [4] VFX Trail "Trail"  (starts at 0.01s)
			{ t = 0.00752469, kind = "vfx", class = "Trail", name = "Trail", enabled = true, dur = 0.312533, tp = 0,
				mount = { part = nil, cf = CFrame.new(1.5333,-1.1696,-3.1279,1,0.0034,-0.0052,0.0052,0.0079,1,0.0035,-1,0.0079) },
				att0 = { part = nil, cf = CFrame.new(1.5189,-1.0268,-5.4236,0.9998,0.0195,-0.0008,0.0195,-0.9998,0.0079,-0.0006,-0.0079,-1) },
				path = { {0, CFrame.new(1.5333,-1.1696,-3.1279,1,0.0034,-0.0052,0.0052,0.0079,1,0.0035,-1,0.0079)}, {0.0552084, CFrame.new(1.7259,2.9453,3.8983,-0.8574,0.2803,-0.4316,0.1119,0.9202,0.3752,0.5023,0.2734,-0.8203)}, {0.114861, CFrame.new(-2.2646,1.7578,4.0652,-0.4752,-0.8558,-0.2043,-0.8799,0.4624,0.1097,0.0006,0.2319,-0.9728)}, {0.166235, CFrame.new(-1.1317,0.62,4.3821,0.171,-0.8082,-0.5635,-0.9852,-0.1362,-0.1037,0.0071,0.5729,-0.8196)}, {0.2361, CFrame.new(1.915,-0.7399,-4.2519,0.2067,0.9159,0.3442,-0.9253,0.0687,0.3729,0.3178,-0.3955,0.8617)}, {0.286708, CFrame.new(-1.5185,-1.8061,-3.9728,0.4235,0.2049,0.8824,-0.8512,-0.2433,0.465,0.31,-0.9481,0.0713)}, {0.347046, CFrame.new(-2.2477,-1.6004,-3.5414,0.4893,-0.1029,0.866,-0.8529,-0.2636,0.4506,0.1819,-0.9591,-0.2168)} },
				props = {
					{"Texture", "rbxassetid://13038979084"},
					{"TextureLength", 1},
					{"TextureMode", Enum.TextureMode.Stretch},
					{"Color", ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.new(0.654902,0.490196,0.796079)),ColorSequenceKeypoint.new(1,Color3.new(0.654902,0.490196,0.796079))})},
					{"Transparency", NumberSequence.new({NumberSequenceKeypoint.new(0,0,0),NumberSequenceKeypoint.new(1,1,0)})},
					{"LightEmission", 0},
					{"LightInfluence", 0},
					{"Lifetime", 0.08},
					{"MinLength", 0.1},
					{"MaxLength", 0},
					{"WidthScale", NumberSequence.new({NumberSequenceKeypoint.new(0,1,0),NumberSequenceKeypoint.new(1,1,0)})},
					{"FaceCamera", false},
				} },

			-- [5] SFX  "Swing2"  (starts at 0.24s)
			{ t = 0.238359, kind = "sfx", name = "Swing2", dur = 0.580499, pos = true, tp = 0.2375,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://111701118737902"},
					{"Volume", 1},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [6] SFX  "Water"  (starts at 0.31s)
			{ t = 0.314239, kind = "sfx", name = "Water", dur = 3, tp = 0.329167,
				props = {
					{"SoundId", "rbxassetid://5761648082"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [7] SFX  "Water"  (starts at 0.31s)
			{ t = 0.314549, kind = "sfx", name = "Water", dur = 0.561134, pos = true, tp = 0.329167,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5761648082"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [8] SFX  "Water"  (starts at 0.35s)
			{ t = 0.35361, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [9] SFX  "Water"  (starts at 0.35s)
			{ t = 0.353857, kind = "sfx", name = "Water", dur = 0.590627, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [10] SFX  "Water"  (starts at 0.54s)
			{ t = 0.538635, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [11] SFX  "Water"  (starts at 0.54s)
			{ t = 0.538811, kind = "sfx", name = "Water", dur = 0.531565, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [12] SFX  "Swing3"  (starts at 0.57s)
			{ t = 0.572947, kind = "sfx", name = "Swing3", dur = 0.534059, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://121592312107730"},
					{"Volume", 1},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [13] VFX Trail "Trail"  (starts at 0.73s)
			{ t = 0.73144, kind = "vfx", class = "Trail", name = "Trail", enabled = true, dur = 0.324347,
				mount = { part = nil, cf = CFrame.new(1.5917,-1.1591,-3.0965,0.9998,0.018,-0.0063,0.0063,-0.0009,1,0.018,-0.9998,-0.0011) },
				att0 = { part = nil, cf = CFrame.new(1.6106,-1.0365,-5.3934,0.9997,0.0207,0.0138,0.0207,-0.9998,-0.0009,0.0138,0.0012,-0.9999) },
				path = { {0, CFrame.new(1.5917,-1.1591,-3.0965,0.9998,0.018,-0.0063,0.0063,-0.0009,1,0.018,-0.9998,-0.0011)}, {0.0602665, CFrame.new(-3.0316,1.0993,2.366,-0.5483,-0.2853,0.7861,0.5113,0.6295,0.5851,-0.6618,0.7227,-0.1993)}, {0.119335, CFrame.new(-0.7039,-0.1222,3.7697,-0.8314,0.3227,0.4524,0.5553,0.4493,0.6999,0.0226,0.8331,-0.5527)}, {0.186873, CFrame.new(-3.3107,-1.1956,0.315,-0.6064,-0.6013,0.5203,0.6567,-0.0098,0.7541,-0.4483,0.799,0.4009)}, {0.256497, CFrame.new(2.387,2.1287,-2.0214,-0.4318,0.0239,-0.9017,0.8915,0.163,-0.4226,0.1368,-0.9863,-0.0916)}, {0.321048, CFrame.new(2.2507,2.279,3.9252,-0.3491,0.9007,0.2587,0.9077,0.3936,-0.1454,-0.2328,0.1841,-0.955)}, {0.381985, CFrame.new(3.4954,1.4487,3.2182,-0.2553,0.963,-0.0867,0.9529,0.2658,0.146,0.1636,-0.0453,-0.9855)} },
				props = {
					{"Texture", "rbxassetid://13038979084"},
					{"TextureLength", 1},
					{"TextureMode", Enum.TextureMode.Stretch},
					{"Color", ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.new(0.654902,0.490196,0.796079)),ColorSequenceKeypoint.new(1,Color3.new(0.654902,0.490196,0.796079))})},
					{"Transparency", NumberSequence.new({NumberSequenceKeypoint.new(0,0,0),NumberSequenceKeypoint.new(1,1,0)})},
					{"LightEmission", 0},
					{"LightInfluence", 0},
					{"Lifetime", 0.08},
					{"MinLength", 0.1},
					{"MaxLength", 0},
					{"WidthScale", NumberSequence.new({NumberSequenceKeypoint.new(0,1,0),NumberSequenceKeypoint.new(1,1,0)})},
					{"FaceCamera", false},
				} },

			-- [14] SFX  "Water"  (starts at 0.98s)
			{ t = 0.983493, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5761648082"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [15] SFX  "Water"  (starts at 0.98s)
			{ t = 0.983696, kind = "sfx", name = "Water", dur = 0.561134, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5761648082"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [16] SFX  "Swing4"  (starts at 0.99s)
			{ t = 0.99458, kind = "sfx", name = "Swing4", dur = 1.06812, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://117243892822517"},
					{"Volume", 1},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [17] SFX  "Water"  (starts at 1.08s)
			{ t = 1.08308, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [18] SFX  "Water"  (starts at 1.08s)
			{ t = 1.08336, kind = "sfx", name = "Water", dur = 0.590627, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [19] VFX Trail "Trail"  (starts at 1.16s)
			{ t = 1.16484, kind = "vfx", class = "Trail", name = "Trail", enabled = true, dur = 0.423731,
				mount = { part = nil, cf = CFrame.new(3.9424,1.0425,2.6823,-0.1453,0.9633,-0.2256,0.9362,0.2076,0.2836,0.32,-0.17,-0.932) },
				att0 = { part = nil, cf = CFrame.new(6.1299,1.5344,2.1687,-0.1444,0.2236,0.9639,0.941,-0.2701,0.2037,0.3059,0.9365,-0.1714) },
				path = { {0, CFrame.new(3.9424,1.0425,2.6823,-0.1453,0.9633,-0.2256,0.9362,0.2076,0.2836,0.32,-0.17,-0.932)}, {0.0608556, CFrame.new(3.0206,1.1119,1.4993,-0.0268,0.8104,-0.5852,0.9874,-0.0698,-0.1418,-0.1557,-0.5817,-0.7984)}, {0.117195, CFrame.new(2.4443,0.9832,-0.4927,0.0452,0.3445,-0.9377,0.9949,-0.0998,0.0113,-0.0897,-0.9335,-0.3473)}, {0.20589, CFrame.new(-2.7256,0.1243,-7.9859,0.8612,-0.3837,-0.3332,0.3301,-0.0762,0.9409,-0.3864,-0.9203,0.0611)}, {0.273822, CFrame.new(-3.4956,-0.0775,-8.7816,0.8369,-0.4195,-0.3517,0.3514,-0.0809,0.9327,-0.4197,-0.9041,0.0797)}, {0.39682, CFrame.new(-3.4456,0.1058,-9.0005,0.8658,-0.3755,-0.3309,0.3448,-0.0318,0.9382,-0.3627,-0.9263,0.1019)}, {0.473142, CFrame.new(-3.6924,0.2058,-8.9892,0.8645,-0.394,-0.3121,0.3356,-0.0099,0.942,-0.3742,-0.9191,0.1237)} },
				props = {
					{"Texture", "rbxassetid://13038979084"},
					{"TextureLength", 1},
					{"TextureMode", Enum.TextureMode.Stretch},
					{"Color", ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.new(0.654902,0.490196,0.796079)),ColorSequenceKeypoint.new(1,Color3.new(0.654902,0.490196,0.796079))})},
					{"Transparency", NumberSequence.new({NumberSequenceKeypoint.new(0,0,0),NumberSequenceKeypoint.new(1,1,0)})},
					{"LightEmission", 0},
					{"LightInfluence", 0},
					{"Lifetime", 0.08},
					{"MinLength", 0.1},
					{"MaxLength", 0},
					{"WidthScale", NumberSequence.new({NumberSequenceKeypoint.new(0,1,0),NumberSequenceKeypoint.new(1,1,0)})},
					{"FaceCamera", false},
				} },

			-- [20] SFX  "Water"  (starts at 1.99s)
			{ t = 1.98668, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [21] SFX  "Water"  (starts at 1.99s)
			{ t = 1.98694, kind = "sfx", name = "Water", dur = 0.590627, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [22] SFX  "Water"  (starts at 2.29s)
			{ t = 2.28816, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [23] SFX  "Water"  (starts at 2.29s)
			{ t = 2.28879, kind = "sfx", name = "Water", dur = 0.531565, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [24] SFX  "Water"  (starts at 2.57s)
			{ t = 2.57016, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [25] SFX  "Water"  (starts at 2.57s)
			{ t = 2.57033, kind = "sfx", name = "Water", dur = 0.590627, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [26] SFX  "Swing1"  (starts at 2.80s)
			{ t = 2.8004, kind = "sfx", name = "Swing1", dur = 0.812698, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://94221495279664"},
					{"Volume", 1},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [27] SFX  "Water"  (starts at 2.89s)
			{ t = 2.891, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [28] SFX  "Water"  (starts at 2.89s)
			{ t = 2.89154, kind = "sfx", name = "Water", dur = 0.531565, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [29] SFX  "Water"  (starts at 3.19s)
			{ t = 3.19077, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [30] SFX  "Water"  (starts at 3.19s)
			{ t = 3.19089, kind = "sfx", name = "Water", dur = 0.590627, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [31] SFX  "Water"  (starts at 3.56s)
			{ t = 3.5583, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [32] SFX  "Water"  (starts at 3.56s)
			{ t = 3.55883, kind = "sfx", name = "Water", dur = 0.531565, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [33] SFX  "Swing2"  (starts at 3.81s)
			{ t = 3.80871, kind = "sfx", name = "Swing2", dur = 0.580499, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://111701118737902"},
					{"Volume", 1},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [34] SFX  "Water"  (starts at 3.85s)
			{ t = 3.84531, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [35] SFX  "Water"  (starts at 3.85s)
			{ t = 3.84546, kind = "sfx", name = "Water", dur = 0.590627, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [36] SFX  "Water"  (starts at 4.14s)
			{ t = 4.14398, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [37] SFX  "Water"  (starts at 4.14s)
			{ t = 4.14418, kind = "sfx", name = "Water", dur = 0.531565, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [38] VFX Trail "Trail"  (starts at 4.41s)
			{ t = 4.41394, kind = "vfx", class = "Trail", name = "Trail", enabled = true, dur = 0.1,
				mount = { part = nil, cf = CFrame.new(4.5404,-0.1785,0.7097,0.1846,0.9429,-0.2772,0.98,-0.1553,0.1243,0.0741,-0.2946,-0.9527) },
				att0 = { part = nil, cf = CFrame.new(6.6674,-0.5408,-0.0874,0.1846,0.2799,0.9421,0.981,-0.1102,-0.1594,0.0592,0.9537,-0.2949) },
				path = { {0, CFrame.new(4.5404,-0.1785,0.7097,0.1846,0.9429,-0.2772,0.98,-0.1553,0.1243,0.0741,-0.2946,-0.9527)}, {0.0572673, CFrame.new(-1.7413,2.2222,0.2191,-0.219,0.0734,0.973,0.8011,0.5828,0.1363,-0.557,0.8093,-0.1864)}, {0.113184, CFrame.new(-0.2764,2.5818,-1.439,0.1701,0.3588,0.9178,0.8563,0.4071,-0.3179,-0.4876,0.84,-0.238)} },
				props = {
					{"Texture", "rbxassetid://13038979084"},
					{"TextureLength", 1},
					{"TextureMode", Enum.TextureMode.Stretch},
					{"Color", ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.new(0.654902,0.490196,0.796079)),ColorSequenceKeypoint.new(1,Color3.new(0.654902,0.490196,0.796079))})},
					{"Transparency", NumberSequence.new({NumberSequenceKeypoint.new(0,0,0),NumberSequenceKeypoint.new(1,1,0)})},
					{"LightEmission", 0},
					{"LightInfluence", 0},
					{"Lifetime", 0.08},
					{"MinLength", 0.1},
					{"MaxLength", 0},
					{"WidthScale", NumberSequence.new({NumberSequenceKeypoint.new(0,1,0),NumberSequenceKeypoint.new(1,1,0)})},
					{"FaceCamera", false},
				} },

			-- [39] SFX  "Water"  (starts at 4.44s)
			{ t = 4.4411, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [40] SFX  "Water"  (starts at 4.44s)
			{ t = 4.44128, kind = "sfx", name = "Water", dur = 0.590627, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [41] SFX  "Swing3"  (starts at 4.45s)
			{ t = 4.44852, kind = "sfx", name = "Swing3", dur = 0.534059, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://121592312107730"},
					{"Volume", 1},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [42] VFX Trail "Trail"  (starts at 4.57s)
			{ t = 4.57, kind = "vfx", class = "Trail", name = "Trail", enabled = true, dur = 0.433647,
				mount = { part = nil, cf = CFrame.new(-0.3644,2.5817,2.1734,0.0889,0.4901,0.8671,0.8563,0.4071,-0.3179,-0.5088,0.7708,-0.3834) },
				att0 = { part = nil, cf = CFrame.new(0.8675,3.4584,3.9068,0.1034,-0.8657,0.4897,0.8534,0.3302,0.4034,-0.511,0.3762,0.7729) },
				path = { {0, CFrame.new(-0.3644,2.5817,2.1734,0.0889,0.4901,0.8671,0.8563,0.4071,-0.3179,-0.5088,0.7708,-0.3834)}, {0.0690317, CFrame.new(-2.233,2.0983,-0.0478,-0.1901,-0.1715,0.9667,0.745,0.6161,0.2558,-0.6394,0.7688,0.0107)}, {0.144158, CFrame.new(-0.3013,2.6226,-1.2727,0.1908,0.3528,0.9161,0.8474,0.4118,-0.3351,-0.4954,0.8402,-0.2204)}, {0.20254, CFrame.new(1.6002,0.4916,-8.4708,0.527,-0.531,-0.6635,0.8475,0.2707,0.4565,-0.0628,-0.803,0.5927)}, {0.277313, CFrame.new(3.5814,0.2773,-1.6645,0.0068,0.9771,0.2125,0.9782,-0.0505,0.2013,0.2074,0.2065,-0.9562)}, {0.432338, CFrame.new(4.5327,0.003,-3.8473,0.0296,0.9797,0.1985,0.9517,-0.0883,0.294,0.3055,0.1802,-0.935)}, {0.489828, CFrame.new(5.3373,-0.207,-5.3512,0.155,0.969,0.1926,0.9669,-0.1888,0.1717,0.2027,0.1597,-0.9661)} },
				props = {
					{"Texture", "rbxassetid://13038979084"},
					{"TextureLength", 1},
					{"TextureMode", Enum.TextureMode.Stretch},
					{"Color", ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.new(0.654902,0.490196,0.796079)),ColorSequenceKeypoint.new(1,Color3.new(0.654902,0.490196,0.796079))})},
					{"Transparency", NumberSequence.new({NumberSequenceKeypoint.new(0,0,0),NumberSequenceKeypoint.new(1,1,0)})},
					{"LightEmission", 0},
					{"LightInfluence", 0},
					{"Lifetime", 0.08},
					{"MinLength", 0.1},
					{"MaxLength", 0},
					{"WidthScale", NumberSequence.new({NumberSequenceKeypoint.new(0,1,0),NumberSequenceKeypoint.new(1,1,0)})},
					{"FaceCamera", false},
				} },

			-- [43] SFX  "Water"  (starts at 4.74s)
			{ t = 4.74478, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [44] SFX  "Water"  (starts at 4.74s)
			{ t = 4.74496, kind = "sfx", name = "Water", dur = 0.531565, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [45] SFX  "Water"  (starts at 5.04s)
			{ t = 5.0443, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [46] SFX  "Water"  (starts at 5.04s)
			{ t = 5.04444, kind = "sfx", name = "Water", dur = 0.590627, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [47] SFX  "Swing4"  (starts at 5.20s)
			{ t = 5.20172, kind = "sfx", name = "Swing4", dur = 1.06812, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://117243892822517"},
					{"Volume", 1},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [48] VFX Trail "Trail"  (starts at 5.34s)
			{ t = 5.33729, kind = "vfx", class = "Trail", name = "Trail", enabled = true, dur = 0.3521,
				mount = { part = nil, cf = CFrame.new(4.3208,0.2072,1.5296,0.1,0.989,-0.1092,0.9903,-0.1095,-0.0853,-0.0963,-0.0996,-0.9904) },
				att0 = { part = nil, cf = CFrame.new(6.5764,-0.0764,1.1793,0.1026,0.1107,0.9885,0.9885,0.0995,-0.1137,-0.1109,0.9889,-0.0992) },
				path = { {0, CFrame.new(4.3208,0.2072,1.5296,0.1,0.989,-0.1092,0.9903,-0.1095,-0.0853,-0.0963,-0.0996,-0.9904)}, {0.0542295, CFrame.new(1.2485,3.2838,2.1425,-0.9386,0.3309,-0.098,0.3027,0.9257,0.2267,0.1657,0.1831,-0.969)}, {0.121984, CFrame.new(-2.0863,1.8775,1.5116,-0.5241,-0.8235,-0.2171,-0.8517,0.5075,0.131,0.0023,0.2535,-0.9673)}, {0.184269, CFrame.new(-0.0951,0.8683,0.7801,0.1394,-0.6582,-0.7398,-0.9902,-0.0907,-0.106,0.0027,0.7474,-0.6644)}, {0.262713, CFrame.new(0.3865,-1.7818,-9.0025,0.4363,0.6557,0.6162,-0.7897,-0.0492,0.6116,0.4314,-0.7534,0.4963)}, {0.350854, CFrame.new(-2.403,-2.1464,-9.4497,0.5293,-0.0705,0.8455,-0.7986,-0.3778,0.4685,0.2864,-0.9232,-0.2563)}, {0.414138, CFrame.new(-4.0419,1.3045,-9.2169,-0.1291,-0.5076,0.8519,-0.6119,0.7168,0.3344,-0.7803,-0.4781,-0.4031)} },
				props = {
					{"Texture", "rbxassetid://13038979084"},
					{"TextureLength", 1},
					{"TextureMode", Enum.TextureMode.Stretch},
					{"Color", ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.new(0.654902,0.490196,0.796079)),ColorSequenceKeypoint.new(1,Color3.new(0.654902,0.490196,0.796079))})},
					{"Transparency", NumberSequence.new({NumberSequenceKeypoint.new(0,0,0),NumberSequenceKeypoint.new(1,1,0)})},
					{"LightEmission", 0},
					{"LightInfluence", 0},
					{"Lifetime", 0.08},
					{"MinLength", 0.1},
					{"MaxLength", 0},
					{"WidthScale", NumberSequence.new({NumberSequenceKeypoint.new(0,1,0),NumberSequenceKeypoint.new(1,1,0)})},
					{"FaceCamera", false},
				} },

			-- [49] SFX  "Water"  (starts at 5.36s)
			{ t = 5.35837, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [50] SFX  "Water"  (starts at 5.36s)
			{ t = 5.3585, kind = "sfx", name = "Water", dur = 0.531565, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [51] SFX  "Water"  (starts at 5.59s)
			{ t = 5.59426, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [52] SFX  "Water"  (starts at 5.59s)
			{ t = 5.59444, kind = "sfx", name = "Water", dur = 0.590627, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [53] VFX Trail "Trail"  (starts at 5.72s)
			{ t = 5.72491, kind = "vfx", class = "Trail", name = "Trail", enabled = true, dur = 0.339886,
				mount = { part = nil, cf = CFrame.new(-2.3121,-2.1464,-3.2792,0.526,-0.0599,0.8484,-0.7986,-0.3778,0.4685,0.2924,-0.924,-0.2466) },
				att0 = { part = nil, cf = CFrame.new(-2.3552,-2.9383,-5.4384,0.5379,-0.8407,-0.0621,-0.7934,-0.4799,-0.3744,0.285,0.2507,-0.9252) },
				path = { {0, CFrame.new(-2.3121,-2.1464,-3.2792,0.526,-0.0599,0.8484,-0.7986,-0.3778,0.4685,0.2924,-0.924,-0.2466)}, {0.050905, CFrame.new(-3.7864,1.8121,-1.8787,-0.4246,-0.4604,0.7796,-0.2908,0.8848,0.3641,-0.8574,-0.0721,-0.5095)}, {0.121779, CFrame.new(-3.4074,0.9373,-1.3305,-0.7373,-0.4739,0.4816,-0.0866,0.7732,0.6283,-0.67,0.4215,-0.611)}, {0.180952, CFrame.new(-3.2019,0.7422,-6.4244,0.099,-0.938,0.3322,0.8114,0.2693,0.5188,-0.5761,0.2182,0.7877)}, {0.25094, CFrame.new(3.6489,1.7556,-4.6481,-0.2535,0.7001,-0.6676,0.9608,0.2625,-0.0895,0.1126,-0.664,-0.7392)}, {0.302769, CFrame.new(2.4559,2.1936,-2.3363,-0.2727,0.9425,0.1935,0.9279,0.3108,-0.2062,-0.2544,0.1233,-0.9592)}, {0.380587, CFrame.new(3.5638,1.7084,-5.2207,-0.254,0.9389,-0.2324,0.9624,0.2694,0.0365,0.0969,-0.2144,-0.9719)} },
				props = {
					{"Texture", "rbxassetid://13038979084"},
					{"TextureLength", 1},
					{"TextureMode", Enum.TextureMode.Stretch},
					{"Color", ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.new(0.654902,0.490196,0.796079)),ColorSequenceKeypoint.new(1,Color3.new(0.654902,0.490196,0.796079))})},
					{"Transparency", NumberSequence.new({NumberSequenceKeypoint.new(0,0,0),NumberSequenceKeypoint.new(1,1,0)})},
					{"LightEmission", 0},
					{"LightInfluence", 0},
					{"Lifetime", 0.08},
					{"MinLength", 0.1},
					{"MaxLength", 0},
					{"WidthScale", NumberSequence.new({NumberSequenceKeypoint.new(0,1,0),NumberSequenceKeypoint.new(1,1,0)})},
					{"FaceCamera", false},
				} },

			-- [54] SFX  "Water"  (starts at 5.94s)
			{ t = 5.94347, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [55] SFX  "Water"  (starts at 5.94s)
			{ t = 5.94373, kind = "sfx", name = "Water", dur = 0.531565, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [56] VFX Trail "Trail"  (starts at 6.09s)
			{ t = 6.09489, kind = "vfx", class = "Trail", name = "Trail", enabled = true, dur = 0.424578,
				mount = { part = nil, cf = CFrame.new(3.1826,1.9549,3.2874,-0.3022,0.9532,0.0007,0.9515,0.3017,-0.0595,-0.057,-0.0173,-0.9982) },
				att0 = { part = nil, cf = CFrame.new(5.3785,2.6199,3.1242,-0.2982,-0.0049,0.9545,0.9518,0.0732,0.2977,-0.0713,0.9973,-0.0171) },
				path = { {0, CFrame.new(3.1826,1.9549,3.2874,-0.3022,0.9532,0.0007,0.9515,0.3017,-0.0595,-0.057,-0.0173,-0.9982)}, {0.0537275, CFrame.new(2.8528,1.7633,1.8624,-0.145,0.9894,0.0051,0.9624,0.1422,-0.2315,-0.2298,-0.0286,-0.9728)}, {0.109777, CFrame.new(2.901,0.8624,-0.3426,0.0812,0.8287,-0.5538,0.9847,-0.1527,-0.0843,-0.1544,-0.5384,-0.8284)}, {0.166205, CFrame.new(2.6612,0.8595,-2.569,0.116,0.4944,-0.8614,0.9895,-0.1328,0.0571,-0.0862,-0.859,-0.5046)}, {0.229342, CFrame.new(2.1909,0.678,-3.9359,0.2326,0.1997,-0.9518,0.9668,-0.1535,0.2041,-0.1054,-0.9678,-0.2288)}, {0.290562, CFrame.new(2.0305,0.7124,-4.3324,0.2017,0.1033,-0.974,0.9726,-0.1383,0.1867,-0.1154,-0.985,-0.1284)}, {0.360734, CFrame.new(1.8465,0.7643,-4.73,0.1667,0.0149,-0.9859,0.9776,-0.133,0.1633,-0.1287,-0.991,-0.0367)}, {0.423473, CFrame.new(2.4546,1.1622,-8.0316,0.6068,0.1294,-0.7842,0.745,0.2511,0.6179,0.2769,-0.9593,0.056)}, {0.493129, CFrame.new(0.6543,0.2634,-9.9359,0.9607,-0.0079,-0.2774,0.2769,-0.0397,0.9601,-0.0186,-0.9992,-0.036)} },
				props = {
					{"Texture", "rbxassetid://13038979084"},
					{"TextureLength", 1},
					{"TextureMode", Enum.TextureMode.Stretch},
					{"Color", ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.new(0.654902,0.490196,0.796079)),ColorSequenceKeypoint.new(1,Color3.new(0.654902,0.490196,0.796079))})},
					{"Transparency", NumberSequence.new({NumberSequenceKeypoint.new(0,0,0),NumberSequenceKeypoint.new(1,1,0)})},
					{"LightEmission", 0},
					{"LightInfluence", 0},
					{"Lifetime", 0.08},
					{"MinLength", 0.1},
					{"MaxLength", 0},
					{"WidthScale", NumberSequence.new({NumberSequenceKeypoint.new(0,1,0),NumberSequenceKeypoint.new(1,1,0)})},
					{"FaceCamera", false},
				} },

			-- [57] SFX  "Water"  (starts at 6.12s)
			{ t = 6.11507, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [58] SFX  "Water"  (starts at 6.12s)
			{ t = 6.11551, kind = "sfx", name = "Water", dur = 0.590627, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [59] SFX  "Water"  (starts at 6.47s)
			{ t = 6.47331, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [60] SFX  "Water"  (starts at 6.47s)
			{ t = 6.47352, kind = "sfx", name = "Water", dur = 0.531565, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [61] SFX  "Water"  (starts at 6.80s)
			{ t = 6.80035, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [62] SFX  "Water"  (starts at 6.80s)
			{ t = 6.80082, kind = "sfx", name = "Water", dur = 0.590627, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [63] SFX  "Water"  (starts at 7.99s)
			{ t = 7.98757, kind = "sfx", name = "Water", dur = 3,
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

			-- [64] SFX  "Water"  (starts at 7.99s)
			{ t = 7.98776, kind = "sfx", name = "Water", dur = 0.590627, pos = true,
				mount = { part = "HumanoidRootPart", cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), rcf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"SoundId", "rbxassetid://5639243489"},
					{"Volume", 0.5},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

}
end,
}
data[9] = { length = 0.3333,
frames = function()
return {
	{ dt = 0, j = {
		["Right Shoulder"] = CFrame.new(0.9359,0.4303,-0.339,0.5816,-0.8134,-0.0116,-0.0492,-0.0209,-0.9986,0.812,0.5813,-0.0522), -- Right Arm rot 93, -1, 54
		["Left Shoulder"] = CFrame.new(0.6353,-0.8819,-0.4176,0.7392,0.6049,0.296,-0.5446,0.2784,0.7912,0.3962,-0.746,0.5352), -- Left Arm rot -56, 17, -39
		["Neck"] = CFrame.new(0,0,0,0.4576,0.8612,-0.2213,-0.8732,0.4822,0.0709,0.1678,0.1608,0.9726), -- Head rot -4, -13, -62
		["RootJoint"] = CFrame.new(0,0.1427,-0.1353,0.3542,-0.8276,0.4355,0.9294,0.3632,-0.0657,-0.1038,0.428,0.8978), -- Torso rot 4, 26, 67
		["Ring"] = CFrame.new(-0.3767,0.4439,0.0561,-0.1705,0.9776,0.1235,-0.9776,-0.1521,-0.1456,-0.1235,-0.1456,0.9816), -- Ring rot 8, 7, -100
		["Middle"] = CFrame.new(-0.4486,0.3782,-0.0153,0.1683,0.9849,-0.0398,-0.9849,0.1696,0.0336,0.0398,0.0336,0.9986), -- Middle rot -2, -2, -80
		["Little"] = CFrame.new(-0.336,0.4006,-0.1437,-0.232,0.9156,-0.3284,-0.9156,-0.0916,0.3915,0.3284,0.3915,0.8596), -- Little rot -24, -19, -104
		["Thumb"] = CFrame.new(0.0751,0.3814,0.1356,-0.9334,-0.338,-0.1202,0.338,-0.7164,-0.6103,0.1202,-0.6103,0.783), -- Thumb rot 38, -7, 160
		["Index"] = CFrame.new(-0.3474,0.3956,0.2452,-0.2845,0.8149,0.5051,-0.8149,0.072,-0.5752,-0.5051,-0.5752,0.6435), -- Index rot 42, 30, -109
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
		["Weld"] = CFrame.new(0.0062,0,0,0.9999,0.0092,-0.0085,-0.0092,1,0,0.0085,0,1), -- Handle rot 0, 0, -1
	} },
	{ dt = 0.0303, j = {
		["Right Shoulder"] = CFrame.new(0.8376,0.1231,-0.7326,0.1757,-0.7039,0.6882,0.8938,-0.1789,-0.4112,0.4126,0.6874,0.5978), -- Right Arm rot 35, 43, 76
		["Left Shoulder"] = CFrame.new(0.6353,-0.8819,-0.4176,0.7682,0.3602,0.5293,-0.6014,0.1222,0.7896,0.2197,-0.9248,0.3105), -- Left Arm rot -69, 32, -25
		["Neck"] = CFrame.new(0,0,0,0.4466,0.8348,-0.3218,-0.8544,0.5047,0.1234,0.2654,0.2199,0.9387), -- Head rot -7, -19, -62
		["RootJoint"] = CFrame.new(0,0.2918,-0.1529,0.3458,-0.8195,0.457,0.924,0.3821,-0.0139,-0.1633,0.4271,0.8894), -- Torso rot 1, 27, 67
		["Ring"] = CFrame.new(-0.3767,0.4439,0.0561,-0.1705,0.9776,0.1235,-0.9776,-0.1521,-0.1456,-0.1235,-0.1456,0.9816), -- Ring rot 8, 7, -100
		["Middle"] = CFrame.new(-0.4486,0.3782,-0.0153,0.1683,0.9849,-0.0398,-0.9849,0.1696,0.0336,0.0398,0.0336,0.9986), -- Middle rot -2, -2, -80
		["Little"] = CFrame.new(-0.336,0.4006,-0.1437,-0.232,0.9156,-0.3284,-0.9156,-0.0916,0.3915,0.3284,0.3915,0.8596), -- Little rot -24, -19, -104
		["Thumb"] = CFrame.new(0.0751,0.3814,0.1356,-0.9334,-0.338,-0.1202,0.338,-0.7164,-0.6103,0.1202,-0.6103,0.783), -- Thumb rot 38, -7, 160
		["Index"] = CFrame.new(-0.3474,0.3956,0.2452,-0.2845,0.8148,0.505,-0.8149,0.072,-0.5752,-0.505,-0.5752,0.6435), -- Index rot 42, 30, -109
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
		["Weld"] = CFrame.new(0.0062,0,0,0.9999,0.0092,-0.0085,-0.0092,1,0,0.0085,0,1), -- Handle rot 0, 0, -1
	} },
	{ dt = 0.0303, j = {
		["Right Shoulder"] = CFrame.new(0.7393,-0.1841,-1.1261,-0.6165,-0.5554,0.5581,0.7141,-0.0959,0.6934,-0.3316,0.8261,0.4557), -- Right Arm rot -57, 34, 138
		["Left Shoulder"] = CFrame.new(0.6353,-0.8819,-0.4176,0.7334,0.0568,0.6774,-0.6778,-0.015,0.7351,0.0519,-0.9983,0.0275), -- Left Arm rot -88, 43, -4
		["Neck"] = CFrame.new(0,0,0,0.4564,0.797,-0.3955,-0.8269,0.5441,0.142,0.3284,0.2623,0.9074), -- Head rot -9, -23, -60
		["RootJoint"] = CFrame.new(0,0.4656,-0.1906,0.3398,-0.7964,0.5002,0.9111,0.4108,0.0352,-0.2335,0.4438,0.8652), -- Torso rot -2, 30, 67
		["Ring"] = CFrame.new(-0.3767,0.4439,0.0561,-0.1705,0.9776,0.1235,-0.9776,-0.1521,-0.1456,-0.1235,-0.1456,0.9816), -- Ring rot 8, 7, -100
		["Middle"] = CFrame.new(-0.4486,0.3782,-0.0153,0.1683,0.9849,-0.0398,-0.9849,0.1696,0.0336,0.0398,0.0336,0.9986), -- Middle rot -2, -2, -80
		["Little"] = CFrame.new(-0.336,0.4006,-0.1437,-0.232,0.9156,-0.3284,-0.9156,-0.0916,0.3915,0.3284,0.3915,0.8596), -- Little rot -24, -19, -104
		["Thumb"] = CFrame.new(0.0751,0.3814,0.1356,-0.9334,-0.338,-0.1202,0.338,-0.7164,-0.6103,0.1202,-0.6103,0.783), -- Thumb rot 38, -7, 160
		["Index"] = CFrame.new(-0.3474,0.3956,0.2452,-0.2845,0.8148,0.505,-0.8149,0.072,-0.5752,-0.505,-0.5752,0.6435), -- Index rot 42, 30, -109
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
		["Weld"] = CFrame.new(0.0062,0,0,0.9999,0.0092,-0.0085,-0.0092,1,0,0.0085,0,1), -- Handle rot 0, 0, -1
	} },
	{ dt = 0.0303, j = {
		["Right Shoulder"] = CFrame.new(0.694,-0.3448,-1.2101,-0.8111,-0.4814,0.3322,0.3706,0.0165,0.9286,-0.4525,0.8763,0.165), -- Right Arm rot -80, 19, 149
		["Left Shoulder"] = CFrame.new(0.584,-0.9427,-0.422,0.7145,-0.1543,0.6824,-0.6958,-0.0543,0.7162,-0.0735,-0.9865,-0.1461), -- Left Arm rot -102, 43, 12
		["Neck"] = CFrame.new(0,0,0,0.4805,0.7532,-0.4492,-0.7983,0.5877,0.1316,0.3631,0.2953,0.8837), -- Head rot -8, -27, -57
		["RootJoint"] = CFrame.new(0,0.5196,-0.2299,0.3338,-0.7663,0.549,0.8936,0.4426,0.0745,-0.3001,0.4657,0.8325), -- Torso rot -5, 33, 66
		["Ring"] = CFrame.new(-0.3767,0.4439,0.0561,-0.1705,0.9776,0.1235,-0.9776,-0.1521,-0.1456,-0.1235,-0.1456,0.9816), -- Ring rot 8, 7, -100
		["Middle"] = CFrame.new(-0.4486,0.3782,-0.0153,0.1683,0.9849,-0.0398,-0.9849,0.1696,0.0336,0.0398,0.0336,0.9986), -- Middle rot -2, -2, -80
		["Little"] = CFrame.new(-0.336,0.4006,-0.1437,-0.232,0.9156,-0.3284,-0.9156,-0.0916,0.3915,0.3284,0.3915,0.8596), -- Little rot -24, -19, -104
		["Thumb"] = CFrame.new(0.0751,0.3814,0.1356,-0.9334,-0.338,-0.1202,0.338,-0.7164,-0.6103,0.1202,-0.6103,0.783), -- Thumb rot 38, -7, 160
		["Index"] = CFrame.new(-0.3474,0.3956,0.2452,-0.2845,0.8148,0.505,-0.8149,0.072,-0.5752,-0.505,-0.5752,0.6435), -- Index rot 42, 30, -109
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
		["Weld"] = CFrame.new(0.0062,0,0,0.9999,0.0092,-0.0085,-0.0092,1,0,0.0085,0,1), -- Handle rot 0, 0, -1
	} },
	{ dt = 0.0303, j = {
		["Right Shoulder"] = CFrame.new(0.6619,-0.4689,-1.2166,-0.8878,-0.4194,0.1897,0.1527,0.1204,0.9809,-0.4342,0.8998,-0.0429), -- Right Arm rot -93, 11, 155
		["Left Shoulder"] = CFrame.new(0.5198,-1.0187,-0.4275,0.6892,-0.3324,0.6438,-0.6994,-0.0731,0.711,-0.1893,-0.9403,-0.2829), -- Left Arm rot -112, 40, 26
		["Neck"] = CFrame.new(0,0,0,0.5102,0.7094,-0.4863,-0.775,0.6244,0.0978,0.373,0.327,0.8683), -- Head rot -6, -29, -54
		["RootJoint"] = CFrame.new(0,0.4327,-0.2569,0.3292,-0.7388,0.5881,0.8772,0.4697,0.0991,-0.3494,0.4833,0.8027), -- Torso rot -7, 36, 66
		["Ring"] = CFrame.new(-0.3767,0.4439,0.0561,-0.1705,0.9776,0.1235,-0.9776,-0.1521,-0.1456,-0.1235,-0.1456,0.9816), -- Ring rot 8, 7, -100
		["Middle"] = CFrame.new(-0.4486,0.3782,-0.0153,0.1683,0.9849,-0.0398,-0.9849,0.1696,0.0336,0.0398,0.0336,0.9986), -- Middle rot -2, -2, -80
		["Little"] = CFrame.new(-0.336,0.4006,-0.1437,-0.232,0.9156,-0.3284,-0.9156,-0.0916,0.3915,0.3284,0.3915,0.8596), -- Little rot -24, -19, -104
		["Thumb"] = CFrame.new(0.0751,0.3814,0.1356,-0.9334,-0.338,-0.1202,0.338,-0.7164,-0.6103,0.1202,-0.6103,0.783), -- Thumb rot 38, -7, 160
		["Index"] = CFrame.new(-0.3474,0.3956,0.2452,-0.2845,0.8148,0.505,-0.8149,0.072,-0.5752,-0.505,-0.5752,0.6435), -- Index rot 42, 30, -109
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
		["Weld"] = CFrame.new(0.0062,0,0,0.9999,0.0092,-0.0085,-0.0092,1,0,0.0085,0,1), -- Handle rot 0, 0, -1
	} },
	{ dt = 0.0303, j = {
		["Right Shoulder"] = CFrame.new(0.6609,-0.5422,-1.2302,-0.8696,-0.4205,0.2587,0.1402,0.292,0.9461,-0.4734,0.859,-0.195), -- Right Arm rot -102, 15, 154
		["Left Shoulder"] = CFrame.new(0.4556,-1.0948,-0.433,0.6432,-0.4991,0.5807,-0.7052,-0.0905,0.7033,-0.2984,-0.8618,-0.4102), -- Left Arm rot -120, 35, 38
		["Neck"] = CFrame.new(0,0,0,0.5369,0.6725,-0.5094,-0.7631,0.6446,0.0466,0.3597,0.3637,0.8593), -- Head rot -3, -31, -51
		["RootJoint"] = CFrame.new(0,0.2638,-0.2659,0.3327,-0.7247,0.6034,0.8675,0.4861,0.1055,-0.3697,0.4884,0.7904), -- Torso rot -8, 37, 65
		["Ring"] = CFrame.new(-0.3767,0.4439,0.0561,-0.1705,0.9776,0.1235,-0.9776,-0.1521,-0.1456,-0.1235,-0.1456,0.9816), -- Ring rot 8, 7, -100
		["Middle"] = CFrame.new(-0.4486,0.3782,-0.0153,0.1683,0.9849,-0.0398,-0.9849,0.1696,0.0336,0.0398,0.0336,0.9986), -- Middle rot -2, -2, -80
		["Little"] = CFrame.new(-0.336,0.4006,-0.1437,-0.232,0.9156,-0.3284,-0.9156,-0.0916,0.3915,0.3284,0.3915,0.8596), -- Little rot -24, -19, -104
		["Thumb"] = CFrame.new(0.0751,0.3814,0.1356,-0.9334,-0.338,-0.1202,0.338,-0.7164,-0.6103,0.1202,-0.6103,0.783), -- Thumb rot 38, -7, 160
		["Index"] = CFrame.new(-0.3474,0.3956,0.2452,-0.2845,0.8148,0.505,-0.8149,0.072,-0.5752,-0.505,-0.5752,0.6435), -- Index rot 42, 30, -109
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
		["Weld"] = CFrame.new(0.0062,0,0,0.9999,0.0092,-0.0085,-0.0092,1,0,0.0085,0,1), -- Handle rot 0, 0, -1
	} },
	{ dt = 0.0303, j = {
		["Right Shoulder"] = CFrame.new(0.6807,-0.5817,-1.2483,-0.7781,-0.4149,0.4716,0.2412,0.4959,0.8342,-0.5799,0.7629,-0.2858), -- Right Arm rot -109, 28, 152
		["Left Shoulder"] = CFrame.new(0.3914,-1.1708,-0.4385,0.5779,-0.6485,0.4954,-0.7129,-0.1058,0.6932,-0.3971,-0.7538,-0.5235), -- Left Arm rot -127, 30, 48
		["Neck"] = CFrame.new(0,0,0,0.6131,0.6074,-0.5052,-0.7229,0.6892,-0.0487,0.3186,0.395,0.8616), -- Head rot 3, -30, -45
		["RootJoint"] = CFrame.new(0,0.0429,-0.2381,0.4446,-0.6996,0.5593,0.8113,0.5792,0.0795,-0.3796,0.4184,0.8252), -- Torso rot -6, 34, 58
		["Ring"] = CFrame.new(-0.3767,0.4439,0.0561,-0.1705,0.9776,0.1235,-0.9776,-0.1521,-0.1456,-0.1235,-0.1456,0.9816), -- Ring rot 8, 7, -100
		["Middle"] = CFrame.new(-0.4486,0.3782,-0.0153,0.1683,0.9849,-0.0398,-0.9849,0.1696,0.0336,0.0398,0.0336,0.9986), -- Middle rot -2, -2, -80
		["Little"] = CFrame.new(-0.336,0.4006,-0.1437,-0.232,0.9156,-0.3284,-0.9156,-0.0916,0.3915,0.3284,0.3915,0.8596), -- Little rot -24, -19, -104
		["Thumb"] = CFrame.new(0.0751,0.3814,0.1356,-0.9334,-0.338,-0.1202,0.338,-0.7164,-0.6103,0.1202,-0.6103,0.783), -- Thumb rot 38, -7, 160
		["Index"] = CFrame.new(-0.3474,0.3956,0.2452,-0.2845,0.8148,0.505,-0.8149,0.072,-0.5752,-0.505,-0.5752,0.6435), -- Index rot 42, 30, -109
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
		["Weld"] = CFrame.new(0.0062,0,0,0.9999,0.0092,-0.0085,-0.0092,1,0,0.0085,0,1), -- Handle rot 0, 0, -1
	} },
	{ dt = 0.0303, j = {
		["Right Shoulder"] = CFrame.new(1.07,-0.5985,-0.809,-0.5753,-0.6525,0.4932,0.2211,0.4564,0.8618,-0.7875,0.6049,-0.1183), -- Right Arm rot -98, 30, 131
		["Left Shoulder"] = CFrame.new(0.5038,-0.7974,-0.293,0.705,-0.029,0.7086,-0.7027,0.1067,0.7035,-0.096,-0.9939,0.0548), -- Left Arm rot -86, 45, 2
		["Neck"] = CFrame.new(0,0,0,0.8801,0.2151,-0.4233,-0.3629,0.8797,-0.3074,0.3063,0.4242,0.8522), -- Head rot 20, -25, -14
		["RootJoint"] = CFrame.new(0,-0.2419,-0.1677,0.7872,-0.398,0.4712,0.4003,0.9109,0.1006,-0.4692,0.1094,0.8763), -- Torso rot -7, 28, 27
		["Ring"] = CFrame.new(-0.3767,0.4439,0.0561,-0.1705,0.9776,0.1235,-0.9776,-0.1521,-0.1456,-0.1235,-0.1456,0.9816), -- Ring rot 8, 7, -100
		["Middle"] = CFrame.new(-0.4486,0.3782,-0.0153,0.1683,0.9849,-0.0398,-0.9849,0.1696,0.0336,0.0398,0.0336,0.9986), -- Middle rot -2, -2, -80
		["Little"] = CFrame.new(-0.336,0.4006,-0.1437,-0.232,0.9156,-0.3284,-0.9156,-0.0916,0.3915,0.3284,0.3915,0.8596), -- Little rot -24, -19, -104
		["Thumb"] = CFrame.new(0.0751,0.3814,0.1356,-0.9334,-0.338,-0.1202,0.338,-0.7164,-0.6103,0.1202,-0.6103,0.783), -- Thumb rot 38, -7, 160
		["Index"] = CFrame.new(-0.3474,0.3956,0.2452,-0.2845,0.8148,0.505,-0.8149,0.072,-0.5752,-0.505,-0.5752,0.6435), -- Index rot 42, 30, -109
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
		["Weld"] = CFrame.new(0.0062,0,0,0.9999,0.0092,-0.0085,-0.0092,1,0,0.0085,0,1), -- Handle rot 0, 0, -1
	} },
	{ dt = 0.0303, j = {
		["Right Shoulder"] = CFrame.new(1.3901,-0.2398,-0.2149,-0.2672,-0.957,0.1131,-0.0439,0.1293,0.9906,-0.9627,0.2597,-0.0765), -- Right Arm rot -94, 6, 106
		["Left Shoulder"] = CFrame.new(0.4054,-0.6538,-0.1948,0.5465,0.2773,0.7902,-0.834,0.0949,0.5435,0.0757,-0.9561,0.2831), -- Left Arm rot -62, 52, -27
		["Neck"] = CFrame.new(0,0,0,0.7211,-0.6863,-0.0949,0.5542,0.6536,-0.5155,0.4158,0.3191,0.8516), -- Head rot 31, -5, 44
		["RootJoint"] = CFrame.new(0,-0.4599,-0.062,0.6933,0.6078,0.3872,-0.6916,0.7122,0.1206,-0.2024,-0.3514,0.9141), -- Torso rot -8, 23, -41
		["Ring"] = CFrame.new(-0.3767,0.4439,0.0561,-0.1705,0.9776,0.1235,-0.9776,-0.1521,-0.1456,-0.1235,-0.1456,0.9816), -- Ring rot 8, 7, -100
		["Middle"] = CFrame.new(-0.4486,0.3782,-0.0153,0.1683,0.9849,-0.0398,-0.9849,0.1696,0.0336,0.0398,0.0336,0.9986), -- Middle rot -2, -2, -80
		["Little"] = CFrame.new(-0.336,0.4006,-0.1437,-0.232,0.9156,-0.3284,-0.9156,-0.0916,0.3915,0.3284,0.3915,0.8596), -- Little rot -24, -19, -104
		["Thumb"] = CFrame.new(0.0751,0.3814,0.1356,-0.9334,-0.338,-0.1202,0.338,-0.7164,-0.6103,0.1202,-0.6103,0.783), -- Thumb rot 38, -7, 160
		["Index"] = CFrame.new(-0.3474,0.3956,0.2452,-0.2845,0.8148,0.505,-0.8149,0.072,-0.5752,-0.505,-0.5752,0.6435), -- Index rot 42, 30, -109
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
		["Weld"] = CFrame.new(0.0062,0,0,0.9999,0.0092,-0.0085,-0.0092,1,0,0.0085,0,1), -- Handle rot 0, 0, -1
	} },
	{ dt = 0.0303, j = {
		["Right Shoulder"] = CFrame.new(0.8902,-0.2457,0.3209,0.2644,-0.9383,-0.2228,-0.1709,-0.273,0.9467,-0.9492,-0.2122,-0.2325), -- Right Arm rot -104, -13, 74
		["Left Shoulder"] = CFrame.new(0.2682,-0.5551,-0.1063,0.3093,0.4812,0.8202,-0.9348,-0.0045,0.3551,0.1746,-0.8766,0.4485), -- Left Arm rot -38, 55, -57
		["Neck"] = CFrame.new(0,0,0,0.286,-0.9437,0.1661,0.8602,0.1765,-0.4784,0.4222,0.2797,0.8623), -- Head rot 29, 10, 73
		["RootJoint"] = CFrame.new(0,-0.2838,0.052,0.2558,0.9358,0.2428,-0.9651,0.2325,0.1207,0.0565,-0.2652,0.9625), -- Torso rot -7, 14, -75
		["Ring"] = CFrame.new(-0.3767,0.4439,0.0561,-0.1705,0.9776,0.1235,-0.9776,-0.1521,-0.1456,-0.1235,-0.1456,0.9816), -- Ring rot 8, 7, -100
		["Middle"] = CFrame.new(-0.4486,0.3782,-0.0153,0.1683,0.9849,-0.0398,-0.9849,0.1696,0.0336,0.0398,0.0336,0.9986), -- Middle rot -2, -2, -80
		["Little"] = CFrame.new(-0.336,0.4006,-0.1437,-0.232,0.9156,-0.3284,-0.9156,-0.0916,0.3915,0.3284,0.3915,0.8596), -- Little rot -24, -19, -104
		["Thumb"] = CFrame.new(0.0751,0.3814,0.1356,-0.9334,-0.338,-0.1202,0.338,-0.7164,-0.6103,0.1202,-0.6103,0.783), -- Thumb rot 38, -7, 160
		["Index"] = CFrame.new(-0.3474,0.3956,0.2452,-0.2845,0.8148,0.505,-0.8149,0.072,-0.5752,-0.505,-0.5752,0.6435), -- Index rot 42, 30, -109
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
		["Weld"] = CFrame.new(0.0062,0,0,0.9999,0.0092,-0.0085,-0.0092,1,0,0.0085,0,1), -- Handle rot 0, 0, -1
	} },
	{ dt = 0.0303, j = {
		["Right Shoulder"] = CFrame.new(0.1539,-0.1816,0.5091,0.9281,-0.3283,-0.1756,0.0609,-0.3313,0.9416,-0.3673,-0.8846,-0.2875), -- Right Arm rot -107, -10, 19
		["Left Shoulder"] = CFrame.new(0.1451,-0.4823,-0.0271,0.0374,0.6508,0.7584,-0.9692,-0.1612,0.1862,0.2434,-0.742,0.6247), -- Left Arm rot -17, 49, -87
		["Neck"] = CFrame.new(0,0,0,0.221,-0.9534,0.2054,0.9237,0.1371,-0.3576,0.3128,0.2688,0.911), -- Head rot 21, 12, 77
		["RootJoint"] = CFrame.new(0,-0.0035,0.0373,0.236,0.9676,0.0897,-0.9694,0.2281,0.0903,0.0669,-0.1083,0.9919), -- Torso rot -5, 5, -76
		["Ring"] = CFrame.new(-0.3767,0.4439,0.0561,-0.1705,0.9776,0.1235,-0.9776,-0.1521,-0.1456,-0.1235,-0.1456,0.9816), -- Ring rot 8, 7, -100
		["Middle"] = CFrame.new(-0.4486,0.3782,-0.0153,0.1683,0.9849,-0.0398,-0.9849,0.1696,0.0336,0.0398,0.0336,0.9986), -- Middle rot -2, -2, -80
		["Little"] = CFrame.new(-0.336,0.4006,-0.1437,-0.232,0.9156,-0.3284,-0.9156,-0.0916,0.3915,0.3284,0.3915,0.8596), -- Little rot -24, -19, -104
		["Thumb"] = CFrame.new(0.0751,0.3814,0.1356,-0.9334,-0.338,-0.1202,0.338,-0.7164,-0.6103,0.1202,-0.6103,0.783), -- Thumb rot 38, -7, 160
		["Index"] = CFrame.new(-0.3474,0.3956,0.2452,-0.2845,0.8148,0.505,-0.8149,0.072,-0.5752,-0.505,-0.5752,0.6435), -- Index rot 42, 30, -109
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
		["Weld"] = CFrame.new(0.0062,0,0,0.9999,0.0092,-0.0085,-0.0092,1,0,0.0085,0,1), -- Handle rot 0, 0, -1
	} },
	{ dt = 0.0303, j = {
		["Right Shoulder"] = CFrame.new(-0.5824,-0.1175,0.6972,0.8186,0.5649,-0.104,0.2437,-0.1777,0.9534,0.5201,-0.8058,-0.2831), -- Right Arm rot -107, -6, -35
		["Left Shoulder"] = CFrame.new(0.1492,-0.6433,-0.0304,-0.2984,0.815,0.4967,-0.8636,-0.4521,0.2229,0.4063,-0.3625,0.8388), -- Left Arm rot -15, 30, -110
		["Neck"] = CFrame.new(0,0,0,0.3167,-0.9347,0.1613,0.9166,0.2578,-0.3057,0.2441,0.2446,0.9384), -- Head rot 18, 9, 71
		["RootJoint"] = CFrame.new(0,0.0847,-0.0313,0.3324,0.943,0.0169,-0.9429,0.3319,0.0278,0.0206,-0.0251,0.9995), -- Torso rot -2, 1, -71
		["Ring"] = CFrame.new(-0.3767,0.4439,0.0561,-0.1705,0.9776,0.1235,-0.9776,-0.1521,-0.1456,-0.1235,-0.1456,0.9816), -- Ring rot 8, 7, -100
		["Middle"] = CFrame.new(-0.4486,0.3782,-0.0153,0.1683,0.9849,-0.0398,-0.9849,0.1696,0.0336,0.0398,0.0336,0.9986), -- Middle rot -2, -2, -80
		["Little"] = CFrame.new(-0.336,0.4006,-0.1437,-0.232,0.9156,-0.3284,-0.9156,-0.0916,0.3915,0.3284,0.3915,0.8596), -- Little rot -24, -19, -104
		["Thumb"] = CFrame.new(0.0751,0.3814,0.1356,-0.9334,-0.338,-0.1202,0.338,-0.7164,-0.6103,0.1202,-0.6103,0.783), -- Thumb rot 38, -7, 160
		["Index"] = CFrame.new(-0.3474,0.3956,0.2452,-0.2845,0.8149,0.5051,-0.8149,0.072,-0.5752,-0.5051,-0.5752,0.6435), -- Index rot 42, 30, -109
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
		["Weld"] = CFrame.new(0.0062,0,0,0.9999,0.0092,-0.0085,-0.0092,1,0,0.0085,0,1), -- Handle rot 0, 0, -1
	} },
}
end,
}
data[10] = { length = 0.9206,
frames = function()
return {
	{ dt = 0, j = {
		["Right Shoulder"] = CFrame.new(-0.5824,-0.1175,0.6972,0.8186,0.5649,-0.104,0.2437,-0.1777,0.9534,0.5201,-0.8058,-0.2831), -- Right Arm rot -107, -6, -35
		["Left Shoulder"] = CFrame.new(0.1492,-0.6433,-0.0304,-0.2984,0.815,0.4967,-0.8636,-0.4521,0.2229,0.4063,-0.3625,0.8388), -- Left Arm rot -15, 30, -110
		["Right Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Right Leg rot 0, 0, 0
		["Left Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Left Leg rot 0, 0, 0
		["Neck"] = CFrame.new(0,0,0,0.3167,-0.9347,0.1613,0.9166,0.2578,-0.3057,0.2441,0.2446,0.9384), -- Head rot 18, 9, 71
		["RootJoint"] = CFrame.new(0,0.0847,-0.0313,0.3324,0.943,0.0169,-0.9429,0.3319,0.0278,0.0206,-0.0251,0.9995), -- Torso rot -2, 1, -71
		["Ring"] = CFrame.new(0.0001,0,0,1,0,0,0,1,0,0,0,1), -- Ring rot 0, 0, 0
		["Middle"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Middle rot 0, 0, 0
		["Little"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Little rot 0, 0, 0
		["Thumb"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Thumb rot 0, 0, 0
		["Index"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Index rot 0, 0, 0
		["Wrap"] = CFrame.new(0.0647,0.0043,0,0.9911,-0.1332,-0.0001,0.1332,0.9911,0,0.0001,0,1), -- Wrap rot 0, 0, 8
		["Weld"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Handle rot 0, 0, 0
		["Holder"] = CFrame.new(0,0,0,1,-0.0001,0.0001,0.0001,1,0,-0.0001,0,1), -- Holder rot 0, 0, 0
	} },
	{ dt = 0.0661, j = {
		["Right Shoulder"] = CFrame.new(-0.5665,-0.142,0.7883,0.9564,-0.2918,0.0129,-0.0631,-0.163,0.9846,-0.2852,-0.9425,-0.1743), -- Right Arm rot -100, 1, 17
		["Left Shoulder"] = CFrame.new(-0.121,-0.1579,0.2663,0.5932,0.7541,0.2819,-0.6049,0.1864,0.7742,0.5312,-0.6298,0.5667), -- Left Arm rot -54, 16, -52
		["Right Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Right Leg rot 0, 0, 0
		["Left Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Left Leg rot 0, 0, 0
		["Neck"] = CFrame.new(0,0,0,0.5026,-0.8416,0.1976,0.8554,0.5172,0.0272,-0.1251,0.1554,0.9799), -- Head rot -2, 11, 59
		["RootJoint"] = CFrame.new(0,0.4616,-0.1115,0.0096,0.9799,-0.1992,-0.9963,-0.0077,-0.0858,-0.0857,0.1993,0.9762), -- Torso rot 5, -11, -89
		["Ring"] = CFrame.new(0.0001,0,0,1,0,0,0,1,0,0,0,1), -- Ring rot 0, 0, 0
		["Middle"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Middle rot 0, 0, 0
		["Little"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Little rot 0, 0, 0
		["Thumb"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Thumb rot 0, 0, 0
		["Index"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Index rot 0, 0, 0
		["Wrap"] = CFrame.new(0.0006,0,0,0.9953,-0.0872,-0.0422,0.0402,0.7678,-0.6394,0.0882,0.6347,0.7677), -- Wrap rot 40, -2, 5
		["Weld"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Handle rot 0, 0, 0
		["Holder"] = CFrame.new(0,0,0,1,0,0,0,0.9183,0.3959,0,-0.3959,0.9183), -- Holder rot -23, 0, 0
	} },
	{ dt = 0.0661, j = {
		["Right Shoulder"] = CFrame.new(-0.5535,-0.1426,0.6041,0.9642,-0.2097,0.1625,-0.1816,-0.0752,0.9805,-0.1934,-0.9749,-0.1105), -- Right Arm rot -96, 9, 12
		["Left Shoulder"] = CFrame.new(-0.0701,-0.1609,0.2843,0.2731,0.9211,0.2776,-0.6271,-0.0484,0.7775,0.7295,-0.3864,0.5643), -- Left Arm rot -54, 16, -73
		["Right Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Right Leg rot 0, 0, 0
		["Left Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Left Leg rot 0, 0, 0
		["Neck"] = CFrame.new(0,0,0,0.3886,-0.9177,0.0827,0.9159,0.3945,0.0738,-0.1003,0.0471,0.9938), -- Head rot -4, 5, 67
		["RootJoint"] = CFrame.new(0.0595,0.7105,-0.0052,0.1908,0.973,-0.13,-0.9784,0.1777,-0.1061,-0.0802,0.1475,0.9858), -- Torso rot 6, -7, -79
		["Ring"] = CFrame.new(0.0001,0,0,1,0,0,0,1,0,0,0,1), -- Ring rot 0, 0, 0
		["Middle"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Middle rot 0, 0, 0
		["Little"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Little rot 0, 0, 0
		["Thumb"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Thumb rot 0, 0, 0
		["Index"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Index rot 0, 0, 0
		["Wrap"] = CFrame.new(0,0,0,0.9921,-0.1177,-0.0424,0.0748,0.8301,-0.5526,0.1002,0.545,0.8324), -- Wrap rot 34, -2, 7
		["Weld"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Handle rot 0, 0, 0
		["Holder"] = CFrame.new(0,0,0,0.9923,-0.1204,-0.0282,0.1143,0.9801,-0.1625,0.0472,0.158,0.9863), -- Holder rot 9, -2, 7
	} },
	{ dt = 0.0661, j = {
		["Right Shoulder"] = CFrame.new(-0.804,-0.1235,0.3745,0.8334,-0.5193,0.1893,-0.2315,-0.017,0.9727,-0.5019,-0.8545,-0.1343), -- Right Arm rot -98, 11, 32
		["Left Shoulder"] = CFrame.new(0.0889,-0.1547,0.4009,-0.1901,0.9761,0.1051,-0.5304,-0.1922,0.8257,0.8262,0.1012,0.5542), -- Left Arm rot -56, 6, -101
		["Right Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Right Leg rot 0, 0, 0
		["Left Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Left Leg rot 0, 0, 0
		["Neck"] = CFrame.new(0,0,0,0.6481,-0.7511,-0.1256,0.7601,0.6483,0.0444,0.0481,-0.1243,0.9911), -- Head rot -3, -7, 49
		["RootJoint"] = CFrame.new(0.0606,0.5263,-0.0033,0.5833,0.8118,0.0276,-0.7875,0.5736,-0.2254,-0.1988,0.1097,0.9739), -- Torso rot 13, 2, -54
		["Ring"] = CFrame.new(0.0001,0,0,1,0,0,0,1,0,0,0,1), -- Ring rot 0, 0, 0
		["Middle"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Middle rot 0, 0, 0
		["Little"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Little rot 0, 0, 0
		["Thumb"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Thumb rot 0, 0, 0
		["Index"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Index rot 0, 0, 0
		["Wrap"] = CFrame.new(0,0,0,0.9879,-0.1483,-0.0457,0.1119,0.8845,-0.4529,0.1076,0.4423,0.8904), -- Wrap rot 27, -3, 9
		["Weld"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Handle rot 0, 0, 0
		["Holder"] = CFrame.new(0,0,0,0.9796,-0.1904,-0.0639,0.1943,0.9791,0.0601,0.0511,-0.0713,0.9961), -- Holder rot -3, -4, 11
	} },
	{ dt = 0.033, j = {
		["Right Shoulder"] = CFrame.new(0.8792,-0.3154,0.0884,0.1789,-0.8727,-0.4544,0.779,-0.1564,0.6072,-0.6009,-0.4626,0.6519), -- Right Arm rot -43, -27, 78
		["Left Shoulder"] = CFrame.new(0.5612,-0.33,0.0509,0.2364,0.9492,0.2079,-0.6163,-0.019,0.7873,0.7512,-0.3142,0.5805), -- Left Arm rot -54, 12, -76
		["Right Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Right Leg rot 0, 0, 0
		["Left Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Left Leg rot 0, 0, 0
		["Neck"] = CFrame.new(0,0,0,0.8862,0.4607,-0.049,-0.4558,0.8859,0.0865,0.0833,-0.0543,0.995), -- Head rot -5, -3, -27
		["RootJoint"] = CFrame.new(0.0439,-0.2435,-0.0033,0.9092,-0.4102,0.0712,0.4148,0.8777,-0.24,0.0359,0.2477,0.9682), -- Torso rot 14, 4, 24
		["Ring"] = CFrame.new(0.0001,0,0,1,0,0,0,1,0,0,0,1), -- Ring rot 0, 0, 0
		["Middle"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Middle rot 0, 0, 0
		["Little"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Little rot 0, 0, 0
		["Thumb"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Thumb rot 0, 0, 0
		["Index"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Index rot 0, 0, 0
		["Wrap"] = CFrame.new(0.0075,0.1117,0.1057,0.9227,-0.0764,-0.3779,0.3821,0.0502,0.9228,-0.0516,-0.9958,0.0755), -- Wrap rot -85, -22, 5
		["Weld"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Handle rot 0, 0, 0
		["Holder"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Holder rot 0, 0, 0
	} },
	{ dt = 0.033, j = {
		["Right Shoulder"] = CFrame.new(0.7956,-0.2576,0.3081,0.3006,-0.7032,-0.6443,0.8116,-0.1663,0.5601,-0.501,-0.6913,0.5207), -- Right Arm rot -47, -40, 67
		["Left Shoulder"] = CFrame.new(0.6822,-0.364,-0.0458,0.5041,0.8162,0.2825,-0.6636,0.1567,0.7315,0.5527,-0.5562,0.6206), -- Left Arm rot -50, 16, -58
		["Right Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Right Leg rot 0, 0, 0
		["Left Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Left Leg rot 0, 0, 0
		["Neck"] = CFrame.new(0,0,0,0.7095,0.6985,-0.0931,-0.6872,0.7151,0.128,0.156,-0.0268,0.9874), -- Head rot -7, -5, -45
		["RootJoint"] = CFrame.new(0.0063,-0.284,-0.0033,0.7398,-0.6529,0.1624,0.6711,0.6988,-0.2475,0.0481,0.2921,0.9552), -- Torso rot 15, 9, 41
		["Ring"] = CFrame.new(0.0001,0,0,1,0,0,0,1,0,0,0,1), -- Ring rot 0, 0, 0
		["Middle"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Middle rot 0, 0, 0
		["Little"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Little rot 0, 0, 0
		["Thumb"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Thumb rot 0, 0, 0
		["Index"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Index rot 0, 0, 0
		["Wrap"] = CFrame.new(0.0075,0.1117,0.1057,0.9207,-0.0985,-0.3777,0.383,0.0417,0.9228,-0.0752,-0.9943,0.0761), -- Wrap rot -85, -22, 6
		["Weld"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Handle rot 0, 0, 0
		["Holder"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Holder rot 0, 0, 0
	} },
	{ dt = 0.033, j = {
		["Right Shoulder"] = CFrame.new(0.7639,-0.2157,0.462,0.3356,-0.5574,-0.7594,0.8484,-0.1715,0.5008,-0.4094,-0.8123,0.4154), -- Right Arm rot -50, -49, 59
		["Left Shoulder"] = CFrame.new(0.7276,-0.3705,-0.1424,0.6342,0.6489,0.4204,-0.6891,0.2277,0.688,0.3507,-0.726,0.5916), -- Left Arm rot -49, 25, -46
		["Right Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Right Leg rot 0, 0, 0
		["Left Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Left Leg rot 0, 0, 0
		["Neck"] = CFrame.new(0,0,0,0.5709,0.8109,-0.1283,-0.7933,0.5851,0.1683,0.2115,0.0057,0.9774), -- Head rot -10, -7, -55
		["RootJoint"] = CFrame.new(0.0141,-0.2162,-0.0033,0.5925,-0.7732,0.226,0.8028,0.5433,-0.2458,0.0673,0.3271,0.9426), -- Torso rot 15, 13, 53
		["Ring"] = CFrame.new(0.0001,0,0,1,0,0,0,1,0,0,0,1), -- Ring rot 0, 0, 0
		["Middle"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Middle rot 0, 0, 0
		["Little"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Little rot 0, 0, 0
		["Thumb"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Thumb rot 0, 0, 0
		["Index"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Index rot 0, 0, 0
		["Wrap"] = CFrame.new(0.0075,0.1117,0.1057,0.9175,-0.1053,-0.3836,0.3892,0.0382,0.9203,-0.0823,-0.9937,0.076), -- Wrap rot -85, -23, 7
		["Weld"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Handle rot 0, 0, 0
		["Holder"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Holder rot 0, 0, 0
	} },
	{ dt = 0.033, j = {
		["Right Shoulder"] = CFrame.new(0.802,-0.1951,0.527,0.2845,-0.5043,-0.8153,0.8871,-0.1841,0.4234,-0.3636,-0.8437,0.395), -- Right Arm rot -47, -55, 61
		["Left Shoulder"] = CFrame.new(0.671,-0.3401,-0.239,0.6185,0.4979,0.6079,-0.7535,0.1562,0.6386,0.223,-0.8531,0.4718), -- Left Arm rot -54, 37, -39
		["Right Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Right Leg rot 0, 0, 0
		["Left Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Left Leg rot 0, 0, 0
		["Neck"] = CFrame.new(0,0,0,0.5529,0.8166,-0.1658,-0.7933,0.5767,0.1952,0.255,0.0236,0.9666), -- Head rot -11, -10, -56
		["RootJoint"] = CFrame.new(0.0833,-0.0024,-0.0033,0.5513,-0.7946,0.2541,0.8302,0.4924,-0.2613,0.0825,0.355,0.9312), -- Torso rot 16, 15, 55
		["Ring"] = CFrame.new(0.0001,0,0,1,0,0,0,1,0,0,0,1), -- Ring rot 0, 0, 0
		["Middle"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Middle rot 0, 0, 0
		["Little"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Little rot 0, 0, 0
		["Thumb"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Thumb rot 0, 0, 0
		["Index"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Index rot 0, 0, 0
		["Wrap"] = CFrame.new(0.0075,0.1117,0.1057,0.9129,-0.0916,-0.3977,0.4026,0.0417,0.9144,-0.0672,-0.9949,0.0749), -- Wrap rot -85, -23, 6
		["Weld"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Handle rot 0, 0, 0
		["Holder"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Holder rot 0, 0, 0
	} },
	{ dt = 0.033, j = {
		["Right Shoulder"] = CFrame.new(0.8053,-0.1933,0.5327,0.2798,-0.4996,-0.8199,0.8901,-0.1849,0.4165,-0.3597,-0.8463,0.3929), -- Right Arm rot -47, -55, 61
		["Left Shoulder"] = CFrame.new(0.6661,-0.3374,-0.2474,0.6155,0.4832,0.6227,-0.759,0.1507,0.6334,0.2122,-0.8625,0.4595), -- Left Arm rot -54, 39, -38
		["Right Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Right Leg rot 0, 0, 0
		["Left Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Left Leg rot 0, 0, 0
		["Neck"] = CFrame.new(0,0,0,0.5512,0.817,-0.169,-0.7932,0.576,0.1975,0.2588,0.0252,0.9656), -- Head rot -12, -10, -56
		["RootJoint"] = CFrame.new(0.0893,0.0162,-0.0033,0.5477,-0.7964,0.2566,0.8325,0.4879,-0.2625,0.0839,0.3574,0.9302), -- Torso rot 16, 15, 55
		["Ring"] = CFrame.new(0.0001,0,0,1,0,0,0,1,0,0,0,1), -- Ring rot 0, 0, 0
		["Middle"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Middle rot 0, 0, 0
		["Little"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Little rot 0, 0, 0
		["Thumb"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Thumb rot 0, 0, 0
		["Index"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Index rot 0, 0, 0
		["Wrap"] = CFrame.new(0.0075,0.1117,0.1057,0.9125,-0.0904,-0.3989,0.4037,0.042,0.9139,-0.0659,-0.995,0.0748), -- Wrap rot -85, -24, 6
		["Weld"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Handle rot 0, 0, 0
		["Holder"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Holder rot 0, 0, 0
	} },
	{ dt = 0.4296, j = {
		["Right Shoulder"] = CFrame.new(0.8053,-0.1934,0.5327,0.2798,-0.4996,-0.8199,0.8901,-0.1849,0.4165,-0.3597,-0.8463,0.3929), -- Right Arm rot -47, -55, 61
		["Left Shoulder"] = CFrame.new(0.6661,-0.3374,-0.2474,0.6155,0.4832,0.6227,-0.759,0.1507,0.6334,0.2122,-0.8625,0.4595), -- Left Arm rot -54, 39, -38
		["Right Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Right Leg rot 0, 0, 0
		["Left Hip"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Left Leg rot 0, 0, 0
		["Neck"] = CFrame.new(0,0,0,0.5512,0.817,-0.169,-0.7932,0.576,0.1975,0.2588,0.0252,0.9656), -- Head rot -12, -10, -56
		["RootJoint"] = CFrame.new(0.0893,0.0162,-0.0033,0.5477,-0.7964,0.2566,0.8325,0.4879,-0.2625,0.0839,0.3574,0.9302), -- Torso rot 16, 15, 55
		["Ring"] = CFrame.new(0.0001,0,0,1,0,0,0,1,0,0,0,1), -- Ring rot 0, 0, 0
		["Middle"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Middle rot 0, 0, 0
		["Little"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Little rot 0, 0, 0
		["Thumb"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Thumb rot 0, 0, 0
		["Index"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Index rot 0, 0, 0
		["Wrap"] = CFrame.new(0.0075,0.1117,0.1057,0.9125,-0.0904,-0.3989,0.4037,0.042,0.9139,-0.0659,-0.995,0.0748), -- Wrap rot -85, -24, 6
		["Weld"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Handle rot 0, 0, 0
		["Holder"] = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1), -- Holder rot 0, 0, 0
	} },
	{ dt = 0.033, j = {
		["Right Shoulder"] = CFrame.new(0.5862,-0.0941,-0.5071,0.29,-0.8873,0.3586,0.9245,0.3566,0.1349,-0.2476,0.2924,0.9237), -- Right Arm rot -8, 21, 72
		["Left Shoulder"] = CFrame.new(0.8133,-0.4183,-0.637,0.6534,0.5017,0.5669,-0.746,0.299,0.5951,0.129,-0.8117,0.5696), -- Left Arm rot -46, 35, -38
		["Right Hip"] = CFrame.new(0.0538,-0.0923,-0.0053,0.9738,-0.2273,-0.0088,0.2267,0.9729,-0.046,0.019,0.0428,0.9989), -- Right Leg rot 3, -1, 13
		["Left Hip"] = CFrame.new(-0.3379,0.209,0.2216,0.937,0.0334,0.3477,-0.0326,0.9994,-0.0081,-0.3478,-0.0037,0.9376), -- Left Leg rot 0, 20, -2
		["Neck"] = CFrame.new(0,0,0,0.9517,-0.3069,-0.0065,0.3067,0.9515,-0.0221,0.0129,0.019,0.9997), -- Head rot 1, 0, 18
		["RootJoint"] = CFrame.new(-0.0069,-0.1795,-0.0598,0.9439,0.3296,-0.0209,-0.3221,0.9047,-0.2788,-0.073,0.2699,0.9601), -- Torso rot 16, -1, -19
		["Ring"] = CFrame.new(0,0,0,0.9964,-0.0103,-0.0846,0.0019,0.995,-0.0994,0.0852,0.0989,0.9914), -- Ring rot 6, -5, 1
		["Middle"] = CFrame.new(0,0,0,0.9897,-0.0015,-0.1432,-0.0159,0.9927,-0.1196,0.1424,0.1207,0.9824), -- Middle rot 7, -8, 0
		["Little"] = CFrame.new(0,0,0,0.9481,0.0939,-0.3036,-0.1654,0.9615,-0.2193,0.2714,0.2582,0.9272), -- Little rot 13, -18, -6
		["Thumb"] = CFrame.new(0,0,0,0.8732,-0.3539,-0.335,0.3579,0.9323,-0.052,0.3307,-0.0745,0.9408), -- Thumb rot 3, -20, 22
		["Index"] = CFrame.new(0,0,0,0.9704,-0.1353,-0.2002,0.1022,0.9806,-0.1675,0.2189,0.1421,0.9653), -- Index rot 10, -12, 8
		["Wrap"] = CFrame.new(0,0,0,0.999,-0.0169,0.0422,-0.0098,0.826,0.5636,-0.0444,-0.5635,0.8249), -- Wrap rot -34, 2, 1
		["Weld"] = CFrame.new(0.0287,0.0039,0.0005,0.9528,-0.0276,0.3022,0.0333,0.9994,-0.0137,-0.3016,0.0231,0.9531), -- Handle rot 1, 18, 2
		["Holder"] = CFrame.new(0,0,0,0.9998,0.0086,-0.0206,-0.0081,0.9996,0.0253,0.0208,-0.0251,0.9995), -- Holder rot -1, -1, 0
	} },
	{ dt = 0.033, j = {
		["Right Shoulder"] = CFrame.new(0.601,-0.1093,-0.77,-0.033,-0.8768,0.4797,0.967,0.0933,0.2371,-0.2527,0.4717,0.8448), -- Right Arm rot -16, 29, 92
		["Left Shoulder"] = CFrame.new(0.6793,-0.4198,-0.5427,0.6227,0.5497,0.5568,-0.7678,0.2925,0.57,0.1505,-0.7825,0.6042), -- Left Arm rot -43, 34, -41
		["Right Hip"] = CFrame.new(0.1324,0.0214,0.0117,0.9343,-0.3509,-0.0633,0.3461,0.9351,-0.0759,0.0858,0.049,0.9951), -- Right Leg rot 4, -4, 21
		["Left Hip"] = CFrame.new(-0.3614,0.5509,0.2618,0.9271,0.052,0.3713,-0.0441,0.9986,-0.0296,-0.3723,0.011,0.9281), -- Left Leg rot 2, 22, -3
		["Neck"] = CFrame.new(0,0,0,0.9301,-0.3674,-0.0009,0.3625,0.9172,0.1656,-0.06,-0.1544,0.9862), -- Head rot -10, 0, 22
		["RootJoint"] = CFrame.new(-0.0309,-0.1479,-0.167,0.9138,0.3943,-0.0975,-0.402,0.8434,-0.3564,-0.0583,0.3649,0.9292), -- Torso rot 21, -6, -23
		["Ring"] = CFrame.new(0,0,0,0.9966,-0.01,-0.0823,0.002,0.9953,-0.0967,0.0829,0.0962,0.9919), -- Ring rot 6, -5, 1
		["Middle"] = CFrame.new(0,0,0,0.9902,-0.0012,-0.1394,-0.0152,0.9931,-0.1165,0.1386,0.1174,0.9834), -- Middle rot 7, -8, 0
		["Little"] = CFrame.new(0,0,0,0.9509,0.0925,-0.2954,-0.1602,0.9636,-0.2142,0.2649,0.251,0.931), -- Little rot 13, -17, -6
		["Thumb"] = CFrame.new(0,0,0,0.8799,-0.3452,-0.3266,0.349,0.9359,-0.0489,0.3226,-0.0709,0.9439), -- Thumb rot 3, -19, 21
		["Index"] = CFrame.new(0,0,0,0.9719,-0.1313,-0.1951,0.1,0.9816,-0.1628,0.2129,0.1387,0.9672), -- Index rot 10, -11, 8
		["Wrap"] = CFrame.new(0,0,0,0.9965,-0.0594,0.0592,0.0124,0.8027,0.5963,-0.083,-0.5935,0.8006), -- Wrap rot -37, 3, 3
		["Weld"] = CFrame.new(0.1289,0.0174,0.0021,0.9643,-0.1321,0.2296,0.1521,0.9858,-0.0715,-0.2169,0.1039,0.9706), -- Handle rot 4, 13, 8
		["Holder"] = CFrame.new(0,0,0,0.995,0.0426,-0.0906,-0.032,0.9929,0.1144,0.0948,-0.111,0.9893), -- Holder rot -7, -5, -2
	} },
	{ dt = 0.033, j = {
		["Right Shoulder"] = CFrame.new(0.6122,-0.1371,-0.9362,-0.2175,-0.8144,0.5379,0.9549,-0.0633,0.2903,-0.2023,0.5768,0.7914), -- Right Arm rot -20, 33, 105
		["Left Shoulder"] = CFrame.new(0.5452,-0.4213,-0.4484,0.5905,0.596,0.5442,-0.7889,0.2841,0.5449,0.1702,-0.751,0.6379), -- Left Arm rot -41, 33, -45
		["Right Hip"] = CFrame.new(0.1946,0.0779,0.0153,0.907,-0.4092,-0.0996,0.3981,0.9102,-0.114,0.1373,0.0637,0.9885), -- Right Leg rot 7, -6, 24
		["Left Hip"] = CFrame.new(-0.3596,0.8211,0.2728,0.9056,0.1341,0.4024,-0.128,0.9909,-0.0422,-0.4044,-0.0133,0.9145), -- Left Leg rot 3, 24, -8
		["Neck"] = CFrame.new(0,0,0,0.9101,-0.4141,-0.0136,0.4034,0.8782,0.257,-0.0945,-0.2394,0.9663), -- Head rot -15, -1, 24
		["RootJoint"] = CFrame.new(-0.0423,-0.1081,-0.2229,0.8876,0.4398,-0.137,-0.4563,0.7987,-0.3924,-0.0631,0.4108,0.9095), -- Torso rot 23, -8, -26
		["Ring"] = CFrame.new(0,0,0,0.9967,-0.0096,-0.0801,0.002,0.9956,-0.0941,0.0806,0.0936,0.9923), -- Ring rot 5, -5, 1
		["Middle"] = CFrame.new(0,0,0,0.9908,-0.0009,-0.1356,-0.0146,0.9935,-0.1133,0.1348,0.1142,0.9843), -- Middle rot 7, -8, 0
		["Little"] = CFrame.new(0,0,0,0.9535,0.091,-0.2872,-0.1551,0.9655,-0.2091,0.2583,0.2439,0.9348), -- Little rot 13, -17, -5
		["Thumb"] = CFrame.new(0,0,0,0.8863,-0.3364,-0.3182,0.34,0.9393,-0.046,0.3144,-0.0674,0.9469), -- Thumb rot 3, -19, 21
		["Index"] = CFrame.new(0,0,0,0.9735,-0.1274,-0.1901,0.0977,0.9826,-0.158,0.2069,0.1353,0.969), -- Index rot 9, -11, 7
		["Wrap"] = CFrame.new(0,0,0,0.9943,-0.0822,0.0676,0.0219,0.7798,0.6256,-0.1041,-0.6206,0.7772), -- Wrap rot -39, 4, 5
		["Weld"] = CFrame.new(0.177,0.0241,0.0101,0.9629,-0.1868,0.1947,0.2096,0.9722,-0.1041,-0.1699,0.141,0.9753), -- Handle rot 6, 11, 11
		["Holder"] = CFrame.new(0,0,0,0.9869,0.0547,-0.1515,-0.0287,0.9852,0.1688,0.1585,-0.1623,0.9739), -- Holder rot -10, -9, -3
	} },
	{ dt = 0.0284, j = {
		["Right Shoulder"] = CFrame.new(0.6208,-0.1642,-1.0548,-0.3346,-0.748,0.5732,0.9311,-0.1685,0.3236,-0.1455,0.642,0.7528), -- Right Arm rot -23, 35, 114
		["Left Shoulder"] = CFrame.new(0.4291,-0.3971,-0.3953,0.5344,0.6609,0.5269,-0.8185,0.2491,0.5177,0.2109,-0.7079,0.6741), -- Left Arm rot -38, 32, -51
		["Right Hip"] = CFrame.new(0.2439,0.112,0.0152,0.8875,-0.4434,-0.1256,0.4251,0.8929,-0.1483,0.1779,0.0783,0.9809), -- Right Leg rot 9, -7, 27
		["Left Hip"] = CFrame.new(-0.3518,1.0352,0.2749,0.8761,0.2185,0.4298,-0.2169,0.9747,-0.0534,-0.4307,-0.0464,0.9013), -- Left Leg rot 3, 25, -14
		["Neck"] = CFrame.new(0,0,0,0.8929,-0.4494,-0.0292,0.4354,0.8449,0.3106,-0.1149,-0.29,0.9501), -- Head rot -18, -2, 27
		["RootJoint"] = CFrame.new(-0.0489,-0.0718,-0.2579,0.8656,0.4739,-0.1617,-0.4955,0.7641,-0.413,-0.0722,0.4376,0.8963), -- Torso rot 25, -9, -29
		["Ring"] = CFrame.new(0,0,0,0.9969,-0.0093,-0.0781,0.0021,0.9958,-0.0918,0.0786,0.0913,0.9927), -- Ring rot 5, -4, 1
		["Middle"] = CFrame.new(0,0,0,0.9912,-0.0007,-0.1323,-0.014,0.9938,-0.1105,0.1315,0.1114,0.985), -- Middle rot 6, -8, 0
		["Little"] = CFrame.new(0,0,0,0.9558,0.0896,-0.2802,-0.1507,0.9672,-0.2046,0.2526,0.2378,0.9379), -- Little rot 12, -16, -5
		["Thumb"] = CFrame.new(0,0,0,0.8917,-0.3288,-0.311,0.3323,0.9422,-0.0435,0.3073,-0.0645,0.9494), -- Thumb rot 3, -18, 20
		["Index"] = CFrame.new(0,0,0,0.9747,-0.124,-0.1858,0.0957,0.9834,-0.154,0.2018,0.1323,0.9705), -- Index rot 9, -11, 7
		["Wrap"] = CFrame.new(0,0,0,0.9927,-0.0968,0.0724,0.0267,0.7598,0.6496,-0.1179,-0.6429,0.7568), -- Wrap rot -41, 4, 6
		["Weld"] = CFrame.new(0.2052,0.0281,0.0186,0.9597,-0.2208,0.174,0.2439,0.9617,-0.1251,-0.1397,0.1624,0.9768), -- Handle rot 7, 10, 13
		["Holder"] = CFrame.new(0,0,0,0.9776,0.0605,-0.2017,-0.018,0.9784,0.206,0.2097,-0.1977,0.9576), -- Holder rot -12, -12, -4
	} },
}
end,
}

local function playEffects(FX, target)
local Debris = game:GetService("Debris")
		local SoundService = game:GetService("SoundService")
		local RunService = game:GetService("RunService")
		local fxChar = target
		local fxRoot = fxChar:WaitForChild("HumanoidRootPart")

		-- Private / blocked audio can't load outside its own game. Map its id to audio that DOES play for you:
		-- SFX_SWAP["123456789"] = 987654321          -- another public rbxassetid
		-- SFX_SWAP["123456789"] = "mysound.mp3"      -- your own file in the executor workspace folder
		local SFX_SWAP = {}

		local function resolveSwap(alt)
			if type(alt) == "number" then return "rbxassetid://" .. math.floor(alt) end
			if type(alt) ~= "string" or alt == "" then return nil end
			if alt:find("^rbxassetid://") then return alt end
			if alt:match("^%d+$") then return "rbxassetid://" .. alt end
			if getcustomasset and isfile and isfile(alt) then
				local ok, r = pcall(getcustomasset, alt)
				if ok and r then return r end
			end
			return nil
		end

		-- another rig names its parts differently (R6 "Right Arm" / R15 "RightHand"): try the matching part
		local PART_ALIAS = {
			["Torso"] = { "UpperTorso", "LowerTorso" }, ["UpperTorso"] = { "Torso" }, ["LowerTorso"] = { "Torso" },
			["Right Arm"] = { "RightHand", "RightLowerArm", "RightUpperArm" }, ["Left Arm"] = { "LeftHand", "LeftLowerArm", "LeftUpperArm" },
			["Right Leg"] = { "RightFoot", "RightLowerLeg", "RightUpperLeg" }, ["Left Leg"] = { "LeftFoot", "LeftLowerLeg", "LeftUpperLeg" },
			["RightHand"] = { "Right Arm" }, ["RightLowerArm"] = { "Right Arm" }, ["RightUpperArm"] = { "Right Arm" },
			["LeftHand"] = { "Left Arm" }, ["LeftLowerArm"] = { "Left Arm" }, ["LeftUpperArm"] = { "Left Arm" },
			["RightFoot"] = { "Right Leg" }, ["RightLowerLeg"] = { "Right Leg" }, ["RightUpperLeg"] = { "Right Leg" },
			["LeftFoot"] = { "Left Leg" }, ["LeftLowerLeg"] = { "Left Leg" }, ["LeftUpperLeg"] = { "Left Leg" },
		}
		local function findPart(name)
			local p = fxChar:FindFirstChild(name, true)
			if p then return p end
			for _, alt in ipairs(PART_ALIAS[name] or {}) do
				p = fxChar:FindFirstChild(alt, true)
				if p then return p end
			end
			return nil
		end

		local function mountFor(m)
			local att = Instance.new("Attachment")
			local part = m and m.part and findPart(m.part)
			if part and part:IsA("BasePart") then
				att.CFrame = m.cf or CFrame.new()
				att.Parent = part
				return att, att
			end
			local p = Instance.new("Part")
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Transparency = 1
			p.Size = Vector3.new(0.2, 0.2, 0.2)
			p.CFrame = fxRoot.CFrame * ((m and ((m.part and m.rcf) or m.cf)) or CFrame.new())
			p:SetAttribute("_Replay", true)
			p.Parent = workspace
			att.Parent = p
			return att, p
		end

		local function setProps(inst, props)
			for _, kv in ipairs(props) do
				pcall(function() inst[kv[1]] = kv[2] end)
			end
		end

		local function mkPart(d)
			local ok, o = pcall(Instance.new, d.cls)
			local p = (ok and o and o:IsA("BasePart")) and o or Instance.new("Part")
			for _, kv in ipairs(d.props) do
				pcall(function() p[kv[1]] = kv[2] end)
			end
			p.Name = d.name
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Massless = true
			local function addKids(parent, kids, depth)
				for _, k in ipairs(kids or {}) do
					local okK, o2 = pcall(Instance.new, k.cls)
					if okK and o2 then
						for _, kv in ipairs(k.props) do pcall(function() o2[kv[1]] = kv[2] end) end
						o2.Parent = parent
						if depth < 2 and k.kids then addKids(o2, k.kids, depth + 1) end
					end
				end
			end
			addKids(p, d.kids, 0)
			return p
		end

		-- a spawned object (sword, dummy, parts...) rebuilt from its parts
		local function playObj(e)
			local holder = Instance.new("Model")
			holder:SetAttribute("_Replay", true)
			holder.Name = e.name or "Spawned"
			local made = {}
			for i, d in ipairs(e.spec.parts) do
				local ok, p = pcall(mkPart, d)
				if ok and p then
					made[i] = p
					p.Parent = holder
				end
			end
			if next(made) == nil then
				holder:Destroy()
				return
			end
			local attached = e.mount and e.mount.part and findPart(e.mount.part)
			local pivotCF
			if attached and attached:IsA("BasePart") then
				pivotCF = attached.CFrame * e.mount.cf
			else
				attached = nil
				pivotCF = fxRoot.CFrame * (e.rel or CFrame.new())
			end
			for i, d in ipairs(e.spec.parts) do
				if made[i] then made[i].CFrame = pivotCF * d.rel end
			end
			holder.Parent = workspace
			local life = (e.dur or 2.5)
			if attached then -- held / worn: follows the animation
				for _, p in pairs(made) do
					p.Anchored = false
					local w = Instance.new("WeldConstraint")
					w.Part0 = attached
					w.Part1 = p
					w.Parent = p
				end
			elseif e.path and #e.path >= 2 then -- flies / moves on its own
				local root0 = fxRoot.CFrame
				task.spawn(function()
					local t0 = os.clock()
					local path = e.path
					local i = 1
					while holder.Parent and os.clock() - t0 < life do
						local t = os.clock() - t0
						while i < #path - 1 and path[i + 1][1] < t do i += 1 end
						local a, b = path[i], path[i + 1]
						local al = math.clamp((t - a[1]) / math.max(b[1] - a[1], 1e-4), 0, 1)
						local pc = root0 * a[2]:Lerp(b[2], al)
						for k, d in ipairs(e.spec.parts) do
							if made[k] then made[k].CFrame = pc * d.rel end
						end
						RunService.Heartbeat:Wait()
					end
				end)
			end
			Debris:AddItem(holder, life + 0.3)
		end

		-- cutscene camera: plays the recorded camera path (relative to where you stand), then gives the camera back
		local function playCam(e)
			local cam = workspace.CurrentCamera
			local pts = e.cam
			if not cam or not pts or #pts < 2 then return end
			local rootCF = fxRoot.CFrame
			local oldType, oldFov = cam.CameraType, cam.FieldOfView
			cam.CameraType = Enum.CameraType.Scriptable
			pcall(function() workspace:SetAttribute("_ReplayCam", true) end)
			local t0 = os.clock()
			local last = pts[#pts][1]
			local i = 1
			while os.clock() - t0 < last do
				local t = os.clock() - t0
				while i < #pts - 1 and pts[i + 1][1] < t do i += 1 end
				local a, b = pts[i], pts[i + 1]
				local al = math.clamp((t - a[1]) / math.max(b[1] - a[1], 1e-4), 0, 1)
				cam.CFrame = rootCF * a[2]:Lerp(b[2], al)
				cam.FieldOfView = a[3] + (b[3] - a[3]) * al
				RunService.RenderStepped:Wait()
			end
			cam.CameraType = oldType
			cam.FieldOfView = oldFov
			pcall(function() workspace:SetAttribute("_ReplayCam", nil) end)
		end

		local TweenService = game:GetService("TweenService")
		local function playGui(e)
			local g = e.gui
			if not g or not g.nodes or #g.nodes == 0 then return end
			local insts = {}
			for i, n in ipairs(g.nodes) do
				local inst = Instance.new(n.c)
				inst.Name = n.n
				for _, kv in ipairs(n.pr) do pcall(function() inst[kv[1]] = kv[2] end) end
				insts[i] = inst
			end
			for i, n in ipairs(g.nodes) do
				if n.p > 0 and insts[n.p] then insts[i].Parent = insts[n.p] end
			end
			local root = insts[1]
			root:SetAttribute("_Replay", true)
			local okH, hui = pcall(function() return gethui() end)
			root.Parent = (okH and hui) or lp:WaitForChild("PlayerGui")
			task.spawn(function()
				local t0 = os.clock()
				for _, k in ipairs(g.keys or {}) do
					local w = k[1] - (os.clock() - t0)
					if w > 0 then task.wait(w) end
					local inst = insts[k[2]]
					if inst then
						pcall(function()
							local tv = typeof(k[4])
							if tv == "UDim2" or tv == "number" or tv == "Color3" or tv == "Vector2" or tv == "UDim" then
								TweenService:Create(inst, TweenInfo.new(0.06, Enum.EasingStyle.Linear), { [k[3]] = k[4] }):Play()
							else
								inst[k[3]] = k[4]
							end
						end)
					end
				end
			end)
			task.delay((e.dur or g.dur or 3) + 0.5, function() pcall(function() root:Destroy() end) end)
		end

		-- Private / blocked audio cannot be downloaded (Roblox only gives it to the game that owns it).
		-- With this on, the script looks for a PUBLIC sound with the same name and the closest length and plays that instead.
		local AUTO_PUBLIC_SFX = true
		local PUBLIC_SFX = {}
		local HttpService = game:GetService("HttpService")

		local function httpJson(url)
			local rq = request or http_request or (syn and syn.request) or (fluxus and fluxus.request)
			if not rq then return nil end
			local ok, res = pcall(rq, { Url = url, Method = "GET", Headers = { ["Accept"] = "application/json" } })
			if not ok or type(res) ~= "table" or not (res.Success or res.StatusCode == 200) then return nil end
			local okJ, data = pcall(function() return HttpService:JSONDecode(res.Body) end)
			return okJ and data or nil
		end

		local function soundLoads(id, wait)
			local s = Instance.new("Sound")
			s:SetAttribute("_Replay", true)
			s.Volume = 0
			s.SoundId = id
			s.Parent = SoundService
			local t0 = os.clock()
			while os.clock() - t0 < (wait or 3) and not (s.IsLoaded and s.TimeLength > 0) do task.wait(0.1) end
			local ok, len = s.IsLoaded and s.TimeLength > 0, s.TimeLength
			pcall(function() s:Destroy() end)
			return ok, len
		end

		local function publicFor(name, target)
			local base = tostring(name or ""):gsub("(%l)(%u)", "%1 %2"):gsub("[_%-%.%d]+", " "):gsub("%s+", " ")
			base = base:match("^%s*(.-)%s*$") or ""
			local words = {}
			if #base >= 3 and base:lower() ~= "sound" then
				words[#words + 1] = base
				words[#words + 1] = base .. " sound effect"
			end
			words[#words + 1] = "sound effect"
			for _, kw in ipairs(words) do
				local data = httpJson("https://apis.roblox.com/toolbox-service/v1/marketplace/3?keyword=" .. HttpService:UrlEncode(kw) .. "&num=20&pageNumber=0&sortType=Relevance")
				local ids = {}
				for _, it in ipairs(data and data.data or {}) do
					if it.id then ids[#ids + 1] = it.id end
				end
				local n = math.min(#ids, 10)
				if n > 0 then
					local res, pending = {}, n
					for i = 1, n do
						task.spawn(function()
							local ok, len = soundLoads("rbxassetid://" .. ids[i], 3)
							res[i] = { id = ids[i], ok = ok, len = len }
							pending = pending - 1
						end)
					end
					local t0 = os.clock()
					while pending > 0 and os.clock() - t0 < 6 do task.wait(0.1) end
					local best, bestScore
					for i = 1, n do
						local r = res[i]
						if r and r.ok then
							local score = target and math.abs(r.len - target) or i
							if not bestScore or score < bestScore then best, bestScore = r.id, score end
						end
					end
					if best then return "rbxassetid://" .. best end
				end
			end
			return nil
		end

		local function sfxSpeed(e)
			for _, kv in ipairs(e.props or {}) do
				if kv[1] == "PlaybackSpeed" then return math.max(tonumber(kv[2]) or 1, 0.1) end
			end
			return 1
		end

		-- checks every sound before it is due, so the replacement is already known when it plays
		local sfxChecked = {}
		local function prepareSfx(e)
			local raw
			for _, kv in ipairs(e.props or {}) do
				if kv[1] == "SoundId" then raw = tostring(kv[2]) end
			end
			if not raw or raw == "" or raw:find("^rbxasset://") or sfxChecked[raw] then return end
			sfxChecked[raw] = true
			task.spawn(function()
				if soundLoads(raw, 3) then return end
				local alt = resolveSwap(SFX_SWAP[raw] or SFX_SWAP[raw:match("%d+") or ""])
				if not alt and AUTO_PUBLIC_SFX then alt = publicFor(e.name, e.dur and e.dur * sfxSpeed(e) or nil) end
				if alt then PUBLIC_SFX[raw] = alt end
			end)
		end

		-- a VFX / SFX that was riding on something that moves follows the recorded path
		local function followPath(holder, e)
			local path = e.path
			if not (holder and holder:IsA("BasePart") and type(path) == "table" and #path >= 2) then return end
			local root0 = fxRoot.CFrame
			task.spawn(function()
				local t0, i = os.clock(), 1
				local last = path[#path][1]
				while holder.Parent and os.clock() - t0 < last do
					local t = os.clock() - t0
					while i < #path - 1 and path[i + 1][1] < t do i += 1 end
					local a, b = path[i], path[i + 1]
					local al = math.clamp((t - a[1]) / math.max(b[1] - a[1], 1e-4), 0, 1)
					holder.CFrame = root0 * a[2]:Lerp(b[2], al)
					RunService.Heartbeat:Wait()
				end
			end)
		end

		local function playFX(e)
			if e.kind == "gui" then return playGui(e) end
			if e.kind == "obj" then return playObj(e) end
			if e.kind == "cam" then return playCam(e) end
			if e.kind == "sfx" then
				local s = Instance.new("Sound")
				s:SetAttribute("_Replay", true)
				setProps(s, e.props)
				local rawNow = tostring(s.SoundId)
				if PUBLIC_SFX[rawNow] then s.SoundId = PUBLIC_SFX[rawNow] end
				local sfxHolder
				if e.pos and e.mount then
					local att
					att, sfxHolder = mountFor(e.mount)
					s.Parent = att
					followPath(sfxHolder, e)
				else
					s.Parent = e.pos and fxRoot or SoundService
				end
				s:Play()
				Debris:AddItem(s, e.dur or 5)
				if sfxHolder then Debris:AddItem(sfxHolder, (e.dur or 5) + 1) end
				task.spawn(function()
					local t0 = os.clock()
					while s.Parent and not s.IsLoaded and os.clock() - t0 < 2 do task.wait(0.1) end
					if not s.Parent or (s.IsLoaded and s.TimeLength > 0) then return end
					local raw = tostring(s.SoundId)
					local alt = resolveSwap(SFX_SWAP[raw] or SFX_SWAP[raw:match("%d+") or ""]) or PUBLIC_SFX[raw]
					if not alt and AUTO_PUBLIC_SFX then
						alt = publicFor(e.name, e.dur and e.dur * sfxSpeed(e) or nil)
						if alt then PUBLIC_SFX[raw] = alt end
					end
					if alt and os.clock() - t0 < 0.6 then
						pcall(function()
							s:Stop()
							s.SoundId = alt
							s:Play()
						end)
					else
						warn("[FX] sound " .. raw .. " is private/blocked here and no public match was found. Add it to SFX_SWAP to hear it.")
					end
				end)
				return
			end

			local cls = e.class
			local fx = Instance.new(cls)
			fx:SetAttribute("_Replay", true)
			fx.Name = e.name or cls
			setProps(fx, e.props)
			local life = (e.dur or 2) + 2 + (e.delay or 0)

			if cls == "Highlight" then
				fx.Adornee = fxChar
				fx.Parent = fxChar
			elseif cls == "Explosion" then
				fx.BlastPressure = 0
				fx.DestroyJointRadiusPercent = 0
				fx.Position = (fxRoot.CFrame * ((e.mount and ((e.mount.part and e.mount.rcf) or e.mount.cf)) or CFrame.new())).Position
				fx.Parent = workspace
			elseif cls == "ForceField" then
				fx.Parent = fxChar
			elseif cls == "Atmosphere" or fx:IsA("PostEffect") then
				fx.Parent = game:GetService("Lighting")
			elseif cls == "Beam" or cls == "Trail" then
				local a0, h0 = mountFor(e.att0 or e.mount)
				local a1, h1 = mountFor(e.att1 or e.mount)
				fx.Attachment0, fx.Attachment1 = a0, a1
				fx.Parent = a0
				Debris:AddItem(h0, life)
				Debris:AddItem(h1, life)
			else
				local att, holder = mountFor(e.mount)
				followPath(holder, e)
				if cls == "Fire" or cls == "Smoke" or cls == "Sparkles" then
					fx.Parent = att.Parent -- these legacy effects need a BasePart
				else
					fx.Parent = att
				end
				if cls == "ParticleEmitter" then
					if e.enabled then
						fx.Enabled = true
						task.delay(e.dur or 1.5, function() pcall(function() fx.Enabled = false end) end)
					else
						fx.Enabled = false
						task.spawn(function()
							RunService.Heartbeat:Wait()
							RunService.Heartbeat:Wait()
							if e.delay then task.wait(e.delay) end
							if fx.Parent then fx:Emit(e.emit or 10) end
						end)
					end
				end
				Debris:AddItem(holder, life)
			end
			Debris:AddItem(fx, life)
		end

		for _, e in ipairs(FX) do
			if e.kind == "sfx" then prepareSfx(e) end
		end

		local mine = false
		if mine then _G.__AnimClock = nil end

		-- load particle textures first, otherwise a burst can be invisible
		local textures = {}
		for _, e in ipairs(FX) do
			for _, kv in ipairs(e.props or {}) do
				if kv[1] == "Texture" then textures[#textures + 1] = tostring(kv[2]) end
			end
		end
		task.spawn(function() pcall(function() game:GetService("ContentProvider"):PreloadAsync(textures) end) end)

		for _, e in ipairs(FX) do
			task.spawn(function()
				local t0 = os.clock()
				while true do
					local clock = mine and _G.__AnimClock
					-- follow the animation's own clock, so lag or speed changes can't desync it
					if (clock or os.clock() - t0) >= (e.t or 0) then break end
					task.wait()
				end
				local ok, err = pcall(playFX, e)
				if not ok then warn("[FX] skipped:", err) end
			end)
		end

	end

-- the effects u added in the fx editor
local REC = {
	vfx3 = function() return ({
			{ t = 2, kind = "vfx", class = "ParticleEmitter", name = "0011", enabled = false, emit = 2, dur = 1.07712,
				mount = { part = nil, cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"Texture", "rbxassetid://17006200673"},
					{"Rate", 8.92121},
					{"Lifetime", NumberRange.new(0.328517,0.577125)},
					{"Speed", NumberRange.new(0.0113358,0.0113358)},
					{"Size", NumberSequence.new({
						NumberSequenceKeypoint.new(0,0,10.1652),
						NumberSequenceKeypoint.new(0.333333,18.5831,10.1652),
						NumberSequenceKeypoint.new(0.666667,27.2784,10.1652),
						NumberSequenceKeypoint.new(1,33.037,10.1652),
						NumberSequenceKeypoint.new(1,33.037,10.1652),
					})},
					{"Color", ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.new(1,1,1)),ColorSequenceKeypoint.new(1,Color3.new(1,1,1))})},
					{"Transparency", NumberSequence.new({NumberSequenceKeypoint.new(0,0.855615,0),NumberSequenceKeypoint.new(1,0.925,0)})},
					{"Rotation", NumberRange.new(-360,360)},
					{"RotSpeed", NumberRange.new(0,0)},
					{"SpreadAngle", Vector2.new(10,10)},
					{"Acceleration", Vector3.new(0,0,0)},
					{"Drag", 0},
					{"EmissionDirection", Enum.NormalId.Top},
					{"LightEmission", 0.5},
					{"LightInfluence", 0},
					{"LockedToPart", false},
					{"ZOffset", 0},
					{"Orientation", Enum.ParticleOrientation.VelocityPerpendicular},
					{"VelocityInheritance", 0},
					{"TimeScale", 0.9},
					{"Squash", NumberSequence.new({NumberSequenceKeypoint.new(0,0,0),NumberSequenceKeypoint.new(1,0,0)})},
					{"Shape", Enum.ParticleEmitterShape.Box},
					{"ShapeInOut", Enum.ParticleEmitterShapeInOut.Outward},
					{"ShapeStyle", Enum.ParticleEmitterShapeStyle.Volume},
					{"ShapePartial", 1},
					{"FlipbookLayout", Enum.ParticleFlipbookLayout.Grid4x4},
					{"FlipbookMode", Enum.ParticleFlipbookMode.OneShot},
					{"FlipbookFramerate", NumberRange.new(0.44606,0.44606)},
					{"FlipbookStartRandom", false},
					{"Brightness", 0.25},
				} },

})[1] end,
	sfx79 = function() return ({
			{ t = 78, kind = "sfx", name = "Bass", dur = 3.05739,
				props = {
					{"SoundId", "rbxassetid://8406997653"},
					{"Volume", 1},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

})[1] end,
	sfx489 = function() return ({
			{ t = 488, kind = "sfx", name = "HeavySwing", dur = 0.537143,
				props = {
					{"SoundId", "rbxassetid://140527314975641"},
					{"Volume", 2},
					{"PlaybackSpeed", 0.7},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

})[1] end,
	sfx1622 = function() return ({
			{ t = 1621, kind = "sfx", name = "Swing2", dur = 1.58954,
				props = {
					{"SoundId", "rbxassetid://102318601910197"},
					{"Volume", 1},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

})[1] end,
	vfx2984 = function() return ({
			{ t = 2983, kind = "vfx", class = "ParticleEmitter", name = "Sparks1", enabled = false, emit = 7, dur = 0.84,
				mount = { part = nil, cf = CFrame.new(-40.6098,0.05,-53.16,1,0,0,0,1,0,0,0,1) },
				props = {
					{"Texture", "rbxassetid://13561656757"},
					{"Rate", 150},
					{"Lifetime", NumberRange.new(0.15,0.34)},
					{"Speed", NumberRange.new(10,10)},
					{"Size", NumberSequence.new({
						NumberSequenceKeypoint.new(0,1,0),
						NumberSequenceKeypoint.new(0.00243034,1.07397,0),
						NumberSequenceKeypoint.new(0.00997816,1.14772,0),
						NumberSequenceKeypoint.new(0.0230251,1.22096,0),
						NumberSequenceKeypoint.new(0.0419274,1.29338,0),
						NumberSequenceKeypoint.new(0.0669965,1.36456,0),
						NumberSequenceKeypoint.new(0.0984685,1.43408,0),
						NumberSequenceKeypoint.new(0.136477,1.50145,0),
						NumberSequenceKeypoint.new(0.181031,1.56617,0),
						NumberSequenceKeypoint.new(0.232,1.62775,0),
						NumberSequenceKeypoint.new(0.28912,1.68573,0),
						NumberSequenceKeypoint.new(0.352005,1.7397,0),
						NumberSequenceKeypoint.new(0.420178,1.78934,0),
						NumberSequenceKeypoint.new(0.493102,1.83441,0),
						NumberSequenceKeypoint.new(0.570221,1.87469,0),
						NumberSequenceKeypoint.new(0.650974,1.91007,0),
						NumberSequenceKeypoint.new(0.734825,1.94043,0),
						NumberSequenceKeypoint.new(0.821266,1.96565,0),
						NumberSequenceKeypoint.new(0.909815,1.98559,0),
						NumberSequenceKeypoint.new(1,2,0),
					})},
					{"Color", ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.new(0.686275,0.686275,0.686275)),ColorSequenceKeypoint.new(1,Color3.new(0.686275,0.686275,0.686275))})},
					{"Transparency", NumberSequence.new({NumberSequenceKeypoint.new(0,0.75,0),NumberSequenceKeypoint.new(1,0.75,0)})},
					{"Rotation", NumberRange.new(-90,-90)},
					{"RotSpeed", NumberRange.new(0,0)},
					{"SpreadAngle", Vector2.new(360,-360)},
					{"Acceleration", Vector3.new(0,0,0)},
					{"Drag", 7},
					{"EmissionDirection", Enum.NormalId.Top},
					{"LightEmission", -2},
					{"LightInfluence", 0},
					{"LockedToPart", false},
					{"ZOffset", 0.5},
					{"Orientation", Enum.ParticleOrientation.VelocityParallel},
					{"VelocityInheritance", 0},
					{"TimeScale", 1},
					{"Squash", NumberSequence.new({NumberSequenceKeypoint.new(0,2,0),NumberSequenceKeypoint.new(1,2,0)})},
					{"Shape", Enum.ParticleEmitterShape.Box},
					{"ShapeInOut", Enum.ParticleEmitterShapeInOut.Outward},
					{"ShapeStyle", Enum.ParticleEmitterShapeStyle.Volume},
					{"ShapePartial", 1},
					{"FlipbookLayout", Enum.ParticleFlipbookLayout.Grid4x4},
					{"FlipbookMode", Enum.ParticleFlipbookMode.OneShot},
					{"FlipbookFramerate", NumberRange.new(1,1)},
					{"FlipbookStartRandom", false},
					{"Brightness", 20},
				} },

})[1] end,
	sfx184 = function() return ({
			{ t = 183, kind = "sfx", name = "Clap", dur = 1.5428, pos = true,
				props = {
					{"SoundId", "rbxassetid://7823511893"},
					{"Volume", 1},
					{"PlaybackSpeed", 1.1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 100},
				} },

})[1] end,
	sfx186 = function() return ({
			{ t = 185, kind = "sfx", name = "Clap", dur = 1.73333, pos = true,
				props = {
					{"SoundId", "rbxassetid://18496842405"},
					{"Volume", 2},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0.2},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 100},
				} },

})[1] end,
	vfx516 = function() return ({
			{ t = 515, kind = "vfx", class = "ParticleEmitter", name = "Blood", enabled = false, emit = 15, dur = 1.5,
				mount = { part = nil, cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"Texture", "rbxassetid://7029770407"},
					{"Rate", 400},
					{"Lifetime", NumberRange.new(0.5,1)},
					{"Speed", NumberRange.new(10,200)},
					{"Size", NumberSequence.new({NumberSequenceKeypoint.new(0,0.4,0),NumberSequenceKeypoint.new(0.3,0.2,0),NumberSequenceKeypoint.new(1,0,0)})},
					{"Color", ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.new(0.458824,0,0)),ColorSequenceKeypoint.new(1,Color3.new(0.458824,0,0))})},
					{"Transparency", NumberSequence.new({NumberSequenceKeypoint.new(0,0,0),NumberSequenceKeypoint.new(1,0,0)})},
					{"Rotation", NumberRange.new(0,0)},
					{"RotSpeed", NumberRange.new(0,0)},
					{"SpreadAngle", Vector2.new(5,5)},
					{"Acceleration", Vector3.new(0,-20,0)},
					{"Drag", 7},
					{"EmissionDirection", Enum.NormalId.Front},
					{"LightEmission", 0},
					{"LightInfluence", 1},
					{"LockedToPart", false},
					{"ZOffset", 0},
					{"Orientation", Enum.ParticleOrientation.VelocityParallel},
					{"VelocityInheritance", 0},
					{"TimeScale", 1},
					{"Squash", NumberSequence.new({
						NumberSequenceKeypoint.new(0,-1,0),
						NumberSequenceKeypoint.new(0.2,0,0),
						NumberSequenceKeypoint.new(0.446345,0.211765,0),
						NumberSequenceKeypoint.new(1,-0.917647,0),
					})},
					{"Shape", Enum.ParticleEmitterShape.Box},
					{"ShapeInOut", Enum.ParticleEmitterShapeInOut.Outward},
					{"ShapeStyle", Enum.ParticleEmitterShapeStyle.Volume},
					{"ShapePartial", 1},
					{"FlipbookLayout", Enum.ParticleFlipbookLayout.None},
					{"FlipbookMode", Enum.ParticleFlipbookMode.Loop},
					{"FlipbookFramerate", NumberRange.new(1,1)},
					{"FlipbookStartRandom", false},
					{"Brightness", 1},
				} },

})[1] end,
	sfx522 = function() return ({
			{ t = 521, kind = "sfx", name = "Hit", dur = 1.74005,
				props = {
					{"SoundId", "rbxassetid://3932141920"},
					{"Volume", 1},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

})[1] end,
	vfx538 = function() return ({
			{ t = 537, kind = "vfx", class = "ParticleEmitter", name = "BloodSpread", enabled = false, emit = 15, dur = 6.5,
				mount = { part = nil, cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"Texture", "rbxassetid://8733226116"},
					{"Rate", 400},
					{"Lifetime", NumberRange.new(4,6)},
					{"Speed", NumberRange.new(30,50)},
					{"Size", NumberSequence.new({NumberSequenceKeypoint.new(0,1.8125,0),NumberSequenceKeypoint.new(0.109244,0.4375,0),NumberSequenceKeypoint.new(1,0.4,0)})},
					{"Color", ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.new(1,0.133333,0.133333)),ColorSequenceKeypoint.new(0.122837,Color3.new(0.666667,0,0)),ColorSequenceKeypoint.new(1,Color3.new(0.666667,0,0))})},
					{"Transparency", NumberSequence.new({NumberSequenceKeypoint.new(0,0,0),NumberSequenceKeypoint.new(1,0,0)})},
					{"Rotation", NumberRange.new(0,0)},
					{"RotSpeed", NumberRange.new(0,0)},
					{"SpreadAngle", Vector2.new(40,360)},
					{"Acceleration", Vector3.new(0,1,0)},
					{"Drag", 8},
					{"EmissionDirection", Enum.NormalId.Left},
					{"LightEmission", 0},
					{"LightInfluence", 0},
					{"LockedToPart", false},
					{"ZOffset", 0},
					{"Orientation", Enum.ParticleOrientation.VelocityParallel},
					{"VelocityInheritance", 0},
					{"TimeScale", 1},
					{"Squash", NumberSequence.new({
						NumberSequenceKeypoint.new(0,0.6,0),
						NumberSequenceKeypoint.new(0.0715397,-1.2,0),
						NumberSequenceKeypoint.new(0.2,0,0),
						NumberSequenceKeypoint.new(1,0,0),
					})},
					{"Shape", Enum.ParticleEmitterShape.Box},
					{"ShapeInOut", Enum.ParticleEmitterShapeInOut.Outward},
					{"ShapeStyle", Enum.ParticleEmitterShapeStyle.Volume},
					{"ShapePartial", 1},
					{"FlipbookLayout", Enum.ParticleFlipbookLayout.Grid4x4},
					{"FlipbookMode", Enum.ParticleFlipbookMode.OneShot},
					{"FlipbookFramerate", NumberRange.new(1,1)},
					{"FlipbookStartRandom", true},
					{"Brightness", 15},
				} },

})[1] end,
	vfx733 = function() return ({
			{ t = 732, kind = "vfx", class = "ParticleEmitter", name = "cresc", enabled = false, emit = 3, dur = 0.873186,
				mount = { part = nil, cf = CFrame.new(0,0,0,1,0,0,0,1,0,0,0,1) },
				props = {
					{"Texture", "rbxassetid://99188828191044"},
					{"Rate", 5.35926},
					{"Lifetime", NumberRange.new(0.186593,0.373186)},
					{"Speed", NumberRange.new(0.000185846,0.000185846)},
					{"Size", NumberSequence.new({
						NumberSequenceKeypoint.new(0,0,0.60467),
						NumberSequenceKeypoint.new(0.1,1.53493,0.60467),
						NumberSequenceKeypoint.new(0.2,2.29461,0.60467),
						NumberSequenceKeypoint.new(0.3,2.85885,0.60467),
						NumberSequenceKeypoint.new(0.4,3.31617,0.60467),
						NumberSequenceKeypoint.new(0.5,3.70101,0.60467),
						NumberSequenceKeypoint.new(0.6,4.03021,0.60467),
						NumberSequenceKeypoint.new(0.7,4.31219,0.60467),
						NumberSequenceKeypoint.new(0.8,4.5495,0.60467),
						NumberSequenceKeypoint.new(0.9,4.73678,0.60467),
						NumberSequenceKeypoint.new(1,4.83736,0.60467),
						NumberSequenceKeypoint.new(1,4.83736,0.60467),
					})},
					{"Color", ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.new(0.92549,0.92549,0.92549)),ColorSequenceKeypoint.new(1,Color3.new(0.92549,0.92549,0.92549))})},
					{"Transparency", NumberSequence.new({NumberSequenceKeypoint.new(0,0,0),NumberSequenceKeypoint.new(0.227216,0.56875,0.0734463),NumberSequenceKeypoint.new(1,1,0)})},
					{"Rotation", NumberRange.new(-360,360)},
					{"RotSpeed", NumberRange.new(0,0)},
					{"SpreadAngle", Vector2.new(56,56)},
					{"Acceleration", Vector3.new(0,0,0)},
					{"Drag", 0.535926},
					{"EmissionDirection", Enum.NormalId.Front},
					{"LightEmission", 1},
					{"LightInfluence", 0},
					{"LockedToPart", false},
					{"ZOffset", 0},
					{"Orientation", Enum.ParticleOrientation.VelocityPerpendicular},
					{"VelocityInheritance", 0},
					{"TimeScale", 1},
					{"Squash", NumberSequence.new({NumberSequenceKeypoint.new(0,0,0),NumberSequenceKeypoint.new(1,0,0)})},
					{"Shape", Enum.ParticleEmitterShape.Box},
					{"ShapeInOut", Enum.ParticleEmitterShapeInOut.Outward},
					{"ShapeStyle", Enum.ParticleEmitterShapeStyle.Volume},
					{"ShapePartial", 1},
					{"FlipbookLayout", Enum.ParticleFlipbookLayout.None},
					{"FlipbookMode", Enum.ParticleFlipbookMode.Loop},
					{"FlipbookFramerate", NumberRange.new(0.535926,0.535926)},
					{"FlipbookStartRandom", false},
					{"Brightness", 1},
				} },

})[1] end,
	sfx1227 = function() return ({
			{ t = 1226, kind = "sfx", name = "Punch", dur = 0.454649,
				props = {
					{"SoundId", "rbxassetid://106685608076122"},
					{"Volume", 1},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

})[1] end,
	sfx249 = function() return ({
			{ t = 248, kind = "sfx", name = "Dash", dur = 1.53687,
				props = {
					{"SoundId", "rbxassetid://3755636152"},
					{"Volume", 1},
					{"PlaybackSpeed", 1},
					{"Looped", false},
					{"TimePosition", 0},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

})[1] end,
	sfx1427 = function() return ({
			{ t = 1426, kind = "sfx", name = "Spin", dur = 0.948148,
				props = {
					{"SoundId", "rbxassetid://8120249833"},
					{"Volume", 2},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0.15},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

})[1] end,
	sfx1586 = function() return ({
			{ t = 1585, kind = "sfx", name = "Swing", dur = 0.826667,
				props = {
					{"SoundId", "rbxassetid://137122553198327"},
					{"Volume", 1},
					{"PlaybackSpeed", 0.9},
					{"Looped", false},
					{"TimePosition", 0.1},
					{"RollOffMode", Enum.RollOffMode.Linear},
					{"RollOffMinDistance", 10},
					{"RollOffMaxDistance", 300},
				} },

})[1] end,
}

local EDITS = {
	{ number = 3, part = "Root", t = 0.2, y = 0, x = 0, z = 0, kind = "vfx", anim = 1, snap = true },
	{ number = 79, part = "Root", kind = "sfx", anim = 1, t = 0.1 },
	{ number = 489, part = "Root", kind = "sfx", anim = 2, t = 0 },
	{ number = 1622, part = "Root", kind = "sfx", anim = 2, t = 1.5 },
	{ number = 2984, x = 41.5, t = 1.55, z = -50, part = "Root", kind = "vfx", anim = 2, y = 0.5 },
	{ number = 184, part = "Root", kind = "sfx", anim = 1, t = 0.15 },
	{ number = 186, part = "Root", kind = "sfx", anim = 1, t = 0.4 },
	{ number = 186, part = "Root", kind = "sfx", anim = 1, t = 0.55 },
	{ number = 79, part = "Root", kind = "sfx", anim = 2, t = 1.5 },
	{ number = 516, anim = 3, t = 0, part = "Root", kind = "vfx", snap = true, size = 0.75 },
	{ number = 522, part = "Root", kind = "sfx", anim = 3, t = 0 },
	{ number = 538, anim = 3, t = 0, part = "Root", kind = "vfx", snap = true, size = 0.5 },
	{ number = 733, y = 1.5, t = 0.5, z = 2, part = "Root", kind = "vfx", snap = true, anim = 4 },
	{ number = 1227, part = "Root", kind = "sfx", anim = 4, t = 0.55 },
	{ number = 249, part = "Root", kind = "sfx", anim = 7, t = 0.1 },
	{ number = 1427, part = "Root", kind = "sfx", anim = 8, t = 0 },
	{ number = 489, part = "Root", kind = "sfx", anim = 9, t = 0 },
	{ number = 1586, part = "Root", kind = "sfx", anim = 10, t = 0 },
}

local function scaleSequence(seq, k)
	local points = {}
	for _, key in seq.Keypoints do
		table.insert(points, NumberSequenceKeypoint.new(key.Time, key.Value * k, key.Envelope * k))
	end
	return NumberSequence.new(points)
end

-- puts ur changes on the effect
local function build(edit)
	local e = REC[edit.kind .. edit.number]()
	if e.kind == "sfx" then
		for _, kv in e.props do
			if kv[1] == "Volume" then kv[2] *= edit.volume or 1 end
			if kv[1] == "PlaybackSpeed" then kv[2] *= edit.speed or 1 end
		end
		return e
	end
	if e.kind == "obj" and edit.snap then
		local rotation = (e.rel or CFrame.new()).Rotation
		e.rel = CFrame.new(edit.x or 0, edit.y or 0, -6 - (edit.z or 0))
			* CFrame.Angles(0, math.rad(edit.turn or 0), 0) * rotation
		e.mount, e.path = nil, nil
	end
	if e.kind ~= "vfx" then return e end
	local size = edit.size or 1
	local shift = CFrame.new(edit.x or 0, edit.y or 0, -(edit.z or 0))
	local turn = CFrame.Angles(0, math.rad(edit.turn or 0), 0)
	local line = e.class == "Trail" or e.class == "Beam"
	if edit.part and edit.part ~= "Root" then
		e.mount = { part = edit.part, cf = CFrame.new() }
		e.att0, e.att1 = nil, nil
	end
	e.mount = e.mount or { cf = CFrame.new() }
	if line then
		e.att0 = e.att0 or { part = e.mount.part, cf = CFrame.new(0, 1, 0) }
		e.att1 = e.att1 or { part = e.mount.part, cf = CFrame.new(0, -1, 0) }
	end
	-- puts the effect on your body, facing your way, ignoring where it was recorded
	if edit.snap then
		e.mount = e.mount or {}
		local a = e.att0 and e.att0.cf and e.att0.cf.Position
		local b = e.att1 and e.att1.cf and e.att1.cf.Position
		local half = a and b and (a - b) / 2
		if not half or half.Magnitude > 10 or half.Magnitude < 0.05 then half = Vector3.new(0, 1, 0) end
		local function place(m, offset)
			if not m then return end
			m.part, m.rcf = nil, nil
			m.cf = CFrame.new(offset)
		end
		place(e.mount, Vector3.zero)
		place(e.att0, half)
		place(e.att1, -half)
		e.path = nil
	end
	local function move(m)
		if not m then return end
		local function apply(cf)
			cf = cf or CFrame.new()
			local position = cf.Position
			-- trails get wider by spreading their two ends apart
			if e.class == "Trail" then position *= size end
			return shift * CFrame.new(position) * turn * cf.Rotation
		end
		local cf = apply(m.cf)
		if m.rcf then m.rcf = apply(m.rcf) end
		m.cf = cf
	end
	move(e.mount)
	move(e.att0)
	move(e.att1)
	for _, kv in e.props do
		local name, value = kv[1], kv[2]
		if name == "Size" and typeof(value) == "NumberSequence" then
			kv[2] = scaleSequence(value, size)
		elseif name == "Speed" and typeof(value) == "NumberRange" then
			kv[2] = NumberRange.new(value.Min * size, value.Max * size)
		elseif (name == "Range" or name == "Width0" or name == "Width1") and type(value) == "number" then
			kv[2] = value * size
		end
	end
	if e.class ~= "ParticleEmitter" then
		e.enabled = true
		table.insert(e.props, { "Enabled", true })
	end
	return e
end

local playing = {} -- model -> the animation on it

local SMOOTH = 22 -- higher follows the keyframes tighter, lower is softer
local RELAX_TIME = 0.2
local fading = {}

local function halt(model)
	if playing[model] then
		playing[model].conn:Disconnect()
		playing[model] = nil
	end
	if fading[model] then
		fading[model]:Disconnect()
		fading[model] = nil
	end
end

local function motorsOf(model)
	local motors = {}
	for _, name in ipairs({ "HumanoidRootPart", "Torso" }) do
		local holder = model:FindFirstChild(name)
		for _, child in ipairs(holder and holder:GetChildren() or {}) do
			if child:IsA("Motor6D") then motors[child.Name] = child end
		end
	end
	return motors
end

-- eases the body back to rest instead of snapping
local function relax(model)
	halt(model)
	local from = {}
	for _, motor in pairs(motorsOf(model)) do from[motor] = motor.Transform end
	local passed = 0
	fading[model] = game:GetService("RunService").Stepped:Connect(function(_, dt)
		passed += dt
		local w = math.min(passed / RELAX_TIME, 1)
		w = w * w * (3 - 2 * w)
		for motor, cf in pairs(from) do
			if motor.Parent then motor.Transform = cf:Lerp(CFrame.new(), w) end
		end
		if passed >= RELAX_TIME and fading[model] then
			fading[model]:Disconnect()
			fading[model] = nil
		end
	end)
end

local function stop(model)
	if playing[model] then relax(model) end
end

-- plays animation number n on any R6 body (you or an NPC)
local function play(model, n, looped, hold)
	halt(model)
	local motors = {}
	for _, holder in ipairs({ model:FindFirstChild("HumanoidRootPart"), model:FindFirstChild("Torso") }) do
		for _, child in ipairs(holder:GetChildren()) do
			if child:IsA("Motor6D") then motors[child.Name] = child end
		end
	end
	local entry = data[n]
	entry.cache = entry.cache or entry.frames()
	local frames = entry.cache
	local total = 0
	for _, f in ipairs(frames) do
		total += f.dt
		f.at = total
	end
	local function effects()
		for _, edit in EDITS do
			if edit.anim == n then
				task.spawn(function()
					local ok, err = pcall(function()
						local e = build(edit)
						e.t = edit.t
						playEffects({ e }, model)
					end)
					if not ok then warn("[FX]", err) end
				end)
			end
		end
		if entry.fx then
			local list = {}
			for _, e in ipairs(entry.fx()) do
				if e.kind ~= "vfx" and e.name ~= "Water" then table.insert(list, e) end -- no water sounds
			end
			task.spawn(function()
				local ok, err = pcall(playEffects, list, model)
				if not ok then warn("[FX]", err) end
			end)
		end
	end
	local elapsed, index = 0, 1
	local current = { motors = motors, n = n }
	local shown = {} -- starts from the pose the body is in now
	for name, motor in pairs(motors) do
		if not (frames[1] and frames[1].j[name]) then motor.Transform = CFrame.new() end
		shown[name] = motor.Transform
	end
	playing[model] = current
	effects()
	-- Stepped runs after the Animator, so these poses win
	current.conn = game:GetService("RunService").Stepped:Connect(function(_, dt)
		if not model.Parent then return stop(model) end
		elapsed += dt
		if elapsed > total then
			if looped then
				elapsed, index = elapsed % total, 1
				effects()
			elseif hold then
				elapsed = total
			elseif elapsed > total + 0.1 then
				return stop(model)
			end
		end
		while frames[index + 1] and frames[index + 1].at <= elapsed do index += 1 end
		local a, b = frames[index], frames[index + 1] or frames[index]
		local alpha = math.clamp((elapsed - a.at) / math.max(b.at - a.at, 1e-6), 0, 1)
		for name, cf in pairs(b.j) do
			local motor = motors[name]
			if motor and motor.Parent and a.j[name] then
				shown[name] = shown[name]:Lerp(a.j[name]:Lerp(cf, alpha), 1 - math.exp(-SMOOTH * dt))
				motor.Transform = shown[name]
			end
		end
	end)
end

local function current(model)
	return playing[model] and playing[model].n
end

local function length(n)
	return data[n].length
end

return { effects = playEffects, play = play, stop = stop, relax = relax, current = current, length = length, count = #data }
end)()

local buildId, cleanup = 0, nil

local REACH_DELAY, REACH_TIME = 1, 5
local CHASE_SPEED = 14
local NPC_COMBO = { 7, 8, 9, 10 } -- the NPC's m1
local MY_COMBO = { 1, 2, 4 } -- your hits back, the last one kills
local REACH_ME, REACH_HIM = 4.5, 7

-- the eat script's arm reach points a shoulder so the hand goes to a spot
local function reach(motor, torsoCF, side, target, weight)
	local pivot = torsoCF * motor.C0
	local animated = pivot * motor.Transform * motor.C1:Inverse()
	local armRot = animated.Rotation
	local toHand = Vector3.new(0.5 * side, -1.5, 0)
	local current = armRot:VectorToWorldSpace(toHand).Unit
	local offset = target - pivot.Position
	if offset.Magnitude < 0.05 then return end
	local wanted = offset.Unit
	local axis = current:Cross(wanted)
	if axis.Magnitude > 1e-4 then
		armRot = CFrame.fromAxisAngle(axis.Unit, math.atan2(axis.Magnitude, current:Dot(wanted))) * armRot
	end
	local stretch = math.clamp(offset.Magnitude - toHand.Magnitude, -0.8, 1.5)
	local joint = pivot.Position + wanted * stretch
	local goal = CFrame.new(joint) * armRot * CFrame.new(-motor.C1.Position)
	motor.Transform = motor.Transform:Lerp(pivot:Inverse() * goal * motor.C1, weight)
end

local function build()
	if not running then return end
	buildId += 1
	local myBuild = buildId
	local char = player.Character
	if not char then return end
	local backpack = player:WaitForChild("Backpack")
	local myHum = char:WaitForChild("Humanoid", 10)
	if not myHum then return end
	local r6 = myHum.RigType == Enum.HumanoidRigType.R6
	local torso = char:WaitForChild(r6 and "Torso" or "UpperTorso", 10)
	local hand = char:WaitForChild(r6 and "Right Arm" or "RightHand", 10)
	-- a newer build started while this one was waiting
	if myBuild ~= buildId or not torso or not hand then return end
	if cleanup then pcall(cleanup) cleanup = nil end

	local tool = Instance.new("Tool")
	tool.Name = "Knife"
	tool.CanBeDropped = false
	tool.RequiresHandle = false

	local A = CFrame.Angles(-math.pi, 0, -math.pi)
	local B = CFrame.Angles(0, math.pi / 2, 0)
	local W = CFrame.Angles(math.pi / 2, -math.pi / 4, -math.pi / 2)
	local I = CFrame.new()

	-- { kind, x, y, z, rotation, size x, size y, size z }  (values from Grab Knife v3) (sorry me skid)
	local data = {
		{ "Cylinder", 20.4525, 6.145, -134.4, A, 1, .25, .25 },
		{ "Ball", 19.9725, 6.145, -134.4, B, .35, .35, .35 },
		{ "Ball", 20.9725, 6.145, -134.4, B, .25, .25, .25 },
		{ "Block", 19.9475, 6.145, -134.4, B, .35, .35, .1 },
		{ "Cylinder", 19.9475, 6.325, -134.4, A, .1, .35, .35 },
		{ "Cylinder", 19.9475, 5.975, -134.4, A, .1, .35, .35 },
		{ "Blade", 18.4375, 6.145, -134.401, B, .05, .28, .84 },
		{ "Blade", 19.7425, 6.145, -134.401, B, .05, .28, .29 },
		{ "Blade", 19.1075, 6.085, -134.401, B, .05, .16, .98 },
		{ "Wedge", 18.0163, 6.1438, -134.4, W, .05, .2, .2 },
		{ "White", 19.947, 5.975, -134.4, I, .05, .36, .36, true },
		{ "White", 18.98, 6.14, -134.405, I, 1.82, .1, .05 },
		{ "White", 19.947, 6.325, -134.4, I, .05, .36, .36, true },
		{ "White", 19.883, 6.145, -134.4, I, .05, .32, .32, true },
		{ "White", 20.943, 6.145, -134.4, I, .05, .26, .26, true },
		{ "White", 20.123, 6.145, -134.4, I, .05, .26, .26, true },
	}
	for _, x in ipairs({ 18.8563, 18.9663, 19.0663, 19.1663, 19.2763, 19.3863, 19.4963, 19.5963 }) do
		table.insert(data, { "Wedge", x, 6.1538, -134.4004, W, .05, .2, .2 })
	end

	local model = Instance.new("Model")
	model.Name = "NPCKnife"
	local root
	local welds = {}
	for _, d in ipairs(data) do
		local kind = d[1]
		local part = Instance.new(kind == "Wedge" and "WedgePart" or "Part")
		if kind == "Cylinder" or (kind == "White" and d[9]) then
			part.Shape = Enum.PartType.Cylinder
		elseif kind == "Ball" then
			part.Shape = Enum.PartType.Ball
		end
		part.Size = Vector3.new(d[6], d[7], d[8])
		part.CFrame = CFrame.new(d[2], d[3], d[4]) * d[5]
		if kind == "Blade" or kind == "Wedge" then
			part.Color, part.Material = Color3.fromRGB(237, 234, 234), Enum.Material.Metal
			Instance.new("BlockMesh", part).Scale = Vector3.new(0.5, 1, 1)
		elseif kind == "White" then
			part.Color, part.Material = Color3.fromRGB(248, 248, 248), Enum.Material.SmoothPlastic
		else
			part.Color, part.Material = Color3.fromRGB(27, 27, 27), Enum.Material.Concrete
		end
		part.CanCollide, part.Massless, part.Anchored = false, true, false
		part.Parent = model
		if not root then
			root = part
		else
			local w = Instance.new("Weld")
			w.Part0, w.Part1 = root, part
			w.C0 = root.CFrame:ToObjectSpace(part.CFrame)
			w.Parent = part
			table.insert(welds, { weld = w, part = part })
		end
	end
	model.PrimaryPart = root
	knifeRoot, myTool, flying = root, tool, nil
	if hatKnife then
		for _, part in ipairs(model:GetChildren()) do part.Transparency = 1 end
	end

	local tip, base = Instance.new("Attachment", root), Instance.new("Attachment", root)
	tip.Position, base.Position = Vector3.new(2.3, 0, 0), Vector3.new(0.6, 0, 0)
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = tip, base
	trail.Lifetime, trail.LightEmission, trail.Enabled = 0.175, 0.5, false
	trail.Transparency = NumberSequence.new(0.5)
	trail.Parent = root

	local knifeWeld = Instance.new("Weld")
	local inHand = CFrame.fromEulerAnglesXYZ(1.55, math.rad(-90), 1.55) * CFrame.new(0, 0.95, 0)
	local reversed = CFrame.fromEulerAnglesXYZ(1.55, math.rad(-90), -1.55) * CFrame.new(0, 0.95, 0)

	local waistPart = r6 and torso or char:FindFirstChild("LowerTorso") or torso
	local thief -- the NPC that took the knife
	local holster
	function holster()
		if thief then return end
		knifeWeld.Part0 = waistPart
		knifeWeld.C1 = CFrame.new()
		-- left hip, blade down and a little back
		knifeWeld.C0 = CFrame.new(-waistPart.Size.X / 2 - 0.15, r6 and -0.8 or 0, -0.1)
			* CFrame.Angles(-0.35, 0, 0) * CFrame.Angles(0, 0, -math.pi / 2)
	end
	local function draw()
		knifeWeld.Part0 = hand
		knifeWeld.C0 = CFrame.new()
		knifeWeld.C1 = inHand
	end
	holster()
	knifeWeld.Part1 = root
	model.Parent = char
	knifeWeld.Parent = root

	local arms = {} -- animation welds, R6 only
	local function restArms()
		for _, arm in pairs(arms) do
			arm.weld:Destroy()
			if arm.motor then arm.motor.Enabled = true end
		end
		table.clear(arms)
	end

	local function getArm(side)
		if arms[side] then return arms[side].weld end
		local limb = char:FindFirstChild(side .. " Arm")
		if not limb then return end
		local motor = torso:FindFirstChild(side .. " Shoulder")
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1 = limb, torso
		weld.C0 = CFrame.new(side == "Right" and -1.5 or 1.5, 0, 0)
		if motor then motor.Enabled = false end
		weld.Parent = limb
		arms[side] = { weld = weld, motor = motor }
		return weld
	end

	local function pose(right, left, time)
		if not r6 then task.wait(time) return end
		local goals = { Right = right, Left = left }
		local starts, welds = {}, {}
		for side, goal in pairs(goals) do
			welds[side] = getArm(side)
			starts[side] = welds[side] and welds[side].C0
		end
		local passed = 0
		while passed < time * 1.4 do
			passed += RunService.Heartbeat:Wait()
			for side, weld in pairs(welds) do
				local w = math.min(passed / (time * 1.4), 1)
				weld.C0 = starts[side]:Lerp(goals[side], w * w * (3 - 2 * w))
			end
		end
	end

	local restR, restL = CFrame.new(-1.5, 0, 0), CFrame.new(1.5, 0, 0)
	local holdR = CFrame.new(-0.9, 0.8, -1.1) * CFrame.Angles(-1.5, 0, -1.3)
	local holdL = CFrame.new(0.8, 1, -0.5) * CFrame.Angles(-1.5, 0, 1.1)

	local takeKnife -- defined below, grab needs it
	local held, heldHum, loop, loop2
	local collisions = {}
	local busy = false
	local holdConn, cutting, heldAt = nil, false, 0

	local function nearestNPC()
		local root = char:FindFirstChild("HumanoidRootPart")
		if not root then return end
		local best, bestDist = nil, RANGE
		for _, obj in ipairs(workspace:GetDescendants()) do
			if obj:IsA("Humanoid") and obj.Parent then
				local npc = npcFrom(npcRoot(obj.Parent))
				if npc then
					local offset = npcRoot(npc).Position - root.Position
					if offset.Magnitude < bestDist and root.CFrame.LookVector:Dot(offset) > 0 then
						best, bestDist = npc, offset.Magnitude
					end
				end
			end
		end
		return best
	end

	local function letGo()
		if loop then loop:Disconnect() loop = nil end
		if loop2 then loop2:Disconnect() loop2 = nil end
		local npc, parts = held, collisions
		if npc and states[npc] then states[npc].held = false end
		if holdConn then holdConn:Disconnect() holdConn = nil end
		if npc then
			busy = false
			Anims.relax(npc)
		end
		collisions = {}
		if heldHum then heldHum.PlatformStand = false end
		held, heldHum = nil, nil
		-- wait before collisions return, so the two bodies don't push apart
		task.delay(0.6, function()
			if held == npc then return end
			for part in pairs(parts) do
				if originalCollide[part] ~= nil then
					part.CanCollide = originalCollide[part]
					originalCollide[part] = nil
				end
			end
		end)
	end

	local function release()
		letGo()
		if tool.Parent == char then knifeWeld.C1 = inHand else holster() end
		restArms()
	end

	-- ur knife sounds
	local function sfx(id)
		local s = Instance.new("Sound")
		s.SoundId = "rbxassetid://" .. id
		s.Volume = 1
		s.Parent = game:GetService("SoundService")
		s.Ended:Once(function() s:Destroy() end)
		s:Play()
	end

	local function swingSound()
		sfx(math.random(2) == 1 and "7801336419" or "7801329626")
	end

	local function grab()
		if busy then return end
		if held then return end
		busy = true
		knifeWeld.C1 = reversed
		pose(CFrame.new(-1.2, 1.3, 0.4) * CFrame.Angles(0.5, 0, -1.2), CFrame.new(1.2, 1.3, 0) * CFrame.Angles(0, 0, 1.2), 0.2)
		local npc = nearestNPC()
		trail.Enabled = true
		pose(holdR, holdL, 0.15)
		trail.Enabled = false
		if npc and tool.Parent == char then
			held, heldHum = npc, npc:FindFirstChildOfClass("Humanoid")
			heldHum.PlatformStand = true
			local st = stateOf(npc)
			for part in pairs(table.clone(st.limp)) do getUp(st, part) end
			st.held = true
			for _, part in ipairs(npc:GetDescendants()) do
				if part:IsA("BasePart") and not (st.lost and st.lost[part]) then
					if originalCollide[part] == nil then originalCollide[part] = part.CanCollide end
					collisions[part] = true
				end
			end
			local function keep()
				if held ~= npc then return end
				local myRoot = char:FindFirstChild("HumanoidRootPart")
				local target = npcRoot(npc)
				if not myRoot or not target or heldHum.Health <= 0 then release() return end
				-- the Humanoid turns collisions back on, so turn them off every step
				for part in pairs(collisions) do
					part.CanCollide = false
					part.AssemblyLinearVelocity = Vector3.zero
					part.AssemblyAngularVelocity = Vector3.zero
				end
				target.CFrame = myRoot.CFrame * CFrame.new(-0.4 + math.sin(os.clock() * 7) * 0.02, 0, -1.3)
					* CFrame.Angles(0, math.sin(os.clock() * 5) * 0.03, 0)
			end
			keep()
			loop = RunService.PreSimulation:Connect(keep)
			loop2 = RunService.Heartbeat:Connect(keep)

			-- they slowly reach for the knife, click before they get it
			heldAt, cutting = os.clock(), false
			local arms2 = getMotors(npc)
			holdConn = RunService.Stepped:Connect(function()
				-- only the hat npcs can take ur knife
				if held ~= npc or cutting or not hatNPCs[npc] then return end
				local progress = math.clamp((os.clock() - heldAt - REACH_DELAY) / REACH_TIME, 0, 1)
				local theirTorso, theirHead = npc:FindFirstChild("Torso"), npc:FindFirstChild("Head")
				if theirTorso and theirHead then
					local blade = (hatKnife and hatKnife.Parent and hatKnife) or knifeRoot
					local weight = math.min(progress / 0.85, 1) -- hands arrive, then hold on before the take
					weight = weight * weight * (3 - 2 * weight)
					for side, key in pairs({ [1] = "rs", [-1] = "ls" }) do
						local motor = arms2[key]
						if motor then
							motor.Transform = CFrame.new()
							reach(motor, theirTorso.CFrame, side, blade.Position + theirTorso.CFrame.RightVector * 0.2 * side, weight)
						end
					end
				end
				if progress >= 1 then task.spawn(takeKnife, npc) end
			end)
			return -- stays busy until the click, the let go or the take
		end
		pose(restR, restL, 0.15)
		release()
		busy = false
	end

	local function cut()
		local npc = held
		if not npc or cutting or not holdConn or os.clock() - heldAt < 0.3 then return end
		cutting = true
		holdConn:Disconnect()
		holdConn = nil
		pose(CFrame.new(-0.9, 0.8, -1.1) * CFrame.Angles(-1.9, 0, -1.4), CFrame.new(0.8, 0.5, -0.5) * CFrame.Angles(-1.5, 0.4, 1.1), 0.15)
		local myRoot = char:FindFirstChild("HumanoidRootPart")
		if held == npc and myRoot and tool.Parent == char then
			trail.Enabled = true
			swingSound()
			local look, right = myRoot.CFrame.LookVector, myRoot.CFrame.RightVector
			letGo()
			busy = true
			local head = npc:FindFirstChild("Head")
			local body = npc:FindFirstChild("Torso") or npc:FindFirstChild("UpperTorso")
			kill(npc, look * 20 + Vector3.yAxis * 10, true)
			if head then
				head.AssemblyLinearVelocity = right * 6 + Vector3.yAxis * 16 + look * 4
				head.AssemblyAngularVelocity = Vector3.new(math.random(-12, 12), math.random(-12, 12), math.random(-12, 12))
				burst(head.Position - Vector3.new(0, 0.5, 0), 45)
				if not hatBlood() then bleed(head, Vector3.new(0, -head.Size.Y / 2, 0), BLEED_TIME, 10) end
			end
			if body then bleed(body, Vector3.new(0, body.Size.Y / 2, 0), BLEED_TIME, 24) end
			pose(CFrame.new(-0.9, 1.7, -0.5) * CFrame.Angles(-0.25, 0, -1.4), CFrame.new(0.8, 1.6, -0.5) * CFrame.Angles(-1.5, -1, 1.1), 0.1)
			trail.Enabled = false
			task.wait(0.2)
		end
		pose(restR, restL, 0.15)
		release()
		busy = false
	end

	-- the body part under the tap or cursor, else the one closest to it on screen
	local function aimedPart(npc)
		local camera = workspace.CurrentCamera
		local mouse = player:GetMouse()
		local point = Vector2.new(mouse.X, mouse.Y)
		if not game:GetService("UserInputService").MouseEnabled and mouse.X <= 0 then
			point = camera.ViewportSize / 2
		end
		local best, score = nil, math.huge
		for _, name in ipairs(BODY) do
			local part = npc:FindFirstChild(name)
			if part then
				local at2, visible = camera:WorldToScreenPoint(part.Position)
				local d = (Vector2.new(at2.X, at2.Y) - point).Magnitude
				if visible and d < score then best, score = part, d end
			end
		end
		if not best then -- weird model, check every part u can see
			local root = npcRoot(npc)
			for _, part in npc:GetDescendants() do
				if part:IsA("BasePart") and part ~= root and part.Transparency < 1 then
					local at2, visible = camera:WorldToScreenPoint(part.Position)
					local d = (Vector2.new(at2.X, at2.Y) - point).Magnitude
					if visible and d < score then best, score = part, d end
				end
			end
		end
		return best or npc:FindFirstChild("Torso") or npc:FindFirstChild("UpperTorso")
	end

	local function stab()
		if held then cut() return end
		if busy then return end
		busy = true
		pose(CFrame.new(-0.2, 0.2, -0.5) * CFrame.Angles(0, -3.1, 0.9), CFrame.new(1.5, 0.6, 0) * CFrame.Angles(0, 0, 0.5), 0.15)
		local npc = nearestNPC()
		local part = npc and aimedPart(npc)
		trail.Enabled = true
		swingSound()
		pose(CFrame.new(-0.5, 2, 0) * CFrame.Angles(0, 0, -1.55), restL, 0.12)
		local myRoot = char:FindFirstChild("HumanoidRootPart")
		if part and part.Parent and myRoot and tool.Parent == char then
			local offset = part.CFrame:PointToObjectSpace(myRoot.Position)
			local half = part.Size / 2
			offset = Vector3.new(math.clamp(offset.X, -half.X, half.X), math.clamp(offset.Y, -half.Y, half.Y), math.clamp(offset.Z, -half.Z, half.Z))
			burst(part.CFrame:PointToWorldSpace(offset), 14)
			bleed(part, offset, BLEED_TIME, 14)
			if part.Name == "Head" then
				kill(npc, myRoot.CFrame.LookVector * 14 + Vector3.yAxis * 10, true)
			elseif TORSO[part.Name] or isCore(npc, part) then
				if hurt(npc, STAB_DAMAGE, true) then kill(npc) end
			else
				sever(npc, part, myRoot.CFrame.LookVector * 10 + Vector3.yAxis * 12)
				if hurt(npc, STAB_DAMAGE, true) then kill(npc) end -- arms n legs can finish em too
			end
		end
		trail.Enabled = false
		task.wait(0.15)
		pose(restR, restL, 0.15)
		release()
		busy = false
	end

	local function giveBack(keepMyAnim)
		local t = thief
		if not t then return end
		thief = nil
		t.conn:Disconnect()
		if t.solid then
			task.delay(0.6, function()
				if t.hum.Parent and t.hum.Health > 0 then
					for part, was in pairs(t.solid) do
						part.CanCollide, part.CanTouch = was[1], was[2]
					end
				end
			end)
		end
		for _, c in ipairs(t.inputs) do c:Disconnect() end
		t.prompt:Destroy()
		if t.emote then t.emote(nil) end
		if t.thaw then t.thaw() end
		Anims.stop(t.npc)
		if not keepMyAnim then Anims.stop(char) end
		if t.rec then
			t.rec.chasing, t.rec.anim = false, nil
			t.rec.fleeUntil = os.clock() + FLEE_TIME
		elseif t.hum.Parent then
			t.hum.WalkSpeed = t.speed
		end
		holster()
		model.Parent = char
		tool.Parent = player:FindFirstChildOfClass("Backpack")
	end

	function takeKnife(npc)
		if thief or held ~= npc then return end
		local hum = npc:FindFirstChildOfClass("Humanoid")
		local root = npc:FindFirstChild("HumanoidRootPart")
		local torso = npc:FindFirstChild("Torso") or npc:FindFirstChild("UpperTorso")
		local arm = npc:FindFirstChild("Right Arm") or npc:FindFirstChild("RightHand")
		local lost = stateOf(npc).lost
		if arm and lost and lost[arm] then arm = npc:FindFirstChild("Left Arm") or torso end
		if arm and lost and lost[arm] then arm = torso end
		if not (hum and root and torso and arm) then release() return end

		local t = { npc = npc, hum = hum, rec = hatNPCs[npc], speed = hum.WalkSpeed, inputs = {} }
		thief = t
		if t.rec then
			t.rec.chasing, t.rec.beg, t.rec.anim = true, false, nil
			for _, track in pairs(t.rec.tracks) do track:Stop(0) end
		end
		letGo()
		restArms()
		myHum:UnequipTools()
		tool.Parent = nil
		knifeWeld.Part0 = arm
		knifeWeld.C0, knifeWeld.C1 = CFrame.new(), inHand
		model.Parent = hatFolder

		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText, prompt.ObjectText = "Take knife", "Your knife"
		prompt.HoldDuration = 0.4
		prompt.MaxActivationDistance = 9
		prompt.RequiresLineOfSight = false
		prompt.Parent = torso
		t.prompt = prompt

		local function myRootNow()
			return char:FindFirstChild("HumanoidRootPart")
		end

		-- laugh / cheer on the NPC, nil stops it
		local function emote(name)
			if t.track then t.track:Stop(0.2) t.track = nil end
			if t.rec then setAnim(t.rec, name) return end
			local animator = name and hum:FindFirstChildOfClass("Animator")
			if not animator then return end
			local animation = Instance.new("Animation")
			animation.AnimationId = "rbxassetid://" .. (name == "laugh" and 129423131 or 129423030)
			local ok, track = pcall(function() return animator:LoadAnimation(animation) end)
			if ok then
				track.Looped = true
				track:Play(0.2)
				t.track = track
			end
		end
		t.emote = emote

		local saved
		local function freeze()
			if not saved then saved = { myHum.WalkSpeed, myHum.JumpPower, myHum.JumpHeight } end
			myHum.WalkSpeed, myHum.JumpPower, myHum.JumpHeight = 0, 0, 0
		end
		local function thaw()
			if not saved then return end
			myHum.WalkSpeed, myHum.JumpPower, myHum.JumpHeight = saved[1], saved[2], saved[3]
			saved = nil
		end
		t.thaw = thaw

		local mode, nextHit, m1 = "intro", 0, 0

		local function startChase()
			if thief ~= t then return end
			emote(nil)
			mode, nextHit = "chase", os.clock()
			prompt.Enabled = true
		end

		-- turns round to face you, pulls the knife out and hits: you react, he laughs
		local myRoot = myRootNow()
		if myRoot then
			local spot = myRoot.Position + myRoot.CFrame.LookVector * 2.8
			root.CFrame = CFrame.lookAt(spot, Vector3.new(myRoot.Position.X, spot.Y, myRoot.Position.Z))
		end
		prompt.Enabled = false
		Anims.play(npc, 10)
		local swing = Anims.length(10)
		task.delay(0.35, function()
			if thief ~= t then return end
			local mine = myRootNow()
			if mine then burst(mine.Position + Vector3.yAxis * 0.5, 14) end
			Anims.play(char, 3)
		end)
		task.delay(swing, function()
			if thief ~= t then return end
			Anims.stop(npc)
			emote("laugh")
			if t.rec then say(t.rec, "HAHAHA") end
		end)
		-- 0.5s after your A3 ends (he always gets at least 1s of laughing)
		task.delay(math.max(0.35 + Anims.length(3), swing + 1) + 0.5, startChase)

		-- his hit "kills" you: he cheers, you get up by yourself, he waits, then chases again
		local GET_UP_WAIT = 1.5
		local function knockDown()
			mode = "down"
			prompt.Enabled = false
			freeze()
			local mine = myRootNow()
			if mine then burst(mine.Position + Vector3.yAxis * 0.5, 14) end
			Anims.play(char, 5, false, true)
			task.delay(0.6, function()
				if thief ~= t or (mode ~= "down" and mode ~= "rising") then return end
				Anims.stop(npc)
				emote("cheer")
			end)
			task.delay(Anims.length(5), function()
				if thief ~= t or mode ~= "down" then return end
				mode = "rising"
				Anims.play(char, 1)
				task.delay(Anims.length(1), function()
					if thief ~= t then return end
					thaw()
					task.delay(GET_UP_WAIT, startChase)
				end)
			end)
		end

		local function faceMe(mine)
			local flat = Vector3.new(root.Position.X - mine.Position.X, 0, root.Position.Z - mine.Position.Z)
			local look = flat.Magnitude > 0.1 and flat.Unit or mine.CFrame.LookVector
			mine.CFrame = CFrame.lookAt(mine.Position, mine.Position + look)
			local spot = mine.Position + look * 3
			root.CFrame = CFrame.lookAt(spot, spot - look)
			return look
		end

		-- the prompt: one of two take-backs, A4 or A2
		prompt.Triggered:Connect(function()
			local mine = myRootNow()
			if thief ~= t or mode ~= "chase" or not mine then return end
			mode = "countered"
			prompt.Enabled = false
			emote(nil)
			Anims.stop(npc)
			freeze()
			local look = faceMe(mine)
			local anim = math.random(2) == 1 and 4 or 2
			Anims.play(char, anim)
			task.delay(anim == 2 and 1.5 or 0.55, function()
				if thief ~= t then return end
				burst(torso.Position, 30)
				bleed(torso, Vector3.zero, BLEED_TIME, 14)
				giveBack(true)
				-- now they acutally die and go flying
				kill(npc, look * TAKE_KNOCKBACK + Vector3.yAxis * 25)
			end)
		end)

		t.conn = RunService.Stepped:Connect(function(_, dt)
			local mine = myRootNow()
			if not (npc.Parent and root.Parent and hum.Parent and hum.Health > 0 and mine and myHum.Health > 0) then
				giveBack()
				return
			end
			-- his body and the knife can't touch or push you, so he can't fling or kill you
			t.solid = t.solid or {}
			for _, part in ipairs(npc:GetDescendants()) do
				if part:IsA("BasePart") then
					if not t.solid[part] then
						local was = originalCollide[part]
						if was == nil then was = part.CanCollide end
						t.solid[part] = { was, part.CanTouch }
					end
					part.CanCollide, part.CanTouch = false, false
				end
			end
			if mine.AssemblyLinearVelocity.Magnitude > 90 then
				mine.AssemblyLinearVelocity = Vector3.zero
				mine.AssemblyAngularVelocity = Vector3.zero
			end
			local now = os.clock()
			local offset = Vector3.new(mine.Position.X - root.Position.X, 0, mine.Position.Z - root.Position.Z)
			local distance = offset.Magnitude
			local dir = distance > 0.1 and offset.Unit or root.CFrame.LookVector
			local moving = mode == "chase" and distance > 3 and now >= nextHit - 0.5
			if t.rec then
				local pos = root.Position
				if moving then pos += dir * CHASE_SPEED * dt end
				pos = Vector3.new(pos.X, floorUnder(pos).Y + 3, pos.Z)
				root.CFrame = CFrame.lookAt(pos, pos + dir)
			else
				hum.WalkSpeed = CHASE_SPEED
				hum:MoveTo(moving and mine.Position or root.Position)
			end
			if mode ~= "chase" then return end

			-- A6 while running, A7 to A10 when close
			if distance <= REACH_ME and now >= nextHit then
				m1 = m1 % #NPC_COMBO + 1
				local anim = NPC_COMBO[m1]
				local duration = Anims.length(anim)
				nextHit = now + duration + (m1 == #NPC_COMBO and 1.6 or 0.55)
				Anims.play(npc, anim)
				task.delay(duration * 0.5, function()
					local still = myRootNow()
					if thief ~= t or mode ~= "chase" or not still then return end
					if (still.Position - root.Position).Magnitude <= REACH_ME + 1 then knockDown() end
				end)
			else
				local current = Anims.current(npc)
				if moving and current == nil then
					Anims.play(npc, 6, true)
				elseif not moving and current == 6 then
					Anims.stop(npc)
				end
			end
		end)
	end

	local function throw()
		if busy or held then return end
		busy = true
		pose(CFrame.new(-1.5, 0.9, -0.5) * CFrame.Angles(-math.pi / 0.75, -math.pi / 8, 0), restL, 0.25)
		pose(CFrame.new(-1.5, 1.2, 0.1) * CFrame.Angles(math.pi / 0.9, 0, 0), restL, 0.08)
		if tool.Parent ~= char then release() busy = false return end

		local knife = Instance.new("Model")
		for _, part in ipairs(model:GetChildren()) do
			local copy = part:Clone()
			copy:ClearAllChildren()
			local mesh = part:FindFirstChildOfClass("BlockMesh")
			if mesh then mesh:Clone().Parent = copy end
			copy.Anchored = true
			copy.Parent = knife
			if part == root then knife.PrimaryPart = copy end
		end

		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { char, knife, fx, hatFolder }

		-- aim where the camera is looking (works with touch too)
		local cam = workspace.CurrentCamera
		local aim = workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * 500, params)
		local goal = aim and aim.Position or cam.CFrame.Position + cam.CFrame.LookVector * 500
		local pos = root.Position
		local dir = (goal - pos).Unit
		local face = CFrame.Angles(0, math.pi / 2, 0)

		knife.Parent = workspace
		flying = knife.PrimaryPart
		sfx("94303475810529")
		for _, part in ipairs(model:GetChildren()) do part.Transparency = 1 end
		task.spawn(function()
			pose(restR, restL, 0.15)
			restArms()
		end)

		local travelled = 0
		while travelled < 150 do
			local step = dir * THROW_SPEED * RunService.Heartbeat:Wait()
			local hit = workspace:Raycast(pos, step, params)
			if hit then
				local npc = npcFrom(hit.Instance)
				knife:PivotTo(CFrame.lookAt(hit.Position - dir, hit.Position) * face)
				sfx("137951817204948")
				if npc then
					local target = hit.Instance
					local hatOn = target:FindFirstAncestorOfClass("Accessory")
					if hatOn then target = npc:FindFirstChild("Head") end
					if not target or target.Name == "HumanoidRootPart" then
						target = npc:FindFirstChild("Torso") or npc:FindFirstChild("UpperTorso")
					end
					if target then
						local offset = target.CFrame:PointToObjectSpace(hit.Position)
						burst(hit.Position, 30)
						bleed(target, offset, BLEED_TIME, 18)
						local lethal = isCore(npc, target)
						if hurt(npc, THROW_DAMAGE, lethal) or lethal then
							local flat = Vector3.new(dir.X, 0, dir.Z)
							kill(npc, (flat.Magnitude > 0.1 and flat.Unit or dir) * KNOCKBACK + Vector3.yAxis * 8)
						else
							goLimp(npc, target)
						end
					end
				end
				task.wait(0.5)
				break
			end
			pos += step
			travelled += step.Magnitude
			knife:PivotTo(CFrame.lookAt(pos, pos + dir) * face)
		end

		knife:Destroy()
		flying = nil
		for _, part in ipairs(model:GetChildren()) do part.Transparency = hatKnife and 1 or 0 end
		busy = false
	end

	local binds = {
		{ "KnifeGrab", "Grab", Enum.KeyCode.E, grab, UDim2.new(1, -90, 0, 10) },
		{ "KnifeStab", "Stab", Enum.KeyCode.F, stab, UDim2.new(1, -160, 0, 50) },
		{ "KnifeThrow", "Throw", Enum.KeyCode.G, throw, UDim2.new(1, -90, 0, -60) },
	}

	local function unbind()
		for _, b in ipairs(binds) do Actions:UnbindAction(b[1]) end
		release()
		holster()
	end

	tool.Equipped:Connect(function()
		draw()
		for _, b in ipairs(binds) do
			Actions:BindAction(b[1], function(_, state)
				if state == Enum.UserInputState.Begin then task.spawn(b[4]) end
			end, true, b[3])
			Actions:SetTitle(b[1], b[2])
			Actions:SetPosition(b[1], b[5])
		end
	end)
	tool.Unequipped:Connect(unbind)
	tool.Activated:Connect(stab)
	myHum.Died:Connect(unbind)

	-- puts back any weld that got broken and hides the parts only while the hat knife exists
	local watch = RunService.Heartbeat:Connect(function()
		if model.Parent ~= char and not thief then return end
		for _, info in ipairs(welds) do
			if info.weld.Parent ~= info.part then
				local w = Instance.new("Weld")
				w.Part0, w.Part1, w.C0 = root, info.part, info.weld.C0
				w.Parent = info.part
				info.weld = w
			end
		end
		if knifeWeld.Parent ~= root then
			local w = Instance.new("Weld")
			w.Part0, w.Part1, w.C0, w.C1 = knifeWeld.Part0, root, knifeWeld.C0, knifeWeld.C1
			w.Parent = root
			knifeWeld = w
		end
		local hidden = flying ~= nil or (hatKnife ~= nil and hatKnife:IsDescendantOf(workspace))
		for _, part in ipairs(model:GetChildren()) do part.Transparency = hidden and 1 or 0 end
	end)

	cleanup = function()
		giveBack()
		Anims.stop(char)
		watch:Disconnect()
		unbind()
		tool:Destroy()
		model:Destroy()
	end

	tool.Parent = backpack
end

local resetCount = 0

local function gather()
	for _, rec in ipairs(records) do
		local front = rec.rig and not rec.eating and frontOfMe((rec.index - 1.5) * 7)
		if front then
			rec.home, rec.goal = front.Position, nil
			rec.root.CFrame = front
		end
	end
end

local ignoreResetsUntil = 0


local function reanimate()
	-- running the loader again stacks a second copy on top of the first
	if reanimated then return end
	reanimated = true
	local hold = math.max(Players.RespawnTime, 1) + 9
	ignoreResetsUntil = os.clock() + hold
	task.spawn(function()
		local ok, err = pcall(function()
			runReanimator()
		end)
		if not ok then warn("Reanimator failed: " .. tostring(err)) end
	end)
	task.wait(hold)
	gather()
end

local function allItems()
	local list = {}
	for _, rec in ipairs(records) do
		for _, it in ipairs(rec.items) do table.insert(list, it) end
	end
	return list
end

local function regrabHats()
	if os.clock() < ignoreResetsUntil then return end
	reanimated = false -- new character, so it has to reanimate again
	hatFolder:SetAttribute("Warned", false)
	resetCount += 1
	local mine = resetCount
	task.wait(math.max(Players.RespawnTime, 1) + 2)
	while busyFetching and running and mine == resetCount do task.wait(0.2) end
	if not running or mine ~= resetCount then return end
	gather()
	busyFetching = true
	for _, rec in ipairs(records) do
		for _, it in ipairs(rec.items) do
			if it.handle and it.handle.Parent then it.handle.Parent:Destroy() end
			it.handle = nil
		end
	end
	for _, handle in ipairs(spares) do
		if handle.Parent then handle.Parent:Destroy() end
	end
	table.clear(spares)
	dropExtras()
	local done = false
	task.spawn(function()
		pcall(fetchExtras)
		done = true
	end)
	local ok, got = pcall(fetch, allItems())
	while not done do task.wait() end
	if not (ok and got) then note("Some hats are still missing") end
	if running and mine == resetCount then reanimate() end
	busyFetching = false
end


---------------------------------------------------------------- start

local knifeStarted = false
local function startKnife()
	if knifeStarted then return end
	knifeStarted = true
	player.CharacterAdded:Connect(function(c)
		c:WaitForChild("Humanoid")
		build()
	end)
	if player.Character then task.spawn(build) end
end

local function startHats()
	table.insert(connections, workspace.DescendantAdded:Connect(function(d)
		if d:IsA("Accessory") then task.spawn(claim, d) end
	end))
	table.insert(connections, RunService.PreSimulation:Connect(function(dt)
		for _, rec in ipairs(records) do
			local hum = rec.rig and rec.rig:FindFirstChildOfClass("Humanoid")
			if hum and not rec.eating then
				if hum.Health <= 0 then
					kill(rec.rig)
				elseif not hum.PlatformStand and not rec.chasing then
					wander(rec, dt) -- keeps walking with limp parts, stops only while held
				end
			end
		end
	end))
	for _, signal in ipairs({ RunService.PreSimulation, RunService.Heartbeat }) do
		table.insert(connections, signal:Connect(followHats))
		table.insert(connections, signal:Connect(followExtras))
	end

	for index, items in ipairs(NPC_DATA) do
		table.insert(records, { index = index, items = items })
	end

	note("Getting hats...")
	busyFetching = true
	startKnife() -- dont make u wait for hats
	local done = false
	task.spawn(function()
		pcall(fetchExtras)
		done = true
	end)
	local ok, got = pcall(fetch, allItems())
	if not ok then warn("Hat fetch failed: " .. tostring(got)) end
	if not (ok and got) then pcall(fetch, allItems()) end -- second try BEFORE reanimating
	while not done do task.wait() end
	busyFetching = false
	if not running then return end
	for _, rec in ipairs(records) do spawnRig(rec) end
	reanimate()
	if not running then return end

	for _, it in ipairs(allItems()) do
		if not alive(it) then
			note("Some hats are missing. Press Reset once to load them")
			break
		end
	end
	table.insert(connections, lp.CharacterAdded:Connect(regrabHats))

	-- the game or the reanimator can delete a hat later, so keep checking
	task.spawn(function()
		local left = 6
		while running and left > 0 do
			task.wait(4)
			if not busyFetching and not (here(hatKnife) and here(bloodHats[1]) and here(bloodHats[2])) then
				left -= 1
				busyFetching = true
				pcall(fetchExtras, 1)
				busyFetching = false
			end
		end
	end)
end

local function eligible()
	-- no game name check: Roblox translates the name into the player's language
	-- the hats only need the 01_server remote
	local storage = game:GetService("ReplicatedStorage")
	if storage:FindFirstChild("01_server") or storage:WaitForChild("01_server", 30) then return true end
	note("No prompt: 01_server not found")
	return false
end

local function ask()
	local promptGui = Instance.new("ScreenGui")
	promptGui.Name = "KnifeNPCPrompt"
	promptGui.ResetOnSpawn = false
	promptGui.Parent = gethui and gethui() or lp:WaitForChild("PlayerGui")
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.4)
	frame.Size = UDim2.fromOffset(300, 130)
	frame.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
	frame.Parent = promptGui
	Instance.new("UICorner", frame)
	local function label(class, text, x, y, w, h)
		local o = Instance.new(class)
		o.Position, o.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
		o.Text, o.TextColor3 = text, Color3.new(1, 1, 1)
		o.Font, o.TextSize, o.TextWrapped = Enum.Font.GothamBold, 14, true
		o.BackgroundColor3 = Color3.fromRGB(45, 45, 45)
		o.BackgroundTransparency = class == "TextLabel" and 1 or 0
		o.Parent = frame
		if class == "TextButton" then Instance.new("UICorner", o) end
		return o
	end
	label("TextLabel", "Game eligible", 10, 8, 280, 24)
	label("TextLabel", "Would you like to use hats and reanimator", 10, 36, 280, 36)
	label("TextButton", "Yes", 12, 84, 110, 34).Activated:Connect(function()
		promptGui:Destroy()
		if running then startHats() end
	end)
	label("TextButton", "No, normal script", 130, 84, 158, 34).Activated:Connect(function()
		promptGui:Destroy()
		startKnife()
	end)
end


task.spawn(function()
	startKnife() -- knife first, hats load after
	local ok, err = pcall(function()
		if eligible() and running then ask() end
	end)
	if not ok then note("Prompt error: " .. tostring(err)) end
end)

---------------------------------------------------------------- !clear

task.spawn(function()
	local TextChatService = game:GetService("TextChatService")
	local StarterGui = game:GetService("StarterGui")
	local links = {}

	local function systemMessage(text)
		local channels = TextChatService:FindFirstChild("TextChannels")
		local general = channels and channels:FindFirstChild("RBXGeneral")
		if general then
			general:DisplaySystemMessage(text)
		else
			pcall(StarterGui.SetCore, StarterGui, "ChatMakeSystemMessage", { Text = text })
		end
	end

	local function send(command)
		local storage = game:GetService("ReplicatedStorage")
		local remote = storage:FindFirstChild("01_system") or storage:FindFirstChild("01_server")
		if not remote then
			warn("[clear] remote not found, could not send " .. command)
		elseif remote:IsA("RemoteFunction") then
			task.spawn(pcall, remote.InvokeServer, remote, "cmd", command)
		else
			pcall(remote.FireServer, remote, "cmd", command)
		end
	end

	local function removeScript()
		if not running then return end
		running = false
		for _, link in ipairs(links) do link:Disconnect() end
		if env.AutoNetStop then pcall(env.AutoNetStop) end
		for _, link in ipairs(connections) do pcall(function() link:Disconnect() end) end
		table.clear(connections)
		unfreeze()

		buildId += 1
		if cleanup then pcall(cleanup) cleanup = nil end
		if lp.Character then pcall(Anims.stop, lp.Character) end

		for _, rec in ipairs(records) do
			if rec.rig then
				hatNPCs[rec.rig] = nil
				pcall(rec.rig.Destroy, rec.rig)
			end
		end
		table.clear(records)
		pcall(dropExtras)
		hatFolder:Destroy()
		fx:Destroy()

		for _, parent in ipairs({ gethui and gethui() or false, lp:FindFirstChild("PlayerGui") }) do
			if parent then
				for _, gui in ipairs(parent:GetChildren()) do
					if gui.Name == "KnifeNPCPrompt" then gui:Destroy() end
				end
			end
		end
		pcall(StarterGui.SetCore, StarterGui, "ResetButtonCallback", true)
		env.DuaKNoKnifeLoaded = nil -- so you can execute it again

		send("-ch")
		task.wait(2)
		send("-rs")
	end

	local function heard(message)
		if string.lower((string.gsub(message, "%s", ""))) == "!clear" then task.spawn(removeScript) end
	end

	table.insert(links, lp.Chatted:Connect(heard))
	table.insert(links, TextChatService.MessageReceived:Connect(function(message)
		local source = message.TextSource
		if source and source.UserId == lp.UserId then heard(message.Text) end
	end))

	systemMessage("Type !clear to remove the script")
end)
