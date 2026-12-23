-- GameClient (LocalScript in StarterPlayer/StarterPlayerScripts)
-- Baut die GUI im Glas-Look (Coins, Tasche, Shop, Angelplaetze, Reaktions-Minigame,
-- Fang-Popups) und spielt Soundeffekte.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local eventsRemote = remotes:WaitForChild("Events")
local actionsRemote = remotes:WaitForChild("Actions")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Wird unten gefuellt; hier vorwaerts deklariert, damit Klick-Handler ihn lesen koennen.
local currentState = nil

-- ---------------------------------------------------------------------------
-- Farben, Schriften, Sounds
-- ---------------------------------------------------------------------------

local COLOR_GLASS = Color3.fromRGB(14, 22, 38)
local COLOR_ROW = Color3.fromRGB(28, 42, 66)
local COLOR_ACCENT = Color3.fromRGB(85, 205, 255)
local COLOR_GOLD = Color3.fromRGB(255, 205, 80)
local COLOR_TEXT = Color3.fromRGB(255, 255, 255)
local COLOR_SOFT = Color3.fromRGB(185, 205, 230)
local COLOR_OK = Color3.fromRGB(44, 160, 95)
local COLOR_OPEN = Color3.fromRGB(40, 130, 95)
local COLOR_LOCKED = Color3.fromRGB(70, 86, 112)
local COLOR_MAX = Color3.fromRGB(195, 140, 35)
local COLOR_EDGE = Color3.fromRGB(150, 205, 255)

local FONT_BLACK = Enum.Font.GothamBlack
local FONT_BOLD = Enum.Font.GothamBold
local FONT_MEDIUM = Enum.Font.GothamMedium

-- Eingebaute Roblox-Sounds (rbxasset), damit keine eigenen Audio-Assets noetig sind.
local SOUND_IDS = {
	cast = "rbxasset://sounds/impact_generic.mp3",
	bite = "rbxasset://sounds/electronicpingshort.wav",
	catch = "rbxasset://sounds/action_fetch.mp3",
	sell = "rbxasset://sounds/action_fetch.mp3",
	upgrade = "rbxasset://sounds/switch3.wav",
	denied = "rbxasset://sounds/impact_generic.mp3",
	click = "rbxasset://sounds/clickfast.wav",
}

local function playSound(name, volume, speed)
	local soundId = SOUND_IDS[name]
	if not soundId then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = soundId
	sound.Volume = volume or 0.5
	sound.PlaybackSpeed = speed or 1
	sound.Parent = SoundService
	SoundService:PlayLocalSound(sound)
	task.delay(5, function()
		if sound.Parent then
			sound:Destroy()
		end
	end)
end

-- ---------------------------------------------------------------------------
-- GUI-Hilfsfunktionen
-- ---------------------------------------------------------------------------

local function new(className, props, parent)
	local instance = Instance.new(className)
	for key, value in pairs(props) do
		instance[key] = value
	end
	instance.Parent = parent
	return instance
end

local function addCorner(parent, radius)
	return new("UICorner", { CornerRadius = UDim.new(0, radius or 14) }, parent)
end

