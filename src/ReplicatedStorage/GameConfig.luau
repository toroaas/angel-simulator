-- GameConfig (ModuleScript in ReplicatedStorage)
-- Gemeinsame Werte fuer Server und Client: Seltenheiten, Fische, Angelplaetze,
-- Upgrades und Formeln. So koennen Server und GUI nie auseinanderlaufen.

local GameConfig = {}

GameConfig.GameTitle = "Angel-Simulator: Fang die Fische"

-- Seltenheiten von haeufig (1) bis selten (5).
GameConfig.RarityOrder = { "Common", "Uncommon", "Rare", "Epic", "Mythic" }

GameConfig.Rarities = {
	Common = {
		tier = 1,
		name = "Gewöhnlich",
		color = Color3.fromRGB(205, 215, 230),
		baseValue = 8,
	},
	Uncommon = {
		tier = 2,
		name = "Selten",
		color = Color3.fromRGB(86, 220, 130),
		baseValue = 22,
	},
	Rare = {
		tier = 3,
		name = "Episch",
		color = Color3.fromRGB(95, 165, 255),
		baseValue = 65,
	},
	Epic = {
		tier = 4,
		name = "Legendär",
		color = Color3.fromRGB(255, 190, 60),
		baseValue = 180,
	},
	Mythic = {
		tier = 5,
		name = "Mythisch",
		color = Color3.fromRGB(235, 95, 255),
		baseValue = 600,
	},
}

-- Angelplaetze. "weights" sind die Startgewichte der Seltenheiten in Prozent.
GameConfig.AreaOrder = { "pond", "river", "ocean", "deep" }

GameConfig.Areas = {
	pond = {
		name = "Teich",
		tagline = "Ruhiges Wasser, kleine Fische",
		unlockCost = 0,
		valueMultiplier = 1,
		weights = { 70, 24, 5, 0.9, 0.1 },
		fish = {},
	},
	river = {
		name = "Fluss",
		tagline = "Schnelles Wasser, größere Fische",
		unlockCost = 150,
		valueMultiplier = 2.2,
		weights = { 55, 31, 11, 2.4, 0.6 },
		fish = {},
	},
	ocean = {
		name = "Ozean",
		tagline = "Salzwasser und Meeresriesen",
		unlockCost = 1500,
		valueMultiplier = 5,
		weights = { 40, 33, 18, 6.5, 2.5 },
		fish = {},
	},
	deep = {
		name = "Tiefsee",
		tagline = "Dunkel, geheimnisvoll, wertvoll",
		unlockCost = 15000,
		valueMultiplier = 11,
		weights = { 25, 32, 25, 12, 6 },
		fish = {},
	},
}

-- Fische: pro Angelplatz einer je Seltenheit (4 x 5 = 20 Arten).
GameConfig.Species = {}

local function makeSpecies(id, area, rarity, name, body, fin, size, neon)
	local rarityInfo = GameConfig.Rarities[GameConfig.RarityOrder[rarity]]
	local species = {
		id = id,
		area = area,
		rarity = rarity,
		name = name,
		bodyColor = Color3.fromRGB(body[1], body[2], body[3]),
		finColor = Color3.fromRGB(fin[1], fin[2], fin[3]),
		size = size,
		neon = neon == true,
		value = math.floor(rarityInfo.baseValue * GameConfig.Areas[area].valueMultiplier + 0.5),
	}
	GameConfig.Species[id] = species
	table.insert(GameConfig.Areas[area].fish, id)
	return species
end

-- Teich
makeSpecies("pond_1", "pond", 1, "Goldfisch", { 255, 140, 40 }, { 255, 90, 30 }, 0.9, false)
makeSpecies("pond_2", "pond", 2, "Karpfen", { 120, 160, 80 }, { 90, 120, 60 }, 1.05, false)
makeSpecies("pond_3", "pond", 3, "Seerosen-Koi", { 255, 150, 190 }, { 255, 240, 245 }, 1.15, false)
makeSpecies("pond_4", "pond", 4, "Regenbogenforelle", { 110, 210, 255 }, { 255, 150, 220 }, 1.3, false)
makeSpecies("pond_5", "pond", 5, "Gold-Karpfen", { 255, 215, 70 }, { 255, 245, 180 }, 1.55, true)

