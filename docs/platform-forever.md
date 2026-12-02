# Platform: WoW: Forever

> **Summary:** what's known about the WoW: Forever client, each fact marked confirmed / unverified / unknown, plus the in-client verification checklist.
> **Read when:** writing code that calls a WoW API, setting the TOC, planning in-client testing, or updating what's been verified.

What we know about the target client, **with confidence marked**. Researched
2026-09-25, before launch. Update this file as facts get verified in the client, and
don't write code that depends on a ⚠️ item until it's ✅.

Legend: ✅ confirmed by multiple credible sources or in-client · ⚠️ reported but
unverified · ❓ unknown

## The game

- ✅ **World of Warcraft: Forever** is Blizzard's "Classic+" flavor, announced at
  BlizzCon 2026, **launching 2026-11-04**. It's vanilla in look and feel, with a level-60
  cap, horizontal expansion (new raids, quests and zones, no new levels) and a separate
  story continuity. It runs on standard game time.
- ✅ **New and revamped zones:** Mount Hyjal, Riverglades, Shen'dralas, Zephras Isle,
  Dalaran in the Alterac Mountains, plus updates to original zones. **The inn list
  differs from Classic and retail.** `Data/Inns` must be built from Forever itself.
- ✅ **Realmless.** One mega-realm per ruleset per region (Normal / PvP / RP /
  Hardcore). Factions stay separate; you group only with the same faction and ruleset.
  ✅ In the beta (2026-09-30): the player GUID is the retail form
  `Player-<serverID>-<8 hex>`; `GetRealmName()` is the ruleset realm (`Classic Beta PvP`,
  normalized `ClassicBetaPvP`). How names look is under **Names** below.
- ✅ **No player housing.** No houses, plots or decor. Hearthstones bind at innkeepers.
- ✅ **Camping.** Players build shared open-world campfires; others add
  profession-crafted objects (3 / 5 / 10 slots by campfire tier). Sitting by the fire for
  about a minute grants rested status, buffs, vendors and repairs. ❓ Whether you can
  bind a hearthstone at a camp (reported as not confirmed). ❓ How camps show up to the
  API (object GUIDs, events). Relevant for post-v1.
- ✅ **Hardcore ruleset announced, but not at launch** ("soon" after, no date).
  ❓ What the client exposes about other characters' deaths.
- ✅ **Names are two-part** (first name and surname; beta, 2026-09-30). The surname
  takes the realm's place in the unit APIs: `UnitName("player")` and
  `UnitFullName("player")` both return `"First", "Surname"`, never a realm. The
  `CHAT_MSG_ADDON` sender (and `target`) is `"First Surname"`: one ASCII space (U+0020,
  byte-checked in the probe log on 2026-10-08, own character), **no realm
  suffix, no dash**. A whisper addressed `"First-Surname"` still arrived. ⚠️ Region-wide
  uniqueness is still only reported. ❓ What `UnitFullName("partyN")` and
  `GetGuildRosterInfo` return for *other* characters (needs a second character or a
  guild). What this broke and how #75 keys names now: [decisions.md](decisions.md),
  2026-09-30 (*Forever beta results*; *Two-part names key as the bare sender form*).
- ✅ **A new world at the start:** the first zone seen, *Zephras Isle* (map 2521, type
  Zone), sits **directly under the Azeroth world map** (947, type World), with no
  Continent-type map between them. New races (e.g. *Skyborne*) map onto Alliance and
  Horde through `UnitFactionGroup`.
- ✅ **Recent Allies** (Blizzard's built-in list of players you grouped with) ships in
  Forever and colors their names.

## AddOns and the API

In-client results below come from a throwaway probe AddOn (branch `spike/12-probe`, never
merged) run in the Forever beta, build **1.60.1.70124** (2026-09-29), on 2026-09-30.

**The live client (2026-11-04):** installed in its own folder, `_forever_` (product
`wowf`), build **1.60.1.70755** at launch, **1.60.1.70938** by 2026-11-13 (the probe's
`api` entry, 6 025 global functions). Checked in it since: the AddOn loads and signs
(the first live signature, 2026-11-13, below); live uses classic-era NPC IDs and each
inn's map chain reads (the Collect and map items below); addon messages in a dungeon
(the instance item). ❓ Still unchecked: the interface number itself (`16001` assumed,
the same 1.60.1 as the beta), and whether the beta's Calmbreeze IDs carry over (not
visited in live yet).