local function addStroke(parent, color, thickness, transparency)
	return new("UIStroke", {
		Color = color or COLOR_EDGE,
		Thickness = thickness or 1.5,
		Transparency = transparency or 0.3,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, parent)
end

local function glassFrame(props, parent, radius, strokeColor, strokeTransparency)
	props.BackgroundColor3 = props.BackgroundColor3 or COLOR_GLASS
	props.BackgroundTransparency = props.BackgroundTransparency or 0.2
	props.BorderSizePixel = 0
	local frame = new("Frame", props, parent)
	addCorner(frame, radius or 18)
	addStroke(frame, strokeColor or COLOR_EDGE, 1.8, strokeTransparency or 0.3)
	return frame
end

local function addLabel(props, parent)
	props.BackgroundTransparency = 1
	props.TextColor3 = props.TextColor3 or COLOR_TEXT
	props.Font = props.Font or FONT_BOLD
	props.Text = props.Text or ""
	props.TextScaled = props.TextScaled == nil and true or props.TextScaled
	props.TextWrapped = props.TextWrapped == true
	return new("TextLabel", props, parent)
end

local function setZIndex(instance, zIndex)
	instance.ZIndex = zIndex
	for _, descendant in ipairs(instance:GetDescendants()) do
		if descendant:IsA("GuiObject") then
			descendant.ZIndex = zIndex
		end
	end
end

local function makeGlassButton(props, parent)
	local radius = props.CornerRadius or 12
	props.CornerRadius = nil
	props.BackgroundColor3 = props.BackgroundColor3 or COLOR_OK
	props.BorderSizePixel = 0
	props.AutoButtonColor = true
	props.Text = props.Text or ""
	props.TextColor3 = props.TextColor3 or COLOR_TEXT
	props.Font = props.Font or FONT_BLACK
	props.TextScaled = true
	local button = new("TextButton", props, parent)
	addCorner(button, radius)
	addStroke(button, COLOR_TEXT, 1.4, 0.7)
	return button
end

-- ---------------------------------------------------------------------------
-- ScreenGui und HUD
-- ---------------------------------------------------------------------------

local screenGui = new("ScreenGui", {
	Name = "FishingSimulatorGui",
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, playerGui)

-- Statuspanel oben links: Coins, Tasche, Fänge
local statusPanel = glassFrame({
	Name = "StatusPanel",
	Position = UDim2.fromOffset(16, 16),
	Size = UDim2.fromOffset(328, 108),
}, screenGui, 20, COLOR_ACCENT, 0.25)

local coinDot = new("Frame", {
	Name = "CoinDot",
	Position = UDim2.fromOffset(16, 12),
	Size = UDim2.fromOffset(30, 30),
	BackgroundColor3 = COLOR_GOLD,
	BorderSizePixel = 0,
}, statusPanel)
addCorner(coinDot, 999)
addLabel({
	Name = "CoinLetter",
	Position = UDim2.fromScale(0, 0),
	Size = UDim2.fromScale(1, 1),
	Text = "C",
	Font = FONT_BLACK,
	TextColor3 = Color3.fromRGB(70, 45, 0),
}, coinDot)

local coinsLabel = addLabel({
	Name = "CoinsLabel",
	Position = UDim2.fromOffset(56, 6),
	Size = UDim2.new(1, -72, 0, 42),
	Text = "0 Coins",
	Font = FONT_BLACK,
	TextColor3 = COLOR_GOLD,
	TextXAlignment = Enum.TextXAlignment.Left,
}, statusPanel)

local bagLabel = addLabel({
	Name = "BagLabel",
	Position = UDim2.fromOffset(18, 52),
	Size = UDim2.new(1, -36, 0, 22),
	Text = "Tasche: 0 / 8   ·   Fänge: 0",
	Font = FONT_BOLD,
	TextColor3 = COLOR_TEXT,
	TextXAlignment = Enum.TextXAlignment.Left,
}, statusPanel)

local bagBarBg = new("Frame", {
	Name = "BagBarBg",
	Position = UDim2.fromOffset(18, 82),
	Size = UDim2.new(1, -36, 0, 12),
	BackgroundColor3 = Color3.fromRGB(42, 58, 86),
	BackgroundTransparency = 0.1,
	BorderSizePixel = 0,
}, statusPanel)
addCorner(bagBarBg, 7)

local bagFill = new("Frame", {
	Name = "BagFill",
	Position = UDim2.fromScale(0, 0),
	Size = UDim2.fromScale(0, 1),
	BackgroundColor3 = COLOR_ACCENT,
	BorderSizePixel = 0,
}, bagBarBg)
addCorner(bagFill, 7)

local saveLabel = addLabel({
	Name = "SaveLabel",
	Position = UDim2.fromOffset(20, 130),
	Size = UDim2.fromOffset(460, 20),
	Text = "",
	Font = FONT_MEDIUM,
	TextColor3 = COLOR_SOFT,
	TextScaled = false,
	TextSize = 13,
	TextXAlignment = Enum.TextXAlignment.Left,
}, screenGui)

-- Legende oben rechts: Seltenheiten
local legendPanel = glassFrame({
	Name = "LegendPanel",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -16, 0, 16),
	Size = UDim2.fromOffset(196, 178),
	BackgroundTransparency = 0.26,
}, screenGui, 18, COLOR_EDGE, 0.4)

addLabel({
	Name = "LegendTitle",
	Position = UDim2.fromOffset(16, 10),
	Size = UDim2.new(1, -32, 0, 22),
	Text = "SELTENHEITEN",
	Font = FONT_BLACK,
	TextColor3 = COLOR_ACCENT,
	TextXAlignment = Enum.TextXAlignment.Left,
}, legendPanel)

for index, rarityKey in ipairs(GameConfig.RarityOrder) do
	local rarity = GameConfig.Rarities[rarityKey]
	local rowY = 38 + (index - 1) * 26
	local dot = new("Frame", {
		Name = "Dot_" .. rarityKey,
		Position = UDim2.fromOffset(16, rowY + 5),
		Size = UDim2.fromOffset(14, 14),
		BackgroundColor3 = rarity.color,
		BorderSizePixel = 0,
	}, legendPanel)
	addCorner(dot, 999)
	addLabel({
		Name = "Name_" .. rarityKey,
		Position = UDim2.fromOffset(38, rowY),
		Size = UDim2.new(1, -52, 0, 24),
		Text = rarity.name,
		Font = FONT_BOLD,
		TextColor3 = rarity.color,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, legendPanel)
end

-- Shop-Knopf unten links
local shopButton = makeGlassButton({
	Name = "ShopButton",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 16, 1, -16),
	Size = UDim2.fromOffset(176, 52),
	BackgroundColor3 = Color3.fromRGB(30, 120, 200),
	Text = "SHOP  [B]",
	CornerRadius = 16,
}, screenGui)

-- Angel-Status unten mittig
local statusBar = glassFrame({
	Name = "FishingStatus",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -22),
	Size = UDim2.fromOffset(470, 52),
	BackgroundTransparency = 0.16,
	Visible = false,
}, screenGui, 16, COLOR_ACCENT, 0.2)

