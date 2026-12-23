-- WorldBuilder (ModuleScript in ServerScriptService)
-- Baut die komplette Welt zur Laufzeit: Hub, goldenen Verkaufsstand, Shop,
-- vier Angelplaetze mit Stegen und Toren, Deko, Grenzen und Licht.
-- Ausserdem: Fang-Modell, Pose mit Schnur, Spritzer und Freischalt-Effekt.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))

local WorldBuilder = {}

local HUB_RADIUS = 20
local DOCK_TOP = 0.9
local WATER_TOP = 0.3
local BASIN_DISTANCE = 104
local BASIN_WATER_RADIUS = 37
local BASIN_GROUND_RADIUS = 44
local GATE_DISTANCE = 27
local CAST_DISTANCE = 67
local BOBBER_DISTANCE = 79

local COLOR_WOOD = Color3.fromRGB(168, 118, 78)
local COLOR_WOOD_DARK = Color3.fromRGB(112, 78, 52)
local COLOR_PANEL = Color3.fromRGB(16, 24, 40)
local COLOR_GOLD = Color3.fromRGB(255, 205, 80)
local COLOR_ACCENT = Color3.fromRGB(80, 200, 255)

local AREA_LAYOUTS = {
	{
		key = "pond",
		dir = Vector3.new(1, 0, 0),
		accent = Color3.fromRGB(95, 205, 255),
		water = Color3.fromRGB(70, 175, 240),
		floor = Color3.fromRGB(125, 195, 110),
		floorMaterial = Enum.Material.Grass,
		stone = Color3.fromRGB(170, 165, 150),
	},
	{
		key = "river",
		dir = Vector3.new(-1, 0, 0),
		accent = Color3.fromRGB(95, 225, 150),
		water = Color3.fromRGB(80, 195, 215),
		floor = Color3.fromRGB(120, 190, 100),
		floorMaterial = Enum.Material.Grass,
		stone = Color3.fromRGB(150, 160, 150),
	},
	{
		key = "ocean",
		dir = Vector3.new(0, 0, 1),
		accent = Color3.fromRGB(255, 195, 85),
		water = Color3.fromRGB(45, 125, 225),
		floor = Color3.fromRGB(235, 215, 165),
		floorMaterial = Enum.Material.Sand,
		stone = Color3.fromRGB(200, 185, 150),
	},
	{
		key = "deep",
		dir = Vector3.new(0, 0, -1),
		accent = Color3.fromRGB(190, 110, 255),
		water = Color3.fromRGB(32, 34, 96),
		floor = Color3.fromRGB(70, 75, 110),
		floorMaterial = Enum.Material.Slate,
		stone = Color3.fromRGB(80, 85, 110),
	},
}

local areaObjects = {} -- [areaKey] = Welt-Referenzen
local sellPrompts = {} -- [ProximityPrompt] = true
local shopPrompts = {} -- [ProximityPrompt] = true
local castPrompts = {} -- [ProximityPrompt] = areaKey
local gatePrompts = {} -- [ProximityPrompt] = areaKey

local function newPart(props)
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	local parent = Workspace
	for key, value in pairs(props) do
		if key == "Parent" then
			parent = value
		else
			part[key] = value
		end
	end
	part.Parent = parent
	return part
end

-- Flache Scheibe (liegender Zylinder). topY ist die Oberkante.
local function createDisc(name, x, z, radius, topY, color, material, transparency, reflectance)
	local thickness = 0.4
	return newPart({
		Name = name,
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(thickness, radius * 2, radius * 2),
		CFrame = CFrame.new(x, topY - thickness * 0.5, z) * CFrame.Angles(0, 0, math.pi * 0.5),
		Color = color,
		Material = material or Enum.Material.SmoothPlastic,
		Transparency = transparency or 0,
		Reflectance = reflectance or 0,
		CanCollide = true,
	})
end

-- Balken entlang der Richtung dir (nur achsenparallel: +-X oder +-Z).
-- along = Abstand vom Hubmittelpunkt, length = Laenge, topY = Oberkante.
local function createBeamBox(name, dir, along, length, width, topY, thickness, color, material)
	local size
	local position
	if dir.X ~= 0 then
		size = Vector3.new(length, thickness, width)
		position = Vector3.new(dir.X * along, topY - thickness * 0.5, 0)
	else
		size = Vector3.new(width, thickness, length)
		position = Vector3.new(0, topY - thickness * 0.5, dir.Z * along)
	end
	return newPart({
		Name = name,
		Size = size,
		Position = position,
		Color = color,
		Material = material or Enum.Material.SmoothPlastic,
	})
end

