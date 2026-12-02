-- Places for WoW: Forever: inns, zones and continents, all keyed by integers so nothing is
-- ever matched by a (localized) name. Plain data, no WoW API. Shape, key schemes and record
-- rules: docs/specs/collection-cosmetics.md, sections 3.1 and 3.2.
-- Filled from the in-client walk of every inn (#12; the spec's section 8 lists what it
-- records). Partial until the walk is done.
--
--   Inns[<NPC ID>]     = { name = "...", zone = <zone key> }                     -- neutral
--   Inns[<NPC ID>]     = { name = "...", zone = <zone key>, faction = "Horde" }  -- one faction
--   Inns[<NPC ID>]     = { alias = <NPC ID of the inn's primary record> }        -- same inn
--   Zones[<map ID>]    = { name = "...", continent = <continent key>, seal = 101 }
--   Zones[<map ID>]    = { name = "...", continent = <continent key>, seal = 101, complete = true }
--   Continents[<map ID>] = { name = "..." }
--   Continents[<map ID>] = { name = "...", complete = true }
--   AtlasComplete      = true
--
-- Completeness marks (spec section 3.11): `complete = true` on a zone says every inn in it
-- is in Inns; on a continent, every zone of it that has an inn is in Zones.
-- AtlasComplete = true says every continent with an inn is in Continents. Only marked
-- places count for the "every inn" rules (a zone's seal, zones n, continent, all): an
-- unmarked zone is never "done". Set a mark only from the walk, never by guessing; any
-- value but true excludes the record. A continent counts as complete only if all its zones
-- are, and the atlas only if all its continents are. None is set yet.
--
-- An inn's continent comes through its zone. Zone and continent keys are the client's own
-- map IDs. A zone's continent is the first Continent-type map above it, or, with none
-- there, the nearest World-type map (Zephras Isle 2521 sits right under Azeroth 947, so
-- Continents[947] = { name = "Azeroth" }). A map ID is never both a zone and a continent.
-- A zone's `seal` is its seal ID (101..999), allocated once in the order zones are added
-- and never reused. After the first release no record is ever removed or renumbered:
-- a retired inn keeps its record, a replacing innkeeper becomes an alias of it.
local _, ns = ...

ns.Data = ns.Data or {}
ns.Data.Inns = {
  [254089] = { name = "Calmbreeze Inn", zone = 2521 }, -- Coriella Calmbreeze, Shen'dar Village
  -- Innkeeper Farley, Goldshire
  [295] = { name = "Lion's Pride Inn", zone = 1429, faction = "Alliance" },
  -- Innkeeper Allison, Trade District
  [6740] = { name = "Unknown inn of Trade District", zone = 1453, faction = "Alliance" },
  -- Innkeeper Heather, Sentinel Hill
  [8931] = { name = "Unknown inn of Sentinel Hill", zone = 1436, faction = "Alliance" },
  -- Innkeeper Brianna, Lakeshire
  [6727] = { name = "Lakeshire Inn", zone = 1433, faction = "Alliance" },
  -- Innkeeper Hearthstove, Thelsamar
  [6734] = { name = "Stoutlager Inn", zone = 1432, faction = "Alliance" },
  -- Innkeeper Helbrek, Menethil Harbor
  [1464] = { name = "Deepwater Tavern", zone = 1437, faction = "Alliance" },
  -- Innkeeper Shaussiy, Auberdine
  [6737] = { name = "Unknown inn of Auberdine", zone = 1439, faction = "Alliance" },
  -- Innkeeper Kimlya, Astranaar
  [6738] = { name = "Unknown inn of Astranaar", zone = 1440, faction = "Alliance" },
  -- Innkeeper Janene, Theramore Isle
  [6272] = { name = "Unknown inn of Theramore Isle", zone = 1445, faction = "Alliance" },
  -- Innkeeper Anderson, Southshore
  [2352] = { name = "Unknown inn of Southshore", zone = 1424, faction = "Alliance" },
  -- Innkeeper Lyshaerya, Nijel's Point
  [11103] = { name = "Unknown inn of Nijel's Point", zone = 1443, faction = "Alliance" },

  -- Not yet walked (decisions.md 2026-12-01): taken from public NPC lists for Forever,
  -- whose NPC IDs matched every innkeeper the probe has met. A town is the list's text
  -- (or the client's, where the probe has read it there); with none, the zone, naming the
  -- faction where a zone has two such inns. The walk replaces any of it the client shows
  -- otherwise. Eastern Kingdoms:
  -- Innkeeper Belm, Kharanos
  [1247] = { name = "Unknown inn of Kharanos", zone = 1426, faction = "Alliance" },
  -- Innkeeper Firebrew, Ironforge
  [5111] = { name = "Unknown inn of Ironforge", zone = 1455, faction = "Alliance" },
  -- Innkeeper Trelayne, Darkshire
  [6790] = { name = "Unknown inn of Darkshire", zone = 1431, faction = "Alliance" },
  -- Innkeeper Thulfram, The Hinterlands
  [7744] = { name = "Unknown Alliance inn of The Hinterlands", zone = 1425, faction = "Alliance" },
  -- Lard, The Hinterlands
  [14731] = { name = "Unknown Horde inn of The Hinterlands", zone = 1425, faction = "Horde" },
  -- Innkeeper Renee, Brill
  [5688] = { name = "Unknown inn of Brill", zone = 1420, faction = "Horde" },
  -- Innkeeper Norman, Undercity
  [6741] = { name = "Unknown inn of Undercity", zone = 1458, faction = "Horde" },
  -- Innkeeper Bates, The Sepulcher
  [6739] = { name = "Unknown inn of The Sepulcher", zone = 1421, faction = "Horde" },
  -- Innkeeper Shay, Tarren Mill
  [2388] = { name = "Unknown inn of Tarren Mill", zone = 1424, faction = "Horde" },
  -- Innkeeper Adegwa, Hammerfall
  [9501] = { name = "Unknown inn of Hammerfall", zone = 1417, faction = "Horde" },
  -- Innkeeper Shul'kar, Kargath
  [9356] = { name = "Unknown inn of Kargath", zone = 1418, faction = "Horde" },
  -- Innkeeper Karakul, Stonard
  [6930] = { name = "Unknown inn of Stonard", zone = 1435, faction = "Horde" },
  -- Innkeeper Thulbek, Grom'gol Base Camp
  [5814] = { name = "Unknown inn of Grom'gol Base Camp", zone = 1434, faction = "Horde" },
  -- Innkeeper Skindle, Booty Bay: the probe read this name as Stranglethorn's subzone text
  [6807] = { name = "The Salty Sailor Tavern", zone = 1434 },
  -- Jessica Chambers, Eastern Plaguelands
  [16256] = { name = "Unknown inn of Eastern Plaguelands", zone = 1423 },
  -- Innkeeper Toka, Riverglades
  [256675] = { name = "Unknown inn of Riverglades", zone = 2548, faction = "Horde" },
  -- Innkeeper Zizplink, Powderfuse Port (the client's subzone text at that spot)
  [255894] = { name = "Unknown inn of Powderfuse Port", zone = 2548 },
  -- Kalimdor:
  -- Innkeeper Keldamyr, Dolanaar
  [6736] = { name = "Unknown inn of Dolanaar", zone = 1438, faction = "Alliance" },
  -- Innkeeper Saelienne, Craftsmen's Terrace
  [6735] = { name = "Unknown inn of Craftsmen's Terrace", zone = 1457, faction = "Alliance" },
  -- Innkeeper Shyria, Feathermoon Stronghold
  [7736] = { name = "Unknown inn of Feathermoon Stronghold", zone = 1444, faction = "Alliance" },
  -- Innkeeper Greul, Camp Mojache
  [7737] = { name = "Unknown inn of Camp Mojache", zone = 1444, faction = "Horde" },
  -- Innkeeper Faralia, Stonetalon Peak
  [16458] = { name = "Unknown inn of Stonetalon Peak", zone = 1442, faction = "Alliance" },
  -- Innkeeper Jayka, Sun Rock Retreat
  [7731] = { name = "Unknown inn of Sun Rock Retreat", zone = 1442, faction = "Horde" },
  -- Innkeeper Grosk, Razor Hill
  [6928] = { name = "Unknown inn of Razor Hill", zone = 1411, faction = "Horde" },
  -- Innkeeper Gryshka, Valley of Strength
  [6929] = { name = "Unknown inn of Valley of Strength", zone = 1454, faction = "Horde" },
  -- Innkeeper Kauth, Bloodhoof Village
  [6747] = { name = "Unknown inn of Bloodhoof Village", zone = 1412, faction = "Horde" },
  -- Innkeeper Pala, Thunder Bluff
  [6746] = { name = "Unknown inn of Thunder Bluff", zone = 1456, faction = "Horde" },
  -- Innkeeper Boorand Plainswind, The Crossroads
  [3934] = { name = "Unknown inn of The Crossroads", zone = 1413, faction = "Horde" },
  -- Innkeeper Byula, Camp Taurajo
  [7714] = { name = "Unknown inn of Camp Taurajo", zone = 1413, faction = "Horde" },
  -- Innkeeper Wiley, Ratchet
  [6791] = { name = "Unknown inn of Ratchet", zone = 1413 },
  -- Innkeeper Kaylisk, Splintertree Post
  [12196] = { name = "Unknown inn of Splintertree Post", zone = 1440, faction = "Horde" },
  -- Innkeeper Sikewa, Shadowprey Village
  [11106] = { name = "Unknown inn of Shadowprey Village", zone = 1443, faction = "Horde" },
  -- Innkeeper Abeqwa, Freewind Post
  [11116] = { name = "Unknown inn of Freewind Post", zone = 1441, faction = "Horde" },
  -- Innkeeper Fizzgrimble, Gadgetzan
  [7733] = { name = "Unknown inn of Gadgetzan", zone = 1446 },
  -- Innkeeper Vizzie, Winterspring
  [11118] = { name = "Unknown inn of Winterspring", zone = 1452 },
  -- Calandrath, Silithus
  [15174] = { name = "Unknown inn of Silithus", zone = 1451 },
  -- Berdun Cliffbrew, Azshara
  [240482] = { name = "Unknown inn of Azshara", zone = 1447, faction = "Alliance" },
  -- Adarien, Shen'dralas
  [252691] = { name = "Unknown inn of Shen'dralas", zone = 2652 },
  -- Caitir Flinthew, Mount Hyjal
  [258380] = { name = "Unknown Alliance inn of Mount Hyjal", zone = 2482, faction = "Alliance" },
  -- Ortak Lomgok, Mount Hyjal
  [244512] = { name = "Unknown Horde inn of Mount Hyjal", zone = 2482, faction = "Horde" },
  -- Sebelia, Mount Hyjal
  [243815] = { name = "Unknown inn of Mount Hyjal", zone = 2482 },
  -- Zephras Isle:
  -- Donaal Downbreeze, Zephras Isle
  [255940] = { name = "Unknown inn of Zephras Isle", zone = 2521 },
}

ns.Data.Zones = {
  [2521] = { name = "Zephras Isle", continent = 947, seal = 101 },
  [1429] = { name = "Elwynn Forest", continent = 1415, seal = 102 },
  [1453] = { name = "Stormwind City", continent = 1415, seal = 103 },
  [1436] = { name = "Westfall", continent = 1415, seal = 104 },
  [1433] = { name = "Redridge Mountains", continent = 1415, seal = 105 },
  [1432] = { name = "Loch Modan", continent = 1415, seal = 106 },
  [1437] = { name = "Wetlands", continent = 1415, seal = 107 },
  [1439] = { name = "Darkshore", continent = 1414, seal = 108 },
  [1440] = { name = "Ashenvale", continent = 1414, seal = 109 },
  [1445] = { name = "Dustwallow Marsh", continent = 1414, seal = 110 },
  [1424] = { name = "Hillsbrad Foothills", continent = 1415, seal = 111 },
  [1443] = { name = "Desolace", continent = 1414, seal = 112 },
  -- Added 2026-12-01 from the public lists (see Inns). Every map ID but these twelve is the
  -- client's own, read by the probe: 1411, 1418, 1425, 1447, 1451, 1452 and 2482 are the
  -- lists' map files; 1420, 1423, 1454, 1456 and 1458 follow Classic's numbering, which
  -- every map the probe has read matches. Mount Hyjal's continent is unverified.
  [1426] = { name = "Dun Morogh", continent = 1415, seal = 113 },
  [1455] = { name = "Ironforge", continent = 1415, seal = 114 },
  [1431] = { name = "Duskwood", continent = 1415, seal = 115 },
  [1425] = { name = "The Hinterlands", continent = 1415, seal = 116 },
  [1420] = { name = "Tirisfal Glades", continent = 1415, seal = 117 },
  [1458] = { name = "Undercity", continent = 1415, seal = 118 },
  [1421] = { name = "Silverpine Forest", continent = 1415, seal = 119 },
  [1417] = { name = "Arathi Highlands", continent = 1415, seal = 120 },
  [1418] = { name = "Badlands", continent = 1415, seal = 121 },
  [1435] = { name = "Swamp of Sorrows", continent = 1415, seal = 122 },
  [1434] = { name = "Stranglethorn Vale", continent = 1415, seal = 123 },
  [1423] = { name = "Eastern Plaguelands", continent = 1415, seal = 124 },
  [2548] = { name = "Riverglades", continent = 1415, seal = 125 },
  [1438] = { name = "Teldrassil", continent = 1414, seal = 126 },
  [1457] = { name = "Darnassus", continent = 1414, seal = 127 },
  [1444] = { name = "Feralas", continent = 1414, seal = 128 },
  [1442] = { name = "Stonetalon Mountains", continent = 1414, seal = 129 },
  [1411] = { name = "Durotar", continent = 1414, seal = 130 },
  [1454] = { name = "Orgrimmar", continent = 1414, seal = 131 },
  [1412] = { name = "Mulgore", continent = 1414, seal = 132 },
  [1456] = { name = "Thunder Bluff", continent = 1414, seal = 133 },
  [1413] = { name = "The Barrens", continent = 1414, seal = 134 },
  [1441] = { name = "Thousand Needles", continent = 1414, seal = 135 },
  [1446] = { name = "Tanaris", continent = 1414, seal = 136 },
  [1452] = { name = "Winterspring", continent = 1414, seal = 137 },
  [1451] = { name = "Silithus", continent = 1414, seal = 138 },
  [1447] = { name = "Azshara", continent = 1414, seal = 139 },
  [2652] = { name = "Shen'dralas", continent = 1414, seal = 140 },
  [2482] = { name = "Mount Hyjal", continent = 1414, seal = 141 },
}

ns.Data.Continents = {
  [947] = { name = "Azeroth" },
  [1415] = { name = "Eastern Kingdoms" },
  [1414] = { name = "Kalimdor" },
}

-- True once every continent with an inn is in Continents and marked (spec 3.11).
ns.Data.AtlasComplete = false
