-- kay was here lol
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local ENV = (getgenv and getgenv()) or _G

if ENV.__MM2HelperStop then pcall(ENV.__MM2HelperStop) end

local lp = Players.LocalPlayer
local cam = workspace.CurrentCamera

local cfg = {
	ESP = true,
	GunESP = true,
	SilentAim = false,
	Debug = true, -- print info remote console
}

local COLORS = {
	Innocent = Color3.fromRGB(0, 255, 80),
	Sheriff = Color3.fromRGB(0, 140, 255),
	Murderer = Color3.fromRGB(255, 40, 40),
	Gun = Color3.fromRGB(255, 220, 0),
}

local alive = true
local conns = {}

local function notify(title, text)
	pcall(function()
		StarterGui:SetCore("SendNotification", { Title = title, Text = tostring(text), Duration = 4 })
	end)
end

local function log(...)
	if cfg.Debug then print("[MM2Helper]", ...) end
end


-- ROLE DETECTION

local roles = {} -- [player name] = { role = "Innocent"/"Sheriff"/"Murderer", dead = bool }

local function normalize(r)
	r = tostring(r or "")
	if r == "Murderer" then return "Murderer" end
	if r == "Sheriff" or r == "Hero" then return "Sheriff" end
	return "Innocent"
end

local function findRemoteFunction(name)
	for _, d in ipairs(RS:GetDescendants()) do
		if d.Name == name and d:IsA("RemoteFunction") then return d end
	end
end

local playerDataRemote
local function refreshRoles()
	playerDataRemote = playerDataRemote or findRemoteFunction("GetPlayerData")
	if playerDataRemote then
		local ok, data = pcall(function() return playerDataRemote:InvokeServer() end)
		if ok and type(data) == "table" then
			local new = {}
			for name, info in pairs(data) do
				if type(info) == "table" then
					new[tostring(name)] = { role = normalize(info.Role), dead = (info.Dead or info.Killed) and true or false }
				end
			end
			roles = new
			return
		end
	end
	-- backup: tool reader
	local new = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		local role = "Innocent"
		if char then
			if char:FindFirstChild("Knife") then role = "Murderer"
			elseif char:FindFirstChild("Gun") then role = "Sheriff" end
		end
		new[plr.Name] = { role = role, dead = false }
	end
	roles = new
end

local function getRole(plr)
	local info = roles[plr.Name]
	return info and info.role or "Innocent", info and info.dead or false
end

local function isAlive(plr)
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local _, dead = getRole(plr)
	return hum and hum.Health > 0 and not dead
end

local function getMurderer()
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= lp and isAlive(plr) and getRole(plr) == "Murderer" then return plr end
	end
end


-- VISIBILITY (plain sight)

local function isVisible(origin, part, char)
	local ignore = { lp.Character, char }
	for _ = 1, 6 do
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = ignore
		local hit = workspace:Raycast(origin, part.Position - origin, params)
		if not hit then return true end
		local inst = hit.Instance
		if inst.Transparency >= 0.9 or not inst.CanCollide then
			table.insert(ignore, inst)
		else
			return false
		end
	end
	return false
end