local statusLabel = addLabel({
	Name = "StatusText",
	Position = UDim2.fromScale(0, 0),
	Size = UDim2.fromScale(1, 1),
	Text = "",
	Font = FONT_BOLD,
	TextColor3 = COLOR_TEXT,
}, statusBar)

-- ---------------------------------------------------------------------------
-- Shop-Panel (Upgrades + Angelplaetze)
-- ---------------------------------------------------------------------------

local SHOP_WIDTH = 480
local SHOP_HEIGHT = 632

local shopPanel = glassFrame({
	Name = "ShopPanel",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(SHOP_WIDTH, SHOP_HEIGHT),
	BackgroundTransparency = 0.08,
	Visible = false,
}, screenGui, 24, COLOR_ACCENT, 0.1)

addLabel({
	Name = "ShopTitle",
	Position = UDim2.fromOffset(26, 16),
	Size = UDim2.fromOffset(200, 40),
	Text = "SHOP",
	Font = FONT_BLACK,
	TextColor3 = COLOR_ACCENT,
	TextXAlignment = Enum.TextXAlignment.Left,
}, shopPanel)

local shopCoinsLabel = addLabel({
	Name = "ShopCoins",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -74, 0, 18),
	Size = UDim2.fromOffset(210, 36),
	Text = "0 Coins",
	Font = FONT_BLACK,
	TextColor3 = COLOR_GOLD,
	TextXAlignment = Enum.TextXAlignment.Right,
}, shopPanel)

local shopCloseButton = makeGlassButton({
	Name = "CloseButton",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -16, 0, 14),
	Size = UDim2.fromOffset(44, 44),
	BackgroundColor3 = Color3.fromRGB(70, 86, 112),
	Text = "X",
	CornerRadius = 13,
}, shopPanel)

addLabel({
	Name = "UpgradeSection",
	Position = UDim2.fromOffset(26, 74),
	Size = UDim2.new(1, -52, 0, 22),
	Text = "UPGRADES",
	Font = FONT_BLACK,
	TextColor3 = COLOR_SOFT,
	TextXAlignment = Enum.TextXAlignment.Left,
}, shopPanel)

local upgradeRows = {}

