-- GameServer (Script in ServerScriptService)
-- Spiel-Logik: Angeln, Fische, Verkauf, Shop, Angelplaetze, Leaderstats und
-- Spielstaende. Die Welt selbst baut WorldBuilder.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local WorldBuilder = require(script.Parent:WaitForChild("WorldBuilder"))

-- ---------------------------------------------------------------------------
-- Einstellungen
-- ---------------------------------------------------------------------------

local DATASTORE_NAME = "FishingSimulator_v1"
local AUTOSAVE_INTERVAL = 120
local MAX_COINS = 2000000000

-- ---------------------------------------------------------------------------
-- Remotes (werden zur Laufzeit in ReplicatedStorage erstellt)
-- ---------------------------------------------------------------------------

local remotesFolder = Instance.new("Folder")
remotesFolder.Name = "Remotes"
remotesFolder.Parent = ReplicatedStorage

local function makeRemote(className, name)
	local remote = Instance.new(className)
	remote.Name = name
	remote.Parent = remotesFolder
	return remote
end

local eventsRemote = makeRemote("RemoteEvent", "Events")
local actionsRemote = makeRemote("RemoteEvent", "Actions")

-- ---------------------------------------------------------------------------
-- Laufzeit-Zustand
-- ---------------------------------------------------------------------------

local playerData = {} -- [Player] = Spielstand
local fishing = {} -- [Player] = { area, phase, token, line }
local areaObjects = {} -- [areaKey] = Welt-Referenzen
local sellPrompts = {} -- [ProximityPrompt] = true (nur fuer den Verkauf)
local shopPrompts = {} -- [ProximityPrompt] = true
local castPrompts = {} -- [ProximityPrompt] = areaKey
local gatePrompts = {} -- [ProximityPrompt] = areaKey

local castCounter = 0
local sellCooldown = {} -- [Player] = os.clock()
local buyCooldown = {} -- [Player] = os.clock()
local shopCooldown = {} -- [Player] = os.clock()

local dataStore = nil
local dataStoreOk = false

-- Vorwaertsdeklarationen: werden beim Weltaufbau in Prompt-Callbacks benutzt
-- und erst weiter unten gefuellt.
local startCast
local unlockArea
local sellAll
local buyUpgrade

-- ---------------------------------------------------------------------------
-- Spielstand (DataStore mit Fallback)
-- ---------------------------------------------------------------------------

local function defaultData()
	return {
		coins = 0,
		rodLevel = 0,
		bagLevel = 0,
		luckLevel = 0,
		areas = { pond = true, river = false, ocean = false, deep = false },
		fish = {},
		totalCaught = 0,
		totalSold = 0,
	}
end

local function countFish(data)
	local total = 0
	for _, count in pairs(data.fish) do
		total += count
	end
	return total
end

local function sanitizeData(raw)
	local data = defaultData()
	if type(raw) ~= "table" then
		return data
	end

	local function safeInt(value, maxValue)
		if type(value) ~= "number" or value ~= value then
			return 0
		end
		return math.clamp(math.floor(value), 0, maxValue or 1000000000)
	end

	data.coins = safeInt(raw.coins, MAX_COINS)
	data.rodLevel = math.clamp(safeInt(raw.rodLevel, 10), 0, GameConfig.Upgrades.rod.maxLevel)
	data.bagLevel = math.clamp(safeInt(raw.bagLevel, 10), 0, GameConfig.Upgrades.bag.maxLevel)
	data.luckLevel = math.clamp(safeInt(raw.luckLevel, 10), 0, GameConfig.Upgrades.luck.maxLevel)
	data.totalCaught = safeInt(raw.totalCaught, 1000000000)
	data.totalSold = safeInt(raw.totalSold, 1000000000)

	if type(raw.areas) == "table" then
		for areaKey in pairs(GameConfig.Areas) do
			data.areas[areaKey] = (areaKey == "pond") or raw.areas[areaKey] == true
		end
	end

	if type(raw.fish) == "table" then
		local total = 0
		local capacity = GameConfig.getCapacity(data.bagLevel)
		for speciesId, count in pairs(raw.fish) do
			local species = GameConfig.Species[speciesId]
			local amount = safeInt(count, 999)
			if type(speciesId) == "string" and species and amount > 0 and total < capacity then
				amount = math.min(amount, capacity - total)
				data.fish[speciesId] = (data.fish[speciesId] or 0) + amount
				total += amount
			end
		end
	end

	return data
end

local function initDataStore()
	local success, result = pcall(function()
		return DataStoreService:GetDataStore(DATASTORE_NAME)
	end)
	if success and result then
		dataStore = result
		dataStoreOk = true
	else
		dataStore = nil
		dataStoreOk = false
		warn("[AngelSimulator] DataStore nicht verfuegbar, nutze Sitzungsdaten: " .. tostring(result))
	end
