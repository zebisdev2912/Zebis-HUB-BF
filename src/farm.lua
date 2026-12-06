-- Farm: Safe init (always OFF on script run), instant cancel on toggle OFF, anti-water dive, Lv 1-3000 + Live Spawn Sync + Full AoE Group Attack + Dynamic Skill Selector + Auto English Game UI.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local LocalizationService = game:GetService("LocalizationService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local LP = Players.LocalPlayer

local M = {}
M.config = {
    questInterval = 5,
    attackInterval = 0.16,
    heightOffset = 14,
    hoverRange = 250,
    bring = true,
    bringDistance = 300,
    useSkillsInFarm = false,
    skills = {
        Z = true,
        X = true,
        C = true,
        V = true,
        F = false,
    },
    equip = true,
    equipType = "Melee",
    equipExactName = "Auto (Theo loại)",
    stat = "Melee",
    statAmount = 1,
}
M._mobName = nil
M._anchor, M._collecting = nil, false
M._fruitSkip = setmetatable({}, { __mode = "k" })
M._fruitTries = setmetatable({}, { __mode = "k" })
M._bringing = {}
M._bringPos = {}
M._simTick = 0
M._bv = nil
M._farmGen = 0
M._lastSkillTick = 0
M._levelToggles = {}
M._nearestToggles = {}
M._bossToggles = {}
M._matToggles = {}
M._nextIslandToggles = {}
M._skillPanels = {}
M.stats = { "Melee", "Defense", "Sword", "Gun", "Blox Fruit" }

local WEAPON_SKILL_KEYS = {
    ["Melee"] = { "Z", "X", "C" },
    ["Sword"] = { "Z", "X" },
    ["Gun"] = { "Z", "X" },
    ["Blox Fruit"] = { "Z", "X", "C", "V", "F" },
}

M.sea1 = {
    { id = "BanditQuest1",  tier = 1, level = 1,   mob = "Bandit",              label = "Bandit (Lv 1)" },
    { id = "JungleQuest",   tier = 1, level = 10,  mob = "Monkey",              label = "Monkey (Lv 10)" },
    { id = "JungleQuest",   tier = 2, level = 15,  mob = "Gorilla",             label = "Gorilla (Lv 15)" },
    { id = "BuggyQuest1",   tier = 1, level = 30,  mob = "Pirate",              label = "Pirate (Lv 30)" },
    { id = "BuggyQuest1",   tier = 2, level = 40,  mob = "Brute",               label = "Brute (Lv 40)" },
    { id = "DesertQuest",   tier = 1, level = 60,  mob = "Desert Bandit",       label = "Desert Bandit (Lv 60)" },
    { id = "DesertQuest",   tier = 2, level = 75,  mob = "Desert Officer",      label = "Desert Officer (Lv 75)" },
    { id = "SnowQuest",     tier = 1, level = 90,  mob = "Snow Bandit",         label = "Snow Bandit (Lv 90)" },
    { id = "SnowQuest",     tier = 2, level = 100, mob = "Snowman",             label = "Snowman (Lv 100)" },
    { id = "MarineQuest2",  tier = 1, level = 120, mob = "Chief Petty Officer", label = "Chief Petty Officer (Lv 120)" },
    { id = "MarineQuest2",  tier = 2, level = 130, mob = "Vice Admiral",        label = "Vice Admiral (Lv 130)" },
    { id = "SkyQuest",      tier = 1, level = 150, mob = "Sky Bandit",          label = "Sky Bandit (Lv 150)" },
    { id = "SkyQuest",      tier = 2, level = 175, mob = "Dark Master",         label = "Dark Master (Lv 175)" },
    { id = "PrisonerQuest", tier = 1, level = 190, mob = "Prisoner",            label = "Prisoner (Lv 190)" },
    { id = "PrisonerQuest", tier = 2, level = 210, mob = "Dangerous Prisoner",  label = "Dangerous Prisoner (Lv 210)" },
    { id = "ColosseumQuest",tier = 1, level = 250, mob = "Toga Warrior",        label = "Toga Warrior (Lv 250)" },
    { id = "ColosseumQuest",tier = 2, level = 275, mob = "Gladiator",           label = "Gladiator (Lv 275)" },
    { id = "MagmaQuest",    tier = 1, level = 300, mob = "Military Soldier",    label = "Military Soldier (Lv 300)" },
    { id = "MagmaQuest",    tier = 2, level = 325, mob = "Military Spy",        label = "Military Spy (Lv 325)" },
    { id = "FishmanQuest",  tier = 1, level = 375, mob = "Fishman Warrior",     label = "Fishman Warrior (Lv 375)" },
    { id = "FishmanQuest",  tier = 2, level = 400, mob = "Fishman Commando",    label = "Fishman Commando (Lv 400)" },
    { id = "SkyExp1Quest",  tier = 1, level = 450, mob = "God's Guard",         label = "God's Guard (Lv 450)" },
    { id = "SkyExp1Quest",  tier = 2, level = 475, mob = "Shanda",              label = "Shanda (Lv 475)" },
    { id = "SkyExp2Quest",  tier = 1, level = 525, mob = "Royal Squad",         label = "Royal Squad (Lv 525)" },
    { id = "SkyExp2Quest",  tier = 2, level = 550, mob = "Royal Soldier",       label = "Royal Soldier (Lv 550)" },
    { id = "FountainQuest", tier = 1, level = 625, mob = "Galley Pirate",       label = "Galley Pirate (Lv 625)" },
    { id = "FountainQuest", tier = 2, level = 650, mob = "Galley Captain",      label = "Galley Captain (Lv 650)" },
}

M.sea2 = {
    { id = "Area1Quest",        tier = 1, level = 700,  mob = "Raider",            label = "Raider (Lv 700)" },
    { id = "Area1Quest",        tier = 2, level = 725,  mob = "Mercenary",         label = "Mercenary (Lv 725)" },
    { id = "Area2Quest",        tier = 1, level = 775,  mob = "Swan Pirate",       label = "Swan Pirate (Lv 775)" },
    { id = "Area2Quest",        tier = 2, level = 800,  mob = "Factory Staff",     label = "Factory Staff (Lv 800)" },
    { id = "MarineQuest3",      tier = 1, level = 875,  mob = "Marine Lieutenant", label = "Marine Lieutenant (Lv 875)" },
    { id = "MarineQuest3",      tier = 2, level = 900,  mob = "Marine Captain",    label = "Marine Captain (Lv 900)" },
    { id = "ZombieQuest",       tier = 1, level = 950,  mob = "Zombie",            label = "Zombie (Lv 950)" },
    { id = "ZombieQuest",       tier = 2, level = 975,  mob = "Vampire",           label = "Vampire (Lv 975)" },
    { id = "SnowMountainQuest", tier = 1, level = 1000, mob = "Snow Trooper",      label = "Snow Trooper (Lv 1000)" },
    { id = "SnowMountainQuest", tier = 2, level = 1050, mob = "Winter Warrior",    label = "Winter Warrior (Lv 1050)" },
    { id = "IceSideQuest",      tier = 1, level = 1100, mob = "Lab Subordinate",   label = "Lab Subordinate (Lv 1100)" },
    { id = "IceSideQuest",      tier = 2, level = 1125, mob = "Horned Warrior",    label = "Horned Warrior (Lv 1125)" },
    { id = "FireSideQuest",     tier = 1, level = 1175, mob = "Magma Ninja",       label = "Magma Ninja (Lv 1175)" },
    { id = "FireSideQuest",     tier = 2, level = 1200, mob = "Lava Pirate",       label = "Lava Pirate (Lv 1200)" },
    { id = "ShipQuest1",        tier = 1, level = 1250, mob = "Ship Deckhand",     label = "Ship Deckhand (Lv 1250)" },
    { id = "ShipQuest1",        tier = 2, level = 1275, mob = "Ship Engineer",     label = "Ship Engineer (Lv 1275)" },
    { id = "ShipQuest2",        tier = 1, level = 1300, mob = "Ship Steward",      label = "Ship Steward (Lv 1300)" },
    { id = "ShipQuest2",        tier = 2, level = 1325, mob = "Ship Officer",      label = "Ship Officer (Lv 1325)" },
    { id = "FrostQuest",        tier = 1, level = 1350, mob = "Arctic Warrior",    label = "Arctic Warrior (Lv 1350)" },
    { id = "FrostQuest",        tier = 2, level = 1375, mob = "Snow Lurker",       label = "Snow Lurker (Lv 1375)" },
    { id = "ForgottenQuest",    tier = 1, level = 1425, mob = "Sea Soldier",       label = "Sea Soldier (Lv 1425)" },
    { id = "ForgottenQuest",    tier = 2, level = 1450, mob = "Water Fighter",     label = "Water Fighter (Lv 1450)" },
    { id = "BartiloQuest",      tier = 1, level = 775,  mob = "Swan Pirate",       kills = 50, label = "Bartilo Quest (50 Swan Pirates)" },
}

M.sea3 = {
    { id = "PiratePortQuest",     tier = 1,  level = 1500, mob = "Pirate Millionaire",    label = "Pirate Millionaire (Lv 1500)" },
    { id = "PiratePortQuest",     tier = 2,  level = 1525, mob = "Pistol Billionaire",    label = "Pistol Billionaire (Lv 1525)" },
    { id = "DragonCrewQuest",     tier = 1,  level = 1575, mob = "Dragon Crew Warrior",   label = "Dragon Crew Warrior (Lv 1575)" },
    { id = "VenomCrewQuest",      tier = 4,  level = 1700, mob = "Marine Commodore",      label = "Marine Commodore (Lv 1700)" },
    { id = "VenomCrewQuest",      tier = 5,  level = 1725, mob = "Marine Rear Admiral",   label = "Marine Rear Admiral (Lv 1725)" },
    { id = "VenomCrewQuest",      tier = 7,  level = 1775, mob = "Fishman Raider",        label = "Fishman Raider (Lv 1775)" },
    { id = "VenomCrewQuest",      tier = 8,  level = 1800, mob = "Fishman Captain",       label = "Fishman Captain (Lv 1800)" },
    { id = "VenomCrewQuest",      tier = 9,  level = 1825, mob = "Forest Pirate",         label = "Forest Pirate (Lv 1825)" },
    { id = "VenomCrewQuest",      tier = 10, level = 1850, mob = "Mythological Pirate",   label = "Mythological Pirate (Lv 1850)" },
    { id = "VenomCrewQuest",      tier = 12, level = 1900, mob = "Jungle Pirate",         label = "Jungle Pirate (Lv 1900)" },
    { id = "VenomCrewQuest",      tier = 13, level = 1925, mob = "Musketeer Pirate",      label = "Musketeer Pirate (Lv 1925)" },
    { id = "HauntedQuest1",       tier = 1,  level = 1975, mob = "Reborn Skeleton",       label = "Reborn Skeleton (Lv 1975)" },
    { id = "HauntedQuest1",       tier = 2,  level = 2000, mob = "Living Zombie",         label = "Living Zombie (Lv 2000)" },
    { id = "HauntedQuest2",       tier = 2,  level = 2050, mob = "Posessed Mummy",        label = "Posessed Mummy (Lv 2050)" },
    { id = "NutsIslandQuest",     tier = 1,  level = 2075, mob = "Peanut Scout",          label = "Peanut Scout (Lv 2075)" },
    { id = "NutsIslandQuest",     tier = 2,  level = 2100, mob = "Peanut President",      label = "Peanut President (Lv 2100)" },
    { id = "IceCreamIslandQuest", tier = 1,  level = 2125, mob = "Ice Cream Chef",        label = "Ice Cream Chef (Lv 2125)" },
    { id = "IceCreamIslandQuest", tier = 2,  level = 2150, mob = "Ice Cream Commander",   label = "Ice Cream Commander (Lv 2150)" },
    { id = "CakeQuest2",          tier = 1,  level = 2250, mob = "Baking Staff",          label = "Baking Staff (Lv 2250)" },
    { id = "CakeQuest2",          tier = 2,  level = 2275, mob = "Head Baker",            label = "Head Baker (Lv 2275)" },
    { id = "ChocQuest1",          tier = 1,  level = 2300, mob = "Cocoa Warrior",         label = "Cocoa Warrior (Lv 2300)" },
    { id = "ChocQuest1",          tier = 2,  level = 2325, mob = "Chocolate Bar Battler", label = "Chocolate Bar Battler (Lv 2325)" },
    { id = "ChocQuest2",          tier = 1,  level = 2350, mob = "Sweet Thief",           label = "Sweet Thief (Lv 2350)" },
    { id = "ChocQuest2",          tier = 2,  level = 2375, mob = "Candy Rebel",           label = "Candy Rebel (Lv 2375)" },
    { id = "CandyQuest1",         tier = 1,  level = 2400, mob = "Candy Pirate",          label = "Candy Pirate (Lv 2400)" },
    { id = "CandyQuest1",         tier = 2,  level = 2425, mob = "Snow Demon",            label = "Snow Demon (Lv 2425)" },
    { id = "TikiQuest1",          tier = 1,  level = 2450, mob = "Isle Outlaw",           label = "Isle Outlaw (Lv 2450)" },
    { id = "TikiQuest1",          tier = 2,  level = 2475, mob = "Island Boy",            label = "Island Boy (Lv 2475)" },
    { id = "TikiQuest2",          tier = 1,  level = 2500, mob = "Sun-kissed Warrior",    label = "Sun-kissed Warrior (Lv 2500)" },
    { id = "TikiQuest2",          tier = 2,  level = 2525, mob = "Isle Champion",         label = "Isle Champion (Lv 2525)" },
    { id = "TikiQuest3",          tier = 1,  level = 2550, mob = "Serpent Hunter",        label = "Serpent Hunter (Lv 2550)" },
    { id = "TikiQuest3",          tier = 2,  level = 2575, mob = "Skull Slayer",          label = "Skull Slayer (Lv 2575)" },
    { id = "SubmergedQuest1",     tier = 1,  level = 2600, mob = "Reef Bandit",           label = "Reef Bandit (Lv 2600)" },
    { id = "SubmergedQuest1",     tier = 2,  level = 2625, mob = "Coral Pirate",          label = "Coral Pirate (Lv 2625)" },
    { id = "SubmergedQuest2",     tier = 1,  level = 2650, mob = "Sea Chanter",           label = "Sea Chanter (Lv 2650)" },
    { id = "SubmergedQuest2",     tier = 2,  level = 2675, mob = "Ocean Prophet",         label = "Ocean Prophet (Lv 2675)" },
    { id = "SubmergedQuest3",     tier = 1,  level = 2700, mob = "High Disciple",         label = "High Disciple (Lv 2700)" },
    { id = "SubmergedQuest3",     tier = 2,  level = 2725, mob = "Grand Devotee",         label = "Grand Devotee (Lv 2725)" },
    { id = "SubmergedQuest4",     tier = 1,  level = 2750, mob = "Abyssal Guard",         label = "Abyssal Guard (Lv 2750)" },
    { id = "SubmergedQuest4",     tier = 2,  level = 2800, mob = "Tidal Warden",          label = "Tidal Warden (Lv 2800)" },
    { id = "SubmergedQuest5",     tier = 1,  level = 2875, mob = "Deep Sea Zealot",       label = "Deep Sea Zealot (Lv 2875)" },
    { id = "SubmergedQuest5",     tier = 2,  level = 2950, mob = "Sunken Sovereign",      label = "Sunken Sovereign (Lv 2950)" },
}

M.spawns = {
    ["Bandit"] = Vector3.new(1038.0, 20.0, 1550.0),
    ["Monkey"] = Vector3.new(-1866.3, 29.9, 21.6),
    ["Gorilla"] = Vector3.new(-1266.6, 14.5, -462.0),
    ["Pirate"] = Vector3.new(-981.0, 30.4, 3966.8),
    ["Brute"] = Vector3.new(-1085.9, 28.1, 4342.7),
    ["Desert Bandit"] = Vector3.new(999.9, 7.6, 4490.3),
    ["Desert Officer"] = Vector3.new(1523.8, 15.3, 4095.4),
    ["Snow Bandit"] = Vector3.new(1519.5, 78.0, -1510.9),
    ["Snowman"] = Vector3.new(1121.5, 98.2, -1669.0),
    ["Chief Petty Officer"] = Vector3.new(-4763.7, 13.4, 4288.8),
    ["Vice Admiral"] = Vector3.new(-4980.0, 35.0, 4360.0),
    ["Sky Bandit"] = Vector3.new(-4973.7, 280.7, -1119.4),
    ["Dark Master"] = Vector3.new(-5283.2, 505.1, -221.0),
    ["Prisoner"] = Vector3.new(5278.6, 7.1, 391.6),
    ["Dangerous Prisoner"] = Vector3.new(5058.3, 9.1, 900.9),
    ["Toga Warrior"] = Vector3.new(-1973.1, 9.0, -2744.9),
    ["Gladiator"] = Vector3.new(-1161.9, 11.6, -3097.2),
    ["Military Soldier"] = Vector3.new(-5623.8, 17.0, 8314.1),
    ["Military Spy"] = Vector3.new(-5952.5, 76.9, 8742.4),
    ["Fishman Warrior"] = Vector3.new(60736.8, 23.8, 1396.3),
    ["Fishman Commando"] = Vector3.new(61808.1, 24.6, 1328.6),
    ["God's Guard"] = Vector3.new(-4082.9, 1087.3, -414.1),
    ["Shanda"] = Vector3.new(-6040.2, 5468.0, 1734.2),
    ["Royal Squad"] = Vector3.new(-6706.9, 5551.4, 1155.4),
    ["Royal Soldier"] = Vector3.new(-7138.5, 5541.1, 1050.8),
    ["Galley Pirate"] = Vector3.new(5430.4, 78.0, 3953.6),
    ["Galley Captain"] = Vector3.new(5409.5, 77.7, 4687.0),
    ["Raider"] = Vector3.new(-612.4, 40.0, 2557.4),
    ["Mercenary"] = Vector3.new(-1135.9, 72.9, 1248.3),
    ["Swan Pirate"] = Vector3.new(1067.0, 72.8, 1080.9),
    ["Factory Staff"] = Vector3.new(386.1, 72.8, 91.8),
    ["Marine Lieutenant"] = Vector3.new(-2583.9, 71.0, -3039.6),
    ["Marine Captain"] = Vector3.new(-2103.9, 73.0, -3259.3),
    ["Zombie"] = Vector3.new(-5615.0, 49.3, -938.5),
    ["Vampire"] = Vector3.new(-6132.4, 9.0, -1466.2),
    ["Snow Trooper"] = Vector3.new(484.3, 400.8, -5472.4),
    ["Winter Warrior"] = Vector3.new(1226.3, 428.8, -5216.0),
    ["Lab Subordinate"] = Vector3.new(-5998.3, 90.0, -4386.5),
    ["Horned Warrior"] = Vector3.new(-6540.0, 29.2, -5718.0),
    ["Magma Ninja"] = Vector3.new(-5711.4, 47.4, -5658.5),
    ["Lava Pirate"] = Vector3.new(-5111.3, 32.2, -5115.9),
    ["Ship Deckhand"] = Vector3.new(1157.3, 125.6, 32930.1),
    ["Ship Engineer"] = Vector3.new(834.8, 43.7, 32720.9),
    ["Ship Steward"] = Vector3.new(801.4, 125.8, 33505.2),
    ["Ship Officer"] = Vector3.new(694.5, 179.9, 33112.6),
    ["Arctic Warrior"] = Vector3.new(6271.3, 27.6, -6151.5),
    ["Snow Lurker"] = Vector3.new(5524.2, 27.6, -6583.8),
    ["Sea Soldier"] = Vector3.new(-2550.9, 28.5, -9840.0),
    ["Water Fighter"] = Vector3.new(-3331.7, 239.1, -10553.4),
    ["Pirate Millionaire"] = Vector3.new(-232.9, 57.0, 5757.8),
    ["Pistol Billionaire"] = Vector3.new(-54.8, 83.8, 5947.8),
    ["Dragon Crew Warrior"] = Vector3.new(7217.8, 56.6, -680.8),
    ["Marine Commodore"] = Vector3.new(2577.3, 75.6, -7739.9),
    ["Marine Rear Admiral"] = Vector3.new(3920.1, 146.2, -7175.2),
    ["Fishman Raider"] = Vector3.new(-10223.1, 332.6, -8482.5),
    ["Fishman Captain"] = Vector3.new(-10736.7, 331.8, -8807.6),
    ["Forest Pirate"] = Vector3.new(-13105.5, 332.2, -7705.8),
    ["Mythological Pirate"] = Vector3.new(-13221.0, 519.1, -6689.0),
    ["Jungle Pirate"] = Vector3.new(-12321.3, 331.4, -10669.3),
    ["Musketeer Pirate"] = Vector3.new(-13556.1, 391.4, -9735.9),
    ["Reborn Skeleton"] = Vector3.new(-8710.1, 141.0, 6112.9),
    ["Living Zombie"] = Vector3.new(-10170.9, 141.2, 6159.6),
    ["Posessed Mummy"] = Vector3.new(-9399.6, 12.2, 6118.8),
    ["Peanut Scout"] = Vector3.new(-1924.0, 37.3, -10199.7),
    ["Peanut President"] = Vector3.new(-1993.4, 37.2, -10682.9),
    ["Ice Cream Chef"] = Vector3.new(-502.4, 64.6, -10873.8),
    ["Ice Cream Commander"] = Vector3.new(-366.8, 64.7, -11094.4),
    ["Baking Staff"] = Vector3.new(-1774.1, 34.7, -12850.5),
    ["Head Baker"] = Vector3.new(-2389.2, 51.0, -13018.3),
    ["Cocoa Warrior"] = Vector3.new(-128.7, 26.2, -12249.8),
    ["Chocolate Bar Battler"] = Vector3.new(598.8, 25.6, -12395.1),
    ["Sweet Thief"] = Vector3.new(-77.6, 25.6, -12765.6),
    ["Candy Rebel"] = Vector3.new(166.8, 25.6, -13035.3),
    ["Candy Pirate"] = Vector3.new(-1226.8, 36.3, -14777.6),
    ["Snow Demon"] = Vector3.new(-936.2, 14.0, -14552.5),
    ["Isle Outlaw"] = Vector3.new(-16351.8, 23.5, -282.5),
    ["Island Boy"] = Vector3.new(-16736.2, 22.2, -131.7),
    ["Sun-kissed Warrior"] = Vector3.new(-16413.5, 56.7, 1054.4),
    ["Isle Champion"] = Vector3.new(-16735.7, 23.3, 1110.6),
    ["Serpent Hunter"] = Vector3.new(-16536.0, 106.9, 1347.1),
    ["Skull Slayer"] = Vector3.new(-16829.4, 193.2, 1753.4),
    ["Reef Bandit"] = Vector3.new(10899.9, -2145.2, 9279.3),
    ["Coral Pirate"] = Vector3.new(10703.7, -2087.3, 9255.4),
    ["Sea Chanter"] = Vector3.new(10680.1, -2056.7, 9933.9),
    ["Ocean Prophet"] = Vector3.new(11129.8, -2007.8, 10051.5),
    ["High Disciple"] = Vector3.new(9820.0, -2010.0, 9650.0),
    ["Grand Devotee"] = Vector3.new(9559.2, -1994.4, 9798.7),
    ["Abyssal Guard"] = Vector3.new(10150.0, -2030.0, 9450.0),
    ["Tidal Warden"] = Vector3.new(10420.0, -2060.0, 9680.0),
    ["Deep Sea Zealot"] = Vector3.new(9710.0, -1985.0, 9920.0),
    ["Sunken Sovereign"] = Vector3.new(9480.0, -1970.0, 10080.0),
}

M.kills = {
    Bandit = 5, Monkey = 6, Gorilla = 8, Pirate = 8, Brute = 8,
    ["Desert Bandit"] = 8, ["Desert Officer"] = 6, ["Snow Bandit"] = 7, Snowman = 8,
    ["Chief Petty Officer"] = 8, ["Vice Admiral"] = 1, ["Sky Bandit"] = 7, ["Dark Master"] = 8,
    Prisoner = 8, ["Dangerous Prisoner"] = 8, ["Toga Warrior"] = 7, Gladiator = 8,
    ["Military Soldier"] = 7, ["Military Spy"] = 8, ["Fishman Warrior"] = 8, ["Fishman Commando"] = 7,
    Shanda = 9, ["Royal Squad"] = 8, ["Royal Soldier"] = 8, ["Galley Pirate"] = 8, ["Galley Captain"] = 9,
    Raider = 8, Mercenary = 8, ["Swan Pirate"] = 8, ["Factory Staff"] = 8,
    ["Marine Lieutenant"] = 8, ["Marine Captain"] = 9, Zombie = 8, Vampire = 8,
    ["Snow Trooper"] = 8, ["Winter Warrior"] = 9, ["Lab Subordinate"] = 8, ["Horned Warrior"] = 9,
    ["Magma Ninja"] = 8, ["Lava Pirate"] = 8, ["Ship Deckhand"] = 8, ["Ship Engineer"] = 8,
    ["Ship Steward"] = 8, ["Ship Officer"] = 8, ["Arctic Warrior"] = 8, ["Snow Lurker"] = 8,
    ["Sea Soldier"] = 8, ["Water Fighter"] = 8,
    ["Pirate Millionaire"] = 8, ["Pistol Billionaire"] = 8, ["Dragon Crew Warrior"] = 8,
    ["Marine Commodore"] = 8, ["Marine Rear Admiral"] = 8, ["Fishman Raider"] = 8, ["Fishman Captain"] = 8,
    ["Forest Pirate"] = 8, ["Mythological Pirate"] = 8, ["Jungle Pirate"] = 8, ["Musketeer Pirate"] = 8,
    ["Reborn Skeleton"] = 8, ["Living Zombie"] = 8, ["Posessed Mummy"] = 8, ["Peanut Scout"] = 8,
    ["Peanut President"] = 8, ["Ice Cream Chef"] = 8, ["Ice Cream Commander"] = 8, ["Baking Staff"] = 8,
    ["Head Baker"] = 8, ["Cocoa Warrior"] = 8, ["Chocolate Bar Battler"] = 8, ["Sweet Thief"] = 8,
    ["Candy Rebel"] = 8, ["Candy Pirate"] = 8, ["Snow Demon"] = 8, ["Isle Outlaw"] = 8, ["Island Boy"] = 8,
    ["Sun-kissed Warrior"] = 8, ["Isle Champion"] = 8, ["Serpent Hunter"] = 8, ["Skull Slayer"] = 8,
    ["Reef Bandit"] = 8, ["Coral Pirate"] = 8, ["Sea Chanter"] = 8, ["Ocean Prophet"] = 8,
    ["High Disciple"] = 8, ["Grand Devotee"] = 8, ["Abyssal Guard"] = 8, ["Tidal Warden"] = 8,
    ["Deep Sea Zealot"] = 8, ["Sunken Sovereign"] = 8,
}

M.bosses = {
    { name = "Chef", level = 55, pos = Vector3.new(-1120.5, 54.7, 4121.2) },
    { name = "Yeti", level = 110, pos = Vector3.new(1181.7, 104.0, -1616.9) },
    { name = "Mob Boss", level = 120, pos = Vector3.new(-2880.7, 6.7, 5430.9) },
    { name = "Saber Expert", level = 200, pos = Vector3.new(-1527.2, 34.1, -33.2) },
    { name = "Warden", level = 230, pos = Vector3.new(5623.2, 1.4, 733.8) },
    { name = "Magma General", level = 350, pos = Vector3.new(-5625.7, 55.4, 8623.0) },
    { name = "Fishman Lord", level = 425, pos = Vector3.new(61352.9, 67.2, 1029.1) },
    { name = "Sky Warlord", level = 500, pos = Vector3.new(-6271.6, 5472.8, 1887.8) },
    { name = "Cyborg", level = 675, pos = Vector3.new(6252.4, 9.3, 4941.4) },
    { name = "Ice Admiral", level = 700, pos = Vector3.new(1212.4, 20.4, -1429.6) },
}

M.bosses2 = {
    { name = "Diamond", level = 750, pos = Vector3.new(-1711.4, 206.0, -97.1) },
    { name = "Jeremy", level = 850, pos = Vector3.new(2338.0, 451.4, 700.1) },
    { name = "Smoke Admiral", level = 1150, pos = Vector3.new(-4857.4, 233.7, -5583.2) },
    { name = "Awakened Ice Admiral", level = 1400, pos = Vector3.new(6551.8, 325.3, -6989.9) },
    { name = "rip_indra", level = 1500, pos = Vector3.new(-26952.3, 21.5, 329.4) },
}

M.bosses3 = {
    { name = "Kilo Admiral", level = 1750, pos = Vector3.new(2998.3, 508.8, -7344.3) },
    { name = "Captain Elephant", level = 1875, pos = Vector3.new(-13365.5, 321.2, -8485.0) },
    { name = "Longma", level = 2000, pos = Vector3.new(-10156.2, 337.8, -9445.9) },
    { name = "Cake Queen", level = 2175, pos = Vector3.new(-678.5, 381.9, -11114.3) },
    { name = "Cake Prince", level = 2200, pos = Vector3.new(-2089.9, 4536.9, -14800.0) },
    { name = "Tyrant of the Skies", level = 2600, pos = Vector3.new(-16829.4, 210.0, 1753.4) },
    { name = "Abyssal Leviathan", level = 2850, pos = Vector3.new(9559.2, -1990.0, 9798.7) },
}

M.sea3materials = {
    { mat = "Fish Tail",      mob = "Fishman Raider" },
    { mat = "Mystic Droplet", mob = "Ocean Prophet" },
    { mat = "Ectoplasm",      mob = "Reborn Skeleton" },
    { mat = "Dragon Scale",   mob = "Dragon Crew Warrior" },
    { mat = "Gunpowder",      mob = "Pirate Millionaire" },
    { mat = "Abyssal Pearl",  mob = "Deep Sea Zealot" },
}

M.sea2materials = {
    { mat = "Scrap Metal",    mob = "Factory Staff" },
    { mat = "Vampire Fang",   mob = "Vampire" },
    { mat = "Magma Ore",      mob = "Magma Ninja" },
    { mat = "Conjured Cocoa", mob = "Ship Deckhand" },
    { mat = "Mystic Droplet", mob = "Water Fighter" },
}

M.selectedBoss = nil
M.selected = nil
M._statAuto, M._farmOn, M._bossOn, M._nearestOn, M._berryOn, M._warn = false, false, false, false, false, 0
M._curKey, M._target = nil, nil
M._killCount, M._killReq, M._prevAlive = 0, 8, nil

local function commF()
    local r = RS:FindFirstChild("Remotes")
    return r and r:FindFirstChild("CommF_")
end

local function hrp()
    local ch = LP.Character
    return ch and ch:FindFirstChild("HumanoidRootPart")
end

local function net()
    local mods = RS:FindFirstChild("Modules")
    local n = mods and mods:FindFirstChild("Net")
    if not n then return end
    return n:FindFirstChild("RE/RegisterAttack"), n:FindFirstChild("RE/RegisterHit")
end

local function setToggleList(list, state)
    if not list then return end
    for _, tg in ipairs(list) do
        if tg and tg.Get and tg.Set and tg.Get() ~= state then
            tg.Set(state)
        end
    end
end

-- Ép giao diện hiển thị của game sang Tiếng Anh gốc (en-us) để nhận diện chuẩn tên quái, NPC, Quest
function M.forceEnglishGame()
    pcall(function()
        for _, mod in ipairs(RS:GetDescendants()) do
            if mod:IsA("ModuleScript") and (mod.Name:find("Localiz") or mod.Name:find("Lang") or mod.Name:find("Translat")) then
                local ok, t = pcall(require, mod)
                if ok and type(t) == "table" then
                    if type(t.SetLanguage) == "function" then pcall(t.SetLanguage, t, "en-us") end
                    if type(t.SetLocale) == "function" then pcall(t.SetLocale, t, "en-us") end
                end
            end
        end
    end)

    pcall(function()
        local pg = LP:FindFirstChild("PlayerGui")
        if pg then
            for _, ui in ipairs(pg:GetDescendants()) do
                if ui:IsA("GuiBase2d") or ui:IsA("BillboardGui") then
                    ui.AutoLocalize = false
                end
            end
        end
        for _, obj in ipairs(workspace:GetDescendants()) do
            if obj:IsA("BillboardGui") then
                obj.AutoLocalize = false
            end
        end
    end)

    if sethiddenproperty then
        pcall(sethiddenproperty, LocalizationService, "RobloxLocaleId", "en-us")
        pcall(sethiddenproperty, LP, "LocaleId", "en-us")
    end

    if M._core then M._core.info("Game language forced to English (en-us)") end
end

local function cleanupPhysics()
    local tp = M._core and M._core.modules.teleport
    if tp then
        if tp.stop then tp.stop() elseif tp.cancel then tp.cancel() end
    end
    M._bringPos = {}
    M._bringing = {}
    if M._bv then
        pcall(function() M._bv:Destroy() end)
        M._bv = nil
    end
    local ch = LP.Character
    if ch then
        for _, v in ipairs(ch:GetDescendants()) do
            if v:IsA("BodyVelocity") and v.Name == "ZebisFarmBV" then
                pcall(function() v:Destroy() end)
            end
        end
        local hum = ch:FindFirstChildOfClass("Humanoid")
        if hum then hum.PlatformStand = false end
        for _, part in ipairs(ch:GetDescendants()) do
            if part:IsA("BasePart") and (part.Name == "UpperTorso" or part.Name == "LowerTorso" or part.Name == "Torso" or part.Name == "Head" or part.Name == "HumanoidRootPart") then
                part.CanCollide = true
            end
        end
        local root = ch:FindFirstChild("HumanoidRootPart")
        if root then
            if root.Anchored then root.Anchored = false end
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
        end
    end
    local enemies = workspace:FindFirstChild("Enemies")
    if enemies then
        for _, obj in ipairs(enemies:GetDescendants()) do
            if obj.Name == "ZebisBringAP" or obj.Name == "ZebisBringAtt0" then
                pcall(function() obj:Destroy() end)
            end
        end
    end
end

local function claimSimulationRadius(rad)
    if (tick() - M._simTick) > 0 then
        M._simTick = tick() + 5
        if setsimulationradius then pcall(setsimulationradius, rad) end
        if sethiddenproperty then pcall(sethiddenproperty, LP, "SimulationRadius", rad) end
    end
end

local function attachAlignBring(mob, mobName, hum, root)
    if M._bringing[mob] then return end
    M._bringing[mob] = true

    local att0 = Instance.new("Attachment")
    att0.Name = "ZebisBringAtt0"
    att0.Parent = root

    local ap = Instance.new("AlignPosition")
    ap.Name = "ZebisBringAP"
    ap.Mode = Enum.PositionAlignmentMode.OneAttachment
    ap.Attachment0 = att0
    ap.MaxForce = math.huge
    ap.MaxVelocity = math.huge
    ap.Responsiveness = 200
    ap.Position = M._bringPos[mobName] or root.Position
    ap.Parent = root

    task.spawn(function()
        while (M._farmOn or M._nearestOn) and mob.Parent == workspace:FindFirstChild("Enemies") and hum and hum.Health > 0 and root.Parent == mob do
            local targetPos = M._bringPos[mobName]
            if not M.config.bring or not targetPos then break end
            if (targetPos - root.Position).Magnitude <= M.config.bringDistance then
                if ap.Position ~= targetPos then ap.Position = targetPos end
                for _, bp in ipairs(mob:GetDescendants()) do
                    if bp:IsA("BasePart") and bp.CanCollide then bp.CanCollide = false end
                end
                -- Ép vị trí cụm quái chồng khít tại tâm để mọi đòn đánh AoE đều trúng 100%
                if (root.Position - targetPos).Magnitude > 3 then
                    root.CFrame = CFrame.new(targetPos) * root.CFrame.Rotation
                end
                root.AssemblyLinearVelocity = Vector3.zero
                root.AssemblyAngularVelocity = Vector3.zero
            else
                break
            end
            task.wait(0.08)
        end
        M._bringing[mob] = nil
        pcall(function() ap:Destroy(); att0:Destroy() end)
    end)
end

function M.bringMobsSmart(targetMob, anchorPos, bringAllTypes)
    if not (M._farmOn or M._nearestOn) then return end
    local root = targetMob and (targetMob:FindFirstChild("HumanoidRootPart") or targetMob.PrimaryPart)
    if not root then return end
    local keyName = bringAllTypes and "__NEAREST_ALL__" or targetMob.Name
    claimSimulationRadius(9e9)

    local dest = anchorPos or root.Position
    if not M._bringPos[keyName] or (dest - M._bringPos[keyName]).Magnitude > 25 then
        M._bringPos[keyName] = dest
    end

    local h = hrp()
    local myPos = h and h.Position or dest
    local enemies = workspace:FindFirstChild("Enemies")
    if not enemies then return end

    for _, e in ipairs(enemies:GetChildren()) do
        if bringAllTypes or e.Name:lower() == targetMob.Name:lower() then
            local hum = e:FindFirstChildOfClass("Humanoid")
            local ep = e:FindFirstChild("HumanoidRootPart") or e.PrimaryPart
            if hum and hum.Health > 0 and ep and (myPos - ep.Position).Magnitude <= M.config.bringDistance then
                attachAlignBring(e, keyName, hum, ep)
            end
        end
    end
end

-- Lấy danh sách tất cả quái đang sống nằm trong tầm đánh AoE (bao gồm cả quái vừa gom tới)
function M.getClusterMobs(mobName, centerPos, radius)
    local folder = workspace:FindFirstChild("Enemies")
    local list = {}
    if not folder then return list end
    local h = hrp()
    local myPos = h and h.Position
    local scanRad = math.max(radius or 85, 85)
    for _, e in ipairs(folder:GetChildren()) do
        if not mobName or e.Name:lower() == mobName:lower() then
            local hum = e:FindFirstChildOfClass("Humanoid")
            local part = e:FindFirstChild("HumanoidRootPart") or e.PrimaryPart
            if hum and hum.Health > 0 and part then
                local dCenter = centerPos and (part.Position - centerPos).Magnitude or math.huge
                local dMe = myPos and (part.Position - myPos).Magnitude or math.huge
                if dCenter <= scanRad or dMe <= (scanRad + 35) then
                    list[#list + 1] = e
                end
            end
        end
    end
    return list
end

-- Đánh AoE chuẩn xác toàn bộ cụm quái đã gom (hỗ trợ cả Melee/Sword và Blox Fruit)
function M.attackCluster(combat, primaryTarget, clusterList)
    if not (combat and primaryTarget) then return end
    local targets = {}
    local seen = {}
    if primaryTarget then
        targets[1] = primaryTarget
        seen[primaryTarget] = true
    end
    for _, m in ipairs(clusterList or {}) do
        if not seen[m] then
            seen[m] = true
            targets[#targets + 1] = m
        end
    end

    if #targets <= 1 then
        if combat.attackOnce then combat.attackOnce(primaryTarget) end
        return
    end

    local RegisterAttack, RegisterHit = net()
    if not (RegisterAttack and RegisterHit) then
        for _, m in ipairs(targets) do
            if combat.attackOnce then combat.attackOnce(m) end
        end
        return
    end

    combat._combo = ((combat._combo or 0) % 4) + 1
    local primaryPart = primaryTarget:FindFirstChild("HumanoidRootPart") or primaryTarget:FindFirstChild("Head") or primaryTarget.PrimaryPart
    local extraHits = {}
    for i = 2, #targets do
        local p = targets[i]:FindFirstChild("HumanoidRootPart") or targets[i]:FindFirstChild("Head") or targets[i].PrimaryPart
        if p then
            extraHits[#extraHits + 1] = { targets[i], p }
        end
    end

    -- Gửi gói tin đánh nhóm (batch AoE) + xác nhận hit từng mục tiêu phụ để đảm bảo 100% quái trong đám nhận sát thương
    RegisterAttack:FireServer(0.4, combat._combo)
    if primaryPart then
        RegisterHit:FireServer(primaryPart, extraHits, nil, combat.lastHitId)
    end
    for _, pair in ipairs(extraHits) do
        RegisterAttack:FireServer(0.4, combat._combo)
        RegisterHit:FireServer(pair[2], {}, nil, combat.lastHitId)
    end

    -- Hỗ trợ thêm đòn đánh thường cho Trái Ác Quỷ (LeftClickRemote) vào cụm quái
    local ch = LP.Character
    local tool = ch and ch:FindFirstChildOfClass("Tool")
    local h = hrp()
    if tool and tool.ToolTip == "Blox Fruit" and primaryPart and h then
        local lc = tool:FindFirstChild("LeftClickRemote")
        if lc then
            pcall(function() lc:FireServer((primaryPart.Position - h.Position).Unit, combat._combo) end)
        end
    end
end

-- Lấy loại vũ khí hiện tại đang cầm hoặc đã chọn để lọc danh sách skill hợp lệ
function M.getActiveWeaponCategory()
    local ch = LP.Character
    local tool = ch and ch:FindFirstChildOfClass("Tool")
    if tool then
        local tip = tostring(tool.ToolTip or "")
        if tip == "Blox Fruit" or tool:FindFirstChild("LeftClickRemote") then
            return "Blox Fruit"
        elseif tip == "Sword" then
            return "Sword"
        elseif tip == "Gun" then
            return "Gun"
        elseif tip == "Melee" then
            return "Melee"
        end
    end
    return M.config.equipType or "Melee"
end

-- Tự động tung các skill đã tick chọn theo từng loại vũ khí (Melee: Z/X/C, Sword/Gun: Z/X, Fruit: Z/X/C/V/F)
function M.castSelectedSkills(targetPos)
    if not M.config.useSkillsInFarm then return end
    if (tick() - M._lastSkillTick) < 0.35 then return end

    local ch = LP.Character
    local tool = ch and ch:FindFirstChildOfClass("Tool")
    if not tool then return end

    local cat = M.getActiveWeaponCategory()
    local allowedKeys = WEAPON_SKILL_KEYS[cat] or WEAPON_SKILL_KEYS["Melee"]

    for _, keyName in ipairs(allowedKeys) do
        if M.config.skills[keyName] then
            local kc = Enum.KeyCode[keyName]
            if kc then
                M._lastSkillTick = tick()
                -- Gửi MousePos nếu vũ khí có Remote định hướng
                if targetPos then
                    local re = tool:FindFirstChild("RemoteEvent")
                    if re and re:IsA("RemoteEvent") then
                        pcall(function() re:FireServer(targetPos) end)
                    end
                end
                pcall(function()
                    VirtualInputManager:SendKeyEvent(true, kc, false, game)
                    task.wait(0.03)
                    VirtualInputManager:SendKeyEvent(false, kc, false, game)
                end)
                break
            end
        end
    end
end

-- Tự động quét toàn bộ tọa độ spawn thực tế từ server (EnemySpawns + Enemies đang hoạt động)
function M.syncLiveSpawns()
    local count = 0
    local wo = workspace:FindFirstChild("_WorldOrigin")
    local spawns = wo and wo:FindFirstChild("EnemySpawns")
    if spawns then
        for _, sp in ipairs(spawns:GetChildren()) do
            local clean = sp.Name:gsub(" %[Lv%. %d+%]", ""):gsub(" %[Boss%]", ""):match("^%s*(.-)%s*$")
            if clean and clean ~= "" then
                M.spawns[clean] = sp.Position + Vector3.new(0, 15, 0)
                count = count + 1
            end
        end
    end
    local enemies = workspace:FindFirstChild("Enemies")
    if enemies then
        for _, e in ipairs(enemies:GetChildren()) do
            local root = e:FindFirstChild("HumanoidRootPart") or e.PrimaryPart
            if root then
                M.spawns[e.Name] = root.Position + Vector3.new(0, 15, 0)
                count = count + 1
            end
        end
    end
    return count
end

function M.getDynamicSpawn(mobName)
    local wo = workspace:FindFirstChild("_WorldOrigin")
    local spawns = wo and wo:FindFirstChild("EnemySpawns")
    if spawns then
        for _, sp in ipairs(spawns:GetChildren()) do
            local clean = sp.Name:gsub(" %[Lv%. %d+%]", ""):gsub(" %[Boss%]", ""):match("^%s*(.-)%s*$")
            if clean and clean:lower() == mobName:lower() then
                local pos = sp.Position + Vector3.new(0, 15, 0)
                M.spawns[mobName] = pos
                return pos
            end
        end
    end
    return M.spawns[mobName]
end

function M.playerLevel()
    local ok, lv = pcall(function() return LP.Data.Level.Value end)
    return (ok and lv) or 1
end

function M.currentList()
    local info = M._core and M._core.modules.info
    local sea = info and info.sea
    if sea == "Sea3" then return M.sea3 end
    if sea == "Sea2" then return M.sea2 end
    return M.sea1
end

function M.bestForLevel()
    local list = M.currentList()
    local lv, best = M.playerLevel(), list[1]
    for _, q in ipairs(list) do if q.level <= lv then best = q else break end end
    return best
end

function M.aliveMobs(name)
    local folder, list = workspace:FindFirstChild("Enemies"), {}
    if folder then
        for _, e in ipairs(folder:GetChildren()) do
            if e.Name:lower() == name:lower() then
                local hum = e:FindFirstChildOfClass("Humanoid")
                if hum and hum.Health > 0 then list[#list + 1] = e end
            end
        end
    end
    return list
end

function M.nearestMob(name)
    local h, folder = hrp(), workspace:FindFirstChild("Enemies")
    if not h or not folder then return end
    local best, bestD
    for _, e in ipairs(folder:GetChildren()) do
        if e.Name:lower() == name:lower() then
            local hum = e:FindFirstChildOfClass("Humanoid")
            local part = e:FindFirstChild("HumanoidRootPart") or e.PrimaryPart
            if hum and hum.Health > 0 and part then
                local d = (part.Position - h.Position).Magnitude
                if not bestD or d < bestD then best, bestD = e, d end
            end
        end
    end
    return best
end

function M.warnEnemies(want)
    if os.clock() - M._warn < 4 then return end
    M._warn = os.clock()
    local folder, seen, list = workspace:FindFirstChild("Enemies"), {}, {}
    if folder then
        for _, e in ipairs(folder:GetChildren()) do
            if not seen[e.Name] then seen[e.Name] = true; list[#list + 1] = e.Name end
        end
    end
    if M._core then M._core.warn("no '" .. want .. "' nearby; enemies:", table.concat(list, ", ")) end
end

local function isIgnoredTool(t)
    if not t then return true end
    local tip = tostring(t.ToolTip or "")
    local name = tostring(t.Name or "")
    if tip:find("Fishing") or tip:find("Rod") or name:find("Rod") or name:find("Microchip") or name == "Cup" then
        return true
    end
    return false
end

local function isFruitTool(t)
    local tip = tostring(t.ToolTip or "")
    local orig = t:GetAttribute("OriginalName")
    return tip == "Blox Fruit"
        or (orig and tostring(orig):find("-") ~= nil)
        or (t:FindFirstChild("LeftClickRemote") ~= nil)
end

local function isKind(t, kind)
    if not t or not t:IsA("Tool") or isIgnoredTool(t) then return false end
    local tip = tostring(t.ToolTip or "")
    if kind and t.Name:lower() == tostring(kind):lower() then return true end
    if kind == "Fruit" or kind == "Blox Fruit" then return isFruitTool(t)
    elseif kind == "Melee" then return tip == "Melee"
    elseif kind == "Sword" then return tip == "Sword"
    elseif kind == "Gun" then return tip == "Gun" end
    return tip == kind
end

function M.getOwnedWeapons()
    local list = { "Auto (Theo loại)" }
    local seen = {}
    for _, pool in ipairs({ LP.Character, LP:FindFirstChild("Backpack") }) do
        if pool then
            for _, t in ipairs(pool:GetChildren()) do
                if t:IsA("Tool") and not isIgnoredTool(t) and not seen[t.Name] then
                    seen[t.Name] = true
                    list[#list + 1] = t.Name
                end
            end
        end
    end
    return list
end

function M.equipWeapon(kind)
    local ch = LP.Character
    local hum = ch and ch:FindFirstChildOfClass("Humanoid")
    if not (ch and hum) then return false end

    local targetSpec = kind
    if not targetSpec then
        if M.config.equipExactName and M.config.equipExactName ~= "Auto (Theo loại)" then
            targetSpec = M.config.equipExactName
        else
            targetSpec = M.config.equipType or "Melee"
        end
    end

    local eq = ch:FindFirstChildOfClass("Tool")
    if eq and isKind(eq, targetSpec) then return true end

    for _, pool in ipairs({ ch, LP:FindFirstChild("Backpack") }) do
        if pool then
            for _, t in ipairs(pool:GetChildren()) do
                if t:IsA("Tool") and isKind(t, targetSpec) then
                    pcall(function() hum:EquipTool(t) end)
                    return true
                end
            end
        end
    end

    if targetSpec ~= M.config.equipType and M.config.equipType then
        for _, pool in ipairs({ ch, LP:FindFirstChild("Backpack") }) do
            if pool then
                for _, t in ipairs(pool:GetChildren()) do
                    if t:IsA("Tool") and isKind(t, M.config.equipType) then
                        pcall(function() hum:EquipTool(t) end)
                        return true
                    end
                end
            end
        end
    end
    return false
end

function M.startQuest()
    if not M._farmOn then return end
    local c = commF()
    if not c then return end
    local q = M.selected or M.bestForLevel()
    pcall(function() return c:InvokeServer("StartQuest", q.id, q.tier) end)
    if M._core then M._core.info("StartQuest", q.id, q.tier, q.label) end
end

function M.addPoint(stat, amount)
    local c = commF()
    if not c then return end
    stat, amount = stat or M.config.stat, amount or M.config.statAmount
    pcall(function() return c:InvokeServer("AddPoint", stat, amount) end)
    if M._core then M._core.info("AddPoint", stat, amount) end
end

local function loop(flag, fn, interval)
    if not M._core then return end
    M._core.spawn(function() while M[flag] do fn(); task.wait(interval) end end)
end

function M.setStatAuto(on)
    M._statAuto = on
    if on then loop("_statAuto", function() M.addPoint() end, 1) end
end

function M.setBerryFarm(on)
    M._berryOn = on and true or false
    if not M._berryOn then cleanupPhysics(); return end
    local tp = M._core and M._core.modules.teleport
    if not M._core then return end
    M._core.spawn(function()
        while M._berryOn do
            local h = hrp()
            local bushes = CollectionService:GetTagged("BerryBush")
            local best, bestD = nil, math.huge
            if h then
                for _, bush in ipairs(bushes) do
                    if bush.Parent and next(bush:GetAttributes()) ~= nil then
                        local pos = bush.Parent:GetPivot().Position
                        local d = (pos - h.Position).Magnitude
                        if d < bestD then best, bestD = bush, d end
                    end
                end
            end
            if best and tp and M._berryOn then
                local pos = best.Parent:GetPivot().Position
                if tp.go then tp.go(pos + Vector3.new(0, 4, 0)) elseif tp.to then tp.to(pos + Vector3.new(0, 4, 0)) end
                if bestD < 25 then
                    for _, d in ipairs(best.Parent:GetDescendants()) do
                        if d:IsA("ProximityPrompt") and fireproximityprompt then
                            pcall(fireproximityprompt, d)
                        end
                    end
                end
                task.wait(0.4)
            else
                task.wait(1.2)
            end
        end
        if not M._berryOn then cleanupPhysics() end
    end)
end

local function moveToPos(tp, pos)
    if not tp then return end
    if tp.go then tp.go(pos) elseif tp.to then tp.to(pos) end
end

local function cancelMove(tp)
    if not tp then return end
    if tp.cancel then tp.cancel() elseif tp.cleanPhysics then tp.cleanPhysics() end
end

function M._farmStep(combat, teleport, gen)
    if not M._farmOn or M._farmGen ~= gen then return end
    local q = M.selected or M.bestForLevel()
    M._mobName = q.mob
    local key = q.id .. "#" .. q.tier

    local fr = M._core.modules.fruits
    local ffruit, fpart = nil, nil
    if fr and fr._collect and fr.nearestGroundFruit then ffruit, fpart = fr.nearestGroundFruit(M._fruitSkip) end
    if ffruit and fpart and teleport then
        if not M._farmOn or M._farmGen ~= gen then return end
        M._collecting = true
        moveToPos(teleport, fpart.Position)
        M._fruitTries[ffruit] = (M._fruitTries[ffruit] or 0) + 1
        if M._fruitTries[ffruit] > 5 then M._fruitSkip[ffruit] = true end
        task.wait(0.5)
        return
    end
    M._collecting = false

    if not M._farmOn or M._farmGen ~= gen then return end
    if M.config.equip then M.equipWeapon() end

    local list = M.aliveMobs(q.mob)
    local curr = {}
    for _, e in ipairs(list) do curr[e] = true end
    if M._prevAlive then
        for e in pairs(M._prevAlive) do if not curr[e] then M._killCount = M._killCount + 1 end end
    end
    M._prevAlive = curr
    if key ~= M._curKey then
        M._curKey, M._target, M._anchor = key, nil, nil
        M._killCount, M._killReq, M._prevAlive = 0, (q.kills or M.kills[q.mob] or 8), nil
        M.startQuest()
    elseif M._killCount >= M._killReq then
        M._killCount = 0
        M.startQuest()
    end

    if not M._farmOn or M._farmGen ~= gen then return end
    local target = M.nearestMob(q.mob)
    if target and teleport and combat then
        if target ~= M._target then M._target = target end
        local part = target:FindFirstChild("HumanoidRootPart") or target.PrimaryPart
        local h = hrp()
        if part and h then
            if (part.Position - h.Position).Magnitude > M.config.hoverRange then
                moveToPos(teleport, part.Position + Vector3.new(0, M.config.heightOffset, 0))
            else
                cancelMove(teleport)
            end
            if M.config.bring then
                M.bringMobsSmart(target, part.Position, false)
            end
        end
        if not M._farmOn or M._farmGen ~= gen then return end
        if M.config.equip then M.equipWeapon() end

        local center = (M.config.bring and M._bringPos[q.mob]) or (part and part.Position)
        local cluster = M.getClusterMobs(q.mob, center, 85)
        M.attackCluster(combat, target, cluster)

        if M.config.useSkillsInFarm and center then
            M.castSelectedSkills(center)
        end
        if combat.config and combat.config.targetPlayers and combat.attackPlayersInRange then
            combat.attackPlayersInRange(combat.config.playerRange)
        end
        task.wait(M.config.attackInterval)
    else
        M._target = nil
        local sp, h = M.getDynamicSpawn(q.mob), hrp()
        if sp and teleport and h then
            local dist = (h.Position - sp).Magnitude
            if dist > 150 then
                if not M._farmOn or M._farmGen ~= gen then return end
                moveToPos(teleport, sp + Vector3.new(0, M.config.heightOffset, 0))
                local spd = (teleport.config and teleport.config.speed) or teleport.tweenSpeed or 250
                local waitTime = math.clamp(dist / spd, 0.25, 30)
                local elapsed = 0
                while M._farmOn and M._farmGen == gen and elapsed < waitTime do
                    M._lastTick = os.clock()
                    if M.nearestMob(q.mob) then break end
                    if sp.Y < -500 and h.Position.Y > -500 then
                        moveToPos(teleport, sp)
                    end
                    task.wait(0.25)
                    elapsed = elapsed + 0.25
                end
            else
                task.wait(0.5)
            end
        else
            M.warnEnemies(q.mob)
            task.wait(M.config.attackInterval)
        end
    end
end

function M._runFarmLoop()
    local gen = M._farmGen
    M._core.spawn(function()
        local combat, teleport = M._core.modules.combat, M._core.modules.teleport
        if combat and combat.setupHitId then
            combat.setupHitId()
            task.delay(0.7, function()
                if M._farmOn and M._farmGen == gen and M.config.equip then M.equipWeapon() end
            end)
        end
        while M._farmOn and M._farmGen == gen do
            M._lastTick = os.clock()
            local ok, err = pcall(M._farmStep, combat, teleport, gen)
            if not ok and M._core then M._core.warn("farm step:", tostring(err)); task.wait(0.3) end
        end
        if not M._farmOn then
            cleanupPhysics()
        end
    end)
end

function M.startWatchdog()
    if M._watchdogOn then return end
    M._watchdogOn = true
    M._core.spawn(function()
        while M._farmOn do
            if M._lastTick and (os.clock() - M._lastTick) > 6 then
                if not M._farmOn then break end
                if M._core then M._core.warn("farm watchdog: restarting loop") end
                M._farmGen = (M._farmGen or 0) + 1
                M._lastTick = os.clock()
                M._runFarmLoop()
            end
            task.wait(2)
        end
        M._watchdogOn = false
    end)
end

function M.setFarm(on)
    local state = on and true or false
    M._farmOn = state
    M._farmGen = (M._farmGen or 0) + 1
    setToggleList(M._levelToggles, state)

    if state then
        M._bossOn, M._nearestOn = false, false
        setToggleList(M._bossToggles, false)
        setToggleList(M._nearestToggles, false)
        M.forceEnglishGame()
        M.syncLiveSpawns()
    else
        M._target, M._collecting, M._curKey = nil, false, nil
        setToggleList(M._matToggles, false)
        setToggleList(M._nextIslandToggles, false)
        cleanupPhysics()
        if M._core then M._core.info("level farm OFF") end
        return
    end
    if not M._core then return end
    M._curKey, M._target, M._collecting, M._anchor = nil, nil, false, nil
    M._killCount, M._killReq, M._prevAlive = 0, 8, nil
    M._bringPos = {}
    M._fruitSkip = setmetatable({}, { __mode = "k" })
    M._fruitTries = setmetatable({}, { __mode = "k" })
    if not M.selected and M._ui then M._ui.notify("Auto quest: " .. M.bestForLevel().label) end
    if M.config.equip then M.equipWeapon() end
    M._lastTick = os.clock()
    M._runFarmLoop()
    M.startWatchdog()
    M._core.info("level farm ON")
end

function M.setNearestFarm(on)
    local state = on and true or false
    M._nearestOn = state
    M._farmGen = (M._farmGen or 0) + 1
    local gen = M._farmGen
    setToggleList(M._nearestToggles, state)

    if state then
        M._farmOn, M._bossOn = false, false
        setToggleList(M._levelToggles, false)
        setToggleList(M._bossToggles, false)
        M.forceEnglishGame()
    else
        M._target = nil
        cleanupPhysics()
        if M._core then M._core.info("nearest farm OFF") end
        return
    end
    if not M._core then return end
    M._mobName, M._anchor, M._target = nil, nil, nil
    M._bringPos = {}
    M._core.spawn(function()
        local combat, teleport = M._core.modules.combat, M._core.modules.teleport
        if combat and combat.setupHitId then
            combat.setupHitId()
            task.delay(0.7, function()
                if M._nearestOn and M._farmGen == gen and M.config.equip then M.equipWeapon() end
            end)
        end
        while M._nearestOn and M._farmGen == gen do
            if M.config.equip then M.equipWeapon() end
            local target = combat and combat.nearest and combat.nearest(1e9)
            if target and teleport and combat and M._nearestOn and M._farmGen == gen then
                M._target = target
                M._mobName = "__NEAREST_ALL__"
                local part = target:FindFirstChild("HumanoidRootPart") or target.PrimaryPart
                local h = hrp()
                if part and h then
                    if (part.Position - h.Position).Magnitude > M.config.hoverRange then
                        moveToPos(teleport, part.Position + Vector3.new(0, M.config.heightOffset, 0))
                    else
                        cancelMove(teleport)
                    end
                    if M.config.bring then M.bringMobsSmart(target, part.Position, true) end
                end
                local center = (M.config.bring and M._bringPos["__NEAREST_ALL__"]) or (part and part.Position)
                local cluster = M.getClusterMobs(nil, center, 85)
                M.attackCluster(combat, target, cluster)

                if M.config.useSkillsInFarm and center then
                    M.castSelectedSkills(center)
                end
                if combat.config and combat.config.targetPlayers and combat.attackPlayersInRange then
                    combat.attackPlayersInRange(combat.config.playerRange)
                end
            else
                M._target = nil
            end
            task.wait(M.config.attackInterval)
        end
        if not M._nearestOn then cleanupPhysics() end
    end)
    M._core.info("nearest farm ON")
end

function M.setBossFarm(on)
    local state = on and true or false
    M._bossOn = state
    M._farmGen = (M._farmGen or 0) + 1
    local gen = M._farmGen
    setToggleList(M._bossToggles, state)

    if state then
        M._farmOn, M._nearestOn = false, false
        setToggleList(M._levelToggles, false)
        setToggleList(M._nearestToggles, false)
        M.forceEnglishGame()
    else
        M._target = nil
        cleanupPhysics()
        if M._core then M._core.info("boss farm OFF") end
        return
    end
    if not M._core then return end
    M._target = nil
    M._core.spawn(function()
        local combat, teleport = M._core.modules.combat, M._core.modules.teleport
        if combat and combat.setupHitId then
            combat.setupHitId()
            task.delay(0.7, function()
                if M._bossOn and M._farmGen == gen and M.config.equip then M.equipWeapon() end
            end)
        end
        while M._bossOn and M._farmGen == gen do
            if M.config.equip then M.equipWeapon() end
            local b = M.selectedBoss
            if not b then
                task.wait(1)
            else
                local target = M.nearestMob(b.name)
                if target and M._bossOn and M._farmGen == gen then
                    M._target = target
                    local part = target:FindFirstChild("HumanoidRootPart") or target.PrimaryPart
                    local h = hrp()
                    if part and h and teleport then
                        if (part.Position - h.Position).Magnitude > M.config.hoverRange then
                            moveToPos(teleport, part.Position + Vector3.new(0, M.config.heightOffset, 0))
                        else
                            cancelMove(teleport)
                        end
                    end
                    if combat then
                        if combat.attackOnce then combat.attackOnce(target) end
                        if M.config.useSkillsInFarm and part then
                            M.castSelectedSkills(part.Position)
                        end
                        if combat.config and combat.config.targetPlayers and combat.attackPlayersInRange then
                            combat.attackPlayersInRange(combat.config.playerRange)
                        end
                    end
                    task.wait(M.config.attackInterval)
                else
                    M._target = nil
                    local tp = M._core and M._core.modules.teleport
                    local spPos = M.getDynamicSpawn(b.name) or b.pos
                    if tp and spPos and M._bossOn and M._farmGen == gen then
                        moveToPos(tp, spPos + Vector3.new(0, M.config.heightOffset, 0))
                    end
                    task.wait(1.5)
                end
            end
        end
        if not M._bossOn then cleanupPhysics() end
    end)
    M._core.info("boss farm ON")
end

local function entryByMob(list, mob)
    for _, q in ipairs(list) do if q.mob == mob then return q end end
end

function M.setMaterialFarm(on)
    setToggleList(M._matToggles, on and true or false)
    if on then
        local list = M.currentList()
        local src = M._matMob or (list[1] and list[1].mob)
        local q = src and entryByMob(list, src)
        if not q then
            if M._ui then M._ui.notify("Vui lòng chọn nguyên liệu trước!") end
            setToggleList(M._matToggles, false)
            return
        end
        M.selected, M._curKey = q, nil
        if M._ui then M._ui.notify("Material farm: " .. src) end
    end
    M.setFarm(on)
end

function M.setAutoNextIsland(on)
    setToggleList(M._nextIslandToggles, on and true or false)
    if on then M.selected, M._curKey = nil, nil end
    M.setFarm(on)
end

function M.stop()
    M._statAuto, M._farmOn, M._bossOn, M._nearestOn, M._berryOn = false, false, false, false, false
    M._farmGen = (M._farmGen or 0) + 1
    M._target, M._collecting, M._curKey = nil, false, nil
    setToggleList(M._levelToggles, false)
    setToggleList(M._nearestToggles, false)
    setToggleList(M._bossToggles, false)
    setToggleList(M._matToggles, false)
    setToggleList(M._nextIslandToggles, false)
    cleanupPhysics()
    local h = hrp()
    if h and h.Anchored then h.Anchored = false end
end

-- Cập nhật hiển thị bảng chọn skill theo loại vũ khí (Melee: 3, Sword/Gun: 2, Blox Fruit: 5)
function M.refreshSkillPanels()
    local cat = M.getActiveWeaponCategory()
    local allowed = {}
    for _, k in ipairs(WEAPON_SKILL_KEYS[cat] or WEAPON_SKILL_KEYS["Melee"]) do
        allowed[k] = true
    end

    for _, panel in ipairs(M._skillPanels) do
        if panel.frame then
            panel.frame.Visible = M.config.useSkillsInFarm
        end
        if panel.header then
            panel.header.Text = ("Chọn chiêu (%s):"):format(cat)
        end
        for keyName, btnObj in pairs(panel.buttons or {}) do
            local show = allowed[keyName] == true
            if btnObj.btn then
                btnObj.btn.Visible = show
            end
            if btnObj.sync then
                btnObj.sync()
            end
        end
    end
end

function M.init(Core, UI)
    M._core, M._ui = Core, UI
    M.stop()
    M.syncLiveSpawns()

    Core.track(RunService.Stepped:Connect(function()
        local farming = M._farmOn or M._bossOn or M._nearestOn
        local ch = LP.Character
        if not ch then return end

        if farming then
            for _, part in ipairs(ch:GetDescendants()) do
                if part:IsA("BasePart") and part.CanCollide then part.CanCollide = false end
            end
            local torso = ch:FindFirstChild("UpperTorso") or ch:FindFirstChild("HumanoidRootPart")
            if torso then
                if not M._bv or not M._bv.Parent then
                    M._bv = Instance.new("BodyVelocity")
                    M._bv.Name = "ZebisFarmBV"
                    M._bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
                    M._bv.Velocity = Vector3.zero
                    M._bv.Parent = torso
                end
                M._bv.Velocity = Vector3.zero
            end
        elseif M._bv then
            pcall(function() M._bv:Destroy() end)
            M._bv = nil
        end
    end))

    Core.track(RunService.RenderStepped:Connect(function()
        if not (M._farmOn or M._bossOn or M._nearestOn) then return end
        local h = hrp()
        if not h or M._collecting then return end
        if h.Anchored then h.Anchored = false end
        h.AssemblyLinearVelocity = Vector3.zero

        local t = M._target
        local part = t and (t:FindFirstChild("HumanoidRootPart") or t.PrimaryPart)
        if part and (part.Position - h.Position).Magnitude < M.config.hoverRange then
            local focusPos = (M.config.bring and M._mobName and M._bringPos[M._mobName]) or part.Position
            h.CFrame = CFrame.new(focusPos + Vector3.new(0, M.config.heightOffset, 0))
            h.AssemblyLinearVelocity = Vector3.zero
        end
    end))

    local combat = Core.modules.combat
    local equipToggles = {}
    local autoSkillToggles = {}

    local function syncEquipToggleUI(state)
        M.config.equip = state
        for _, tg in ipairs(equipToggles) do
            if tg and tg.Get() ~= state then
                tg.Set(state)
            end
        end
    end

    local function syncAutoSkillToggleUI(state)
        M.config.useSkillsInFarm = state
        for _, tg in ipairs(autoSkillToggles) do
            if tg and tg.Get and tg.Get() ~= state then
                tg.Set(state)
            end
        end
        M.refreshSkillPanels()
    end

    local function buildSkillSelectorPanel(parentPage)
        local holder = Instance.new("Frame")
        holder.Name = "SkillSelectorPanel"
        holder.Size = UDim2.new(1, 0, 0, 58)
        holder.BackgroundColor3 = Color3.fromRGB(24, 27, 36)
        holder.BorderSizePixel = 0
        holder.Visible = M.config.useSkillsInFarm
        holder.Parent = parentPage

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 8)
        corner.Parent = holder

        local stroke = Instance.new("UIStroke")
        stroke.Color = Color3.fromRGB(52, 58, 76)
        stroke.Thickness = 1
        stroke.Parent = holder

        local header = Instance.new("TextLabel")
        header.Size = UDim2.new(1, -16, 0, 20)
        header.Position = UDim2.new(0, 10, 0, 4)
        header.BackgroundTransparency = 1
        header.Font = Enum.Font.GothamSemibold
        header.TextSize = 12
        header.TextColor3 = Color3.fromRGB(200, 210, 230)
        header.TextXAlignment = Enum.TextXAlignment.Left
        header.Text = "Chọn chiêu (Melee):"
        header.Parent = holder

        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, -16, 0, 26)
        row.Position = UDim2.new(0, 8, 0, 26)
        row.BackgroundTransparency = 1
        row.Parent = holder

        local layout = Instance.new("UIListLayout")
        layout.FillDirection = Enum.FillDirection.Horizontal
        layout.Padding = UDim.new(0, 6)
        layout.VerticalAlignment = Enum.VerticalAlignment.Center
        layout.Parent = row

        local buttons = {}
        for _, keyName in ipairs({ "Z", "X", "C", "V", "F" }) do
            local btn = Instance.new("TextButton")
            btn.Name = "Skill_" .. keyName
            btn.Size = UDim2.new(0, 44, 0, 24)
            btn.Font = Enum.Font.GothamBold
            btn.TextSize = 12
            btn.AutoButtonColor = false
            btn.Parent = row

            local bCorner = Instance.new("UICorner")
            bCorner.CornerRadius = UDim.new(0, 6)
            bCorner.Parent = btn

            local function syncBtn()
                local active = M.config.skills[keyName] == true
                btn.BackgroundColor3 = active and Color3.fromRGB(58, 134, 255) or Color3.fromRGB(38, 42, 54)
                btn.TextColor3 = active and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(160, 170, 190)
                btn.Text = (active and "✓ " or "") .. keyName
            end

            btn.MouseButton1Click:Connect(function()
                M.config.skills[keyName] = not M.config.skills[keyName]
                M.refreshSkillPanels()
            end)

            syncBtn()
            buttons[keyName] = { btn = btn, sync = syncBtn }
        end

        M._skillPanels[#M._skillPanels + 1] = {
            frame = holder,
            header = header,
            buttons = buttons,
        }
    end

    local function buildFarm(page, mobs, bosses, saber, materials)
        if not page then return end
        local lvTg = UI.toggle(page, "Auto level farm", "Tự nhận nhiệm vụ & bay đánh quái theo cấp độ", false, function(s) M.setFarm(s) end)
        M._levelToggles[#M._levelToggles + 1] = lvTg

        local nrTg = UI.toggle(page, "Farm Nearest", "Đánh quái gần nhất mà không nhận nhiệm vụ", false, function(s) M.setNearestFarm(s) end)
        M._nearestToggles[#M._nearestToggles + 1] = nrTg

        if materials then
            local niTg = UI.toggle(page, "Auto Next Island", "Tự động chuyển đảo & quái phù hợp với cấp hiện tại", false, function(s) M.setAutoNextIsland(s) end)
            M._nextIslandToggles[#M._nextIslandToggles + 1] = niTg
        end

        local labels = { "Auto (by level)" }
        for _, q in ipairs(mobs) do labels[#labels + 1] = q.label end
        UI.dropdown(page, "Quest", "Chọn quái mục tiêu (Auto = tự chọn theo cấp)", labels, function(sel)
            if sel == "Auto (by level)" then
                M.selected = nil
            else
                for _, q in ipairs(mobs) do if q.label == sel then M.selected = q; break end end
            end
            M._curKey = nil
        end)

        UI.button(page, "Đồng bộ tọa độ quái mới (Auto-Sync)", "Quét trực tiếp tọa độ spawn từ server hiện tại", function()
            local n = M.syncLiveSpawns()
            UI.notify(("Đã cập nhật %d điểm spawn quái từ server!"):format(n))
        end)

        UI.numberInput(page, "Height offset", "Độ cao đứng trên đầu quái (studs)", 0, 40, M.config.heightOffset, function(v)
            M.config.heightOffset = v
        end)
        UI.toggle(page, "Bring mob", "Gom quái mượt mà bằng vật lý AlignPosition", M.config.bring, function(s)
            M.config.bring = s
        end)
        UI.numberInput(page, "Bring Distance", "Bán kính tối đa gom quái lại một điểm (studs)", 50, 500, M.config.bringDistance, function(v)
            M.config.bringDistance = v
        end)

        local skTg = UI.toggle(page, "Auto skills", "Tự động dùng chiêu vũ khí khi đang farm", M.config.useSkillsInFarm, function(s)
            syncAutoSkillToggleUI(s)
        end)
        autoSkillToggles[#autoSkillToggles + 1] = skTg
        buildSkillSelectorPanel(page)

        UI.toggle(page, "Auto attack (mobs)", "Tự đánh quái gần nhất (chạy độc lập)", false, function(s)
            if s and M.config.equip then M.equipWeapon() end
            if combat and combat.setMobAuto then combat.setMobAuto(s) end
        end)
        UI.numberInput(page, "Attack range", "Tầm phát hiện & đánh quái (studs)", 1, 300, (combat and combat.config and combat.config.range) or 120, function(v)
            if combat and combat.config then combat.config.range = v end
        end)

        UI.section(page, "CHỌN VŨ KHÍ FARM")
        UI.dropdown(page, "Loại vũ khí", "Chọn nhóm: Melee, Sword, Gun hoặc Blox Fruit", { "Melee", "Sword", "Gun", "Blox Fruit" }, function(s)
            M.config.equipType = s
            M.config.equipExactName = "Auto (Theo loại)"
            syncEquipToggleUI(true)
            M.equipWeapon(s)
            M.refreshSkillPanels()
        end)

        UI.dropdown(page, "Vũ khí trong túi", "Chọn nhanh vũ khí hiện có trong hành trang", M.getOwnedWeapons(), function(sel)
            M.config.equipExactName = sel
            syncEquipToggleUI(true)
            if sel == "Auto (Theo loại)" then
                M.equipWeapon(M.config.equipType)
            else
                M.equipWeapon(sel)
            end
            M.refreshSkillPanels()
        end)

        local weaponBox = UI.textbox(page, "Hoặc nhập tên vũ khí cụ thể (VD: Sharkman Karate)...")
        UI.button(page, "Áp dụng tên vũ khí", "Cầm đúng vũ khí vừa nhập", function()
            local txt = weaponBox.Text:match("^%s*(.-)%s*$")
            if txt == "" then
                M.config.equipExactName = "Auto (Theo loại)"
                UI.notify("Đang dùng chế độ tự động theo loại: " .. M.config.equipType)
            else
                M.config.equipExactName = txt
                syncEquipToggleUI(true)
                local ok = M.equipWeapon(txt)
                UI.notify(ok and ("Đã trang bị: " .. txt) or ("Không tìm thấy '" .. txt .. "' trong túi!"))
            end
            M.refreshSkillPanels()
        end)

        local eqToggle = UI.toggle(page, "Tự động cầm vũ khí", "Luôn giữ vũ khí đã chọn khi đang farm", M.config.equip, function(s)
            M.config.equip = s
            if s then M.equipWeapon() end
        end)
        equipToggles[#equipToggles + 1] = eqToggle

        UI.section(page, "BOSS")
        local bl = {}
        for _, b in ipairs(bosses) do bl[#bl + 1] = ("%s (Lv %d)"):format(b.name, b.level) end
        M.selectedBoss = bosses[1]
        UI.dropdown(page, "Boss", "Chọn Boss muốn săn", bl, function(sel)
            for _, b in ipairs(bosses) do if ("%s (Lv %d)"):format(b.name, b.level) == sel then M.selectedBoss = b; break end end
        end)
        local bossTg = UI.toggle(page, "Farm Boss", "Tự động bay tới & săn Boss khi hồi sinh", false, function(s) M.setBossFarm(s) end)
        M._bossToggles[#M._bossToggles + 1] = bossTg

        if saber then
            UI.toggle(page, "Auto Saber", "Tự động săn Saber Expert để mở khóa kiếm Saber", false, function(s)
                if s then for _, b in ipairs(bosses) do if b.name == "Saber Expert" then M.selectedBoss = b; break end end end
                M.setBossFarm(s)
            end)
        end

        if materials then
            UI.section(page, "MATERIALS")
            local mlabels = {}
            for _, m in ipairs(materials) do mlabels[#mlabels + 1] = m.mat .. "  (" .. m.mob .. ")" end
            M._matMob = materials[1] and materials[1].mob
            UI.dropdown(page, "Material", "Chọn nguyên liệu cần cày", mlabels, function(sel)
                for _, m in ipairs(materials) do if (m.mat .. "  (" .. m.mob .. ")") == sel then M._matMob = m.mob; break end end
            end)
            local matTg = UI.toggle(page, "Material Farm", "Tự động farm quái rơi nguyên liệu đã chọn", false, function(s) M.setMaterialFarm(s) end)
            M._matToggles[#M._matToggles + 1] = matTg
        end

        UI.section(page, "STATS")
        UI.dropdown(page, "Stat", "Chỉ số tự động cộng điểm", M.stats, function(s) M.config.stat = s end)
        UI.numberInput(page, "Amount", "Số điểm cộng mỗi lần", 1, 100, M.config.statAmount, function(v) M.config.statAmount = v end)
        UI.toggle(page, "Auto add points", "Tự động cộng điểm liên tục khi có điểm dư", false, function(s) M.setStatAuto(s) end)
    end

    buildFarm(UI.page("Farm"), M.sea1, M.bosses, true, nil)
    buildFarm(UI.page("Farm 2"), M.sea2, M.bosses2, false, M.sea2materials)
    buildFarm(UI.page("Farm 3"), M.sea3, M.bosses3, false, M.sea3materials)
    M.refreshSkillPanels()

    local mp = UI.page("Farm")
    if mp then
        UI.section(mp, "CHESTS & BERRIES")
        UI.toggle(mp, "Auto collect berries", "Tự động thu hoạch bụi Berry gần đó", false, function(s) M.setBerryFarm(s) end)
    end

    Core.register("farm", M)
    return M
end

return M