for index, key in ipairs(GameConfig.UpgradeOrder) do
	local upgrade = GameConfig.Upgrades[key]
	local row = glassFrame({
		Name = "UpgradeRow_" .. key,
		Position = UDim2.fromOffset(20, 102 + (index - 1) * 88),
		Size = UDim2.new(1, -40, 0, 80),
		BackgroundColor3 = COLOR_ROW,
		BackgroundTransparency = 0.12,
	}, shopPanel, 14, COLOR_EDGE, 0.62)

	local nameLabel = addLabel({
		Name = "Name",
		Position = UDim2.fromOffset(14, 8),
		Size = UDim2.new(1, -176, 0, 26),
		Text = upgrade.name,
		Font = FONT_BOLD,
		TextColor3 = COLOR_TEXT,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, row)

	local infoLabel = addLabel({
		Name = "Info",
		Position = UDim2.fromOffset(14, 40),
		Size = UDim2.new(1, -176, 0, 24),
		Text = "Stufe 0/" .. upgrade.maxLevel,
		Font = FONT_MEDIUM,
		TextColor3 = COLOR_SOFT,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, row)

	local button = makeGlassButton({
		Name = "BuyButton",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(146, 50),
		Text = "",
		CornerRadius = 12,
	}, row)

	button.MouseButton1Click:Connect(function()
		actionsRemote:FireServer({ type = "buy", id = key })
		playSound("click", 0.3, 1.15)
	end)

	upgradeRows[key] = {
		button = button,
		infoLabel = infoLabel,
		nameLabel = nameLabel,
	}
end

addLabel({
	Name = "AreaSection",
	Position = UDim2.fromOffset(26, 378),
	Size = UDim2.new(1, -52, 0, 22),
	Text = "ANGELPLÄTZE",
	Font = FONT_BLACK,
	TextColor3 = COLOR_SOFT,
	TextXAlignment = Enum.TextXAlignment.Left,
}, shopPanel)

local areaRows = {}
local areaRowIndex = 0

for _, areaKey in ipairs(GameConfig.AreaOrder) do
	local conf = GameConfig.Areas[areaKey]
	if conf.unlockCost > 0 then
		areaRowIndex += 1
		local row = glassFrame({
			Name = "AreaRow_" .. areaKey,
			Position = UDim2.fromOffset(20, 406 + (areaRowIndex - 1) * 68),
			Size = UDim2.new(1, -40, 0, 60),
			BackgroundColor3 = COLOR_ROW,
			BackgroundTransparency = 0.12,
		}, shopPanel, 14, COLOR_EDGE, 0.62)

		local nameLabel = addLabel({
			Name = "Name",
			Position = UDim2.fromOffset(14, 6),
			Size = UDim2.new(1, -180, 0, 24),
			Text = conf.name,
			Font = FONT_BOLD,
			TextColor3 = COLOR_TEXT,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, row)

		local taglineLabel = addLabel({
			Name = "Tagline",
			Position = UDim2.fromOffset(14, 32),
			Size = UDim2.new(1, -180, 0, 20),
			Text = conf.tagline,
			Font = FONT_MEDIUM,
			TextColor3 = COLOR_SOFT,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, row)

		local button = makeGlassButton({
			Name = "UnlockButton",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -12, 0.5, 0),
			Size = UDim2.fromOffset(146, 42),
			Text = "",
			CornerRadius = 11,
		}, row)

		button.MouseButton1Click:Connect(function()
			if currentState and currentState.areas and currentState.areas[areaKey] then
				return
			end
			actionsRemote:FireServer({ type = "unlock", area = areaKey })
			playSound("click", 0.3, 1.15)
		end)

		areaRows[areaKey] = {
			button = button,
			nameLabel = nameLabel,
			taglineLabel = taglineLabel,
		}
	end
end

setZIndex(shopPanel, 3)

-- ---------------------------------------------------------------------------
-- Reaktions-Minigame
-- ---------------------------------------------------------------------------

local minigameFrame = glassFrame({
	Name = "Minigame",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.44),
	Size = UDim2.fromOffset(440, 196),
	BackgroundTransparency = 0.08,
	Visible = false,
}, screenGui, 22, COLOR_GOLD, 0.05)

addLabel({
	Name = "BiteTitle",
	Position = UDim2.fromOffset(0, 10),
	Size = UDim2.new(1, 0, 0, 48),
	Text = "BISS!",
	Font = FONT_BLACK,
	TextColor3 = COLOR_GOLD,
}, minigameFrame)

addLabel({
	Name = "BiteHint",
	Position = UDim2.fromOffset(0, 60),
	Size = UDim2.new(1, 0, 0, 24),
	Text = "Klick schnell! (E, Leertaste oder der Knopf)",
	Font = FONT_BOLD,
	TextColor3 = COLOR_TEXT,
}, minigameFrame)

local miniBarBg = new("Frame", {
	Name = "BarBackground",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 92),
	Size = UDim2.fromOffset(380, 14),
	BackgroundColor3 = Color3.fromRGB(42, 58, 86),
	BorderSizePixel = 0,
}, minigameFrame)
addCorner(miniBarBg, 8)

local miniBarFill = new("Frame", {
	Name = "BarFill",
	Position = UDim2.fromScale(0, 0),
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = COLOR_GOLD,
	BorderSizePixel = 0,
}, miniBarBg)
addCorner(miniBarFill, 8)

local reelButton = makeGlassButton({
	Name = "ReelButton",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 120),
	Size = UDim2.fromOffset(340, 56),
	BackgroundColor3 = Color3.fromRGB(255, 170, 50),
	Text = "JETZT KLICKEN!",
	TextColor3 = Color3.fromRGB(45, 28, 5),
	CornerRadius = 15,
}, minigameFrame)
addStroke(reelButton, COLOR_TEXT, 2, 0.3)