end

local function loadData(player)
	local data = defaultData()
	if not dataStore then
		dataStoreOk = false
		return data
	end
	local success, result = pcall(function()
		return dataStore:GetAsync("Player_" .. player.UserId)
	end)
	if success then
		dataStoreOk = true
		data = sanitizeData(result)
	else
		dataStoreOk = false
		warn("[AngelSimulator] Laden fehlgeschlagen fuer " .. player.Name .. ": " .. tostring(result))
	end
	return data
end

local function saveData(player, data)
	if not dataStore then
		return false
	end
	local areasCopy = {}
	for areaKey, unlocked in pairs(data.areas) do
		areasCopy[areaKey] = unlocked == true
	end
	local fishCopy = {}
	for speciesId, count in pairs(data.fish) do
		fishCopy[speciesId] = count
	end
	local success, err = pcall(function()
		dataStore:SetAsync("Player_" .. player.UserId, {
			coins = data.coins,
			rodLevel = data.rodLevel,
			bagLevel = data.bagLevel,
			luckLevel = data.luckLevel,
			areas = areasCopy,
			fish = fishCopy,
			totalCaught = data.totalCaught,
			totalSold = data.totalSold,
		})
	end)
	if not success then
		dataStoreOk = false
		warn("[AngelSimulator] Speichern fehlgeschlagen fuer " .. player.Name .. ": " .. tostring(err))
	end
	return success
end

-- ---------------------------------------------------------------------------
-- Zustand, Leaderstats und Feedback
-- ---------------------------------------------------------------------------

local function sendEvent(player, payload)
	if player and player.Parent then
		eventsRemote:FireClient(player, payload)
	end
end

local function sendFeedback(player, payload)
	payload.type = "feedback"
	sendEvent(player, payload)
end

local function updateLeaderstats(player, data)
	local stats = player:FindFirstChild("leaderstats")
	if not stats then
		return
	end
	local coinsValue = stats:FindFirstChild("Coins")
	if coinsValue then
		coinsValue.Value = math.min(2147483647, data.coins)
	end
	local catchesValue = stats:FindFirstChild("Fänge")
	if catchesValue then
		catchesValue.Value = math.min(2147483647, data.totalCaught)
	end
end

local function buildState(player)
	local data = playerData[player]
	if not data then
		return nil
	end
	local levels = {
		rod = data.rodLevel,
		bag = data.bagLevel,
		luck = data.luckLevel,
	}
	local costs = {}
	for _, key in ipairs(GameConfig.UpgradeOrder) do
		costs[key] = GameConfig.getUpgradeCost(key, levels[key])
	end
	local areasCopy = {}
	for areaKey, unlocked in pairs(data.areas) do
		areasCopy[areaKey] = unlocked == true
	end
	local fishCopy = {}
	for speciesId, count in pairs(data.fish) do
		fishCopy[speciesId] = count
	end
	return {
		coins = data.coins,
		carried = countFish(data),
		capacity = GameConfig.getCapacity(data.bagLevel),
		levels = levels,
		costs = costs,
		areas = areasCopy,
		fish = fishCopy,
		totalCaught = data.totalCaught,
		dataStoreOk = dataStoreOk,
	}
end

local function sendState(player)
	local state = buildState(player)
	if state then
		sendEvent(player, { type = "state", state = state })
	end
end

-- ---------------------------------------------------------------------------
-- Angeln
-- ---------------------------------------------------------------------------

local function stopFishing(player)
	local state = fishing[player]
	if not state then
		return
	end
	fishing[player] = nil
	local line = state.line
	if line then
		if line.idleTween then
			line.idleTween:Cancel()
		end
		for _, instance in ipairs({ line.ball, line.top, line.anchor }) do
			if instance and instance.Parent then
				instance:Destroy()
			end
		end
	end
end

local function finishMiss(player)
	if not fishing[player] then
		return
	end
	stopFishing(player)
	sendEvent(player, { type = "miss" })
end