-- Quer zur Richtung dir: bei Abstand r von der Mitte, seitlich um acrossOffset versetzt.
local function acrossBox(name, dir, r, acrossOffset, y, height, width, thickness, color, material, transparency)
	local perpX = -dir.Z
	local perpZ = dir.X
	local x = dir.X * r + perpX * acrossOffset
	local z = dir.Z * r + perpZ * acrossOffset
	local size
	if dir.X ~= 0 then
		size = Vector3.new(thickness, height, width)
	else
		size = Vector3.new(width, height, thickness)
	end
	return newPart({
		Name = name,
		Size = size,
		Position = Vector3.new(x, y, z),
		Color = color,
		Material = material or Enum.Material.SmoothPlastic,
		Transparency = transparency or 0,
	})
end

local function makePrompt(parentPart, actionText, objectText, distance)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = distance or 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = parentPart
	return prompt
end

local function addSignGui(board, title, subtitle, accent)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "SignGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.LightInfluence = 0
	gui.Parent = board

	local bg = Instance.new("Frame")
	bg.Name = "Background"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = COLOR_PANEL
	bg.BackgroundTransparency = 0.06
	bg.BorderSizePixel = 0
	bg.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 16)
	corner.Parent = bg

	local stroke = Instance.new("UIStroke")
	stroke.Color = accent
	stroke.Thickness = 3
	stroke.Transparency = 0.1
	stroke.Parent = bg

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "Title"
	titleLabel.Position = UDim2.new(0, 12, 0, 12)
	titleLabel.Size = UDim2.new(1, -24, 0, 56)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = Enum.Font.GothamBlack
	titleLabel.Text = title
	titleLabel.TextColor3 = accent
	titleLabel.TextScaled = true
	titleLabel.Parent = bg

	local subtitleLabel = Instance.new("TextLabel")
	subtitleLabel.Name = "Subtitle"
	subtitleLabel.Position = UDim2.new(0, 12, 0, 76)
	subtitleLabel.Size = UDim2.new(1, -24, 0, 40)
	subtitleLabel.BackgroundTransparency = 1
	subtitleLabel.Font = Enum.Font.GothamBold
	subtitleLabel.Text = subtitle or ""
	subtitleLabel.TextColor3 = Color3.fromRGB(240, 247, 255)
	subtitleLabel.TextScaled = true
	subtitleLabel.Parent = bg

	return subtitleLabel
end

local function createTree(x, z, scale, leafColor, trunkColor, palm)
	local baseY = 0
	local trunkHeight = (palm and 8.5 or 6.5) * scale
	local trunk = newPart({
		Name = "Baumstamm",
		Size = Vector3.new(1.2 * scale, trunkHeight, 1.2 * scale),
		Position = Vector3.new(x, baseY + trunkHeight * 0.5, z),
		Color = trunkColor or Color3.fromRGB(120, 82, 55),
		Material = Enum.Material.Wood,
	})
	if palm then
		local leafColorA = leafColor or Color3.fromRGB(95, 195, 105)
		for index = 1, 6 do
			local angle = index * math.pi * 2 / 6
			newPart({
				Name = "Palmblatt",
				Size = Vector3.new(4.2 * scale, 0.3, 1.3 * scale),
				CFrame = CFrame.new(
					x + math.cos(angle) * 1.9 * scale,
					baseY + trunkHeight - 0.2,
					z + math.sin(angle) * 1.9 * scale
				) * CFrame.Angles(0, -angle, math.rad(-18)),
				Color = leafColorA,
				Material = Enum.Material.Grass,
				CanCollide = false,
				CastShadow = false,
			})
		end
		newPart({
			Name = "Kokosnuss",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.9, 0.9, 0.9) * scale,
			Position = Vector3.new(x + 0.6 * scale, baseY + trunkHeight - 0.9, z + 0.3 * scale),
			Color = Color3.fromRGB(95, 65, 40),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
		})
	else
		local leafA = leafColor or Color3.fromRGB(80, 185, 95)
		local leafB = Color3.fromRGB(105, 205, 110)
		local topY = baseY + trunkHeight
		for index, offset in ipairs({
			Vector3.new(0, 0.9, 0),
			Vector3.new(1.5, 0.1, 0.5),
			Vector3.new(-1.4, 0.2, -0.5),
			Vector3.new(0.2, 0.3, -1.5),
			Vector3.new(-0.3, 0.2, 1.5),
		}) do
			newPart({
				Name = "Blattkrone",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(3.6, 3.2, 3.6) * scale * (index == 1 and 1.15 or 0.92),
				Position = Vector3.new(x, topY, z) + offset * scale,
				Color = (index % 2 == 0) and leafB or leafA,
				Material = Enum.Material.Grass,
				CanCollide = false,
			})
		end
	end
	return trunk
end