setZIndex(minigameFrame, 4)

-- ---------------------------------------------------------------------------
-- Fang- und Verkaufs-Popup (Karten-Warteschlange)
-- ---------------------------------------------------------------------------

local catchCard = glassFrame({
	Name = "CatchCard",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.28),
	Size = UDim2.fromOffset(440, 150),
	BackgroundTransparency = 0.14,
	Visible = false,
}, screenGui, 22, COLOR_GOLD, 0.05)

local catchStroke = catchCard:FindFirstChildOfClass("UIStroke")

local cardCaption = addLabel({
	Name = "Caption",
	Position = UDim2.fromOffset(0, 12),
	Size = UDim2.new(1, 0, 0, 22),
	Text = "NEUER FANG!",
	Font = FONT_BOLD,
	TextColor3 = COLOR_GOLD,
}, catchCard)

local cardName = addLabel({
	Name = "FishName",
	Position = UDim2.fromOffset(20, 36),
	Size = UDim2.new(1, -40, 0, 54),
	Text = "",
	Font = FONT_BLACK,
	TextColor3 = COLOR_TEXT,
}, catchCard)

local cardDetail = addLabel({
	Name = "Detail",
	Position = UDim2.fromOffset(0, 98),
	Size = UDim2.new(1, 0, 0, 26),
	Text = "",
	Font = FONT_BOLD,
	TextColor3 = COLOR_GOLD,
}, catchCard)

setZIndex(catchCard, 5)

local cardQueue = {}
local cardBusy = false

local function processNextCard()
	if #cardQueue == 0 then
		cardBusy = false
		catchCard.Visible = false
		return
	end
	cardBusy = true
	local card = table.remove(cardQueue, 1)

	if card.kind == "catch" then
		local rarity = GameConfig.getRarity(card.rarity)
		local color = rarity and rarity.color or COLOR_TEXT
		local rarityName = rarity and rarity.name or "Fisch"
		catchStroke.Color = color
		cardCaption.Text = "NEUER FANG!"
		cardCaption.TextColor3 = color
		cardName.Text = card.name or "Fisch"
		cardName.TextColor3 = COLOR_TEXT
		cardDetail.Text = rarityName .. "  ·  +" .. GameConfig.formatNumber(card.value or 0) .. " Coins Wert"
		cardDetail.TextColor3 = color
	elseif card.kind == "sold" then
		catchStroke.Color = COLOR_GOLD
		cardCaption.Text = "VERKAUFT!"
		cardCaption.TextColor3 = COLOR_GOLD
		cardName.Text = "+" .. GameConfig.formatNumber(card.total or 0) .. " Coins"
		cardName.TextColor3 = COLOR_GOLD
		cardDetail.Text = tostring(card.count or 0) .. " Fische verkauft"
		cardDetail.TextColor3 = COLOR_TEXT
	end

	catchCard.Visible = true
	catchCard.Size = UDim2.fromOffset(370, 130)
	catchCard.Position = UDim2.fromScale(0.5, 0.33)
	TweenService:Create(catchCard, TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Size = UDim2.fromOffset(440, 150),
		Position = UDim2.fromScale(0.5, 0.28),
	}):Play()

	task.delay(1.75, function()
		if cardBusy then
			catchCard.Visible = false
			processNextCard()
		end
	end)
