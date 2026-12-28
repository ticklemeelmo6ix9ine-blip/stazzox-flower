-- Blossom Menu (LocalScript)
-- Put in: StarterPlayer > StarterPlayerScripts
-- H or click the center: open/close. Drag the center to move it.
-- Left/Right: change category. Up/Down: choose a petal.
-- Enter: open/toggle. Backspace: go back.
-- Page Up/Down: change the speed of the highlighted Fly or Speed petal.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local ContextActionService = game:GetService("ContextActionService")

local player = Players.LocalPlayer
local PETAL = Color3.fromRGB(255, 183, 206)
local PETAL_ON = Color3.fromRGB(232, 78, 137)
local PETAL_BACK = Color3.fromRGB(255, 218, 230)
local CENTER = Color3.fromRGB(255, 209, 92)
local INK = Color3.fromRGB(110, 30, 66)
local WHITE = Color3.new(1, 1, 1)

local function humanoid()
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

---------------- MODS (edit these) ----------------
-- apply(on) makes an on/off mod. run() makes a one-press button.
local RunService = game:GetService("RunService")
local mouse = player:GetMouse()

local function root()
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end

local function prop(object, name, onValue)
	local original
	return function(on)
		local target = object()
		if not target then return end
		if on then
			if original == nil then original = target[name] end
			target[name] = onValue
		elseif original ~= nil then
			target[name] = original
			original = nil
		end
	end
end

local function lighting() return Lighting end
local function camera() return workspace.CurrentCamera end

local active = {}
local speeds = { Fly = 60, Speed = 40 }
local SPEED_STEP, SPEED_MIN, SPEED_MAX = 10, 10, 300
local made = {}

local function effect(key, on, build)
	if made[key] then made[key]:Destroy() made[key] = nil end
	if on then made[key] = build() end
end

local function new(className, props, parent)
	local item = Instance.new(className)
	for k, v in pairs(props) do item[k] = v end
	item.Parent = parent
	return item
end

local solid = {}
local categories = {
	{ name = "Movement", mods = {
		{ name = "Fly", apply = function(on)
			local r, h = root(), humanoid()
			effect("flyMove", on and r, function()
				return new("BodyVelocity", { MaxForce = Vector3.one * 1e6,
					Velocity = Vector3.zero }, r)
			end)
			effect("flyTurn", on and r, function()
				return new("BodyGyro", { MaxTorque = Vector3.one * 1e6, P = 1e4,
					CFrame = r.CFrame }, r)
			end)
			if h then h.PlatformStand = on end
		end },
		{ name = "Speed", apply = function(on)
			local h = humanoid()
			if not h then return end
			if on then
				if not h:GetAttribute("NormalSpeed") then
					h:SetAttribute("NormalSpeed", h.WalkSpeed)
				end
				h.WalkSpeed = speeds.Speed
			else
				h.WalkSpeed = h:GetAttribute("NormalSpeed") or 16
				h:SetAttribute("NormalSpeed", nil)
			end
		end },
		{ name = "High jump", apply = function(on)
			local h = humanoid()
			if h then h.UseJumpPower = true h.JumpPower = on and 110 or 50 end
		end },
		{ name = "Infinite jump", apply = function() end },
		{ name = "Noclip", apply = function(on)
			if not on then
				for part in pairs(solid) do part.CanCollide = true end
				table.clear(solid)
			end
		end },
	} },
	{ name = "Combat", mods = {
		{ name = "Shield look", apply = function(on)
			effect("shield", on and player.Character, function()
				return new("ForceField", {}, player.Character)
			end)
		end },
		{ name = "Click blast", apply = function() end },
		{ name = "Target dummy", apply = function(on)
			effect("dummy", on and root(), function()
				return new("Part", {
					Name = "TargetDummy", Anchored = true, Color = PETAL_ON,
					Size = Vector3.new(3, 6, 2),
					CFrame = root().CFrame * CFrame.new(0, 0, -12),
				}, workspace)
			end)
		end },
	} },
	{ name = "Visuals", mods = {
		{ name = "Sparkles", apply = function(on)
			effect("sparkles", on and root(), function()
				return new("Sparkles", { SparkleColor = PETAL }, root())
			end)
		end },
		{ name = "Glow outline", apply = function(on)
			effect("glow", on and player.Character, function()
				return new("Highlight", { FillTransparency = 0.8, FillColor = PETAL,
					OutlineColor = PETAL_ON }, player.Character)
			end)
		end },
		{ name = "Wide view", apply = prop(camera, "FieldOfView", 100) },
	} },
	{ name = "World", mods = {
		{ name = "Low gravity", apply = prop(function() return workspace end, "Gravity", 60) },
		{ name = "Night", apply = prop(lighting, "ClockTime", 0) },
		{ name = "No fog", apply = prop(lighting, "FogEnd", 100000) },
		{ name = "Bright", apply = prop(lighting, "Brightness", 5) },
	} },
	{ name = "Player", mods = {
		{ name = "Freeze", apply = function(on)
			local r = root()
			if r then r.Anchored = on end
		end },
		{ name = "Sit", run = function()
			local h = humanoid()
			if h then h.Sit = true end
		end },
		{ name = "Reset", run = function()
			local h = humanoid()
			if h then h.Health = 0 end
		end },
	} },
	{ name = "Misc", mods = {
		{ name = "Click teleport", apply = function() end },
		{ name = "Spin", apply = function(on)
			effect("spin", on and root(), function()
				return new("BodyAngularVelocity", {
					AngularVelocity = Vector3.new(0, 12, 0),
					MaxTorque = Vector3.new(0, 1e6, 0),
				}, root())
			end)
		end },
		{ name = "Far zoom", apply = prop(function() return player end, "CameraMaxZoomDistance", 500) },
	} },
}