local function createCloud(x, y, z, scale)
	for index, offset in ipairs({
		Vector3.new(0, 0, 0),
		Vector3.new(5, 0.6, 0),
		Vector3.new(-5, 0.4, 0.5),
		Vector3.new(2.2, -0.5, 1.5),
	}) do
		newPart({
			Name = "Wolke",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(8, 5.5, 7) * scale * (index == 1 and 1.15 or 0.85),
			Position = Vector3.new(x, y, z) + offset * scale,
			Color = Color3.fromRGB(250, 252, 255),
			Material = Enum.Material.SmoothPlastic,
			Transparency = 0.12,
			CanCollide = false,
			CastShadow = false,
		})
	end
end

local function createInvisibleWall(position, size, rotationY)
	return newPart({
		Name = "Grenze",
		Size = size,
		CFrame = CFrame.new(position) * CFrame.Angles(0, rotationY or 0, 0),
		Transparency = 1,
		CanCollide = true,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Material = Enum.Material.SmoothPlastic,
	})
end

local function splash(position, radius, color)
	local ring = newPart({
		Name = "Spritzer",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.2, radius, radius),
		CFrame = CFrame.new(position.X, WATER_TOP + 0.06, position.Z) * CFrame.Angles(0, 0, math.pi * 0.5),
		Color = color or Color3.fromRGB(200, 235, 255),
		Material = Enum.Material.Neon,
		Transparency = 0.25,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	local tween = TweenService:Create(ring, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.2, radius * 2.7, radius * 2.7),
		Transparency = 1,
	})
	tween:Play()
	task.delay(0.75, function()
		if ring.Parent then
			ring:Destroy()
		end
	end)
end

local function unlockFx(position, color)
	for index = 1, 12 do
		local angle = index * math.pi * 2 / 12
		local ball = newPart({
			Name = "Feuerwerk",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.8, 0.8, 0.8),
			Position = position,
			Color = color,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
		})
		local target = position + Vector3.new(math.cos(angle) * 7, 4 + (index % 3) * 1.5, math.sin(angle) * 7)
		local tween = TweenService:Create(ball, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = target,
			Transparency = 1,
			Size = Vector3.new(0.2, 0.2, 0.2),
		})
		tween:Play()
		task.delay(0.9, function()
			if ball.Parent then
				ball:Destroy()
			end
		end)
	end
end

-- ---------------------------------------------------------------------------
-- Fische als 3D-Modell (fuer die Fang-Animation ueber dem Wasser)
-- ---------------------------------------------------------------------------

local function spawnFishShow(species, origin)
	local scale = species.size
	local model = Instance.new("Model")
	model.Name = "Fang_" .. species.name
	model.Parent = Workspace

	local bodyMaterial = species.neon and Enum.Material.Neon or Enum.Material.SmoothPlastic

	local body = Instance.new("Part")
	body.Name = "Body"
	body.Anchored = true
	body.CanCollide = false
	body.CastShadow = false
	body.TopSurface = Enum.SurfaceType.Smooth
	body.BottomSurface = Enum.SurfaceType.Smooth
	body.Shape = Enum.PartType.Block
	body.Size = Vector3.new(1.25, 0.95, 1.95) * scale
	body.Color = species.bodyColor
	body.Material = bodyMaterial
	body.CFrame = origin
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Scale = Vector3.new(1, 1, 1)
	mesh.Parent = body
	body.Parent = model

	local function addFinPart(className, name, size, offset, color, material, angles)
		local part = Instance.new(className)
		part.Name = name
		part.Anchored = true
		part.CanCollide = false
		part.CastShadow = false
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Size = size * scale
		part.Color = color
		part.Material = material
		part.CFrame = origin * CFrame.new(offset * scale) * (angles or CFrame.identity)
		part.Parent = model
		return part
	end

	-- Schwanzflosse oben und unten, Rueckenflosse, Seitenflossen, Augen.
	addFinPart(
		"WedgePart",
		"TailTop",
		Vector3.new(0.16, 1.0, 1.0),
		Vector3.new(0, 0.36, -1.25),
		species.finColor,
		bodyMaterial,
		CFrame.Angles(0, math.pi, 0)
	)
	addFinPart(
		"WedgePart",
		"TailBottom",
		Vector3.new(0.16, 1.0, 1.0),
		Vector3.new(0, -0.36, -1.25),
		species.finColor,
		bodyMaterial,
		CFrame.Angles(0, math.pi, math.pi)
	)
	addFinPart(
		"WedgePart",
		"Dorsal",
		Vector3.new(0.14, 0.62, 0.9),
		Vector3.new(0, 0.55, -0.1),
		species.finColor,
		bodyMaterial,
		CFrame.Angles(0, 0, math.pi)
	)
	addFinPart(
		"WedgePart",
		"FinLeft",
		Vector3.new(0.6, 0.12, 0.7),
		Vector3.new(0.68, -0.16, 0.1),
		species.finColor,
		bodyMaterial,
		CFrame.Angles(0, 0, math.rad(20))
	)
	addFinPart(
		"WedgePart",
		"FinRight",
		Vector3.new(0.6, 0.12, 0.7),
		Vector3.new(-0.68, -0.16, 0.1),
		species.finColor,
		bodyMaterial,
		CFrame.Angles(0, 0, math.rad(-20))
	)
	addFinPart(
		"Part",
		"EyeLeft",
		Vector3.new(0.17, 0.17, 0.17),
		Vector3.new(0.46, 0.2, 0.62),
		Color3.fromRGB(18, 18, 24),
		Enum.Material.SmoothPlastic,
		nil
	).Shape =
		Enum.PartType.Ball
	addFinPart(
		"Part",
		"EyeRight",
		Vector3.new(0.17, 0.17, 0.17),
		Vector3.new(-0.46, 0.2, 0.62),
		Color3.fromRGB(18, 18, 24),
		Enum.Material.SmoothPlastic,
		nil
	).Shape =
		Enum.PartType.Ball

	model.PrimaryPart = body
	model.WorldPivot = origin

	task.spawn(function()
		local start = os.clock()
		local duration = 2.3
		while true do
			if not model.Parent then
				return
			end
			local elapsed = os.clock() - start
			local t = math.clamp(elapsed / duration, 0, 1)
			if elapsed >= duration then
				break
			end
			local rise = 4.4 * (1 - (1 - t) ^ 2)
			local position = origin.Position + Vector3.new(0, rise, 0)
			local wobble = 0.35 * math.sin(t * 14) * (1 - t)
			model:PivotTo(CFrame.new(position) * CFrame.Angles(0, t * math.pi * 3, wobble))
			task.wait()
		end
		if model.Parent then
			model:Destroy()
		end
	end)