end

local function pushCard(card)
	table.insert(cardQueue, card)
	if not cardBusy then
		processNextCard()
	end
end

-- Toast oben mittig (Hinweise, Fehler, Erfolge)
local toastFrame = glassFrame({
	Name = "Toast",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 92),
	Size = UDim2.fromOffset(560, 46),
	BackgroundTransparency = 0.12,
	Visible = false,
}, screenGui, 16, COLOR_GOLD, 0.2)

local toastLabel = addLabel({
	Name = "ToastText",
	Position = UDim2.new(0, 14, 0, 0),
	Size = UDim2.new(1, -28, 1, 0),
	Text = "",
	Font = FONT_BOLD,
	TextColor3 = COLOR_TEXT,
}, toastFrame)
setZIndex(toastFrame, 6)

local toastToken = 0
local toastTween = nil

local function showToast(text, color, duration)
	toastToken += 1
	local token = toastToken
	toastLabel.Text = text
	toastLabel.TextColor3 = color or COLOR_TEXT
	toastFrame.Size = UDim2.fromOffset(560, 46)
	toastFrame.Position = UDim2.new(0.5, 0, 0, 80)
	toastFrame.Visible = true
	if toastTween then
		toastTween:Cancel()
	end
	toastTween = TweenService:Create(toastFrame, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = UDim2.new(0.5, 0, 0, 92),
	})
	toastTween:Play()
	task.delay(duration or 2.2, function()
		if token == toastToken and toastFrame.Visible then
			toastFrame.Visible = false
		end
	end)
end

-- ---------------------------------------------------------------------------
-- Zustand verwalten
-- ---------------------------------------------------------------------------

currentState = nil
local shopOpen = false