RunService.RenderStepped:Connect(function()
	local move, turn = made.flyMove, made.flyTurn
	if not (active["Fly"] and move and move.Parent and turn) then return end
	local look = camera().CFrame
	local direction = Vector3.zero
	if not UserInputService:GetFocusedTextBox() then
		local function held(key)
			return UserInputService:IsKeyDown(Enum.KeyCode[key]) and 1 or 0
		end
		direction = look.LookVector * (held("W") - held("S"))
			+ look.RightVector * (held("D") - held("A"))
			+ Vector3.yAxis * (held("Space") - held("LeftShift"))
	end
	move.Velocity = direction.Magnitude > 0 and direction.Unit * speeds.Fly or Vector3.zero
	turn.CFrame = look
end)

RunService.Heartbeat:Connect(function()
	local h = humanoid()
	if active.Speed and h and h.WalkSpeed ~= speeds.Speed then
		h.WalkSpeed = speeds.Speed
	end
end)

UserInputService.JumpRequest:Connect(function()
	local h = humanoid()
	if active["Infinite jump"] and h then
		h:ChangeState(Enum.HumanoidStateType.Jumping)
	end
end)

RunService.Stepped:Connect(function()
	if not (active["Noclip"] and player.Character) then return end
	for _, part in ipairs(player.Character:GetDescendants()) do
		if part:IsA("BasePart") and part.CanCollide then
			solid[part] = true
			part.CanCollide = false
		end
	end
end)

mouse.Button1Down:Connect(function()
	if not mouse.Target then return end
	if active["Click teleport"] and root() then
		root().CFrame = CFrame.new(mouse.Hit.Position + Vector3.new(0, 4, 0))
	elseif active["Click blast"] then
		new("Explosion", { Position = mouse.Hit.Position, BlastPressure = 0,
			DestroyJointRadiusPercent = 0 }, workspace)
	end
end)

---------------- UI ----------------
local gui = Instance.new("ScreenGui")
gui.Name = "BlossomMenu"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")

local holder = Instance.new("Frame")
holder.Size = UDim2.fromOffset(0, 0)
holder.Position = UDim2.new(1, -180, 0, 180)
holder.BackgroundTransparency = 1
holder.Parent = gui

local function make(className, props, parent)
	local item = Instance.new(className)
	for key, value in pairs(props) do item[key] = value end
	item.Parent = parent
	return item
end

local function round(item)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, item)
	return item
end

local function dot(parent, x, y, size, color, z)
	return round(make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(size, size), BackgroundColor3 = color,
		BorderSizePixel = 0, ZIndex = z or 1,
	}, parent))
end

local function around(degrees, radius)
	local a = math.rad(degrees)
	return UDim2.fromOffset(math.cos(a) * radius, math.sin(a) * radius)
end