-- Fluss
makeSpecies("river_1", "river", 1, "Bachforelle", { 170, 190, 140 }, { 130, 150, 100 }, 0.95, false)
makeSpecies("river_2", "river", 2, "Hecht", { 90, 150, 80 }, { 60, 110, 55 }, 1.2, false)
makeSpecies("river_3", "river", 3, "Stör", { 120, 130, 160 }, { 90, 100, 130 }, 1.35, false)
makeSpecies("river_4", "river", 4, "Riesenwels", { 110, 90, 75 }, { 80, 65, 55 }, 1.7, false)
makeSpecies("river_5", "river", 5, "Flussdrache", { 90, 230, 170 }, { 250, 220, 90 }, 1.6, true)

-- Ozean
makeSpecies("ocean_1", "ocean", 1, "Makrele", { 120, 170, 210 }, { 90, 130, 170 }, 0.95, false)
makeSpecies("ocean_2", "ocean", 2, "Lachs", { 255, 150, 120 }, { 220, 110, 90 }, 1.15, false)
makeSpecies("ocean_3", "ocean", 3, "Thunfisch", { 80, 110, 180 }, { 230, 200, 80 }, 1.35, false)
makeSpecies("ocean_4", "ocean", 4, "Schwertfisch", { 100, 130, 200 }, { 240, 240, 250 }, 1.65, false)
makeSpecies("ocean_5", "ocean", 5, "Riesenkrake", { 170, 80, 220 }, { 255, 120, 220 }, 1.7, true)

-- Tiefsee
makeSpecies("deep_1", "deep", 1, "Laternenfisch", { 70, 110, 150 }, { 60, 180, 220 }, 0.9, false)
makeSpecies("deep_2", "deep", 2, "Vampirtintenfisch", { 150, 40, 70 }, { 220, 80, 120 }, 1.15, false)
makeSpecies("deep_3", "deep", 3, "Riesenkalmar", { 200, 80, 140 }, { 255, 170, 200 }, 1.4, false)
makeSpecies("deep_4", "deep", 4, "Tiefsee-Angler", { 40, 60, 110 }, { 80, 240, 200 }, 1.5, true)
makeSpecies("deep_5", "deep", 5, "Uralter Leviathan", { 60, 220, 230 }, { 255, 230, 120 }, 2.0, true)

-- Upgrades: Stufen 0 bis maxLevel (10). Kosten wachsen pro Stufe.
GameConfig.UpgradeOrder = { "rod", "bag", "luck" }

GameConfig.Upgrades = {
	rod = {
		name = "Bessere Angel",
		shortDescription = "Schnellere Bisse, seltenere Fische",
		baseCost = 55,
		growth = 1.6,
		maxLevel = 10,
	},
	bag = {
		name = "Größere Tasche",
		shortDescription = "+4 Plätze pro Stufe",
		baseCost = 45,
		growth = 1.55,
		maxLevel = 10,
	},
	luck = {
		name = "Glückshaken",
		shortDescription = "Mehr seltene Fische pro Stufe",
		baseCost = 70,
		growth = 1.6,
		maxLevel = 10,
	},
}

GameConfig.BaseCapacity = 8
GameConfig.CapacityPerLevel = 4
GameConfig.BaseBiteTime = 3.2
GameConfig.BiteTimePerLevel = 0.19
GameConfig.MinBiteTime = 1.3
GameConfig.LuckPerRodLevel = 0.04
GameConfig.LuckPerLuckLevel = 0.12