- ✅ **The modern (retail/Midnight) API, not the Classic one.** The install folder and
  product are `_classic_beta_` / `wow_classic_beta`, but `WOW_PROJECT_ID` is `1`
  (`WOW_PROJECT_MAINLINE`), with 5 988 global functions and 271 `C_` namespaces,
  Midnight-era ones included (`C_Secrets`, `C_RestrictedActions`, `C_EncodingUtil`,
  `C_DamageMeter`, `C_SwingTimer`, `C_Housing`). `SendAddonMessage` exists only as
  `C_ChatInfo.SendAddonMessage` (returns `Enum.SendAddonMessageResult`, `0` = Success);
  `GetAddOnMetadata` only as `C_AddOns.GetAddOnMetadata`; `GuildRoster` only as
  `C_GuildInfo.GuildRoster`. The Midnight secret-value functions are there
  (`issecretvalue`, `canaccessvalue`, `issecrettable`, `hasanysecretvalues`,
  `scrubsecretvalues`, `secretwrap`, `canaccesssecrets`, `dropsecretaccess`).
- ✅ **TOC interface number: `16001`** (`select(4, GetBuildInfo())`). The TOC carries it.
- ✅ **AddOn and embedded libraries load** with no Lua error; the ledger opens (GUID
  readable at `PLAYER_LOGIN`), and `RegisterAddonMessagePrefix` returns `0` (Success).
- ✅ **Hidden values outside combat: none seen.** `UnitGUID("player")`,
  `UnitGUID("npc")`, `UnitName("npc")`, `UnitFactionGroup("player")` and the
  `CHAT_MSG_ADDON` sender all read normally (`issecretvalue` false, `canaccessvalue`
  true). **In combat and in a dungeon too** (live, 2026-11-10: 323 whispers and 7 party
  messages received in combat, 68 of them inside The Deadmines, every sender readable;
  all 109 NPC GUIDs read). Encounters lock addon messages; see the instance item in the
  checklist.
  `C_ChatInfo.AreOutgoingAddonChatMessagesRestricted` and
  `C_ChatInfo.InChatMessagingLockdown` (false out of combat) exist to ask.
- ✅ **NPC GUIDs are the retail form** `Creature-0-<server>-<instance>-<zoneUID>-<npcID>-<spawn>`;
  field 6 is the NPC ID (e.g. `251361`). Forever NPC IDs seen so far are 251 000–264 000.
  **Live keeps the classic-era world's IDs** for its old-world NPCs (Innkeeper Farley is
  `295`, Innkeeper Allison `6740`); new Forever NPCs still sit above 250 000 (`268511`).
- ✅ **Gossip:** `GOSSIP_SHOW` fires; `C_GossipInfo.GetOptions()` / `GetText()` work;
  `GossipFrame` is the retail frame (`GossipFrame.GreetingPanel.ScrollBox`, 338×496).
  A `UIPanelButtonTemplate` button parented to `GossipFrame` and anchored under it shows
  and takes clicks.
- ✅ **At an innkeeper (2026-10-05):** the first one met is *Coriella Calmbreeze*
  (NPC `254089`, Calmbreeze Inn, Shen'dar Village, Zephras Isle; GUID
  `Creature-0-4615-2991-62-254089-…`). `GOSSIP_SHOW` fires, her GUID and name read
  normally, the probe's button shows under the frame and takes clicks, and
  **`IsResting()` is `true`** at her. `UnitFactionGroup("npc")` returns nothing
  (neutral; Zephras Isle mixes Alliance and Horde NPCs). Her greeting is "Welcome to the
  Calmbreeze Inn, traveler…", and her options are *Make this inn your home.*
  (`gossipOptionID` 137079, icon 132052, the binder icon) and *I would like to buy from
  you.* (icon 132060). The binder option is what marks an innkeeper in the probe's log;
  no other NPC logged so far has it.