local function shades(tip, middle, base)
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, tip),
		ColorSequenceKeypoint.new(0.5, middle),
		ColorSequenceKeypoint.new(1, base),
	})
end

local rgb = Color3.fromRGB
local RESTING = shades(rgb(255, 244, 248), rgb(255, 196, 216), rgb(214, 74, 128))
local ACTIVE = shades(rgb(255, 150, 190), rgb(226, 62, 128), rgb(122, 16, 68))
local BEHIND = shades(rgb(255, 232, 240), rgb(244, 170, 198), rgb(170, 55, 105))

local function makePetal(angle, radius, scale, colors, z)
	local canvas = make("CanvasGroup", {
		AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(120, 160),
		BackgroundTransparency = 1, Rotation = angle + 90, ZIndex = z,
	}, holder)
	for k = 0, 24 do
		local t = k / 24
		dot(canvas, 60, 144 - 72 * t, 8 + 80 * math.sin(t * math.pi / 2), WHITE)
	end
	dot(canvas, 36, 46, 52, WHITE)
	dot(canvas, 84, 46, 52, WHITE)
	for _, lean in ipairs({ -16, -7, 0, 7, 16 }) do
		round(make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(60 + lean, 100), Size = UDim2.fromOffset(1, 70),
			Rotation = lean * 1.2, BorderSizePixel = 0, ZIndex = 2,
			BackgroundColor3 = rgb(190, 120, 150), BackgroundTransparency = 0.45,
		}, canvas))
	end
	local gradient = make("UIGradient", { Rotation = 90, Color = colors }, canvas)
	local size = make("UIScale", { Scale = 0 }, canvas)
	return { object = canvas, gradient = gradient, scaler = size,
		position = around(angle, radius), scale = scale }
end

local blooms, petals = {}, {}
local selected, open = 1, false
local page

local function items()
	if not page then return categories end
	local list = table.clone(page.mods)
	table.insert(list, { name = "Back", back = true })
	return list
end

local bud

local function refresh()
	local list = items()
	if open then bud.Text = page and page.name or "Close" end
	for i, p in ipairs(petals) do
		local item = list[i]
		local on = item ~= nil and active[item.name] == true
		local chosen = i == selected
		p.label.Visible = open and item ~= nil
		local text = item and item.name or ""
		if speeds[text] then text = text .. "\n" .. speeds[text] end
		p.label.Text = text
		p.label.TextColor3 = on and WHITE or INK
		p.label.BackgroundTransparency = chosen and 0.15 or 1
		p.label.BackgroundColor3 = on and Color3.fromRGB(150, 24, 82) or WHITE
		p.outline.Enabled = chosen
		p.petal.gradient.Color = on and ACTIVE or RESTING
		if open then
			local goal = item and (chosen and 1.14 or 1) or 0.7
			TweenService:Create(p.petal.scaler, TweenInfo.new(0.15), { Scale = goal }):Play()
		end
	end
end

local function choose(i)
	local item = items()[i]
	if not item then return end
	selected = i
	if item.mods then
		page, selected = item, 1
	elseif item.back then
		selected = table.find(categories, page)
		page = nil
	elseif item.run then
		item.run()
	else
		active[item.name] = not active[item.name]
		item.apply(active[item.name])
	end
	refresh()
end

for i = 1, 6 do
	local angle = (i - 1) * 60 - 90
	table.insert(blooms, makePetal(angle + 30, 90, 0.95, BEHIND, 1))
	local petal = makePetal(angle, 88, 1, RESTING, 2)
	table.insert(blooms, petal)

	local label = round(make("TextButton", {
		AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(82, 46),
		Position = around(angle, 108), BackgroundTransparency = 1,
		AutoButtonColor = false, ZIndex = 4, Font = Enum.Font.FredokaOne,
		TextSize = 15, TextWrapped = true, Visible = false,
	}, holder))
	local outline = make("UIStroke", {
		Color = CENTER, Thickness = 3, Enabled = false,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, label)
	label.Activated:Connect(function() choose(i) end)
	label.MouseEnter:Connect(function()
		if items()[i] then selected = i refresh() end
	end)
	petals[i] = { petal = petal, label = label, outline = outline }
end

local stamens = make("Frame", { BackgroundTransparency = 1, ZIndex = 3, Visible = false }, holder)
for i = 0, 17 do
	local angle, length = i * 20 + 7, 48 + (i % 3) * 7
	local mid = around(angle, length / 2)
	make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = mid,
		Size = UDim2.fromOffset(length, 2), Rotation = angle, BorderSizePixel = 0,
		BackgroundColor3 = rgb(255, 236, 214),
	}, stamens)
	local tip = around(angle, length)
	dot(stamens, tip.X.Offset, tip.Y.Offset, 7, CENTER, 2)