-- Zeit in Sekunden: so lange zeigt der Client das Klick-Fenster an,
-- so lange nimmt der Server den Klick hoechstens an (etwas Luft fuer Verzoegerung).
GameConfig.ClientReactionWindow = 2.2
GameConfig.ReactionWindow = 2.6

-- Kosten fuer die naechste Stufe. nil bedeutet: Maximalstufe erreicht.
function GameConfig.getUpgradeCost(key, currentLevel)
	local upgrade = GameConfig.Upgrades[key]
	if not upgrade then
		return nil
	end
	currentLevel = math.max(0, math.floor(currentLevel or 0))
	if currentLevel >= upgrade.maxLevel then
		return nil
	end
	return math.floor(upgrade.baseCost * (upgrade.growth ^ currentLevel) + 0.5)
end

function GameConfig.getCapacity(level)
	level = math.max(0, math.floor(level or 0))
	return GameConfig.BaseCapacity + GameConfig.CapacityPerLevel * level
end

function GameConfig.getBiteTime(rodLevel)
	rodLevel = math.max(0, math.floor(rodLevel or 0))
	return math.max(GameConfig.MinBiteTime, GameConfig.BaseBiteTime - GameConfig.BiteTimePerLevel * rodLevel)
end

function GameConfig.getLuckBonus(rodLevel, luckLevel)
	rodLevel = math.max(0, math.floor(rodLevel or 0))
	luckLevel = math.max(0, math.floor(luckLevel or 0))
	return GameConfig.LuckPerRodLevel * rodLevel + GameConfig.LuckPerLuckLevel * luckLevel
end

-- Gewichte der Seltenheiten fuer einen Angelplatz mit Gluecksbonus.
-- Der Bonus verstaerkt die seltenen Seltenheiten (Index 1 = Gewöhnlich bleibt 1).
function GameConfig.getRarityWeights(areaKey, luckBonus)
	local area = GameConfig.Areas[areaKey]
	if not area then
		return nil, 0
	end
	luckBonus = math.max(0, luckBonus or 0)
	local weights = {}
	local total = 0
	for index = 1, #GameConfig.RarityOrder do
		local weight = area.weights[index] * ((1 + luckBonus) ^ (index - 1))
		weights[index] = weight
		total += weight
	end
	return weights, total
end

-- Wahrscheinlichkeiten (0..1) je Seltenheit, z. B. fuer Tests oder Anzeigen.
function GameConfig.getRarityChances(areaKey, luckBonus)
	local weights, total = GameConfig.getRarityWeights(areaKey, luckBonus)
	local chances = {}
	if not weights or total <= 0 then
		return chances
	end
	for index = 1, #weights do
		chances[index] = weights[index] / total
	end
	return chances
end

-- Wuerfelt eine Seltenheit (Index 1..5). randomValue (0..1) ist optional (fuer Tests).
function GameConfig.rollRarity(areaKey, luckBonus, randomValue)
	local weights, total = GameConfig.getRarityWeights(areaKey, luckBonus)
	if not weights or total <= 0 then
		return 1
	end
	local roll = (randomValue or math.random()) * total
	local accumulated = 0
	for index = 1, #weights do
		accumulated += weights[index]
		if roll < accumulated then
			return index
		end
	end
	return #weights
end

-- Seltenheits-Infos zu einem Index (1..5).
function GameConfig.getRarity(rarityIndex)
	local key = GameConfig.RarityOrder[rarityIndex]
	if not key then
		return nil
	end
	return GameConfig.Rarities[key], key
end

-- Zahl mit Punkt als Tausendertrenner, z. B. 12345 -> "12.345".
function GameConfig.formatNumber(amount)
	local negative = amount < 0
	local text = tostring(math.abs(math.floor((amount or 0) + 0.5)))
	local result = ""
	while #text > 3 do
		result = "." .. string.sub(text, -3) .. result
		text = string.sub(text, 1, -4)
	end
	result = text .. result
	if negative then
		result = "-" .. result
	end
	return result
end

return GameConfig
