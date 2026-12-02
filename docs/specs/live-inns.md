# Spec: live inns — signing at any innkeeper the client recognizes

> **Summary:** the spike for #167. Lets a player sign the guestbook at **any** innkeeper
> the client recognizes (the binder gossip option's icon), not only those in `Data/Inns`,
> so the in-client walk (#12) becomes polish instead of the launch blocker. Covers
> recognition and fail-closed reads, the per-character **found-inn record** (built on
> #157's notes, PR #163), a deny-list hook for false positives, signing there and the
> DRAFT fallback name, sync at security-review depth (five options weighed; peers'
> entries accepted only at inns the receiver lists or found itself, plus a bounded,
> expiring fix for repeated asks), the collection, cosmetics and the book, the export and
> the JSON, what happens when a later `Data/Inns` lists a found innkeeper, a
> recommendation with its size and child tickets, and the maintainer's open questions.
> **Read when:** deciding #167; building any of its child tickets; touching how an
> innkeeper is recognized, the notes / found-inn record, `SyncProtocol` rule 16 or
> `decideWant`, or how inns outside `Data/Inns` count and show.

**Status:** DRAFT for the maintainer's decision (spike #167, written 2026-11-30; the
reviewer's findings applied the same day, verdict PASS with changes). **Not
self-approved:** it changes product scope (which inns can be signed, what counts toward
the collection, what the book shows) and the timing of #157, which are the maintainer's
calls ([Open questions](#open-questions-maintainer)). Nothing is built from it until he
answers. Player-facing lines in it are DRAFTs.
**Security-sensitive:** yes. The recommended sync option widens `SyncProtocol`'s
known-ID rule (rule 16) and changes `decideWant`. The reviewer applies security-level
scrutiny to [§3.4](#34-sync) and [§5](#5-security-notes) and tries hostile input of its
own on every child ticket that touches them.

Builds on (and, where a child ticket says so, amends):
[architecture.md → Security model](../architecture.md#security-model--the-riskiest-part-of-the-addon)
("Known IDs only"); [sync-ledger.md](sync-ledger.md) §3.3 (digest, `decideWant`), §4.4
(caps), §5.1 (validation table, rule 16); [sync-glue.md](sync-glue.md) §3.3.1, §3.5.4,
§3.5.5; [collection-cosmetics.md](collection-cosmetics.md) §3.1, §3.3, §3.6, §3.11;
[sign.md](sign.md) §3.3, §3.4, §3.8, §3.9; [book.md](book.md) §3.4, §3.5, §3.9;
[export.md](export.md) and [export-format.md](../export-format.md);
[data-json.md](data-json.md). **PR #163** (#157, branch `feat/157-inn-notes`; its spec
is `docs/specs/inn-notes.md` on that branch, not on `dev` yet, so it isn't linked here):
recognition by the binder icon, the zone and continent from the map chain, the notes
record, pruning, and the export's `notes` field.

Client facts relied on: [platform-forever.md → AddOns and the API](../platform-forever.md#addons-and-the-api)
(*Recognizing an innkeeper in live*: icon `132052` on every innkeeper and no other NPC;
`gossipOptionID` not stable; name text sources vary; `IsResting()` true at all eight;
NPC GUID form; no hidden values seen at NPCs, in combat or in a dungeon), *The game*
(camps grant rested status; whether a hearthstone binds at a camp and how camps show up
to the API are unknown), and the verification checklist's Collect and map items. Facts
it needs that aren't verified are in [§9](#9-in-client-checks).

Already decided (not reopened): *Inns only in v1*
([archive/decisions-2026-09.md](../archive/decisions-2026-09.md#2026-09-25--inns-only-in-v1));
peer data is untrusted and only a sender's **own** signatures are accepted; `Data/Inns`
changes only with an AddOn update; an inn the client doesn't name is `Unknown inn of <town>`,
never an invented name ([decisions.md](../decisions.md) 2026-11-30, superseding
2026-11-13's `<town> Inn`); #157 ships after the first tag
(decisions.md 2026-11-04; [§3.8](#38-overlap-with-157-and-pr-163) recommends changing
that, for the maintainer to decide); after the first release no `Data/Inns` record is
removed or renumbered.

---

## 1. Problem

A player can sign only at an innkeeper whose NPC ID is in `Data/Inns`, and that table
grows only from one maintainer's walk of the live client (#12): nine inns as of
2026-11-14 (twelve once the Southshore, Theramore and Nijel's Point PR merges), every one
Alliance or neutral. WoW: Forever launched on 2026-11-04 and the AddOn isn't released.
Shipped today, a Horde player could sign nowhere but Calmbreeze Inn, and an Alliance
player would find most inns silent, so release waits on the walk. Yet the client already
tells the AddOn everything it needs at every innkeeper: a stable NPC ID, the binder
option that marks an innkeeper in any language, and the zone and continent map IDs.
This spike lays out how a player could sign at any innkeeper the client recognizes,
safely: what is saved, how such signatures sync between players without opening the
known-ID rule to forged inn IDs, how they count and show, and what changes when the data
later learns the inn.

## 2. Scope

**In (this spec, no code):**
- Recognition, the found-inn record, signing at a found inn, sync, collection and
  cosmetics, the book, export and the JSON, overlap with #157, data updates.
- A recommendation, a rough size, and the child tickets ([§8](#8-recommendation-size-and-child-tickets)),
  written here, not filed.

**In (the feature, if the maintainer says go):** the child tickets of §8, including an
empty `Data/NotInns` deny-list hook ([§3.1.3](#313-false-positives-and-camps)).

**Out (scope guard):**
- **Camps** and any rest area that isn't an inn. Only a creature GUID is recognized, so
  a camp's fire, if it reaches the API as a game object, can never be found. Camps grant
  rested status and might bind a hearthstone, so a camp that exposes a *creature* with
  the binder option would be recognized; that is a release-blocking in-client check and
  has a data-only remedy ([§3.1.3](#313-false-positives-and-camps)).
- **Filling `Data/Inns`** (#12 continues as polish) and turning found inns into
  `Data/Inns` records automatically. The maintainer still adds records by hand.
- **Any free text from the client in SavedVariables, on the wire or in the export:** the
  NPC's name, the gossip text, an option's text, subzone or minimap text. A found inn
  holds integers and one two-value token (as #157's notes do).
- **Syncing the found-inn record** in any form. Only your own signatures travel, as
  today. (Sync still leaks one low-value bit about which innkeepers you've met, as it
  already does about your `Data/Inns` version; [§5](#5-security-notes).)
- **A wire format change** (`E1` stays; [§3.4](#34-sync)).
- **Zone seals for zones the data doesn't list:** a seal ID must be global, so only a
  `Data/Zones` record can carry one ([collection-cosmetics.md §3.5](collection-cosmetics.md#35-cosmetic-ids)).
- **Selecting a gossip option, confirming a bind, reading the bind location**
  ([security-checklist.md → The forbidden-API check](../security-checklist.md#the-forbidden-api-check)).

## 3. Approach

### 3.1 Recognition

**Listed innkeepers don't change:** the NPC ID from `UnitGUID("npc")` is looked up in
`Data/Inns` as today ([sign.md §3.9](sign.md#39-signlua-the-glue)), and nothing else is
read.

**An unlisted innkeeper** is recognized at `GOSSIP_SHOW` only when **all** of these
hold, read lazily in this order (each read happens only if the ones before it passed):

| # | Read | Rule | Source |
|---|---|---|---|
| 1 | `UnitGUID("npc")` | a creature GUID with a 1..7-digit NPC ID, no leading zero (`Ledger.npcFromGUID`, added by #163) | sync-ledger.md §5.2's pattern |
| 2 | `Data/Inns`, `Data/NotInns` | `rawget(ns.Data.Inns, id) == nil` (any record, primary or alias, counts as listed; the test rule 16 uses) **and** `rawget(ns.Data.NotInns, id) == nil` (the deny-list, [§3.1.3](#313-false-positives-and-camps)) | |
| 3 | `C_GossipInfo.GetOptions()` | among the first 32 options, an `icon` that is exactly the **number** `132052` (`InnNotes.isInnkeeper`) | the *Make this inn your home.* option, the binder icon |
| 4 | the map chain | `C_Map.GetBestMapForUnit("player")` then `C_Map.GetMapInfo(id).parentMapID`, at most 8 steps; the first Zone-type map is the zone, the first Continent-type map above it (or a World-type map reached first) the continent (`InnNotes.place`) | the same rule `Data/Inns`'s keys use ([collection-cosmetics.md §3.1](collection-cosmetics.md#31-places-inns-zones-continents)) |
| 5 | `UnitFactionGroup("npc")` | first return exactly `"Alliance"` or `"Horde"`, else absent (neutral or unreadable) | optional |
| 6 | `GetServerTime()` | an integer in `tMin`..`tMax` | |

Never by `gossipOptionID` (it differs per innkeeper), never by the option's text
(English only), its position in the list, or the NPC's name.

#### 3.1.1 Hidden and unreadable values fail closed

Every value is checked with `issecretvalue` (an `issecretvalue` that raises counts as
hidden) **before** it is compared, indexed or stored, as `Sign.lua` and #163's
`Notes.lua` already do. Outcomes:

| Unreadable or hidden | Outcome |
|---|---|
| the NPC GUID (or not a creature) | not an innkeeper: no buttons (today's behavior) |
| the options table, an option, or every option's `icon` | not recognized: no buttons |
| an `icon` that is a string, a float or anything but the number `132052` | not recognized (§9 check 1 confirms the client's type) |
| the map chain (a dungeon's `nil`, a hidden map value, no Zone, no Continent or World above it) | **recognized but unplaceable:** buttons show; a Sign click says `cannot_record` ([§3.3](#33-signing-at-a-found-inn)) |
| the NPC's faction | recorded without `faction` (counts as neutral, [§3.5](#35-collection-cosmetics-and-totals)) |
| the server time | recognized but not recordable now: `cannot_record` |

A recognized innkeeper is never signed at unless it is in the found-inn record: an inn
that can't be placed on the map can't be shown in the book or counted, so it isn't
signed.

#### 3.1.2 Cost

Step 2 stops every listed innkeeper before anything else is read. Every other creature
whose gossip opens (a vendor, a trainer, a quest giver) reaches step 3: at most 32
options are read and checked for the icon, which is where nearly all of them stop. Only
a recognized innkeeper goes on to the map chain (at most 8 steps), the faction and the
time. **This holds only after T1's adjustment:** #163's `Notes.lua` today reads the map
chain, the faction and the time for every unknown creature before `observe` looks at
the icons ([§3.8](#38-overlap-with-157-and-pr-163)).

#### 3.1.3 False positives and camps

The probe saw the binder icon on every innkeeper and on none of the other 106 NPCs
([platform-forever.md](../platform-forever.md#addons-and-the-api)). Two ways a non-inn
could still be recognized:
- **A camp.** Camps grant rested status, and whether a hearthstone can bind at one is
  unknown ([platform-forever.md → The game](../platform-forever.md#the-game)). If a camp
  of any tier exposes a **creature** whose gossip has the binder option, it would be
  found and signed at, and `IsResting()` would not stop it (a camp rests you too). So
  `IsResting()` is **not** a mitigation here. **§9 check 8 is release-blocking:** a camp
  of every tier exposes no creature with icon `132052`.
- **Some other creature that binds hearthstones** away from an inn (none seen).

**The remedy is data-only: `Data/NotInns`.** `Data/Inns.lua` gains
`ns.Data.NotInns = {}` (empty, shipped in T1), keyed by NPC ID with the value `true`. A
key there:
- stops recognition at step 2 (no buttons, no note);
- is dropped by `InnNotes.read` and therefore by `InnNotes.set` and `InnNotes.list`, so
  it leaves the found set, sync's `ctx.found`, the collection and the export;
- is removed from the saved record by the login prune, like an NPC the data lists.

So a camp NPC found after release is blocked by an AddOn update that adds one line, with
no code change. Signatures already made there stay in the ledger (own entries are never
dropped) and count as `unknown`. `NotInns` is not an inn record: `Collection.bind` and
the data JSON ignore it, and a key in both `Inns` and `NotInns` is a CI test failure.
`NotInns` keys follow the same "never removed after release" rule as records.

### 3.2 The found-inn record

**A found inn is a #157 note.** PR #163's record already holds exactly what signing
needs, so this spec reuses it unchanged in shape:

```lua
InnkeepersLedgerDB.global.notes[<owner GUID>] = {
  v = 1,
  items = {   -- (t, npc) ascending, npc unique, at most 200
    { npc = 3934, t = 1793800000, zone = 1413, continent = 1414, faction = "Horde" },
  },
}
```

From #163, unchanged: the note rule (`InnNotes.validNote`: exactly `npc`, `t`, `zone`,
`continent`, optional `faction`; integers in range; `zone ~= continent`); per character;
**first note wins** (a later visit changes nothing); **at 200 new innkeepers are not
recorded and nothing is evicted**; `read` reads at most 1 000 items of a tampered file;
a record that isn't a table, or whose `v` is an integer above 1, is never written,
while a table record whose `v` is missing or not an integer is replaced whole by the
next add (#163's `read`); an NPC that `Data/Inns` lists is dropped on read and pruned
from the saved file at login. This spec adds `Data/NotInns` to "dropped on read and
pruned" ([§3.1.3](#313-false-positives-and-camps)).

**What this spec adds to it:**
- **`InnNotes.set(rec, inns, notInns)`** (pure): a fresh `{ [npc] = true }` built from
  `read(rec, inns, notInns).items` (at most 200 keys, each an integer in 1..`innMax`),
  `{}` for an unreadable record. `Notes:Set()` (glue) returns the owner's set, cached
  for the session and rebuilt after every `"added"` and after the login prune. This one
  table is what signing ([§3.3](#33-signing-at-a-found-inn)) and sync ([§3.4](#34-sync))
  consult; nothing outside `Notes` writes to it, and each consumer reads it with
  `rawget`.
- **`Notes:Seen()` returns what it found** — `{ innkeeper = bool, found = bool,
  added = bool, npc = id }` — and is **called from `Sign.lua`'s `GOSSIP_SHOW` handler**
  (guarded) instead of from its own event frame, so the record is written before the
  buttons decide whether to show. Two frames on one event have no order we may rely on.
  It reads lazily in §3.1's order and **doesn't return before reading the options** when
  there is no owner or no `db.global` (#163 returns early there), so it can still report
  a recognized innkeeper that can't be recorded. On `added`, `Sign.lua` calls
  `ns.Sync:FoundChanged(npc)` (guarded; [§3.4.2](#342-asking-less-both-a-and-b-need-it)).
- **At the cap or with a record that can't be written** (not a table, or `v > 1`), a
  recognized but new innkeeper can't be recorded, so it can't be signed
  (`cannot_record`). An honest record stays far below 200: it holds only innkeepers the
  data doesn't list, and the data update that lists them frees the room.

**Why not in the ledger** (`ledgers[guid]`): a schema bump and a migration of every
ledger for data the ledger doesn't need, and one damaged note would make the whole
ledger read-only (#163's reasoning, kept). **Why not derive found inns from own
entries:** an entry has no zone, and the record must exist before the first signature
(and for innkeepers you met but didn't sign, which sync needs, §3.4).

**The ledger never depends on the record to keep a signature.** `addOwn` stores any
structurally valid entry ([sync-ledger.md §4.1](sync-ledger.md#41-entry-in-memory-and-in-storage)),
so an own entry at a found inn stays even if the record is lost; it is then `unknown`
(not shown, not counted) until the player talks to that innkeeper again or the data
lists it.

#### 3.2.1 When a later `Data/Inns` lists a found innkeeper

- **The note is pruned** at the next login and ignored before that (#163, three ways).
- **As a primary:** own entries at that NPC become ordinary listed entries: they count
  under the data's zone and continent, the inn takes the data's name, and its zone's
  completeness follows the data's marks. If the data's zone differs from the noted one,
  **the data wins** (the note is gone).
- **As an alias** of another inn: entries count for the primary
  ([collection-cosmetics.md §3.1](collection-cosmetics.md#31-places-inns-zones-continents));
  the book shows them on the primary's page. A player who signed both NPCs in one week
  keeps both (the weekly rule is per NPC ID; this is already documented).
- **In `Data/NotInns` instead:** the note goes the same way; own entries there become
  `unknown` ([§3.1.3](#313-false-positives-and-camps)).
- **Cosmetics are never taken away:** if a found inn that counted toward `inns n`
  ([§3.5](#35-collection-cosmetics-and-totals)) turns out to be an alias (or a denied
  NPC), the count drops but `earned` keeps every recorded unlock
  ([collection-cosmetics.md §3.6](collection-cosmetics.md#36-unlocks-and-earned-times)).
- **Stored foreign entries** at that NPC stay; they are now known through the data.

### 3.3 Signing at a found inn

**`GOSSIP_SHOW`** (`Sign.lua`), in order, each step guarded:
1. `guid = readNpc()`; `id = Ledger.npcFromGUID(guid)`; `nil` → hide both buttons, as
   today.
2. `id` is **listed** (`atlas.innOf(id) ~= nil`) or **already found**
   (`rawget(ns.Notes:Set(), id) == true`) → show both buttons (no options read).
3. Else, `seen = ns.Notes:Seen()` (guarded; an error counts as `{}`). `seen.found` →
   show both buttons (and on `seen.added`, `Sync:FoundChanged(id)`). `seen.innkeeper`
   without `found` → show both buttons; the session remembers `unrecorded = true`.
   Neither → hide both.

The buttons show at every recognized innkeeper, as at listed ones: a silently missing
button reads as a bug ([sign.md §3.3](sign.md#33-checks-and-reasons)).

**`SignFlow`** (pure) changes:
- `deps` gains `found`: a function returning the found set (`ns.Notes:Set()` in the
  real flow; tests pass fixtures). Anything but a table counts as `{}`.
- **`flow.innAt(guid)`** keeps taking a GUID (as today): `id = Ledger.npcFromGUID(guid)`,
  then `id` if it is listed (`atlas.innOf(id) ~= nil`, today's rule) **or**
  `rawget(found(), id) == true`; else `nil`. A listed NPC that `Collection.bind`
  excluded is not found either (#163 counts any `Data/Inns` record as known), so it
  still shows no button.
- `flow.check(s)`: step 3 becomes "`inn = flow.innAt(s.npc)` is not `nil`, else
  `cannot_record` when `s.unrecorded == true`, else `not_inn`". Steps 1–2 and 4–6
  (`no_ledger`, `readonly`, `clock`, `too_soon`, `not_resting`) are unchanged and in the
  same order. Faction is still not checked: you can only talk to innkeepers your faction
  may use.
- `flow.commit`: unchanged. Its "same inn" step re-reads the NPC GUID and calls
  `innAt`, so a found inn passes it; the entry is `{ inn = <NPC ID>, t, phrase, seal }`
  as for any inn. `Ledger.validEntry` and `addOwn` already accept any NPC ID in
  1..`innMax`.
- `flow.seals(s)`, `recordUnlocks`: unchanged, except that they pass the found list to
  `Cosmetics.unlocked` under package P2 ([§3.5](#35-collection-cosmetics-and-totals)).
- `flow.innName(id, places)`: a listed inn's data name as today; a found inn's
  **fallback name** (below), built from `places`, a map of map ID → display name the
  glue read.

**The composer** is unchanged: the same lists, the same seal row, its title and the
`added` line use `innName`. **The Read button** shows at a found inn and opens the
book on its page ([§3.6](#36-the-book)).

#### 3.3.1 The fallback name (DRAFT, the maintainer's)

**Answered 2026-11-30 (decisions.md):** no invented names, so N1's mechanics with the
wording `Unknown inn of <zone>` ("Unknown inn of The Barrens"); N2 and N3 are out. Read
`An inn in ` below as `Unknown inn of `. The options as weighed:

A found inn has no name in the data. Options:

| | Name | Stored | Pros | Cons |
|---|---|---|---|---|
| **N1 (recommended DRAFT)** | `An inn in <zone>` ("An inn in The Barrens"), with ` (2)`, ` (3)` added when one zone holds several found inns (numbered by `(t, npc)` in the record) | nothing: the zone's name is read from the client's map data when shown | no free text stored, synced or exported; always available; the client's own language | two inns in one zone are told apart only by a number; reads as a description, not a name |
| N2 | `<town> Inn`, the 2026-11-13 convention, from the subzone text read when found (minimap text if the subzone is empty) | one short client string in the record (a v2 record, validated) | reads like the listed DRAFT names ("Sentinel Hill Inn") | the text is sometimes already the inn's own name (at Farley the minimap reads "Lion's Pride Inn", giving "Lion's Pride Inn Inn"); fixing that needs English-only rules; stores client text |
| N3 | the innkeeper's name, `<NPC name>'s inn` | one client string | unique per innkeeper | reverses sign.md's "the NPC's name is never read or shown"; stores client text |
| N4 | `An unlisted inn` for every found inn, the zone shown only on the place line | nothing | simplest | every row in the list reads the same |

**N1's text rule.** The zone's name comes from `C_Map.GetMapInfo(zone).name` (and the
continent's, for the inn page's place line, unless `Data/Continents` names it), read by
the glue each time it builds a view, hidden-checked, and kept only if it is a string of
1..64 bytes that passes `Ledger.cleanText` with no byte below 32 and no `|`; else the
whole name is `An unlisted inn` (DRAFT). These names are displayed only: never stored,
sent, exported or put in a debug line. A non-English client shows its own zone names
beside the data's English inn names; accepted.

**New messages (DRAFT, `SignFlow.TEXT`):**

| Code | Line (DRAFT) |
|---|---|
| `cannot_record` | `This inn can't be added to your ledger right now.` |

Every other line is unchanged; `added` reads "You signed the guestbook of Unknown inn of
The Barrens." under the answer.

### 3.4 Sync

**Today** ([sync-ledger.md §5.1](sync-ledger.md#51-validation-table), rule 16) a peer's
entry whose `inn` isn't a key of the receiver's `Data/Inns` is skipped (its siblings are
kept).

**Mismatched digests already happen, mostly through our own eviction.** A HELLO carries
the digest of the sender's newest 40 own entries; the receiver compares it with what it
holds for that sender ([sync-ledger.md §3.3](sync-ledger.md#33-digest)). The main
existing source of a permanent mismatch is eviction: a receiver at the foreign cap
(3 000) or an inn's cap (150) has dropped some of the sender's entries and never
matches again. Version skew (a peer whose `Data/Inns` lacks an inn) is a rarer one. In
either case the receiver asks again on every HELLO round
([sync-glue.md §3.5.5](sync-glue.md#355-want)): every 20–25 minutes in a guild, on each
roster change in a group. Step 4 asks with `since` = the newest entry held, so the reply
is usually empty (nothing newer: `n == 0`, nothing is sent) or one small message. Today
that costs about one WANT per such sender per round, all session.

**Found inns would make this common and add a cost:**
1. **Their signatures don't reach anyone** (every receiver skips them).
2. **The asks get replies.** A sender's newest entries are often at found inns, so they
   are newer than what the receiver holds; each round's ask then fetches them again
   (one small reply, up to a large one), only to skip them again.

**Options:**

| | Receiver accepts a peer's entry at an inn not in its `Data/Inns`… | Crossing paths at unlisted inns | Security model | Storage | Wire | Size |
|---|---|---|---|---|---|---|
| **A** | never (rule 16 unchanged) | none until the data lists the inn | unchanged | unchanged | unchanged | small (the ask fix only) |
| **B (recommended)** | only if the receiver **found that innkeeper itself** (its found set) | yes, between players who both talked to that innkeeper (everyone who signed there did) | "known IDs" becomes "IDs known to this player": the data **or its own client's observation**; never a peer's claim | unchanged caps; the found set adds at most 200 IDs | unchanged | medium |
| C | always (any NPC ID in 1..`innMax`) | yes, with everyone; entries wait invisibly until the receiver finds the inn | drops "known IDs only" for `inn` | unchanged caps, but stored entries may name IDs that are no inn at all and are never shown | unchanged | small |
| D | always, but at most 10 of a signer's 40 slots at inns the receiver doesn't know | as C | as C, with a sub-cap | a new per-signer sub-cap | unchanged | medium |
| E | with the sender's zone and continent sent on each entry (protocol v2) | yes, and the receiver could place them | a peer's map claims become stored data | new fields | **v2** | large |

**B is recommended.** The crossing-paths moment happens at an inn both players have
been to, and signing requires talking to the innkeeper, so B delivers almost all of it.
The rule's spirit survives: an ID is accepted because this player's own client saw that
NPC show the binder option, never because a peer said so. **A** is the smaller variant
(signatures at found inns stay local until the data lists the inn, then travel on their
own: the sender's window changes nothing, the receiver simply starts accepting).
**C and D are rejected:** they delete the one check that ties a stored `inn` to a real
inn, and they store entries the player can't see (the book can't place an inn the
receiver hasn't found), which is exactly what a flooder wants. **E is rejected:** a
protocol bump before the first release for little gain over B, and it stores peers'
place claims.

#### 3.4.1 B in detail

- **`ctx.found`** (new, optional): `nil` or a table. Rule 2 ("context sane") adds:
  `ctx.found` is `nil` or a table, else `"ctx"`.
- **Rule 16** becomes: `rawget(ctx.inns, inn) ~= nil` **or** (`ctx.found` is a table and
  `rawget(ctx.found, inn) == true`). Phrase and seal checks are unchanged. A miss still
  skips only that entry (`rejected`), siblings kept.
- **`Sync`** (glue): `deps.found` is a function; for each message, `ctx.found` is set to
  its result inside `pcall` (a non-table or an error → `{}`) before
  `SyncProtocol.receive`. Real deps: `function() return ns.Notes:Set() end`. Nothing in
  `Sync` or `SyncProtocol` ever writes to the set.
- **Unchanged:** `ctx.inns` (still `Data/Inns`), `Ledger.validEntry` (`inn` is any
  integer in 1..`innMax`, already), `addForeign`, the caps of
  [sync-ledger.md §4.4](sync-ledger.md#44-caps-and-eviction) (40 per signer, 150 per
  inn, 3 000 in all, oldest evicted), the weekly rule, the rate limits, the own-signature
  rule, the wire format (`E1`). No protocol version bump.
- **Older peers** (an AddOn without B) skip entries at inns their data lacks, as today,
  and repeat their asks until they update.

#### 3.4.2 Asking less (both A and B need it)

Three pure additions to `SyncProtocol`, each bounded, each session-only, and each able
only to **remove** asks or **narrow** one, never to add traffic beyond today's limits.

**(a) Skipped inns.** `receive`'s ENTRIES result gains `skipped`: the entries skipped
**only** because rule 16's inn check failed (time window, phrase and seal all passed),
as `{ { inn = id, t = t }, ... }`, at most 5 per message (one message holds at most 5
entries). New `SyncProtocol.noteSkipped(memo, guid, skipped, now)`: `memo.skipped[guid]`
= `{ at = now, inns = { [inn] = <smallest t skipped there> } }`, at most **40 inns per
sender** (more are ignored), through `cappedSet` (1 000 senders, a record expiring 2 h
after its `at`, the same callback as (b)). `Sync` calls it after every ENTRIES result
from that sender.

**(b) `memo.tried`: at most twice per window, for 2 hours.** `newWantMemo()` returns
`{ asked = {}, seen = {}, tried = {}, skipped = {}, retry = {} }`. `decideWant` keeps
`memo.tried[guid] = { count, digest, n, at }`:
- **New step 2a** (after "nothing to fetch / in sync", before the per-peer cap): if
  `r = memo.tried[guid]` holds the same `count` and `digest`, `r.n >= 2`, and `r` hasn't
  expired → `nil`. We asked twice about this exact window and still can't match it (our
  eviction, or entries we won't accept).
- **Step 4** (the `since`) is unchanged: `0` only under the existing 10-minute rule,
  else the newest held `t`. So a repeated window costs two cheap asks, never a full
  reply; a receiver at the foreign cap asks an evicted peer at most twice and gets
  nothing back.
- **Step 6** (record): the same pair → `n + 1`; a new pair → `{ count, digest, n = 1,
  at = now }`; through `cappedSet` with 1 000 keys.
- **Expiry: 2 hours.** A record is treated as absent when `now < at` or
  `now >= at + 7200` (the `cappedSet` expired callback, which also prunes it). So asks
  resume after 2 hours, and **a lost reply can't stop sync for the session:** replies are
  lost through a failed hand-off (`SyncSchedule`'s `_replyStep` drops the rest of a reply
  when one message fails), a peer unresolved after a roster change, a peer logging out
  mid-reply, or a hostile flood saturating the 1 200-per-minute global receive limit.
  Without expiry, two such losses would stop asking a legitimate peer until relog; with
  it, at most for 2 hours.
- The bound is therefore "at most twice per `(sender, count, digest)` per 2 hours, or
  more after the 1 000-key table is cleared".

**(c) `FoundChanged(npc)`: narrow, targeted re-asks.** New
`SyncProtocol.foundChanged(memo, npc, now)`: for each sender `g` whose unexpired
`memo.skipped[g].inns[npc]` exists (a loop over our own table, at most 1 000 keys):
clear `memo.tried[g]`, set `memo.retry[g]` = that smallest skipped `t` minus 1 (or `0`
if that is below `tMin`), and remove `npc` from `g`'s skipped set. `decideWant` step 4
then uses `since = min(<newest held>, memo.retry[g])` once and clears the retry. So
finding a new inn re-asks **only** the senders known to hold entries there, from just
before those entries; a sender with nothing at that inn is not asked at all, and no
guild-wide full reply is triggered. `Sync:FoundChanged(npc)` (glue) calls it; `Sign`
calls that on a newly added note (§3.3).

The per-peer cap (2 WANTs per 10 minutes), suppression, the reply gates and the large
reply gate (one per channel per 5 minutes) are unchanged. `tried` also stops today's
eviction and version-skew churn, so it is worth landing even under a no-go.

### 3.5 Collection, cosmetics and totals

Whether found inns count is the maintainer's call. Two coherent packages:

**P1 — a shelf (smaller).** Found inns count nowhere: `Collection`, `Cosmetics` and the
export's `collection` don't change. The book shows them in their own section
([§3.6](#36-the-book)). Cost: a Horde player at launch could sign a dozen inns and see
"1 of 1+ inns signed" and earn nothing (no Wayfarer's seal at 5 inns), until the data
lists those inns.

**P2 — full members (recommended).** A found inn is an inn:
- `atlas.progress(own, faction, found)` and `set.unlocked(own, faction, kept, found)`
  gain an optional `found` argument: the found list (`InnNotes.list`, so denied NPCs are
  already gone), read with `rawget(t, i)` up to 200 items (one more read detects excess,
  which is ignored), each item re-checked with the note rule's integer and range tests
  (`Collection` can't load `InnNotes`, which comes later in the TOC). A `nil` or
  non-table `found` is `{}`, so every existing call and test is unchanged.
- **A found item counts only if** its `npc` isn't an inn the atlas keeps (`innOf(npc) ==
  nil`; data wins), it isn't a duplicate (first wins), its `zone` isn't a kept continent
  key and its `continent` isn't a kept zone key (one map, one role,
  [collection-cosmetics.md §3.2](collection-cosmetics.md#32-record-rules) rule 6). It
  is **open** if it has no `faction` or its faction is the player's (as for listed
  inns).
- **Placement:** in its `zone` if that zone is a kept data zone (and then under the
  data's continent, ignoring the note's); else in a **found zone** keyed by its zone map
  ID, under the data continent if `continent` is kept, else a **found continent** keyed
  by its map ID. Found zones and continents have no name in the data (the book reads
  the client's, [§3.6](#36-the-book)) and **no seal**.
- **Counts:** it joins `signed`, `total`, its zone's and continent's `signed`/`total`,
  and `inns[npc]` (with `found = true`), exactly as a listed inn does. Own entries at it
  no longer count as `unknown`.
- **Completeness fails closed:** any zone or continent holding a counted found inn is
  `complete = false`, and so is the result's `complete` whenever one counts. So no `done`,
  no zone seal, no `zones n`, no `continent` quill and no Innkeeper's seal can come from
  a found inn, and a data zone marked complete loses its seal chance for that player
  while a found inn sits in it (most likely a replaced NPC that should be an alias;
  the data update fixes it). Only `inns n` (Wayfarer's seal at 5, Traveler's quill at
  10, Owl-feather quill at 20) counts found inns.
- **Derived times** stay the `t` of the player's own entries
  ([collection-cosmetics.md §3.6](collection-cosmetics.md#36-unlocks-and-earned-times)),
  so a consumer's check still holds.
- **Every caller passes the same list:** `SignFlow` (`seals`, `recordUnlocks`), `Core`'s
  login recording, `BookView`, `Core:ExportString`.

Not a security boundary: the found record is the player's own SavedVariables, like
`own` and `earned`; tampering with it can unlock only what forging own entries already
could ([collection-cosmetics.md §5](collection-cosmetics.md#5-security-notes)). Seals
earned this way are ordinary catalog seals, so peers accept sealed entries as today.

### 3.6 The book

Under **P2 (recommended)**, found inns join the Inns tab's tree where they belong
([book.md §3.4](book.md#34-the-inns-tab)):
- `BookView` gets the found list and a `places` map (map ID → name, read by the glue as
  in §3.3.1, at most 400 names) in the situation `s`; the place tree is merged per build
  (at most 200 more inns), not once in `new`.
- A found inn's row is its fallback name; found zones and continents take the client's
  names (or DRAFT `Unknown lands` when unreadable), ordered by name in byte order like
  the rest; every row holding a found inn carries `TEXT.more` ("signed 2 of 2+"), since
  it is never complete.
- Its **inn page** is a normal page: title = fallback name, place = "<zone>,
  <continent>", the stamp, your signatures, travelers'. `nav.inn` normalizes to a
  listed primary **or** a found NPC ID.
- **Stamps** ([book.md §3.5](book.md#35-the-collection-tab)): found inns are stamps in
  their continent's pages.
- **Seals list:** unchanged (found zones have no seal).

Under **P1**, the same rows go in one trailing section of the list, headed (DRAFT)
"Found on your travels", grouped by the client's zone names, with inn pages as above
and no counts; stamps unchanged.

Bounds ([book.md §3.9](book.md#39-bounds-and-readiness)): at most 200 found inns and 400
names per build; the inn page's reads are unchanged (one group, one NPC ID for a found
inn). The layout checks (`spec/layout_spec.lua`) must hold the longest fallback name
(`Unknown inn of ` + a 64-byte zone name + ` (12)`), on the inn page's title **and its
stamp** (about 29 characters on two lines today; `spec/layout_spec.lua`'s shipped-names
test); if it doesn't fit, the implementer reports the measured width rather than
shrinking the font.

### 3.7 The export and the JSON

- **Entries** (own, and opted-in travelers') may carry an `inn` that isn't in
  `docs/data/forever.json`. That was always possible (a newer AddOn's data); now it is
  common.
- **`notes`** (#163's optional field, added to v1) lets a consumer place entries at
  found inns by `npc` → `zone`, `continent`. Travelers' entries at found inns can be
  placed too when their inn is noted, since a receiver accepts only inns it lists or
  found (B). Entries stored before a found record was lost (damaged) name an `npc` in
  neither; a consumer shows them as an unnamed inn or ignores them.
- **Privacy: under live inns, a full `notes` is a location history.** #157 put every
  note in every default export. Once every innkeeper you talk to is noted, that becomes
  up to 200 innkeepers, each with a first-seen `t`, including inns you visited and never
  signed. **Recommended (reopening #157's question 3, Open question 8): export only the
  notes an exported entry references** (own entries always; travelers' entries only when
  the player opts in to travelers). That carries no place the export didn't already
  reveal through an entry. The alternative is to export every note but **drop `t`**.
  Either way the Share page's DRAFT description follows. (Under referenced-only and P2,
  a `byZone` key may be a found zone whose only found inns are unsigned, so no note
  names it; a consumer shows it unnamed.)
- **Under P2,** `collection`'s `signed`/`total` and its `byZone`/`byContinent` include
  found inns, and those maps may hold map IDs that aren't in the JSON (found zones and
  continents). The fields' meaning ("open inns signed / all open inns") is unchanged:
  found inns are open inns, and `done` was already absent while the data is partial. So
  **the format stays v1.** But three published contract lines become false and are
  amended in T6 ([§4](#4-data-model-changes)):
  1. [data-json.md §3.2](data-json.md#32-schema-v1), *Versioning*: "the newest file
     renders any export; an ID missing from it means an AddOn newer than the file wrote
     the export" → "the newest file renders every ID the data defines. An inn, zone or
     continent ID missing from it was written either by a newer AddOn or for an inn the
     player found that the data doesn't list (see the export's `notes`)."
  2. [export-format.md → Notes](../export-format.md#notes), first bullet: "An entry's
     `inn` is an innkeeper NPC ID from `Data/Inns`" → "…from `Data/Inns` (possibly an
     alias), or the NPC ID of an innkeeper the player found that the data doesn't list;
     `notes` places it when present".
  3. export-format.md → Notes, the paragraph "Phrase and inn IDs refer to the tables
     shipped…; zone and continent keys … to `Data/Inns`'s `Zones` and `Continents`" →
     adds: "except found inns and the zones and continents only they occupy, which the
     data doesn't name; `total` and the `byZone` / `byContinent` counts include them,
     so `byZone` totals need not match the data's inns".

  The reviewer of T6 confirms this reading keeps v1; if not, P2 keeps `collection`
  data-only and the book alone counts found inns.
- **`docs/data/forever.json`:** unchanged. Found inns aren't data, and `Data/NotInns`
  isn't published (it names no inn).

### 3.8 Overlap with #157 and PR #163

#157 notes unknown innkeepers so the maintainer can add them; this spike signs at them.
Both need the same recognition, the same place rule and the same per-character record,
and #163 builds all three (reviewed, held until after the first tag by the 2026-11-04
decision).

| | Option | Verdict |
|---|---|---|
| **M1 (recommended)** | **Merge #163 as the base**, adjusted (below), then build this feature on it | keeps reviewed work; one record for one fact |
| M2 | Keep them separate: #163 notes, a second record for found inns | two records saying the same thing; two prunes; disagreement possible |
| M3 | Close #163 and rebuild inside this feature | discards reviewed code and tests |

**Adjustments to #163 under M1** (T1):
- **No own event frame:** `Sign.lua` calls `Notes:Seen()`, which returns
  `{ innkeeper, found, added, npc }` (§3.2).
- **Lazy reads in §3.1's order:** #163's `Notes.lua` builds the whole situation
  (options, map chain, faction, time) for every unknown creature before `observe`
  checks the icons; under M1 the options are read first and the rest only for a
  recognized innkeeper (§3.1.2). (`observe` already checks the icons before the record
  is read; the record read stays after it.)
- **No early return before the options:** #163 returns when there is no owner GUID or
  no `db.global`; under M1 it still reads the options and reports `innkeeper`, and
  skips only the write.
- **`Data/NotInns`:** the empty table ships; recognition, `read`, `set`, `list` and the
  prune honor it (§3.1.3).
- **`InnNotes.set` and `Notes:Set()`** are added.
- **The export's `notes`:** as the maintainer answers Open question 8 (recommended:
  referenced-only, §3.7), and the Share page's DRAFT description to match.
- Names stay (`InnNotes`, `Notes`, `notes`): renaming buys nothing and touches a
  reviewed PR.

**Timing:** if the maintainer wants live inns in the first tag, #163 lands before it,
which **supersedes the 2026-11-04 entry's timing** (#157 "ships in the first release
after launch"). That is his decision; under a no-go, #163 keeps its current timing.

### 3.9 Rejected alternatives (one line each)

- **Ship with the partial `Data/Inns` and no live inns:** Horde players can't sign at all.
- **Wait for the walk:** the walk is one person's play time; launch slips for weeks.
- **Recognize by `gossipOptionID`, option text, position or NPC name:** unstable or
  localized ([platform-forever.md](../platform-forever.md#addons-and-the-api)).
- **Rely on `IsResting()` to keep camps out:** camps rest you too.
- **Sign without a map read:** an unplaceable inn can't be shown, counted or exported
  usefully.
- **A found-inn list inside the ledger's saved table:** schema bump and migration, and
  one bad note would lock the ledger.
- **Sync options C, D, E:** [§3.4](#34-sync).
- **`FoundChanged` clearing `tried` for every peer, with a full second ask:** a
  guild-wide 40-entry re-broadcast each time anyone finds an inn.
- **`tried` without expiry:** two lost replies would stop sync with a legitimate peer
  for the session.
- **Sync the found record itself:** peers' place claims become our data; out of scope.
- **Zone seals for found zones:** a seal ID must be global and on the wire; only data
  can allocate one.
- **Counting found inns toward place rules:** a partial atlas would hand out "every inn"
  rewards for good ([collection-cosmetics.md §3.11](collection-cosmetics.md#311-completeness-marks-amended-2026-10-07-110)).
- **Evicting old found inns at the cap:** would orphan signatures' places.
- **Fallback names N2–N4:** [§3.3.1](#331-the-fallback-name-draft-the-maintainers).

## 4. Data model changes

- **SavedVariables:** `InnkeepersLedgerDB.global.notes` from #163 (new table, record
  `v = 1`). **No change to the ledger's schema (stays 1), no migration:** the table is
  new; a missing table or record reads as "nothing found". Own entries at found inns use
  the existing entry shape. The book's record is unchanged. Under N2 or N3 only, the
  notes record would gain a string field, which means a `v = 2` record and a migration
  step (v1 items carry over with no name); N1 needs none.
- **Shipped data:** `ns.Data.NotInns = {}` in `Data/Inns.lua` (empty; §3.1.3).
- **Wire format:** unchanged (`H1`/`W1`/`E1`). Rule 16 accepts more on the receiving
  side (B); nothing new is sent.
- **Runtime only (session):** `memo.tried`, `memo.skipped`, `memo.retry` (each ≤ 1 000
  senders, `tried` and `skipped` records expiring after 2 h, `skipped` ≤ 40 inns per
  sender); `Notes:Set()`'s cached set.
- **Export:** v1 stays. `notes` as #163 defines it, narrowed as Open question 8 decides
  (recommended: referenced-only); under P2 the `collection` reading of §3.7.
- **`docs/data/forever.json`:** unchanged.
- **Docs the child tickets update:**
  - architecture.md: Signing flow step 2 ("or found"); Security model → Known IDs only
    ("or an innkeeper this player's own client recognized").
  - sync-ledger.md: §5.1 rules 2 and 16 and the ENTRIES result's `skipped`; §3.3
    (`tried`, `retry`, step 2a, expiry); §5.1a (`newWantMemo`, `noteSkipped`,
    `foundChanged`).
  - sync-glue.md §3.3.1 (`deps.found`, `noteSkipped` after ENTRIES, `FoundChanged`).
  - sign.md §3.2, §3.3, §3.8, §3.9.
  - collection-cosmetics.md §3.1 (`NotInns`), §3.3 and §3.8 (`found`).
  - book.md §3.2–§3.5.
  - **data-json.md §3.2's Versioning sentence**, export-format.md → Notes (two
    places) and `notes` (§3.7's three amendments, all in T6).
  - platform-forever.md checklist ([§9](#9-in-client-checks)); status.md.
  - decisions.md: one entry per decision the maintainer makes, plus *Rule 16 accepts
    innkeepers the player found* (with §3.4's rejected options) and *`decideWant` asks
    a window at most twice per 2 hours*; `CHANGELOG.md`.

## 5. Security notes

**Flag for the reviewer: security-level review of §3.4 (rule 16, `ctx.found`,
`decideWant`, `noteSkipped`, `foundChanged`), the found set's construction,
`Data/NotInns`, and every new client read.**

- **Untrusted input stays untrusted.** Nothing a peer sends can add to the found set.
  The set is built only from this client's own `GOSSIP_SHOW` reads of a creature GUID
  plus the binder icon plus a readable map chain, minus `Data/NotInns`. A test asserts
  that after any sequence of hostile messages the notes record and the set are
  unchanged.
- **Own-signature rule:** unchanged. Signer and name still come only from the resolved
  sender; rule 17 is untouched. A relayed copy of B's entry at a found inn is stored
  under the relayer, as today.
- **Forged inn IDs:** an entry at an NPC ID in neither the data nor the receiver's found
  set is skipped (siblings kept), exactly as today. An entry at a found NPC ID is
  accepted with the same trust as one at a listed inn: a modified client can already
  claim a signature at any known inn.
- **Storage caps:** unchanged and still binding: 40 per signer, 150 per inn (per NPC
  ID), 3 000 foreign in all, oldest evicted, the weekly rule per `(signer, inn, week)`.
  A hostile signer still stores at most 40 entries. The found set adds at most 200 IDs
  per character, and the notes record is capped at 200 items, read at most 1 000.
- **Rate limits and size caps:** unchanged (40 messages and 80 entries per sender per
  minute, 1 200 overall; 255 bytes, single messages, charset first).
- **`ctx.found` handling:** read with `rawget` only; a value counts only when exactly
  `true` and the key is an integer that already passed rule 11's range; a non-table is
  `{}` in `Sync` and `"ctx"` in `SyncProtocol` (a caller bug); `SyncProtocol` never
  iterates it or writes to it, so a huge or hostile table can't cost work, run a
  metamethod or leak.
- **The memo** (`tried`, `skipped`, `retry`): keyed by resolved sender GUID, at most
  1 000 senders each, session only; `tried` and `skipped` records expire after 2 h;
  `skipped` holds at most 40 inns per sender, recorded only for entries that passed
  every check but the inn's (so junk can't fill it), and a sender can fill only its own
  slot. Every addition only removes or narrows asks: a hostile peer churning its digest
  gets new pairs, still under the per-peer cap of 2 WANTs per 10 minutes; a hostile
  peer can stop us re-asking it, which costs only its own entries, for at most 2 hours.
  `foundChanged` loops over our own table (≤ 1 000 keys) once per newly found inn, and
  re-asks only senders that sent entries at that inn, from just before them.
- **A known, low-value oracle (B):** a peer can put an entry at NPC X in its own window
  and watch whether we keep asking (we stop once we hold it, which happens only if we
  found X). That leaks one bit, "has this player met innkeeper X", per HELLO round,
  limited by the per-peer ask cap and by `tried`. The same oracle exists today for which
  `Data/Inns` version a player runs. Accepted.
- **Hidden values:** every client value in §3.1 is hidden-checked before use; a hidden
  value is a skip or `nil`, never a guess ([sync-ledger.md §5.2](sync-ledger.md#52-hidden-secret-values-and-identity)).
  Map names are checked the same way before display.
- **Text safety:** nothing new is stored as text. Map names (N1) are displayed only, as
  plain text, after the §3.3.1 rule (`Ledger.cleanText`, no control byte, no `|`, 1..64
  bytes); they never reach SavedVariables, the wire, the export or a debug line. Chat
  lines are built by concatenation, never `format` or `gsub` with data.
- **Forbidden APIs:** reading gossip options and map info only. Nothing selects an
  option, confirms a bind or reads the bind location (#163 adds it to the list).
  `C_GossipInfo` and `C_Map` join `.luacheckrc`'s globals (#163). No allow-list widens.
- **Scope:** creature GUIDs only, so a game object is never found. A camp exposing a
  binder creature is a release-blocking in-client check (§9 check 8), with
  `Data/NotInns` as the data-only remedy ([§3.1.3](#313-false-positives-and-camps)).
  `IsResting()` is not a scope guard.
- **Privacy:** the export's `notes` narrowed as §3.7 recommends.
- **Quiet failure:** every handler guarded; debug lines carry our codes and integer NPC
  IDs only.

## 6. Test plan

Per child ticket ([§8](#8-recommendation-size-and-child-tickets)); busted, fixed times,
hostile stand-ins as in [sync-ledger.md §5.2](sync-ledger.md#52-hidden-secret-values-and-identity),
coverage floors unchanged (95% `SyncProtocol`, 90% `InnNotes`, `SignFlow`,
`Collection`, `Cosmetics`, `BookView`).

**T1 (#163 adjusted):** #163's tests, plus:
- `InnNotes.set` → exactly the valid unknown NPC IDs as `true`, fresh table each call,
  `{}` for a non-table or newer record, at most 200 keys from a 1 000-item tampered
  record.
- `Data/NotInns`: a denied NPC with the binder icon → not recognized, `GetOptions` not
  called; a saved note for a denied NPC → dropped by `read`, absent from `set` and
  `list`, removed by the login prune; a key in both `Inns` and `NotInns` fails the
  real-data test; the shipped table is empty.
- `Notes:Seen()` returns `found` + `added` for a new innkeeper, `found` alone for an
  already-noted one, `innkeeper` without `found` at the cap, with an unwritable record,
  with no map chain, with a hidden clock, and with no owner or no `db.global`; neither
  for a vendor.
- **Lazy reads:** at a vendor, `GetBestMapForUnit`, `GetMapInfo`,
  `UnitFactionGroup("npc")` and `GetServerTime` are not called (spies); at a recognized
  innkeeper they are.
- `Notes` has no event frame of its own; `Notes:Set()` is rebuilt after `"added"` and
  after the prune.
- The export's `notes` per Open question 8's answer: referenced-only → a note no
  exported entry references is absent; a traveler's entry's note appears only when
  travelers are opted in.

**T2 (signing):**
- `SignFlow`: `innAt(guid)` finds a listed inn, a found inn, neither; a non-creature GUID
  → `nil`; a found set that's a string, a raising table or a stand-in counts as empty; a
  found NPC that `Data/Inns` lists (stale set) resolves as listed. `check` order:
  `cannot_record` only when `unrecorded`, and after `readonly`, before `clock`; every
  existing case unchanged. `commit` at a found inn → `"added"` and an entry with the
  NPC ID; the NPC changed to a different found inn mid-compose → `changed`; `too_soon`
  at a found inn in the same week; `innName` under N1: one found inn, two in one zone
  (` (2)` by `(t, npc)`), an unreadable or unsafe zone name (a `|`, a control byte, a
  right-to-left override, 65 bytes, a hidden stand-in) → `An unlisted inn`.
- **Round trip:** an entry signed at a found inn, through `encodeEntries`, into a peer's
  `receive` that found the same NPC → stored; into one that didn't → `rejected`, and the
  result's `skipped` names it.
- `Sign.lua` under the stub: an unknown innkeeper (binder icon, readable chain) → note
  written, `Sync:FoundChanged` called once with its NPC ID, both buttons shown, Sign
  opens the composer, commit adds the entry; the same innkeeper again → no options read,
  no second note, no `FoundChanged`, buttons shown; the icon as a string → no buttons;
  no chain (a dungeon's `nil`) → buttons, click prints the `cannot_record` line; the
  record at 200 → the same; a vendor → no buttons, `GetOptions` called but nothing
  written; a listed innkeeper → `GetOptions` not called; `Notes:Seen` raising → buttons
  hidden at an unknown innkeeper, still shown at a listed one, one debug line; nothing
  is sent by signing but `WindowChanged`; no gossip action stub called.

**T3 (sync), hostile cases named:**
- Rule 2: `ctx.found` a string or a number → `"ctx"`; `nil` → accepted (old behavior);
  a table whose metatable raises on every operation → processed normally, and no
  metamethod runs (rule 16 uses `rawget`).
- Rule 16: an entry at a found NPC → added; at an unknown NPC → rejected, its four
  siblings kept; `found[npc] = 1`, `"true"`, a table → not found; a found set with
  10 000 junk keys (strings, floats, stand-in tables) → only exact integer hits; the set
  deep-equal before and after `receive`. **No iteration** is a source-level rule
  (Lua 5.1 has no `__pairs`, and `next` runs no metamethod, so a runtime spy can't see
  it): `SyncProtocol.lua` never passes `ctx.found` to `next`, `pairs`, `ipairs`,
  `unpack` or `#`, checked by a grep in `spec/sync_protocol_spec.lua` and by the
  reviewer.
- `skipped`: only entries failing on the inn alone are listed (one with a bad phrase or
  seal and an unknown inn is not); at most 5; absent or empty when nothing was skipped.
  `noteSkipped`: keeps the smallest `t` per inn; ignores the 41st inn of a sender;
  1 001 senders → pruned then cleared; expired records ignored; bad arguments → no
  throw, no write.
- **Flooding:** one signer sends 200 entries at 40 found NPCs over 10 minutes → at most
  40 stored, the rate limiter drops the excess, the weekly rule rejects repeats; 40
  signers at one found NPC → the per-inn cap of 150 holds; the total cap holds.
- **Relayed and forged:** A sends B's entry at a found inn → stored under A only; an
  entry at a found NPC with an unknown phrase or seal → rejected.
- **Replay:** the same ENTRIES 1 000 times → storage unchanged.
- `decideWant` with `tried`: same pair → ask (since = newest held), ask (since = newest
  held), then `nil`; after 7 200 s → asks resume; a new pair → asks again; another peer
  unaffected; `now` jumping back below `at` → treated as expired; 1 001 keys → cleared;
  the per-peer cap still binds when pairs churn; with `retry` set → `since` is the
  smaller of the two, once; every existing `decideWant` test passes (with the new memo
  shape).
- `foundChanged`: clears `tried` and sets `retry` only for senders whose skipped set
  holds that NPC; an unrelated NPC → nothing changes; expired skipped records ignored;
  a `retry` below `tMin` becomes `0`.
- **Harness** (`spec/helpers/sync_harness.lua`):
  - A receiver at the foreign cap (3 000) holds an evicted subset of peer P's entries →
    over 10 simulated guild HELLO rounds within 2 hours it sends P at most two WANTs,
    both with `since` = newest held, and P sends no ENTRIES in reply.
  - **Two lost replies:** B asks A twice, both replies dropped by the harness → B stops;
    after 2 simulated hours B asks again and the reply lands → B holds A's window.
  - A signs at found NPC X; B hasn't found X → at most two WANTs for that window, then
    none; B finds X (`FoundChanged(X)`) → B asks A once, with `since` just below A's
    entry at X, and holds it; a third peer C with no entries at X gets no WANT.
  - `FoundChanged` for an NPC no sender has skipped → no WANT at all.
  - A client on an "older" ctx (no `found`, no `tried`) keeps today's behavior.
- `Sync`: `deps.found` raising or returning junk → `ctx.found = {}` and the message is
  still processed; `realDeps.found` returns `ns.Notes:Set()`; `noteSkipped` is called
  after an ENTRIES result with `skipped`; `FoundChanged` raising inside → one debug line.

**T4 (collection, P2):** `progress` with no `found` deep-equals today's result for every
fixture; a found inn in a kept zone → that zone's counts include it, `complete = false`,
no `done`, its seal not derived; in a new zone under a kept continent; in a new zone
under a new continent; a found `npc` that the atlas keeps (data wins) → ignored; a
duplicate `npc` → first counted; `zone` equal to a kept continent key → skipped and
counted `unknown`; another faction's found inn → `open = false`; 201 items → 200 read;
items with each bad field → skipped; hostile `found` arguments (raising table, stand-ins)
→ never throws. `unlocked`: five signed found inns → seal 1 at the fifth `first`; a
found inn becoming an alias in a later bind → the kept floor keeps seal 1; no zone seal,
`continent` quill or Innkeeper's seal from a found inn.

**T5 (book):** the list holds found inns under kept zones and under found zones with
client names, every such row with `TEXT.more`; an unreadable name → `Unknown lands`;
paging repeats headers as today; a found inn's page shows own and foreign entries;
`nav.inn` set to a found NPC builds its page, to an unknown NPC → help page; stamps
include found inns; the layout check with the longest fallback name; the Read button at
a found inn opens its page.

**T6 (export and docs):** an export with own entries at found inns and `notes`
round-trips through the test-only decoder; under P2 `collection` counts them and
`byZone` holds the found zone; the privacy walk still passes, and with referenced-only
notes no unsigned found inn appears; `GOLDEN_F` unchanged (no found inns in F). The
three contract amendments of §3.7 are in data-json.md and export-format.md.

## 7. Acceptance criteria

Overall (each child ticket checks its own part):
- [ ] The maintainer's answers to [Open questions](#open-questions-maintainer) are in
      decisions.md, and this spec's Status says which options were chosen.
- [ ] An unknown innkeeper is recognized only by a creature GUID not in `Data/Inns` or
      `Data/NotInns`, the binder icon as the number `132052` and a readable map chain,
      read lazily in that order; every hidden or unreadable value fails closed as §3.1.1
      says.
- [ ] `Data/NotInns` ships empty, and a key there blocks recognition and leaves the
      found set, the collection and the export at the next login.
- [ ] Found inns live in #163's notes record (≤ 200, first wins, no eviction, pruned when
      the data lists or denies the NPC); the ledger's schema stays 1.
- [ ] A player can sign at a found inn with every check of sign.md §3.3 (plus
      `cannot_record`), and the entry is a normal own entry.
- [ ] Under B, rule 16 accepts an entry at an inn the receiver lists or found, and
      nothing else; the found set is never written from peer data; caps, rate limits,
      the own-signature rule and the wire format are unchanged.
- [ ] `decideWant` asks about one `(sender, count, digest)` at most twice per 2 hours
      (or more after the 1 000-key memo is cleared), never with a full `since = 0`
      because of `tried`; a newly found inn re-asks only senders that sent entries
      there.
- [ ] Under P2, found inns count in `signed`, `total`, their places and `inns n`, never
      make a place complete, and earn no place rule; with no `found` every result is
      unchanged.
- [ ] The book shows found inns (tree or section, as chosen) with the chosen fallback
      name; no client text is stored, sent or exported.
- [ ] The export's `notes` follows the answer to Open question 8; data-json.md and
      export-format.md carry §3.7's three amendments; the format stays v1.
- [ ] Every test of §6 exists and passes; `busted`, `luacheck .`, `check-apis.sh`,
      `check-libs.sh`, `check-links.sh`, coverage and the data JSON check are green.
- [ ] The reviewer did a security-level review of §3.4 and §5 and tried hostile input of
      its own (forged IDs, floods, junk found sets, digest churn, lost replies).
- [ ] §9's checks are on the platform-forever.md checklist and in status.md's in-client
      batch; check 8 (camps) is marked release-blocking.

## 8. Recommendation, size and child tickets

**Recommendation: go, with B for sync, P2 for counting, N1 for the name (DRAFT), M1
for #157, and referenced-only `notes` in the export,** in the first tag. It turns the
walk from a launch blocker into polish (names, aliases, completeness marks), gives
Horde players a working AddOn at launch, and keeps the security model's core rule in a
narrower but still own-observation form. The risky parts are named:
- the icon's raw type is unverified (if it's wrong, recognition fails closed and the
  AddOn behaves as today);
- **camps** could expose a binder creature; §9 check 8 must pass before release, and
  `Data/NotInns` is the data-only remedy if one appears later;
- P2's `collection` reading needs the T6 reviewer's agreement (§3.7);
- sync between two live players is still untested in the client.

**Smaller variants**, in the order they cut:
1. **A instead of B:** signatures at found inns stay local until the data lists the inn.
   Drops T3's rule-16, `skipped` and `foundChanged` parts (keeps `tried` with expiry).
   About one session less.
2. **P1 instead of P2:** found inns count nowhere and sit on a shelf. Drops T4, shrinks
   T5. About one session less.
3. **No-go:** #163 keeps its timing; launch waits on the walk. T3's `tried` with expiry
   is still worth landing (it stops today's eviction churn).

**Rough size (B + P2):** about **6 agent sessions** after the maintainer answers,
roughly 1 800–2 300 changed lines including tests. The review's changes add about half
a session: mostly T3 (`skipped`, `retry`, expiry and their harness cases, now the
largest ticket) and T1 (lazy reads, the early-return change, `NotInns`, the narrowed
`notes`); T6 gains the data-json.md amendment. Each ticket is one session:

| Ticket | What | Size | Depends on |
|---|---|---|---|
| **T1** `feat` `area:ledger` | Land #163 adjusted for M1 (§3.8): rebase on `dev`; no own frame, `Notes:Seen()` returns its result and is called from `Sign.lua`; lazy reads; no early return before the options; empty `Data/NotInns` honored by recognition, `read`, `set`, `list` and the prune; `InnNotes.set` / `Notes:Set()`; `notes` per Open question 8 | M | maintainer: M1, timing, question 8 |
| **T2** `feat` `area:ui` | Signing at found inns (§3.3): `SignFlow` `found` dep, `innAt(guid)`, `cannot_record`, `innName` with the fallback name, `Sign.lua`'s `GOSSIP_SHOW` order and `FoundChanged` call, the Read button, map-name reads | M | T1; maintainer: N1–N4 |
| **T3** `feat` `area:sync` (security) | `memo.tried` with 2 h expiry (§3.4.2 b); under B, `ctx.found` and rule 16 (§3.4.1), `skipped` / `noteSkipped` (a), `foundChanged` / `retry` (c), `Sync`'s `deps.found` and `FoundChanged`; architecture.md's security model amended | M+ | T1 (set); lands **with or before** T2's release (else repeated asks with replies) |
| **T4** `feat` `area:ledger` | P2: `found` in `Collection.progress` and `Cosmetics.unlocked`, every caller passes it (§3.5) | M | T1; maintainer: P1/P2 |
| **T5** `feat` `area:ui` | The book (§3.6): found inns in the tree (or the shelf), inn pages, stamps, client names, layout checks | M | T2, T4 (P2) |
| **T6** `docs` `area:export` | §3.7's three amendments (data-json.md §3.2 Versioning; export-format.md Notes' first bullet; export-format.md's "IDs refer to the tables" paragraph), export.md and export-format.md for entries at found inns, `notes` and (P2) `collection`; CHANGELOG; status.md | S | T1, T4 |

## 9. In-client checks

Needs the live client (a maintainer gate). Items 1–3 are new client facts this spec
relies on; none blocks building (the stub stands in), but items 1, 2 and 8 must pass
before the release leans on the feature. **Item 8 is release-blocking.**
1. **The option's `icon` is a number** (`type(icon) == "number"`, value `132052`) at an
   innkeeper. The probe stored option fields as strings, so the raw type is unseen
   (#163's check 1).
2. **The binder option shows at the innkeeper where your hearthstone is already bound.**
   If it doesn't, that one inn is recognized only if it was found before (it was, if you
   bound there with the AddOn installed); otherwise it waits for the data.
3. **`C_Map.GetMapInfo(id).name` reads for a map you're not in** (for example Kalimdor's
   zones while in Stormwind), not hidden, so the book can name found zones anywhere.
4. **A Horde innkeeper** shows the same icon and `UnitFactionGroup("npc")` reads
   `"Horde"` (needs a Horde character).
5. **Sign at an unlisted innkeeper:** the buttons show, the composer opens, the entry is
   saved with that NPC ID, and the notes record holds the inn.
6. **Two characters who found the same unlisted inn** see each other's signature there
   after a party sync; a third who hasn't, doesn't, and its WANTs for that window stop
   after two (`/ledger debug`).
7. **No other NPC** (vendors, trainers, flight masters, quest givers) ever shows the
   buttons; keep watching for a non-inn binder (§3.1.3).
8. **Camps (release-blocking):** at a camp of **every** tier (3, 5 and 10 slots), with
   the probe on, nothing at the camp exposes a creature whose gossip has an option with
   icon `132052`, and the AddOn shows no Sign button there. Also note whether a
   hearthstone can be bound at a camp, and how (platform-forever.md's open camp item).

## Assumptions (listed for the maintainer)

- **Signing requires talking to the innkeeper**, so everyone who signed an inn has
  found it; B's crossing paths therefore reach almost everyone who'd see the page.
- **200 found inns per character** is far above Forever's innkeepers that the data
  doesn't list; the cap never bites in honest play.
- **Found inns are per character,** like the ledger and the export.
- **A found inn is open to the finder** (you can only talk to innkeepers your faction
  may use); the recorded `faction` only decides openness if a character's faction
  changes or the file is edited.
- **No camp exposes a binder creature** until §9 check 8 says otherwise; if one does,
  `Data/NotInns` blocks it with a data-only update.
- **2 hours** is the right expiry for `tried`: long enough to stop churn across several
  guild HELLO rounds, short enough that a lost reply heals within a play session.
- **The data still wins:** a `Data/Inns` record for a found NPC replaces the note's
  zone, name and grouping at the next login.

## Open questions (maintainer)

1. **Go, no-go or a smaller variant** ([§8](#8-recommendation-size-and-child-tickets))?
   Recommended: go, in the first tag.
2. **#157's timing:** land #163 before the first tag as this feature's base (M1,
   superseding the 2026-11-04 timing), or keep it for the release after?
3. **The fallback name** ([§3.3.1](#331-the-fallback-name-draft-the-maintainers)):
   **answered 2026-11-30**, `Unknown inn of <zone>` (no invented names). Still open: the
   wording of the `cannot_record` line.
4. **Do found inns count** ([§3.5](#35-collection-cosmetics-and-totals))? P2 (in
   totals and `inns n`, never toward place rules; recommended) or P1 (a shelf, counting
   nowhere)?
5. **Where do they show in the book** ([§3.6](#36-the-book))? In the continent and zone
   tree with "+" (recommended with P2), or a separate "Found on your travels" section
   (DRAFT heading)?
6. **Sync** ([§3.4](#34-sync)): accept a peer's signature at an inn you found yourself
   (B, recommended), or keep signatures at found inns local until the data lists the inn
   (A)?
7. **Say anything when an inn is found?** Recommended: no chat line; the Sign button
   appearing is the cue (#157's question 2).
8. **What the export carries of your notes** (reopening #157's question 3,
   [§3.7](#37-the-export-and-the-json)): with live inns, every note in every export is
   a history of up to 200 innkeepers you met and when. Recommended: **only the notes an
   exported entry references** (no place the entries don't already reveal). Or: every
   note without its time; or every note as #157 built it; or an opt-in box like
   travelers. The Share page's DRAFT description follows the answer.