end

bud = round(make("TextButton", {
	AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(58, 58),
	BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 5,
	AutoButtonColor = false, Font = Enum.Font.FredokaOne, TextSize = 15,
	TextColor3 = INK, Text = "Bloom",
}, holder))
make("UIGradient", { Rotation = 90,
	Color = ColorSequence.new(rgb(255, 240, 160), rgb(240, 160, 60)) }, bud)

local ACTION = "BlossomNavigate"
local function navigate(_, state, input)
	if state == Enum.UserInputState.Begin then
		local key = input.KeyCode
		local count = #items()
		if key == Enum.KeyCode.PageUp or key == Enum.KeyCode.PageDown then
			local item = items()[selected]
			if item and speeds[item.name] then
				local change = key == Enum.KeyCode.PageUp and SPEED_STEP or -SPEED_STEP
				speeds[item.name] = math.clamp(speeds[item.name] + change, SPEED_MIN, SPEED_MAX)
				if item.name == "Speed" and active.Speed then item.apply(true) end
			end
		elseif key == Enum.KeyCode.Backspace then
			if page then choose(count) end
		elseif key == Enum.KeyCode.Right or key == Enum.KeyCode.Left then
			local step = key == Enum.KeyCode.Right and 1 or -1
			if page then
				local index = table.find(categories, page)
				page = categories[(index - 1 + step) % #categories + 1]
				selected = 1
			else
				selected = (selected - 1 + step) % count + 1
			end
		elseif key == Enum.KeyCode.Up or key == Enum.KeyCode.Down then
			local step = key == Enum.KeyCode.Down and 1 or -1
			selected = (selected - 1 + step) % count + 1
		else
			choose(selected)
		end
		refresh()
	end
	return Enum.ContextActionResult.Sink
end

local function setOpen(value)
	open = value
	bud.Text = open and (page and page.name or "Close") or "Bloom"
	stamens.Visible = open
	if open then
		ContextActionService:BindActionAtPriority(ACTION, navigate, false, 3000,
			Enum.KeyCode.Left, Enum.KeyCode.Right, Enum.KeyCode.Up,
			Enum.KeyCode.Down, Enum.KeyCode.Return, Enum.KeyCode.Backspace,
			Enum.KeyCode.PageUp, Enum.KeyCode.PageDown)
	else
		ContextActionService:UnbindAction(ACTION)
	end

	local info = TweenInfo.new(0.5, Enum.EasingStyle.Back,
		open and Enum.EasingDirection.Out or Enum.EasingDirection.In)
	for _, b in ipairs(blooms) do
		TweenService:Create(b.object, info,
			{ Position = open and b.position or UDim2.fromOffset(0, 0) }):Play()
		TweenService:Create(b.scaler, info, { Scale = open and b.scale or 0 }):Play()
	end
	refresh()
end

local dragStart, startPosition, moved
bud.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch then
		dragStart, startPosition, moved = input.Position, holder.Position, false
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if dragStart and (input.UserInputType == Enum.UserInputType.MouseMovement
		or input.UserInputType == Enum.UserInputType.Touch) then
		local delta = input.Position - dragStart
		if delta.Magnitude > 6 then moved = true end
		if moved then
			holder.Position = startPosition + UDim2.fromOffset(delta.X, delta.Y)
		end
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if dragStart and (input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch) then
		dragStart = nil
		if not moved then setOpen(not open) end
	end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.H then
		setOpen(not open)
	end
end)

player.CharacterAdded:Connect(function(character)
	character:WaitForChild("Humanoid")
	character:WaitForChild("HumanoidRootPart")
	task.wait(0.2)
	table.clear(solid)
	for _, category in ipairs(categories) do
		for _, mod in ipairs(category.mods) do
			if mod.apply and active[mod.name] then mod.apply(true) end
		end
	end
end)
