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
}

ns.Data.Continents = {
  [947] = { name = "Azeroth" },
  [1415] = { name = "Eastern Kingdoms" },
  [1414] = { name = "Kalimdor" },
}

-- True once every continent with an inn is in Continents and marked (spec 3.11).
ns.Data.AtlasComplete = false