local function bodyPart(char)
	return char and (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso") or char:FindFirstChild("HumanoidRootPart"))
end

local function onScreen(pos)
	local _, vis = cam:WorldToViewportPoint(pos)
	return vis
end


-- ESP CHAMS

local highlights = {}

local function clearHighlight(plr)
	local h = highlights[plr]
	if h then h:Destroy() end
	highlights[plr] = nil
end

local function updateESP()
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= lp then
			local char = plr.Character
			if cfg.ESP and char and isAlive(plr) then
				local color = COLORS[getRole(plr)]
				local h = highlights[plr]
				if not h or h.Parent ~= char then
					if h then h:Destroy() end
					h = Instance.new("Highlight")
					h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
					h.FillTransparency = 0.45
					h.OutlineTransparency = 0
					h.Adornee = char
					h.Parent = char
					highlights[plr] = h
				end
				h.FillColor = color
				h.OutlineColor = color
			else
				clearHighlight(plr)
			end
		end
	end
end

table.insert(conns, Players.PlayerRemoving:Connect(clearHighlight))


-- ESP CHAMS (gun)

local gunDrop, gunHL, gunTag

local function anyPart(inst)
	if inst:IsA("BasePart") then return inst end
	return inst:FindFirstChildWhichIsA("BasePart", true)
end

local function dropAlive()
	return gunDrop and gunDrop.Parent
end

for _, d in ipairs(workspace:GetDescendants()) do
	if d.Name == "GunDrop" then gunDrop = d break end
end
table.insert(conns, workspace.DescendantAdded:Connect(function(d)
	if d.Name == "GunDrop" then gunDrop = d end
end))

local function updateGun()
	if cfg.GunESP and dropAlive() then
		if not gunHL or gunHL.Adornee ~= gunDrop then
			if gunHL then gunHL:Destroy() end
			gunHL = Instance.new("Highlight")
			gunHL.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			gunHL.FillColor = COLORS.Gun
			gunHL.OutlineColor = COLORS.Gun
			gunHL.FillTransparency = 0.2
			gunHL.Adornee = gunDrop
			gunHL.Parent = gunDrop
		end
		local part = anyPart(gunDrop)
		if part and (not gunTag or gunTag.Adornee ~= part) then
			if gunTag then gunTag:Destroy() end
			gunTag = Instance.new("BillboardGui")
			gunTag.Size = UDim2.fromOffset(60, 20)
			gunTag.AlwaysOnTop = true
			gunTag.StudsOffset = Vector3.new(0, 2, 0)
			gunTag.Adornee = part
			gunTag.Parent = part
			local t = Instance.new("TextLabel")
			t.Size = UDim2.fromScale(1, 1)
			t.BackgroundTransparency = 1
			t.Text = "GUN"
			t.Font = Enum.Font.GothamBold
			t.TextSize = 14
			t.TextColor3 = COLORS.Gun
			t.TextStrokeTransparency = 0.3
			t.Parent = gunTag
		end
	else
		if gunHL then gunHL:Destroy() gunHL = nil end
		if gunTag then gunTag:Destroy() gunTag = nil end
	end
end


-- HOOK (belajar format tembakan Gun + knife silent aim)

local shootTemplate -- argumen tembakan manual terakhir (dipelajari otomatis)
local knifeTarget   -- part target yang sedang dalam plain sight (di-cache tiap frame)

local function underTool(inst, toolName)
	local p = inst.Parent
	while p do
		if p.Name == toolName and p.ClassName == "Tool" then return true end
		p = p.Parent
	end
	return false
end

local hookInstalled = false
local function installHook()
	if hookInstalled then return true end
	if not (hookmetamethod and getnamecallmethod) then return false end
	local isCaller = checkcaller or function() return false end
	local old
	old = hookmetamethod(game, "__namecall", function(self, ...)
		local method = getnamecallmethod()
		if method == "FireServer" or method == "InvokeServer" then
			local cls = self.ClassName
			if (cls == "RemoteEvent" or cls == "RemoteFunction") and not isCaller() then
				local name = string.lower(self.Name)

				-- tembakan manual: simpan formatnya
				if name == "shoot" and underTool(self, "Gun") then
					shootTemplate = table.pack(...)
				end

				-- knife silent aim
				if knifeTarget and cfg.SilentAim and string.find(name, "throw") and underTool(self, "Knife") then
					local args = table.pack(...)
					local vel = knifeTarget.AssemblyLinearVelocity
					local aim = knifeTarget.Position + Vector3.new(vel.X, 0, vel.Z) * 0.12
					local types = {}
					for i = 1, args.n do
						local a = args[i]
						types[#types + 1] = typeof(a)
						if typeof(a) == "Vector3" then
							args[i] = aim
						elseif typeof(a) == "CFrame" then
							args[i] = CFrame.lookAt(a.Position, aim)
						end
					end
					log("silent aim ->", self.Name, table.concat(types, ", "))
					return old(self, table.unpack(args, 1, args.n))
				end
			end
		end
		return old(self, ...)
	end)
	hookInstalled = true
	return true
end


-- SHOOT

local function getTool(name)
	local char = lp.Character
	return (char and char:FindFirstChild(name)) or lp.Backpack:FindFirstChild(name)
end

-- salin format tembakan manual, ganti target dengan murderer
local function buildShot(part, mChar)
	local args = table.pack(table.unpack(shootTemplate, 1, shootTemplate.n))
	local vel = part.AssemblyLinearVelocity
	local aim = part.Position + Vector3.new(vel.X, 0, vel.Z) * 0.1
	for i = 1, args.n do
		local a = args[i]
		local t = typeof(a)
		if t == "Vector3" then
			args[i] = aim
		elseif t == "CFrame" then
			args[i] = CFrame.lookAt(a.Position, aim)
		elseif t == "Instance" then
			if a:IsA("BasePart") and not (lp.Character and a:IsDescendantOf(lp.Character)) then
				args[i] = part
			elseif a:IsA("Model") and a ~= lp.Character and a:FindFirstChildOfClass("Humanoid") then
				args[i] = mChar
			end
		end
	end
	return args
end

local function sheriffShoot()
	local char = lp.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local head = char and char:FindFirstChild("Head")
	if not (hum and head and hum.Health > 0) then return notify("Shoot", "charcter not ready") end

	local gun = getTool("Gun")
	if not gun then return notify("Shoot", "Invalid item invoked") end

	local murderer = getMurderer()
	local mChar = murderer and murderer.Character
	local part = bodyPart(mChar)
	if not part then return notify("Shoot", "?Murderer") end

	if not (onScreen(part.Position) and isVisible(head.Position, part, mChar)) then
		return notify("Sheriff Shoot", "murderer out sight")
	end

	if not hookInstalled then
		return notify("Shoot", "Executor dont support hook, cant learn/log gun remote")
	end
	if not shootTemplate then
		return notify("Shoot", "shoot 1x first so it log")
	end

	if gun.Parent ~= char then
		hum:EquipTool(gun)
		task.wait(0.2)
	end

	local remote = gun:FindFirstChild("Shoot")
	if not remote then
		log("Invalid remote invoked", gun.Name)
		return notify("Shoot", "Remote Not Found")
	end

	local args = buildShot(part, mChar)
	local ok, err = pcall(function()
		if remote:IsA("RemoteFunction") then
			remote:InvokeServer(table.unpack(args, 1, args.n))
		else
			remote:FireServer(table.unpack(args, 1, args.n))
		end
	end)
	if not ok then
		log("tembak gagal:", err)
		notify("Shoot", "Error: " .. tostring(err))
	end
end


-- KNIFE SILENT AIM (target)

local function updateKnifeTarget()
	knifeTarget = nil
	if not cfg.SilentAim then return end
	local char = lp.Character
	local head = char and char:FindFirstChild("Head")
	if not (head and char:FindFirstChild("Knife")) then return end

	local center = cam.ViewportSize / 2
	local bestDist = math.huge
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= lp and isAlive(plr) then
			local part = bodyPart(plr.Character)
			if part then
				local pos, vis = cam:WorldToViewportPoint(part.Position)
				if vis then
					local d = (Vector2.new(pos.X, pos.Y) - center).Magnitude
					if d < bestDist and isVisible(head.Position, part, plr.Character) then
						bestDist, knifeTarget = d, part
					end
				end
			end
		end
	end
end

pcall(installHook) -- manual learning


-- GUI

local gui = Instance.new("ScreenGui")
gui.Name = "MM2"
gui.ResetOnSpawn = false
gui.DisplayOrder = 50
local okp = pcall(function() gui.Parent = (gethui and gethui()) or game:GetService("CoreGui") end)
if not okp or not gui.Parent then gui.Parent = lp:WaitForChild("PlayerGui") end

local function make(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end

local FULL_H = 218
local panel = make("Frame", {
	Size = UDim2.fromOffset(176, FULL_H),
	Position = UDim2.new(1, -188, 0.3, 0),
	BackgroundColor3 = Color3.fromRGB(25, 25, 30),
	BackgroundTransparency = 0.1,
	BorderSizePixel = 0,
}, gui)
make("UICorner", { CornerRadius = UDim.new(0, 8) }, panel)

make("TextLabel", {
	Size = UDim2.new(1, -36, 0, 28),
	Position = UDim2.fromOffset(10, 0),
	BackgroundTransparency = 1,
	Text = "MM2",
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = Color3.new(1, 1, 1),
	TextXAlignment = Enum.TextXAlignment.Left,
}, panel)

local body = make("Frame", {
	Position = UDim2.fromOffset(0, 30),
	Size = UDim2.new(1, 0, 1, -30),
	BackgroundTransparency = 1,
}, panel)

local minBtn = make("TextButton", {
	Position = UDim2.new(1, -28, 0, 4),
	Size = UDim2.fromOffset(20, 20),
	BackgroundColor3 = Color3.fromRGB(60, 60, 68),
	BorderSizePixel = 0,
	Text = "-",
	Font = Enum.Font.GothamBold,
	TextSize = 16,
	TextColor3 = Color3.new(1, 1, 1),
}, panel)
make("UICorner", { CornerRadius = UDim.new(0, 4) }, minBtn)

local ON, OFF = Color3.fromRGB(50, 160, 70), Color3.fromRGB(170, 50, 50)

local function toggleButton(y, label, get, set)
	local b = make("TextButton", {
		Position = UDim2.fromOffset(10, y),
		Size = UDim2.new(1, -20, 0, 28),
		BorderSizePixel = 0,
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextColor3 = Color3.new(1, 1, 1),
	}, body)
	make("UICorner", { CornerRadius = UDim.new(0, 6) }, b)
	local function refresh()
		b.Text = label .. ": " .. (get() and "ON" or "OFF")
		b.BackgroundColor3 = get() and ON or OFF
	end
	b.Activated:Connect(function() set(not get()); refresh() end)
	refresh()
end

toggleButton(4, "ESP Chams", function() return cfg.ESP end, function(v) cfg.ESP = v end)
toggleButton(38, "Dropped Gun ESP", function() return cfg.GunESP end, function(v) cfg.GunESP = v end)
toggleButton(72, "Knife Silent Aim", function() return cfg.SilentAim end, function(v)
	if v and not installHook() then
		notify("Silent Aim", "Executor dont support hookmetamethod")
		cfg.SilentAim = false
		return
	end
	cfg.SilentAim = v
end)

local shootBtn = make("TextButton", {
	Position = UDim2.fromOffset(10, 106),
	Size = UDim2.new(1, -20, 0, 32),
	BackgroundColor3 = Color3.fromRGB(0, 110, 210),
	BorderSizePixel = 0,
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = Color3.new(1, 1, 1),
	Text = "Shoot",
}, body)
make("UICorner", { CornerRadius = UDim.new(0, 6) }, shootBtn)
shootBtn.Activated:Connect(function() task.spawn(sheriffShoot) end)

local status = make("TextLabel", {
	Position = UDim2.fromOffset(10, 144),
	Size = UDim2.new(1, -20, 0, 40),
	BackgroundTransparency = 1,
	Font = Enum.Font.Gotham,
	TextSize = 12,
	TextColor3 = Color3.fromRGB(200, 200, 200),
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
	TextWrapped = true,
	Text = "Murderer: -",
}, body)

local minimized = false
minBtn.Activated:Connect(function()
	minimized = not minimized
	body.Visible = not minimized
	panel.Size = minimized and UDim2.fromOffset(176, 30) or UDim2.fromOffset(176, FULL_H)
	minBtn.Text = minimized and "+" or "-"
end)


-- LOOPS

task.spawn(function()
	while alive do
		pcall(refreshRoles)
		local m = getMurderer()
		status.Text = "Murderer: " .. (m and m.DisplayName or "-")
			.. "\nDropped gun: " .. (dropAlive() and "ye" or "naw")
			.. "\nShoot: " .. (shootTemplate and "Ready" or "No log")
		task.wait(1.5)
	end
end)

local acc = 0
table.insert(conns, RunService.Heartbeat:Connect(function(dt)
	cam = workspace.CurrentCamera
	if not cam then return end
	updateKnifeTarget()
	acc += dt
	if acc >= 0.25 then
		acc = 0
		pcall(updateESP)
		pcall(updateGun)
	end
end))

ENV.__MM2HelperStop = function()
	alive = false
	for _, c in ipairs(conns) do c:Disconnect() end
	for plr in pairs(highlights) do clearHighlight(plr) end
	if gunHL then gunHL:Destroy() end
	if gunTag then gunTag:Destroy() end
	cfg.SilentAim = false
	shootTemplate = nil
	gui:Destroy()
end

notify("MM2", "Ready")