- ✅ **Recognizing an innkeeper in live (probe through 2026-11-14, 114 NPCs):** every
  innkeeper's gossip has *Make this inn your home.* with **icon 132052**, and none of the
  other 106 NPCs has that icon. **The `gossipOptionID` is not stable:** it differs per
  innkeeper (95566 Farley; 96506 Brianna, Allison, Heather; 96527 Helbrek, Hearthstove;
  98485 Shaussiy, Kimlya; 137079 Calmbreeze in the beta), so only the icon (locale-free)
  or the option text (English only) can mark one. `IsResting()` is `true` at all eight.
  Where the name text comes from varies: at Farley the subzone text is empty and the
  zone and minimap texts both read *Lion's Pride Inn*; elsewhere the subzone or minimap
  text gives the inn's name or only the town (the Collect item below)
- ✅ **Sitting detection: no query API.** Only actions exist (`ToggleSit`,
  `SitStandOrDescendStart`); nothing reports the stand state.
- ✅ **Addon messages on custom channels are allowed** (retail behavior): `"CHANNEL"` to a
  joined temporary channel returned Success and arrived (`localID` and channel name
  filled in).
- ✅ **Size:** a message over 255 bytes is **silently truncated to 255** and still returns
  Success (256 and 300 arrived as 255). 255 arrives whole. `SyncProtocol` already caps
  at 255.
- ✅ **Order is not guaranteed:** 30 whispers-to-self sent in one frame all arrived, out
  of order. ❓ Group and guild channels not tested.
- ✅ **Weekly reset:** `C_DateAndTime.GetSecondsUntilWeeklyReset()` works at login; in
  the beta (`GetCurrentRegion()` = 90, name empty) it lands on **Tuesday 16:00 UTC**.
- ✅ **Export edit box:** a 256 000-byte string fits (default `GetMaxLetters()` is 0, no
  cap), `SetText` takes 2.3 ms the first time, with no measurable memory held.
- ❓ **Addon messages in instances and encounters,** and which chat type instance groups
  use. Needs a dungeon run.
- ❓ **Party, raid and guild round-trips** between two characters. Needs a second
  character (or a guild).

## Verification checklist (needs a Forever client: beta until 2026-10-21, or launch 2026-11-04)

Ticked items were checked in the beta on 2026-09-30 and 2026-10-05 (build 1.60.1.70124); the results are
in the sections above. **Partly** means the rest of the item is still open.

- [x] TOC interface number (`16001`); AddOn loads ✅
- [x] `GOSSIP_SHOW` fires for innkeepers; `UnitGUID("npc")` yields a creature GUID with
      NPC ID ✅ (Coriella Calmbreeze, 2026-10-05)
- [x] Gossip option injection approach works ✅ (a button parented to `GossipFrame`,
      anchored under it; shows and clicks at an innkeeper too)
- [x] `IsResting()` true inside inns ✅ (`true` at the Calmbreeze Inn, `false` outside,
      readable)
- [x] Embedded libraries (see [libraries.md](libraries.md)) load without errors ✅
- [ ] Addon message PARTY / RAID / GUILD round-trip between two characters. **Partly**
      ✅ (live, 2026-11-14, one character in a party and a guild): the AddOn's own
      `PARTY` and `GUILD` sends on its `InnLedger` prefix echo back to the sender
      (6 and 8 received, sender = the player), and the ledger drops them as designed
      ([sync-ledger.md](specs/sync-ledger.md), receive step 5): `travelers` stays empty.
      No other player in the party or guild ran the AddOn, so a round-trip is still open