local function updateState(state)
	if type(state) ~= "table" then
		return
	end
	currentState = state

	coinsLabel.Text = GameConfig.formatNumber(state.coins or 0) .. " Coins"
	shopCoinsLabel.Text = GameConfig.formatNumber(state.coins or 0) .. " Coins"
	bagLabel.Text = "Tasche: "
		.. tostring(state.carried or 0)
		.. " / "
		.. tostring(state.capacity or 0)
		.. "   ·   Fänge: "
		.. GameConfig.formatNumber(state.totalCaught or 0)

	local capacity = math.max(1, state.capacity or 1)
	local fraction = math.clamp((state.carried or 0) / capacity, 0, 1)
	bagFill.Size = UDim2.fromScale(fraction, 1)
	if (state.carried or 0) >= capacity then
		bagFill.BackgroundColor3 = Color3.fromRGB(255, 130, 110)
	else
		bagFill.BackgroundColor3 = COLOR_ACCENT
	end

	if state.dataStoreOk then
		saveLabel.Text = "Fortschritt wird automatisch gespeichert"
		saveLabel.TextColor3 = Color3.fromRGB(150, 235, 180)
	else
		saveLabel.Text = "Speichern nicht verfügbar – Fortschritt gilt nur für diese Sitzung"
		saveLabel.TextColor3 = Color3.fromRGB(255, 190, 120)
	end

	local coins = state.coins or 0
	local levels = state.levels or {}
	local costs = state.costs or {}

	for _, key in ipairs(GameConfig.UpgradeOrder) do
		local row = upgradeRows[key]
		if row then
			local upgrade = GameConfig.Upgrades[key]
			local level = levels[key] or 0
			local cost = costs[key]
			local effectText
			if key == "rod" then
				effectText = "Biss in " .. string.format("%.1f", GameConfig.getBiteTime(level)) .. " s"
			elseif key == "bag" then
				effectText = GameConfig.getCapacity(level) .. " Plätze"
			else
				effectText = "+" .. math.floor(GameConfig.getLuckBonus(0, level) * 100 + 0.5) .. " % Glück"
			end
			row.infoLabel.Text = "Stufe " .. level .. "/" .. upgrade.maxLevel .. " · " .. effectText
			if cost == nil then
				row.button.Text = "MAX"
				row.button.BackgroundColor3 = COLOR_MAX
				row.button.TextColor3 = COLOR_TEXT
			else
				row.button.Text = GameConfig.formatNumber(cost) .. " Coins"
				if coins >= cost then
					row.button.BackgroundColor3 = COLOR_OK
					row.button.TextColor3 = COLOR_TEXT
				else
					row.button.BackgroundColor3 = COLOR_LOCKED
					row.button.TextColor3 = COLOR_SOFT
				end
			end
		end
	end

	local areas = state.areas or {}
	for _, areaKey in ipairs(GameConfig.AreaOrder) do
		local row = areaRows[areaKey]
		if row then
			local conf = GameConfig.Areas[areaKey]
			if areas[areaKey] then
				row.button.Text = "OFFEN"
				row.button.BackgroundColor3 = COLOR_OPEN
				row.button.TextColor3 = Color3.fromRGB(220, 255, 235)
			else
				local cost = conf.unlockCost
				row.button.Text = GameConfig.formatNumber(cost) .. " Coins"
				if coins >= cost then
					row.button.BackgroundColor3 = COLOR_GOLD
					row.button.TextColor3 = Color3.fromRGB(45, 30, 5)
				else
					row.button.BackgroundColor3 = COLOR_LOCKED
					row.button.TextColor3 = COLOR_SOFT
				end
			end
		end
	end
end

local function setShopOpen(open)
	shopOpen = open
	shopPanel.Visible = open
	if open and currentState then
		updateState(currentState)
	end
end

-- ---------------------------------------------------------------------------
-- Angeln: Status, Minigame, Klick
-- ---------------------------------------------------------------------------

local accepting = false
local minigameToken = 0
local miniBarTween = nil

local function hideMinigame()
	accepting = false
	minigameToken += 1
	if miniBarTween then
		miniBarTween:Cancel()
		miniBarTween = nil
	end
	minigameFrame.Visible = false
end

local function reelClicked()
	if not accepting then
		return
	end
	accepting = false
	hideMinigame()
	actionsRemote:FireServer({ type = "reel" })
	playSound("click", 0.35, 1.4)
end

reelButton.MouseButton1Click:Connect(reelClicked)

local function onCast(payload)
	hideMinigame()
	statusLabel.Text = "Angel ausgeworfen – warte auf einen Biss …"
	statusBar.Visible = true
	playSound("cast", 0.4, 0.7)
end

local function onBite(payload)
	statusLabel.Text = "BISS! Klick schnell!"
	statusBar.Visible = true
	minigameToken += 1
	local token = minigameToken
	accepting = true
	minigameFrame.Visible = true
	miniBarFill.Size = UDim2.fromScale(1, 1)
	if miniBarTween then
		miniBarTween:Cancel()
	end
	local window = payload.window or GameConfig.ClientReactionWindow
	miniBarTween = TweenService:Create(miniBarFill, TweenInfo.new(window, Enum.EasingStyle.Linear), {
		Size = UDim2.fromScale(0, 1),
	})
	miniBarTween:Play()
	playSound("bite", 0.55, 1.45)
	task.delay(window + 0.05, function()
		if token == minigameToken and accepting then
			accepting = false
			minigameFrame.Visible = false
		end
	end)
end

local function onCatch(payload)
	hideMinigame()
	statusBar.Visible = false
	pushCard({
		kind = "catch",
		name = payload.name,
		rarity = payload.rarity,
		value = payload.value,
	})
	playSound("catch", 0.6, 1.05)
	task.delay(0.1, function()
		playSound("bite", 0.35, 1.7)
	end)