end

-- ---------------------------------------------------------------------------
-- Angel-Schnur und Pose (pro Wurf neu erstellt, damit mehrere Spieler
-- gleichzeitig an einem Steg angeln koennen)
-- ---------------------------------------------------------------------------

local function createCastLine(areaObj)
	local base = areaObj.bobberPosition
	local ball = newPart({
		Name = "Pose",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(0.85, 0.85, 0.85),
		CFrame = CFrame.new(base),
		Color = Color3.fromRGB(240, 70, 70),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	local top = newPart({
		Name = "PoseSpitze",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(0.42, 0.42, 0.42),
		CFrame = CFrame.new(base + Vector3.new(0, 0.5, 0)),
		Color = Color3.fromRGB(250, 250, 255),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	top.Anchored = false
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = ball
	weld.Part1 = top
	weld.Parent = ball

	local anchor = newPart({
		Name = "SchnurAnker",
		Size = Vector3.new(0.2, 0.2, 0.2),
		Position = areaObj.lineAnchorPosition,
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})

	local attach0 = Instance.new("Attachment")
	attach0.Parent = anchor
	local attach1 = Instance.new("Attachment")
	attach1.Position = Vector3.new(0, 0.9, 0)
	attach1.Parent = ball

	local beam = Instance.new("Beam")
	beam.Name = "Schnur"
	beam.Attachment0 = attach0
	beam.Attachment1 = attach1
	beam.Color = ColorSequence.new(Color3.fromRGB(245, 250, 255))
	beam.Width0 = 0.07
	beam.Width1 = 0.07
	beam.FaceCamera = true
	beam.LightEmission = 0.7
	beam.Transparency = 0.08
	beam.CurveSize0 = -3
	beam.CurveSize1 = 3
	beam.Parent = anchor

	local idleTween = TweenService:Create(
		ball,
		TweenInfo.new(1.25, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ CFrame = CFrame.new(base + Vector3.new(0, 0.14, 0)) }
	)
	idleTween:Play()

	return {
		ball = ball,
		top = top,
		beam = beam,
		anchor = anchor,
		idleTween = idleTween,
		basePosition = base,
	}
end

local function dipBobber(line)
	if line.idleTween then
		line.idleTween:Cancel()
	end
	TweenService:Create(line.ball, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		CFrame = CFrame.new(line.basePosition + Vector3.new(0, -0.38, 0)) * CFrame.Angles(0, 0, -0.25),
	}):Play()
end

-- ---------------------------------------------------------------------------
-- Welt aufbauen
-- ---------------------------------------------------------------------------

local function setupLighting()
	Lighting.Ambient = Color3.fromRGB(135, 140, 165)
	Lighting.OutdoorAmbient = Color3.fromRGB(175, 180, 200)
	Lighting.Brightness = 2.5
	Lighting.ClockTime = 14
	Lighting.GeographicLatitude = 35
	Lighting.FogColor = Color3.fromRGB(190, 225, 255)
	Lighting.FogStart = 380
	Lighting.FogEnd = 1600
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.3
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.6
end

local function buildHub()
	createDisc("Hub_Wiese", 0, 0, HUB_RADIUS, 0, Color3.fromRGB(118, 198, 118), Enum.Material.Grass)

	-- Spawn
	local spawnLocation = Instance.new("SpawnLocation")
	spawnLocation.Name = "SpawnLocation"
	spawnLocation.Size = Vector3.new(9, 1, 9)
	spawnLocation.Position = Vector3.new(0, 0.5, 7)
	spawnLocation.Anchored = true
	spawnLocation.CanCollide = true
	spawnLocation.Neutral = true
	spawnLocation.Duration = 0
	spawnLocation.Color = COLOR_ACCENT
	spawnLocation.Material = Enum.Material.Neon
	spawnLocation.TopSurface = Enum.SurfaceType.Smooth
	spawnLocation.BottomSurface = Enum.SurfaceType.Smooth
	spawnLocation.Parent = Workspace

	-- Baeume und Blumen auf dem Hub
	createTree(-15, 4, 1.0, nil, nil, false)
	createTree(15, 4, 1.05, nil, nil, false)
	createTree(-5, -16, 0.9, nil, nil, false)
	createTree(5, -16, 0.95, nil, nil, false)

	local flowerColors = {
		Color3.fromRGB(255, 120, 170),
		Color3.fromRGB(255, 220, 100),
		Color3.fromRGB(160, 140, 255),
		Color3.fromRGB(255, 160, 90),
		Color3.fromRGB(120, 220, 255),
	}
	for index = 1, 22 do
		local angle = index * math.pi * 2 / 22 + 0.12
		local radius = 11.5 + (index % 3) * 2.4
		local x = math.cos(angle) * radius
		local z = math.sin(angle) * radius
		if math.abs(x) > 5.5 and math.abs(z) > 5.5 then
			local color = flowerColors[(index % #flowerColors) + 1]
			newPart({
				Name = "Blume",
				Size = Vector3.new(0.16, 0.9, 0.16),
				Position = Vector3.new(x, 0.45, z),
				Color = Color3.fromRGB(70, 150, 80),
				Material = Enum.Material.Grass,
				CanCollide = false,
				CastShadow = false,
			})
			newPart({
				Name = "Bluete",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(0.6, 0.6, 0.6),
				Position = Vector3.new(x, 1.0, z),
				Color = color,
				Material = Enum.Material.SmoothPlastic,
				CanCollide = false,
				CastShadow = false,
			})
		end
	end
end

local function buildSellStation()
	local station = Vector3.new(-12, 0, -12)

	-- Goldene Verkaufsplatte
	local pad = createDisc("Verkaufspad", station.X, station.Z, 4.8, 0.35, COLOR_GOLD, Enum.Material.Neon, 0.1)
	local padTween =
		TweenService:Create(pad, TweenInfo.new(1.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
			Transparency = 0.35,
		})
	padTween:Play()

	local prompt = makePrompt(pad, "Alles verkaufen", "Goldener Fisch-Stand", 12)
	sellPrompts[prompt] = true

	-- Tresen und Schild
	newPart({
		Name = "Verkaufstresen",
		Size = Vector3.new(5.6, 2.4, 2.4),
		CFrame = CFrame.new(-14.4, 1.2, -14.4) * CFrame.Angles(0, math.pi * 0.25, 0),
		Color = COLOR_GOLD,
		Material = Enum.Material.Metal,
	})
	newPart({
		Name = "Tresenplatte",
		Size = Vector3.new(6.2, 0.35, 3.0),
		CFrame = CFrame.new(-14.4, 2.55, -14.4) * CFrame.Angles(0, math.pi * 0.25, 0),
		Color = Color3.fromRGB(255, 235, 160),
		Material = Enum.Material.Neon,
	})
	for _, offset in ipairs({ Vector3.new(-1.8, 0, 0), Vector3.new(1.8, 0, 0) }) do
		local postPos = Vector3.new(-12, 0, -12) + Vector3.new(-0.707, 0, -0.707) * 3.4 + offset
		newPart({
			Name = "Schildpfosten",
			Size = Vector3.new(0.45, 6.2, 0.45),
			Position = Vector3.new(postPos.X, 3.1, postPos.Z),
			Color = COLOR_WOOD_DARK,
			Material = Enum.Material.Wood,
			CanCollide = false,
		})
	end
	local signPos = Vector3.new(-12, 7.4, -12)
	local sellBoard = newPart({
		Name = "Verkaufsschild",
		Size = Vector3.new(9.5, 3.1, 0.4),
		CFrame = CFrame.lookAt(signPos, Vector3.new(0, 7.4, 0)),
		Color = COLOR_PANEL,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
	})
	addSignGui(sellBoard, "FISCH-VERKAUF", "Verkaufe alle Fische auf einmal", COLOR_GOLD)
end

local function buildShopStall()
	local base = newPart({
		Name = "ShopTresen",
		Size = Vector3.new(6.2, 2.6, 2.6),
		CFrame = CFrame.new(13, 1.3, -13) * CFrame.Angles(0, -math.pi * 0.25, 0),
		Color = Color3.fromRGB(70, 150, 220),
		Material = Enum.Material.SmoothPlastic,
	})
	local prompt = makePrompt(base, "Shop öffnen", "Angel-Shop", 11)
	shopPrompts[prompt] = true

	-- Gestreiftes Dach
	newPart({
		Name = "ShopDach",
		Size = Vector3.new(8.4, 0.5, 4.6),
		CFrame = CFrame.new(14.2, 6.6, -14.2) * CFrame.Angles(0, -math.pi * 0.25, 0),
		Color = Color3.fromRGB(230, 80, 80),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
	})
	newPart({
		Name = "ShopDachStreifen",
		Size = Vector3.new(8.5, 0.2, 1.5),
		CFrame = CFrame.new(14.2, 6.9, -14.2) * CFrame.Angles(0, -math.pi * 0.25, 0),
		Color = Color3.fromRGB(250, 250, 255),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
	})
	for _, sign in ipairs({ -1, 1 }) do
		newPart({
			Name = "ShopPfosten",
			Size = Vector3.new(0.45, 6.2, 0.45),
			Position = Vector3.new(13 + sign * 2.6, 3.1, -13 + sign * 2.6) * Vector3.new(1, 1, 1)
				+ Vector3.new(sign * 0.9, 0, sign * 0.9),
			Color = COLOR_WOOD_DARK,
			Material = Enum.Material.Wood,
			CanCollide = false,
		})
	end
	local signPos = Vector3.new(13.5, 8.6, -13.5)
	local shopBoard = newPart({
		Name = "ShopSchild",
		Size = Vector3.new(7.5, 2.7, 0.4),
		CFrame = CFrame.lookAt(signPos, Vector3.new(0, 8.6, 0)),
		Color = COLOR_PANEL,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
	})
	addSignGui(shopBoard, "SHOP", "Upgrades, Angelplätze & Taschen", COLOR_ACCENT)
end

local function buildArea(layout)
	local key = layout.key
	local conf = GameConfig.Areas[key]
	local dir = layout.dir
	local perp = Vector3.new(-dir.Z, 0, dir.X)
	local center = dir * BASIN_DISTANCE

	-- Grundflaeche, Wasser, Steinkante
	createDisc("Boden_" .. key, center.X, center.Z, BASIN_GROUND_RADIUS, 0, layout.floor, layout.floorMaterial)
	createDisc(
		"Wasser_" .. key,
		center.X,
		center.Z,
		BASIN_WATER_RADIUS,
		WATER_TOP,
		layout.water,
		Enum.Material.SmoothPlastic,
		0.22,
		0.06
	)

	for index = 1, 18 do
		local angle = index * math.pi * 2 / 18
		local rel =
			Vector3.new(math.cos(angle) * (BASIN_WATER_RADIUS + 0.9), 0, math.sin(angle) * (BASIN_WATER_RADIUS + 0.9))
		-- Luecke dort lassen, wo der Steg ins Wasser zeigt.
		if rel:Dot(-dir) < 33 then
			newPart({
				Name = "Stein",
				Size = Vector3.new(4.6 + (index % 3) * 0.5, 1.3, 3.2),
				CFrame = CFrame.new(center + rel + Vector3.new(0, 0.45, 0)) * CFrame.Angles(0, angle + index * 0.7, 0),
				Color = layout.stone,
				Material = Enum.Material.Slate,
				CanCollide = false,
			})
		end
	end

	-- Weg vom Hub und Steg ins Wasser
	createBeamBox("Weg_" .. key, dir, 25, 18, 8, DOCK_TOP, 0.9, COLOR_WOOD, Enum.Material.WoodPlanks)
	createBeamBox("Steg_" .. key, dir, 52, 36, 8, DOCK_TOP, 0.9, COLOR_WOOD, Enum.Material.WoodPlanks)

	for _, r in ipairs({ 44, 56, 68 }) do
		for _, side in ipairs({ -1, 1 }) do
			acrossBox("Stegpfosten", dir, r, side * 4.25, 2.2, 2.8, 1.0, 1.0, COLOR_WOOD_DARK, Enum.Material.Wood)
		end
	end

	-- Gesperrter Durchgang
	local gatePosition = dir * GATE_DISTANCE + Vector3.new(0, DOCK_TOP + 3, 0)
	local gate = acrossBox(
		"Gesperrt_" .. key,
		dir,
		GATE_DISTANCE,
		0,
		DOCK_TOP + 3,
		6,
		8.8,
		0.6,
		layout.accent,
		Enum.Material.Neon,
		0.45
	)
	local gatePosts = {
		acrossBox(
			"TorPfosten",
			dir,
			GATE_DISTANCE,
			4.9,
			DOCK_TOP + 3.5,
			7,
			1.3,
			1.3,
			COLOR_PANEL,
			Enum.Material.SmoothPlastic
		),
		acrossBox(
			"TorPfosten",
			dir,
			GATE_DISTANCE,
			-4.9,
			DOCK_TOP + 3.5,
			7,
			1.3,
			1.3,
			COLOR_PANEL,
			Enum.Material.SmoothPlastic
		),
	}
	local gatePrompt = makePrompt(
		gate,
		"Freischalten",
		conf.name .. " · " .. GameConfig.formatNumber(conf.unlockCost) .. " Coins",
		10
	)
	gatePrompts[gatePrompt] = key

	-- Schild am Hub
	local signBase = dir * 22.6 + perp * 6.4
	local signPos = Vector3.new(signBase.X, 3.7, signBase.Z)
	local board = newPart({
		Name = "Schild_" .. key,
		Size = Vector3.new(6.8, 3.8, 0.4),
		CFrame = CFrame.lookAt(signPos, Vector3.new(signPos.X - dir.X, signPos.Y, signPos.Z - dir.Z)),
		Color = COLOR_PANEL,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
	})
	newPart({
		Name = "Schildpfosten",
		Size = Vector3.new(0.6, 3.8, 0.6),
		Position = Vector3.new(signBase.X, 1.9, signBase.Z),
		Color = COLOR_WOOD_DARK,
		Material = Enum.Material.Wood,
		CanCollide = false,
	})
	local signStatus = addSignGui(
		board,
		string.upper(conf.name),
		"Gesperrt · " .. GameConfig.formatNumber(conf.unlockCost) .. " Coins",
		layout.accent
	)
	if conf.unlockCost <= 0 then
		signStatus.Text = "Offen · Viel Glück!"
		signStatus.TextColor3 = Color3.fromRGB(150, 255, 180)
	end

	-- Angel-Platz am Stegende
	local castAnchor = newPart({
		Name = "Angelplatz_" .. key,
		Size = Vector3.new(1, 1, 1),
		Position = dir * CAST_DISTANCE + Vector3.new(0, 2.6, 0),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	local castPrompt = makePrompt(castAnchor, "Angel auswerfen", conf.name, 10)
	castPrompts[castPrompt] = key

	-- Deko je nach Angelplatz
	local groundDecorations = {}
	if key == "pond" or key == "river" then
		groundDecorations = { 30, 150, 210, 330 }
	else
		groundDecorations = { 30, 150, 210, 330 }
	end
	for _, degree in ipairs(groundDecorations) do
		local angle = math.rad(degree)
		local rel = Vector3.new(math.cos(angle), 0, math.sin(angle)) * 41.5
		createTree(
			center.X + rel.X,
			center.Z + rel.Z,
			key == "ocean" and 0.9 or 1.0,
			key == "ocean" and Color3.fromRGB(110, 200, 95) or nil,
			nil,
			key == "ocean"
		)
	end

	if key == "pond" then
		for index = 1, 7 do
			local angle = index * 0.9
			local radius = 8 + (index % 4) * 6
			local rel = Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
			if not (rel:Dot(-dir) > 12 and math.abs(rel:Dot(perp)) < 9) then
				newPart({
					Name = "Seerose",
					Shape = Enum.PartType.Cylinder,
					Size = Vector3.new(0.14, 2.6 + (index % 3) * 0.5, 2.6 + (index % 3) * 0.5),
					CFrame = CFrame.new(center + rel + Vector3.new(0, WATER_TOP + 0.05, 0))
						* CFrame.Angles(0, 0, math.pi * 0.5),
					Color = Color3.fromRGB(70, 170, 95),
					Material = Enum.Material.Grass,
					CanCollide = false,
					CastShadow = false,
				})
			end
		end
	elseif key == "river" then
		for index = 1, 8 do
			local angle = index * 1.3 + 0.4
			local radius = 9 + (index % 4) * 5.5
			local rel = Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
			newPart({
				Name = "Flussstein",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(2.2 + (index % 3) * 0.8, 1.4, 2.0 + (index % 2) * 0.8),
				Position = center + rel + Vector3.new(0, WATER_TOP - 0.3, 0),
				Color = Color3.fromRGB(150, 158, 165),
				Material = Enum.Material.Slate,
				CanCollide = false,
			})
		end
	elseif key == "ocean" then
		local coralColors = {
			Color3.fromRGB(255, 120, 130),
			Color3.fromRGB(255, 170, 90),
			Color3.fromRGB(190, 120, 255),
			Color3.fromRGB(255, 220, 120),
		}
		for index = 1, 10 do
			local angle = index * 0.75 + 0.5
			local rel = Vector3.new(math.cos(angle), 0, math.sin(angle)) * (40 + (index % 2) * 1.6)
			local color = coralColors[(index % #coralColors) + 1]
			local basePos = center + rel + Vector3.new(0, 0.5, 0)
			newPart({
				Name = "Koralle",
				Size = Vector3.new(0.7, 2.6 + (index % 3) * 0.7, 0.7),
				Position = basePos,
				Color = color,
				Material = Enum.Material.Neon,
				CanCollide = false,
			})
			newPart({
				Name = "Koralle",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(1.2, 1.2, 1.2),
				Position = basePos + Vector3.new(0.6, 0.8, 0.3),
				Color = color,
				Material = Enum.Material.Neon,
				CanCollide = false,
			})
		end
	elseif key == "deep" then
		for index = 1, 9 do
			local angle = index * 0.8 + 0.2
			local rel = Vector3.new(math.cos(angle), 0, math.sin(angle)) * (39.5 + (index % 3) * 1.2)
			local height = 3 + (index % 4) * 1.6
			local basePos = center + rel + Vector3.new(0, height * 0.5, 0)
			newPart({
				Name = "Kristall",
				Size = Vector3.new(0.9, height, 0.9),
				CFrame = CFrame.new(basePos)
					* CFrame.Angles(0.18 * (index % 3 - 1), angle, 0.14 * (index % 2 == 0 and 1 or -1)),
				Color = index % 2 == 0 and Color3.fromRGB(150, 110, 255) or Color3.fromRGB(90, 200, 255),
				Material = Enum.Material.Neon,
				CanCollide = false,
			})
		end
	end

	areaObjects[key] = {
		layout = layout,
		conf = conf,
		accent = layout.accent,
		dir = dir,
		gate = gate,
		gatePosts = gatePosts,
		gatePrompt = gatePrompt,
		gatePosition = gatePosition,
		castPrompt = castPrompt,
		signStatus = signStatus,
		bobberPosition = dir * BOBBER_DISTANCE + Vector3.new(0, WATER_TOP + 0.25, 0),
		lineAnchorPosition = dir * 68 + Vector3.new(0, 4.8, 0),
	}
end

local function buildWalls()
	-- Unsichtbarer Ring um den Hub (mit Luecken an den vier Wegen).
	local hubSegments = 36
	for index = 1, hubSegments do
		local angle = (index - 0.5) * math.pi * 2 / hubSegments
		local x = math.cos(angle) * (HUB_RADIUS + 0.5)
		local z = math.sin(angle) * (HUB_RADIUS + 0.5)
		if math.abs(x) > 5.5 and math.abs(z) > 5.5 then
			createInvisibleWall(Vector3.new(x, 7, z), Vector3.new(4.2, 16, 0.8), -(angle + math.pi * 0.5))
		end
	end
	-- Unsichtbare Ringe um die vier Gebiete (mit Luecke am Steg).
	for _, layout in ipairs(AREA_LAYOUTS) do
		local dir = layout.dir
		local perp = Vector3.new(-dir.Z, 0, dir.X)
		local center = dir * BASIN_DISTANCE
		local radius = BASIN_GROUND_RADIUS - 0.6
		local segments = 40
		for index = 1, segments do
			local angle = (index - 0.5) * math.pi * 2 / segments
			local rel = Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius
			local open = rel:Dot(-dir) > radius - 4.5 and math.abs(rel:Dot(perp)) < 8
			if not open then
				local position = center + rel + Vector3.new(0, 7, 0)
				createInvisibleWall(position, Vector3.new(7.4, 16, 0.8), -(angle + math.pi * 0.5))
			end
		end
	end
end

-- Baut die Welt und gibt die Referenzen fuer die Spiel-Logik zurueck.
function WorldBuilder.build()
	setupLighting()
	buildHub()
	buildSellStation()
	buildShopStall()
	for _, layout in ipairs(AREA_LAYOUTS) do
		buildArea(layout)
	end
	buildWalls()

	-- Weiche Wolken ueber der Welt
	for index = 1, 8 do
		local x = -150 + index * 38
		local z = -70 + (index * 57) % 150
		local y = 52 + (index % 3) * 7
		createCloud(x, y, z, 1.1 + (index % 2) * 0.4)
	end

	return {
		areaObjects = areaObjects,
		sellPrompts = sellPrompts,
		shopPrompts = shopPrompts,
		castPrompts = castPrompts,
		gatePrompts = gatePrompts,
	}
end

function WorldBuilder.splash(position, radius, color)
	return splash(position, radius, color)
end

function WorldBuilder.spawnFishShow(species, origin)
	return spawnFishShow(species, origin)
end

function WorldBuilder.createCastLine(areaObj)
	return createCastLine(areaObj)
end

function WorldBuilder.dipBobber(line)
	return dipBobber(line)
end

function WorldBuilder.unlockFx(position, color)
	return unlockFx(position, color)
end

return WorldBuilder