- [ ] Addon messages inside an instance / during an encounter, and which chat type
      instance groups use (`PARTY`/`RAID` or `INSTANCE_CHAT`). **Partly** ✅ (live, one
      Deadmines run in a party, 2026-11-10, 7 boss encounters): `PARTY` sends work inside
      the dungeon, in combat too. **Encounters lock addon messages:** between
      `ENCOUNTER_START` and `ENCOUNTER_END` a `WHISPER` returns `11`
      (`AddOnMessageLockdown`) and a `PARTY` send returns `0` (Success) **but never
      arrives** (0 of 7); the `PARTY` send at `ENCOUNTER_END` arrives. In all 7 the
      player was in combat too, so `Sync`'s combat hold already covers it; the gap is a
      player out of combat mid-encounter (dead, or not pulled), where sends drop
      silently. `C_Map.GetBestMapForUnit("player")` is `nil` inside the dungeon. Still
      open: `INSTANCE_CHAT` in a group-finder group, `RAID`
- [ ] Addon message size limit and send rate limits (what ChatThrottleLib assumes).
      **Partly** ✅: 255 bytes, longer messages truncated silently; 30 whispers in one
      frame all arrived. Group and guild throttles untested
- [x] Hidden values outside combat: `UnitGUID("npc")`, NPC names and the
      `CHAT_MSG_ADDON` sender all arrive as normal values ✅ (at an innkeeper too,
      2026-10-05)
- [x] Addon messages to a custom channel (`"CHANNEL"`): **allowed** ✅
- [x] Player GUID and name format on the mega-realm ✅: retail GUID, **two-part names**
      whose surname fills the realm slot of `UnitName`/`UnitFullName`
- [x] Weekly reset ✅: `C_DateAndTime.GetSecondsUntilWeeklyReset()` works at login; the
      beta resets Tuesday 16:00 UTC (region 90). Live regions: check after launch
- [ ] Addon-message sender name resolves to a GUID: through our own unit scan for group
      members (see the #54 item); guild roster exposes member GUIDs. Two-part names are
      handled since #75 (bare `"First Surname"` keys; [decisions.md](decisions.md),
      2026-09-30); confirm with a second character that a party member's messages
      resolve (`/ledger debug` shows `got hello PARTY`, not `drop unresolved`). If it drops
      (`unresolved` or `sender`), check the separator byte first: #119 accepts only U+0020. First,
      logged in solo, `/ledger debug`'s report must end `names two-part` (#80: the form
      is decided at login and kept for the session). **Partly** ✅: solo, it ends
      `names two-part` (2026-10-05); the party half is still open