local function finishCatch(player, state)
	local data = playerData[player]
	local areaObj = areaObjects[state.area]
	if not data or not areaObj then
		stopFishing(player)
		return
	end
	if countFish(data) >= GameConfig.getCapacity(data.bagLevel) then
		stopFishing(player)
		sendFeedback(player, { kind = "full" })
		return
	end

	local luckBonus = GameConfig.getLuckBonus(data.rodLevel, data.luckLevel)
	local rarityIndex = GameConfig.rollRarity(state.area, luckBonus)
	local speciesId = GameConfig.Areas[state.area].fish[rarityIndex]
	local species = GameConfig.Species[speciesId]
	if not species then
		stopFishing(player)
		return
	end

	data.fish[speciesId] = (data.fish[speciesId] or 0) + 1
	data.totalCaught += 1
	updateLeaderstats(player, data)

	local basePosition = state.line and state.line.basePosition or areaObj.bobberPosition
	stopFishing(player)
	WorldBuilder.splash(basePosition, 5, Color3.fromRGB(170, 230, 255))
	WorldBuilder.spawnFishShow(species, basePosition + Vector3.new(0, 1.0, 0))

	sendEvent(player, {
		type = "catch",
		fishId = speciesId,
		name = species.name,
		rarity = rarityIndex,
		value = species.value,
		area = state.area,
		totalCaught = data.totalCaught,
	})
	sendState(player)
end

local function tryReel(player)
	local state = fishing[player]
	if not state or state.phase ~= "bite" then
		return
	end
	finishCatch(player, state)
end

function startCast(player, areaKey)
	local data = playerData[player]
	local areaObj = areaObjects[areaKey]
	if not data or not areaObj then
		return
	end
	if fishing[player] then
		return
	end
	if not data.areas[areaKey] then
		sendFeedback(player, { kind = "locked", area = areaKey })
		return
	end
	if countFish(data) >= GameConfig.getCapacity(data.bagLevel) then
		sendFeedback(player, { kind = "full" })
		return
	end

	castCounter += 1
	local token = castCounter
	local line = WorldBuilder.createCastLine(areaObj)
	local biteTime = GameConfig.getBiteTime(data.rodLevel)
	fishing[player] = {
		area = areaKey,
		phase = "wait",
		token = token,
		line = line,
	}

	WorldBuilder.splash(line.basePosition, 2.6, Color3.fromRGB(200, 235, 255))
	sendEvent(player, { type = "cast", area = areaKey, biteTime = biteTime })

	task.delay(biteTime, function()
		local state = fishing[player]
		if not state or state.token ~= token or state.phase ~= "wait" then
			return
		end
		state.phase = "bite"
		WorldBuilder.dipBobber(state.line)
		WorldBuilder.splash(state.line.basePosition, 3.8, Color3.fromRGB(230, 245, 255))
		sendEvent(player, { type = "bite", area = areaKey, window = GameConfig.ClientReactionWindow })

		task.delay(GameConfig.ReactionWindow, function()
			local current = fishing[player]
			if current and current.token == token and current.phase == "bite" then
				finishMiss(player)
			end
		end)
	end)
end

-- ---------------------------------------------------------------------------
-- Verkaufen, Upgrades, Angelplaetze
-- ---------------------------------------------------------------------------

function sellAll(player)
	local data = playerData[player]
	if not data then
		return
	end
	local now = os.clock()
	if sellCooldown[player] and now - sellCooldown[player] < 0.35 then
		return
	end
	sellCooldown[player] = now

	local count = 0
	local total = 0
	for speciesId, amount in pairs(data.fish) do
		local species = GameConfig.Species[speciesId]
		if species then
			count += amount
			total += species.value * amount
		end
	end

	if count <= 0 then
		sendFeedback(player, { kind = "empty" })
		return
	end

	data.fish = {}
	data.coins = math.min(MAX_COINS, data.coins + total)
	data.totalSold += count
	updateLeaderstats(player, data)

	sendEvent(player, { type = "sold", count = count, total = total })
	sendState(player)
end

function buyUpgrade(player, upgradeKey)
	local data = playerData[player]
	if not data or type(upgradeKey) ~= "string" then
		return
	end
	local upgrade = GameConfig.Upgrades[upgradeKey]
	if not upgrade then
		return
	end
	local now = os.clock()
	if buyCooldown[player] and now - buyCooldown[player] < 0.15 then
		return
	end
	buyCooldown[player] = now

	local level = data[upgradeKey .. "Level"]
	local cost = GameConfig.getUpgradeCost(upgradeKey, level)
	if cost == nil then
		sendFeedback(player, { kind = "max", upgrade = upgradeKey })
		return
	end
	if data.coins < cost then
		sendFeedback(player, { kind = "denied", upgrade = upgradeKey, cost = cost })
		return
	end

	data.coins -= cost
	data[upgradeKey .. "Level"] = level + 1
	sendFeedback(player, {
		kind = "upgrade",
		upgrade = upgradeKey,
		level = level + 1,
		cost = cost,
	})
	sendState(player)
end