end

local function onMiss()
	hideMinigame()
	statusBar.Visible = false
	showToast("Entwischt! Der Fisch war schneller. Versuch es nochmal!", Color3.fromRGB(255, 190, 120))
	playSound("denied", 0.35, 1.1)
end

local function onSold(payload)
	pushCard({
		kind = "sold",
		count = payload.count or 0,
		total = payload.total or 0,
	})
	playSound("sell", 0.6, 1)
	task.delay(0.12, function()
		playSound("click", 0.35, 1.5)
	end)
end

local function onFeedback(payload)
	local kind = payload.kind
	if kind == "upgrade" then
		local upgrade = GameConfig.Upgrades[payload.upgrade]
		local upgradeName = upgrade and upgrade.name or "Upgrade"
		showToast(upgradeName .. " ist jetzt Stufe " .. tostring(payload.level) .. "!", Color3.fromRGB(150, 255, 180))
		playSound("upgrade", 0.6, 1.15)
	elseif kind == "unlock" then
		showToast(
			(payload.name or "Angelplatz") .. " ist jetzt offen! Viel Spaß beim Angeln!",
			Color3.fromRGB(150, 255, 180)
		)
		playSound("upgrade", 0.65, 1.05)
		task.delay(0.15, function()
			playSound("bite", 0.35, 1.6)
		end)
	elseif kind == "denied" then
		showToast(
			"Zu wenig Coins! Du brauchst " .. GameConfig.formatNumber(payload.cost or 0) .. " Coins.",
			Color3.fromRGB(255, 130, 130)
		)
		playSound("denied", 0.45, 0.9)
	elseif kind == "full" then
		showToast("Tasche voll! Verkaufe deine Fische am goldenen Stand.", Color3.fromRGB(255, 175, 95))
		playSound("denied", 0.45, 0.9)
	elseif kind == "empty" then
		showToast("Deine Tasche ist leer. Fange zuerst ein paar Fische!", COLOR_SOFT)
		playSound("click", 0.3, 0.7)
	elseif kind == "max" then
		local upgrade = GameConfig.Upgrades[payload.upgrade]
		local upgradeName = upgrade and upgrade.name or "Dieses Upgrade"
		showToast(upgradeName .. " ist schon auf der Maximalstufe!", COLOR_GOLD)
		playSound("click", 0.35, 0.8)
	elseif kind == "locked" then
		showToast("Dieser Angelplatz ist noch gesperrt.", Color3.fromRGB(255, 175, 95))
		playSound("denied", 0.4, 0.9)
	end
end

eventsRemote.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then
		return
	end
	local kind = payload.type
	if kind == "state" then
		updateState(payload.state)
	elseif kind == "cast" then
		onCast(payload)
	elseif kind == "bite" then
		onBite(payload)
	elseif kind == "catch" then
		onCatch(payload)
	elseif kind == "miss" then
		onMiss(payload)
	elseif kind == "sold" then
		onSold(payload)
	elseif kind == "feedback" then
		onFeedback(payload)
	elseif kind == "shop" then
		setShopOpen(true)
	end
end)

-- ---------------------------------------------------------------------------
-- Eingaben und Knoepfe
-- ---------------------------------------------------------------------------

shopButton.MouseButton1Click:Connect(function()
	setShopOpen(not shopOpen)
	playSound("click", 0.3, 1.15)
end)

shopCloseButton.MouseButton1Click:Connect(function()
	setShopOpen(false)
	playSound("click", 0.3, 0.9)
end)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if UserInputService:GetFocusedTextBox() then
		return
	end
	if input.KeyCode == Enum.KeyCode.B then
		setShopOpen(not shopOpen)
		playSound("click", 0.3, 1.15)
		return
	end
	if gameProcessed then
		return
	end
	if accepting and (input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.Space) then
		reelClicked()
	end
end)

-- Ersten Spielstand anfragen. Der Server sendet ihn ausserdem von selbst.
actionsRemote:FireServer({ type = "hello" })
task.delay(1.6, function()
	if currentState == nil then
		actionsRemote:FireServer({ type = "hello" })
	end
end)