- [ ] Sync glue ([specs/sync-glue.md §8](specs/sync-glue.md#8-unverified-client-facts-this-spec-relies-on)).
      **Partly** ✅: the `CHAT_MSG_ADDON` sender is `"First Surname"` (a space, no realm
      suffix); `GetNormalizedRealmName()` is `ClassicBetaPvP`; `UnitGUID("player")` and
      the weekly-reset API are readable at `PLAYER_LOGIN`; `RegisterAddonMessagePrefix`
      returns `0`; `LE_PARTY_CATEGORY_HOME` = 1 and `_INSTANCE` = 2 exist. Live
      (2026-11-09..12): `GetGuildRosterInfo` returns 17 values and the 17th is the
      member's `Player-…` GUID; `GUILD_ROSTER_UPDATE` fires (often: ~1 300 in three
      days); `PLAYER_REGEN_DISABLED`/`_ENABLED` fire in pairs (329 each), and
      `C_ChatInfo.InChatMessagingLockdown()` reads `false` at `PLAYER_REGEN_DISABLED`.
      Still open: `C_GuildInfo.GuildRoster()`, ChatThrottleLib's `didSend`,
      home-versus-instance group separation
- [ ] Group sender names (#54). **Partly** ✅: the sender is a bare `"First Surname"`
      with no `-Realm`; `UnitFullName("player")` returns the surname, not our realm;
      `UNKNOWNOBJECT` is `"Unknown"` (AceDB's profile key read it at load). Still open:
      what `UnitFullName("partyN")` returns (#75 assumes `"First", "Surname"` like
      `player`, and also accepts the whole name with `nil` or our realm) and what
      `GetGuildRosterInfo` gives as a name (with or without `-ClassicBetaPvP`, both
      handled; a one-word roster name is skipped); unit-token names;
      `GROUP_ROSTER_UPDATE` after a name loads. Also: in a cross-realm or group-finder
      group, does a member's `UnitFullName` slot hold a surname or another realm? The
      group map reads any one-word slot as a surname, which is only safe while groups
      stay within one ruleset realm (release review, 2026-10-01)
- [ ] Collect every inn for the `Data/Inns` table (#12), per innkeeper: the NPC ID; the
      inn's English name; the zone's map ID and English name; the continent's map ID
      and English name (the World map's, if no Continent is above the zone); the
      innkeeper's faction (`"Alliance"`, `"Horde"`, or neutral if
      both can use it); whether another innkeeper serves the same inn (an alias). Zone
      seals are numbered 101, 102, … in the order zones are added
      ([specs/collection-cosmetics.md §8](specs/collection-cosmetics.md#8-contract-for-later-slices)).
      The probe logs every NPC talked to, so this fills in during normal play.
      **Partly** ✅: 12 inns so far. Calmbreeze Inn (Zephras Isle, from the beta), and from
      the live probe (read 2026-11-06, twice on 2026-11-13 and on 2026-11-30; 196 NPCs
      talked to), 11 Alliance inns, four named by the client: Lion's Pride Inn (Elwynn),
      Lakeshire Inn (Redridge), Stoutlager Inn (Loch Modan), Deepwater Tavern (Wetlands);
      and seven the client gives only a town for, listed as `Unknown inn of <town>`
      (decisions.md 2026-11-30): Trade District (Innkeeper Allison 6740, Stormwind),
      Sentinel Hill (Westfall), Southshore (Innkeeper Anderson 2352, Hillsbrad
      Foothills), Auberdine (Darkshore), Astranaar (Innkeeper Kimlya 6738, Ashenvale),
      Theramore Isle (Innkeeper Janene 6272, Dustwallow Marsh) and Nijel's Point
      (Innkeeper Lyshaerya 11103, Desolace). The four names are the client's minimap or subzone text; the town text is verbatim
      (no name is invented or taken from outside the client). No alias seen yet. **The other 42 inns in
      `Data/Inns` are from public NPC lists, not the client** (decisions.md 2026-12-01):
      confirm each one's town text, faction and map chain on the walk. The probe's
      `npcs` table keeps every NPC; its `log` rolls over at 3 000 entries (about three
      days of play), so read `npcs` for inns
- [ ] Map IDs readable at each inn (`C_Map.GetBestMapForUnit("player")`, then the
      `C_Map.GetMapInfo(id).parentMapID` chain up to the first *Zone*- and
      *Continent*-type maps, or a *World* map if it comes first); a capital city is its
      own zone. **Partly** ✅: the chain reads; Zephras Isle has **no Continent
      ancestor** (Zone 2521 → World 947), so it's grouped under Azeroth (947) (#76). In
      live, every inn's chain reads Zone → Continent → World 947: Eastern Kingdoms
      (1415) for Elwynn 1429, Stormwind City 1453, Westfall 1436, Redridge 1433, Loch
      Modan 1432, Wetlands 1437 and Hillsbrad Foothills 1424; Kalimdor (1414) for
      Darkshore 1439, Ashenvale 1440, Dustwallow Marsh 1445 and Desolace 1443. The
      probe's chains (to 2026-11-30) also read Riverglades 2548 (Eastern Kingdoms) and
      Shen'dralas 2652 (Kalimdor), both Forever-only, and 20 more Classic zones, every one
      at its Classic map ID. Still open: the chains for 1411, 1418, 1420, 1423, 1425,
      1447, 1451, 1452, 1454, 1456, 1458 and Mount Hyjal 2482 (its continent too)
- [x] The player's faction token ✅: `UnitFactionGroup("player")` returns `"Alliance"`
      (readable, English); `UnitFactionGroup("npc")` gives an NPC's faction (`"Horde"`,
      `"Alliance"`, or nothing for neutral ones), `UnitReaction` its standing
- [ ] Export ([specs/export.md §3.10](specs/export.md#310-size-budget)). **Partly** ✅: an
      edit box holds a 256 000-byte string (`SetText` 2.3 ms). Still open: copying it
      out; build time and memory of an opted-in export at the foreign cap
- [x] Sitting detection ✅: none (no query API)
- [ ] Signing the guestbook ([specs/sign.md §8](specs/sign.md#8-in-client-checks-for-12)),
      at Coriella Calmbreeze (`254089`) with `/ledger debug` on, reading
      `InnkeepersLedger.lua` from disk after a `/reload`:
  - [x] "Sign the guestbook" shows under her gossip frame, not under other NPCs' ✅
        (2026-10-05). Still to watch: it hides when the gossip closes
  - [x] a click opens the composer right of the gossip frame; background, font strings
        and `<` `>` buttons render; the preview reads "Rested here, dreaming of home." ✅
        (maintainer's screenshot, 2026-10-05). Cycling and the second line: not yet
        exercised
  - [x] Sign → "You signed the guestbook of Calmbreeze Inn."; after a restart the saved
        file holds one own entry `{ inn = 254089, phrase = { 1, 1306 } }` (20:45 UTC) and
        `earned` holds 1101 (an ink, dropped 2026-10-06), 1003, 2 and 101 ✅. That all four unlock at once is the
        partial-data effect in [status.md](status.md) → Follow-ups (release gate)
  - [x] a second click the same week → "You've signed this guestbook this week. Sign
        again after the weekly reset (in 19 hours)." ✅, i.e. Tuesday 16:00 UTC
  - [x] **the first live signature** ✅ (2026-11-13, build 70938): at Innkeeper Shaussiy
        (Auberdine, `6737`), the saved file holds one own entry
        `{ inn = 6737, phrase = { 382, 1404 } }` ("We are most pleased with a quiet
        village.", a voice-8 template). The owner's name is stored in the two-part
        `<name> <surname>` form; `earned` stays empty, as it should while no zone is
        marked complete and the ledger is under 5 inns (#110)
  - [ ] the list composer (#102, replacing the voice rows of #100): the voice strip, the
        template list and the category and word lists render, with the faint gold
        selection mark (`SetColorTexture`) on the chosen row; clicking a row picks it and
        the preview follows; `<` `>` page the template and word lists; **the mouse wheel
        scrolls them** (`EnableMouseWheel` / `OnMouseWheel` are unverified on Forever);
        the "First line" / "Second line" tabs switch lines and line 2 shows the
        conjunction strip; long voice and conjunction names fit their buttons; nothing
        overlaps in the ~600-pixel frame. A screenshot of each line for the maintainer.
        **2026-10-11 (the harness's composer tour):** both strips, the three lists, the
        gold mark, the line tabs, the seal row and the preview render on both lines ✅;
        `>` pages the template list ✅; line 2 shows the conjunction strip, 3 wider
        buttons a row with its own `<` `>` (#143) ✅; the six conjunctions shown are 30
        to 67.5 wide in 124-wide buttons ✅; no text is truncated on either line ✅. The
        client's gossip frame is 338 × 496, and the 420 × 600 composer stands at its
        right edge with the Sign and Read buttons under it ✅. **2026-10-12 (the tour
        again, #148):** every voice's conjunction strip, 30 labels, 30 to 95.8 wide in
        124-wide buttons; the longest ("Then, LOUDER...") fits ✅. Still open: clicking
        a row by hand and **the mouse wheel**
  - [ ] closing the gossip mid-compose hides the composer; talking to another NPC with it
        open closes it; *I would like to buy from you.* closes it too (`GOSSIP_CLOSED`)
  - [ ] after the next weekly reset (Tuesday 2026-10-06 16:00 UTC): the seal row offers Zephras
        Isle's seal and the Innkeeper's seal; a sealed signature is stored with `seal = 101`
  - [ ] with a second character in a party, the signature reaches them (with the
        round-trip item above)
  - [ ] at any innkeeper whose rest area doesn't cover where you talk to them: the
        `not_resting` line
- [ ] The book ([specs/book.md §8](specs/book.md#8-in-client-checks-for-12)), with
      `/ledger debug` on and Lua errors shown; screenshots go to the maintainer (the
      look is a DRAFT):
  - [ ] opening: `/ledger` opens the book mid-screen and closes it; `/ledger version`
        prints the version; no Lua error. **2026-10-12 (the harness's book tour):**
        `/ledger` opens it in the middle of the screen (976 × 560 at 578.7, 320 of
        2133 × 1200) with no Lua error ✅. Still open: `/ledger` again closes it;
        `/ledger version`
  - [ ] the look: the dark frame, two parchment pages and the spine render; for each
        texture candidate (`UI-DialogBox-Background-Dark`, `Spellbook-Page-1` / `-2`,
        `QuestBG`, `StationeryTest1`), whether it loads (not blank, not green) and looks
        right; the chosen files' coordinates. A screenshot of each tab.
        **2026-10-09, first look (4 tabs; the installed copy predated #102/#110, but
        `UI/Book.lua` was current):** `UI-DialogBox-Background-Dark` ✅.
        `Spellbook-Page-1` loads as a full page, but its outer ~12% is a blue cover and
        a teal ribbon that hid the first letters of every line. `Spellbook-Page-2` loads
        as different, smaller art, stretched into a blur. **Fix (#135):** both pages
        use `Spellbook-Page-1` (the right one mirrored, `SetTexCoord(1, 0, 0, 1)`), and
        each texture reaches 56 past the writing area on its outer side; the book is
        972 wide. **Second look, same day (current `dev` installed):** no text on a
        cover ✅, the mirrored right page looks right ✅, "1 of 1+" and "Zones
        completed: 0 of 1" show the #110 rule ✅. A signed stamp had no bottom side and
        a stray red line sat above the book: the bottom side was placed `h - 2` above
        the stamp (fixed, #136). Still to read: the page label (`1 / 1`, bottom center
        of a paged page) didn't show in the screenshots. **The maintainer's call on the
        look:** the covers on the outer edges and the black gap between the pages read
        wrong, because a book's crease is in the middle. The covers now meet in the
        middle as the spine, with no gap (#137). **2026-10-11:** seen in the
        harness's screenshots, the covers meet in the middle ✅ (one ribbon or two is
        still the maintainer's call)
  - [ ] fonts and glyphs: titles in the Morpheus face (`QuestTitleFont` exists), body
        text in the game font, the ink readable on the parchment; `‹` `›` and `·` render
        (else `TEXT.prev` / `TEXT.next` become `<` / `>` and `TEXT.dot` ` - `).
        **2026-10-09:** Morpheus titles ✅, game-font body ✅, `·` ✅ ("Sign 10 inns ·
        1 of 10"), ink readable on `Spellbook-Page-1` ✅. **2026-10-11 (the harness's
        dump):** `‹` `›` are 4.2 wide in the button font, so the page buttons looked
        blank ❌; they are now `<` `>`. The page label (`1 / 1`) was there but in ink on
        the page file's dark bottom edge ❌; it is now parchment-colored. Re-checked the
        same day (#146): `1 / 1` and both arrows read on both pages ✅
  - [ ] Escape closes the book; with the Share box focused, the first Escape clears focus
        and the second closes; Escape in combat closes it too, with no "blocked" or
        taint message
  - [ ] page turns: `<` and `>` enabled and disabled correctly on the list and on
        Calmbreeze's page; later, with more travelers or inns, a second page turns and
        repeats its heading. **2026-10-12 (the harness's dumps), every page at
        `1 / 1`:** on the list `<` is enabled (it turns back to the title page) and `>`
        disabled; on Calmbreeze's page, Collection and Cosmetics both are disabled ✅.
        Still open: a second page
  - [ ] the Read button: at Coriella Calmbreeze, "Read the guestbook" sits beside "Sign
        the guestbook" without overlapping; it opens the book on Calmbreeze Inn's page;
        both buttons hide when the gossip closes and the book stays open.
        **2026-10-12 (the composer tour):** the two buttons are 160 wide, 6 apart, on
        one line under the gossip frame ✅; Read opens the book on Calmbreeze Inn's
        page ✅. Still open: both hide when the gossip closes while the book stays
  - [ ] Share: `/ledger share` shows the string preselected and the box unticked; Ctrl+C
        then a paste outside the game gives the whole string (its length equals the
        debug line's `book: share <n> bytes`); ticking rebuilds it longer when travelers
        exist; `GetChecked()` returns `true` (a boolean) when ticked; reopening starts
        unticked. After one more signature, reopening shows "1 new signature since you
        last shared."
  - [ ] refresh while open: with a second character in the party, open your inn page and
        let them sync (`got entries … added n`): their signature appears without anything
        popping up or printing
  - [ ] dates: an entry's date matches the local calendar (one made late in the evening,
        local time, when UTC is already the next day)
  - [ ] quill: once one is earned (else the plain quill only), Use it, `/reload`, the
        choice holds and own signatures show its flourish; `InnkeepersLedger.lua` holds
        `book[<guid>] = { v = 1, quill = … }`
  - [ ] first open on a fresh character: the title page with the two-part name and the
        help page; nothing else is written to SavedVariables until a share or a quill
        choice
- [x] The dev harness (#139, [testing.md](testing.md#testing-posture)), **first run
      2026-10-11:**
  - an AddOn's `Screenshot()` call writes a file (`Screenshots/WoWScrnShot_*.jpg`, the
    whole screen) and the tour moves on after each ✅ (7 of 7 shots, 0 Lua errors);
  - a Button's `:Click()` from an AddOn runs the book's tab and page handlers ✅;
  - **a reload from a timer is blocked** ❌: `C_UI.Reload()` (or `ReloadUI()`) from
    ILDev's timer did nothing, and the results were on disk only after a typed
    `/reload`. So every run needs one typed `/reload`, and **watch mode can't work on
    Forever** (its reload is the same call; the idle-logout question no longer matters);
  - measured in the dump: a line of `GameFontNormal` is 11.7 high, `GameFontNormalSmall`
    10, `QuestTitleFont` 18.3; text is 0.43 to 0.60 em a character (40 strings; the
    layout checks assume 0.6, [testing.md](testing.md#testing-posture));
  - the screen was 2133 × 1200 UI units (2560 × 1440 px), so the 976-wide book fits with
    room; the player frame (moved by the player to the bottom center) and the beta's
    Issue Reporter button drew over the tabs under the book, although the tabs are on
    `HIGH`.
- [x] The composer tour (`/ildev run composer` at an innkeeper), **2026-10-11:** it
      runs only while the gossip window is open (a first try without it was skipped,
      as designed), clicks the AddOn's own buttons and ends on the inn's page through
      Read ✅. **The inn page (#143) in the client:** the title, place and count hang 8
      apart; the rows' tops are 118, 148, 212 and 242 below the page's top (a heading,
      a signature, a heading, a note), exactly the layout checks' numbers ✅. The long
      cases (three phrase lines, a wrapped traveler line, a two-line inn name) aren't
      in this ledger: they rest on the layout checks

## Sources

- [Warcraft Wiki — World of Warcraft: Forever](https://warcraft.wiki.gg/wiki/World_of_Warcraft:_Forever)
- [Windows Central — Forever is Blizzard's take on Classic+](https://www.windowscentral.com/gaming/blizzard/world-of-warcraft-forever-is-blizzards-take-on-classic-revamping-vanilla-azeroth)
- [Blizzard Watch — Forever will be realmless](https://blizzardwatch.com/2026/09/13/world-warcraft-forever-will-realmless/)
- [Blizzard Watch — Forever's campfire system](https://blizzardwatch.com/2026/09/15/need-know-wow-forevers-campfire-system-works/)
- [Vice — Forever's camping system explained](https://www.vice.com/en/article/world-of-warcraft-forevers-camping-system-explained/)
- [Icy Veins — Addons in WoW Forever](https://www.icy-veins.com/wow-forever/news/addons-in-wow-forever-blizzard-devs-just-addressed-the-big-question/) (not fetched; headline only)
- [Blizzard forums — Housing in Forever?](https://us.forums.blizzard.com/en/wow/t/housing-in-forever/2347632)