function unlockArea(player, areaKey)
	local data = playerData[player]
	local areaObj = areaObjects[areaKey]
	local conf = GameConfig.Areas[areaKey]
	if not data or not areaObj or not conf then
		return
	end
	if data.areas[areaKey] then
		sendFeedback(player, { kind = "already", area = areaKey })
		return
	end
	local cost = conf.unlockCost
	if data.coins < cost then
		sendFeedback(player, { kind = "denied", area = areaKey, cost = cost })
		return
	end

	data.coins -= cost
	data.areas[areaKey] = true

	if areaObj.gatePrompt then
		areaObj.gatePrompt:Destroy()
		areaObj.gatePrompt = nil
	end
	if areaObj.gate and areaObj.gate.Parent then
		areaObj.gate:Destroy()
	end
	areaObj.gate = nil
	for _, post in ipairs(areaObj.gatePosts) do
		if post.Parent then
			post:Destroy()
		end
	end
	areaObj.gatePosts = {}
	if areaObj.signStatus and areaObj.signStatus.Parent then
		areaObj.signStatus.Text = "Offen · Viel Glück!"
		areaObj.signStatus.TextColor3 = Color3.fromRGB(150, 255, 180)
	end

	WorldBuilder.unlockFx(areaObj.gatePosition, areaObj.accent)
	updateLeaderstats(player, data)
	sendFeedback(player, { kind = "unlock", area = areaKey, name = conf.name })
	sendState(player)
end

-- ---------------------------------------------------------------------------
-- Spieler-Ereignisse
-- ---------------------------------------------------------------------------

local function onCharacterAdded(player)
	stopFishing(player)
	local character = player.Character
	if not character then
		return
	end
	local humanoid = character:WaitForChild("Humanoid", 8)
	if humanoid then
		humanoid.WalkSpeed = 18
		humanoid.BreakJointsOnDeath = false
	end
	task.delay(0.6, function()
		sendState(player)
	end)
end

local function onPlayerAdded(player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	stats.Parent = player

	local coinsValue = Instance.new("IntValue")
	coinsValue.Name = "Coins"
	coinsValue.Value = 0
	coinsValue.Parent = stats

	local catchesValue = Instance.new("IntValue")
	catchesValue.Name = "Fänge"
	catchesValue.Value = 0
	catchesValue.Parent = stats

	local data = loadData(player)
	playerData[player] = data
	updateLeaderstats(player, data)

	player.CharacterAdded:Connect(function()
		onCharacterAdded(player)
	end)
	if player.Character then
		task.spawn(onCharacterAdded, player)
	end

	task.delay(0.8, function()
		sendState(player)
	end)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	local data = playerData[player]
	if data then
		saveData(player, data)
	end
	stopFishing(player)
	playerData[player] = nil
	sellCooldown[player] = nil
	buyCooldown[player] = nil
	shopCooldown[player] = nil
end)

actionsRemote.OnServerEvent:Connect(function(player, payload)
	if type(payload) ~= "table" then
		return
	end
	local kind = payload.type
	if kind == "hello" then
		sendState(player)
	elseif kind == "reel" then
		tryReel(player)
	elseif kind == "buy" then
		buyUpgrade(player, payload.id)
	elseif kind == "unlock" then
		unlockArea(player, payload.area)
	end
end)

-- ---------------------------------------------------------------------------
-- Start: Welt bauen (WorldBuilder), Prompt-Callbacks verbinden, DataStore, Autosave
-- ---------------------------------------------------------------------------

local world = WorldBuilder.build()
areaObjects = world.areaObjects
sellPrompts = world.sellPrompts
shopPrompts = world.shopPrompts
castPrompts = world.castPrompts
gatePrompts = world.gatePrompts

for prompt in pairs(sellPrompts) do
	prompt.Triggered:Connect(function(player)
		sellAll(player)
	end)
end

for prompt in pairs(shopPrompts) do
	prompt.Triggered:Connect(function(player)
		local now = os.clock()
		if shopCooldown[player] and now - shopCooldown[player] < 0.4 then
			return
		end
		shopCooldown[player] = now
		sendEvent(player, { type = "shop" })
	end)
end

for prompt, areaKey in pairs(castPrompts) do
	prompt.Triggered:Connect(function(player)
		startCast(player, areaKey)
	end)
end

for prompt, areaKey in pairs(gatePrompts) do
	prompt.Triggered:Connect(function(player)
		unlockArea(player, areaKey)
	end)
end

initDataStore()

task.spawn(function()
	while true do
		task.wait(AUTOSAVE_INTERVAL)
		for player, data in pairs(playerData) do
			if player.Parent then
				saveData(player, data)
			end
		end
	end
end)

game:BindToClose(function()
	for player, data in pairs(playerData) do
		if player.Parent then
			saveData(player, data)
		end
	end
	if #Players:GetPlayers() > 0 then
		task.wait(1)
	end
end)
