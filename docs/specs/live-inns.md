# Spec: live inns — signing at any innkeeper the client recognizes

> **Summary:** the spike for #167. Lets a player sign the guestbook at **any** innkeeper
> the client recognizes (the binder gossip option's icon), not only those in `Data/Inns`,
> so the in-client walk (#12) becomes polish instead of the launch blocker. Covers
> recognition and fail-closed reads, the per-character **found-inn record** (built on
> #157's notes, PR #163), signing there and the DRAFT fallback name, sync at
> security-review depth (five options weighed; peers' entries accepted only at inns the
> receiver lists or found itself, plus a fix for repeated asks), the collection,
> cosmetics and the book, the export and the JSON, what happens when a later `Data/Inns`
> lists a found innkeeper, a recommendation with its size and child tickets, and the
> maintainer's open questions.
> **Read when:** deciding #167; building any of its child tickets; touching how an
> innkeeper is recognized, the notes / found-inn record, `SyncProtocol` rule 16 or
> `decideWant`, or how inns outside `Data/Inns` count and show.

**Status:** DRAFT for the maintainer's decision (spike #167, written 2026-11-30). **Not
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
NPC GUID form; no hidden values seen at NPCs, in combat or in a dungeon) and the
verification checklist's Collect and map items. Facts it needs that aren't verified are
in [§9](#9-in-client-checks).

Already decided (not reopened): *Inns only in v1*
([archive/decisions-2026-09.md](../archive/decisions-2026-09.md#2026-09-25--inns-only-in-v1));
peer data is untrusted and only a sender's **own** signatures are accepted; `Data/Inns`
changes only with an AddOn update; an inn the client doesn't name is `<town> Inn`
(DRAFT, [decisions.md](../decisions.md) 2026-11-13); #157 ships after the first tag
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

**In (the feature, if the maintainer says go):** the child tickets of §8.

**Out (scope guard):**
- **Camps** and any rest area that isn't an inn. Only a creature GUID is recognized, so
  a camp's fire, if it reaches the API as a game object (expected; how camps show up to
  the API is still unknown, [platform-forever.md](../platform-forever.md)), can never be
  found ([§3.1](#31-recognition)). A non-inn creature that binds hearthstones is a named
  risk ([§3.1.3](#313-false-positives)), not a feature.
- **Filling `Data/Inns`** (#12 continues as polish) and turning found inns into
  `Data/Inns` records automatically. The maintainer still adds records by hand.
- **Any free text from the client in SavedVariables, on the wire or in the export:** the
  NPC's name, the gossip text, an option's text, subzone or minimap text. A found inn
  holds integers and one two-value token (as #157's notes do).
- **Syncing the found-inn record** in any form. Peers learn nothing about which
  innkeepers you met; only your own signatures travel, as today.
- **A wire format change** (`E1` stays; [§3.4](#34-sync)).
- **Zone seals for zones the data doesn't list:** a seal ID must be global, so only a
  `Data/Zones` record can carry one ([collection-cosmetics.md §3.5](collection-cosmetics.md#35-cosmetic-ids)).
- **Selecting a gossip option, confirming a bind, reading the bind location**
  ([security-checklist.md → The forbidden-API check](../security-checklist.md#the-forbidden-api-check)).
- A deny-list for false positives (`Data/NotInns`): designed as a follow-up only if one
  is ever seen ([§3.1.3](#313-false-positives)).

## 3. Approach

### 3.1 Recognition

**Listed innkeepers don't change:** the NPC ID from `UnitGUID("npc")` is looked up in
`Data/Inns` as today ([sign.md §3.9](sign.md#39-signlua-the-glue)), and nothing else is
read.

**An unlisted innkeeper** is recognized at `GOSSIP_SHOW` only when **all** of these
hold, read in this order (each read stops the chain when it fails):

| # | Read | Rule | Source |
|---|---|---|---|
| 1 | `UnitGUID("npc")` | a creature GUID with a 1..7-digit NPC ID, no leading zero (`Ledger.npcFromGUID`, added by #163) | sync-ledger.md §5.2's pattern |
| 2 | `Data/Inns` | `rawget(ns.Data.Inns, id) == nil` (any record, primary or alias, counts as listed; the test rule 16 uses) | |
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
time.

#### 3.1.3 False positives

The probe saw the binder icon on every innkeeper and on none of the other 106 NPCs
([platform-forever.md](../platform-forever.md#addons-and-the-api)). If Forever has a
creature that binds hearthstones somewhere that isn't an inn (unknown, as is how camps
show up to the API), it would be found and could be signed at, which is scope creep the
data can't take back (records are never removed). Mitigations: signing still needs
`IsResting()` to be exactly `true`; and if one is ever seen, a follow-up adds
`ns.Data.NotInns = { [<NPC ID>] = true }` to `Data/Inns.lua`, checked at step 2, so an
update stops recognizing it (signatures already made there stay in the ledger and count
as `unknown`). Not built until needed.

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
a damaged or newer record is never written; an NPC that `Data/Inns` lists is dropped on
read and pruned from the saved file at login.

**What this spec adds to it:**
- **`InnNotes.set(rec, inns)`** (pure): a fresh `{ [npc] = true }` built from
  `read(rec, inns).items` (at most 200 keys, each an integer in 1..`innMax`), `{}` for an
  unreadable record. `Notes:Set()` (glue) returns the owner's set, cached for the
  session and rebuilt after every `"added"` and after the login prune. This one table is
  what signing ([§3.3](#33-signing-at-a-found-inn)) and sync ([§3.4](#34-sync)) consult;
  nothing outside `Notes` writes to it, and each consumer reads it with `rawget`.
- **`Notes:Seen()` returns what it found** — `{ innkeeper = bool, found = bool, npc = id }`
  — and **reads the options before the record** (#163 reads the record first), so it
  can report a recognized innkeeper even when the record is full or can't be written.
  It is **called from `Sign.lua`'s `GOSSIP_SHOW` handler** (guarded) instead of from its
  own event frame, so the record is written before the buttons decide whether to show.
  Two frames on one event have no order we may rely on.
- **At the cap or with a read-only record** (damaged, or `v > 1`), a recognized but new
  innkeeper can't be recorded, so it can't be signed (`cannot_record`). An honest record
  stays far below 200: it holds only innkeepers the data doesn't list, and the data
  update that lists them frees the room.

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
- **Cosmetics are never taken away:** if a found inn that counted toward `inns n`
  ([§3.5](#35-collection-cosmetics-and-totals)) turns out to be an alias, the count
  drops but `earned` keeps every recorded unlock
  ([collection-cosmetics.md §3.6](collection-cosmetics.md#36-unlocks-and-earned-times)).
- **Stored foreign entries** at that NPC stay; they are now known through the data.

### 3.3 Signing at a found inn

**`GOSSIP_SHOW`** (`Sign.lua`), in order, each step guarded:
1. `id = Ledger.npcFromGUID(readNpc())`; `nil` → hide both buttons, as today.
2. `flow.innAt(npc)` finds a **listed** inn → show both buttons (no options read).
3. Else, `seen = ns.Notes:Seen()` (guarded; an error counts as `{}`). `seen.found` →
   the inn is found: show both buttons. `seen.innkeeper` without `found` → show both
   buttons; the session remembers `unrecorded = true`. Neither → hide both.

The buttons show at every recognized innkeeper, as at listed ones: a silently missing
button reads as a bug ([sign.md §3.3](sign.md#33-checks-and-reasons)).

**`SignFlow`** (pure) changes:
- `deps` gains `found`: a function returning the found set (`ns.Notes:Set()` in the
  real flow; tests pass fixtures). Anything but a table counts as `{}`.
- `flow.innAt(npc)`: the NPC ID if it is listed (as today, `atlas.innOf(id) ~= nil`),
  **or** `rawget(found(), id) == true`; else `nil`. A listed NPC that `Collection.bind`
  excluded is not found either (#163 counts any `Data/Inns` record as known), so it
  still shows no button.
- `flow.check(s)`: step 3 becomes "`inn = flow.innAt(s.npc)` is not `nil`, else
  `cannot_record` when `s.unrecorded == true`, else `not_inn`". Steps 1–2 and 4–6
  (`no_ledger`, `readonly`, `clock`, `too_soon`, `not_resting`) are unchanged and in the
  same order. Faction is still not checked: you can only talk to innkeepers your faction
  may use.
- `flow.commit`: unchanged. Its "same inn" step re-reads the NPC and calls `innAt`, so a
  found inn passes it; the entry is `{ inn = <NPC ID>, t, phrase, seal }` as for any inn.
  `Ledger.validEntry` and `addOwn` already accept any NPC ID in 1..`innMax`.
- `flow.seals(s)`, `recordUnlocks`: unchanged, except that they pass the found list to
  `Cosmetics.unlocked` under package P2 ([§3.5](#35-collection-cosmetics-and-totals)).
- `flow.innName(id, places)`: a listed inn's data name as today; a found inn's
  **fallback name** (below), built from `places`, a map of map ID → display name the
  glue read.

**The composer** is unchanged: the same lists, the same seal row, its title and the
`added` line use `innName`. **The Read button** shows at a found inn and opens the
book on its page ([§3.6](#36-the-book)).

#### 3.3.1 The fallback name (DRAFT, the maintainer's)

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

Every other line is unchanged; `added` reads "You signed the guestbook of An inn in The
Barrens." under N1.

### 3.4 Sync

**Today** ([sync-ledger.md §5.1](sync-ledger.md#51-validation-table), rule 16) a peer's
entry whose `inn` isn't a key of the receiver's `Data/Inns` is skipped (its siblings are
kept). Two consequences once players sign at found inns:
1. **Their signatures there don't reach anyone** (every receiver skips them).
2. **Repeated asks.** The sender's HELLO digest covers its newest 40 own entries, found
   inns included; a receiver that skipped some never matches it, so it asks again on
   every HELLO round ([sync-glue.md §3.5.5](sync-glue.md#355-want)): about one WANT and
   one to eight ENTRIES messages per such sender per round (every 20–25 minutes in a
   guild, on each roster change in a group), for as long as the session lasts. The
   existing limits bound it (2 WANTs per peer per 10 minutes; one large reply per channel
   per 5 minutes), but it is steady waste. It already happens today between AddOn
   versions with different `Data/Inns`, rarely; found inns would make it common.

**Options:**

| | Receiver accepts a peer's entry at an inn not in its `Data/Inns`… | Crossing paths at unlisted inns | Security model | Storage | Wire | Size |
|---|---|---|---|---|---|---|
| **A** | never (rule 16 unchanged) | none until the data lists the inn | unchanged | unchanged | unchanged | small (the repeat fix only) |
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
  and repeat their asks until they update (bounded as above).

#### 3.4.2 Asking once per digest (both A and B need it)

`decideWant` ([sync-ledger.md §3.3](sync-ledger.md#33-digest)) gains one memo,
`memo.tried`, keyed by sender GUID → `{ count, digest, n }`, so a receiver asks about
**one** `(count, digest)` pair at most twice per session:
- `newWantMemo()` returns `{ asked = {}, seen = {}, tried = {} }`.
- After steps 1–2 (nothing to fetch, or in sync), **new step 2a:** `r = memo.tried[guid]`;
  if `r` holds the same `count` and `digest` and `r.n >= 2` → `nil` (we asked twice
  about this exact window and still can't match it: the gap is entries we won't accept).
- **Step 4** (the `since`): `0` if the 10-minute ask record exists (as today) **or** `r`
  holds the same pair with `r.n == 1` (the second ask about a window is a full one, so a
  lost message is still filled).
- **Step 6** (record): `memo.tried[guid]` becomes `{ count, digest, n = 1 }` for a new
  pair, or `n + 1` for the same pair, through `cappedSet` with 1 000 keys (no expiry: a
  full table is cleared, which at worst allows two more asks per peer).
- **When the found set changes** (a new found inn), `Sync:FoundChanged()` clears
  `memo.tried`, so peers' entries at the newly found inn are fetched within the next two
  HELLO rounds.
- The per-peer cap (2 WANTs per 10 minutes) and suppression are unchanged; `tried`
  only removes asks.

### 3.5 Collection, cosmetics and totals

Whether found inns count is the maintainer's call. Two coherent packages:

**P1 — a shelf (smaller).** Found inns count nowhere: `Collection`, `Cosmetics` and the
export's `collection` don't change. The book shows them in their own section
([§3.6](#36-the-book)). Cost: a Horde player at launch could sign a dozen inns and see
"1 of 1+ inns signed" and earn nothing (no Wayfarer's seal at 5 inns), until the data
lists those inns.

**P2 — full members (recommended).** A found inn is an inn:
- `atlas.progress(own, faction, found)` and `set.unlocked(own, faction, kept, found)`
  gain an optional `found` argument: the found list (`InnNotes.list`), read with
  `rawget(t, i)` up to 200 items (one more read detects excess, which is ignored), each
  item re-checked with the note rule's integer and range tests (`Collection` can't load
  `InnNotes`, which comes later in the TOC). A `nil` or non-table `found` is `{}`, so
  every existing call and test is unchanged.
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
(`An inn in ` + a 64-byte zone name + ` (12)`); if it doesn't fit the inn page's title,
the implementer reports the measured width rather than shrinking the font.

### 3.7 The export and the JSON

- **Entries** (own, and opted-in travelers') may carry an `inn` that isn't in
  `docs/data/forever.json`. That was always allowed (a newer AddOn's data); now it is
  common.
- **`notes`** (#163's optional field, added to v1) lists every found inn the player
  holds, so a consumer can place the player's own entries at found inns by `npc` →
  `zone`, `continent`. Travelers' entries at found inns are covered too, since a
  receiver accepts only inns it lists or found (B). One exception: entries stored before
  a found record was lost (damaged) name an `npc` that is in neither; a consumer shows
  them as an unnamed inn or ignores them.
- **Under P2,** `collection`'s `signed`/`total` and its `byZone`/`byContinent` include
  found inns, and those maps may hold map IDs that aren't in the JSON (found zones and
  continents). The fields' meaning ("open inns signed / all open inns") is unchanged:
  found inns are open inns, and `done` was already absent while the data is partial. So
  **the format stays v1**; export-format.md's Notes gain: "`total` and the `byZone`
  / `byContinent` counts include inns the player found that the exporting AddOn's data
  doesn't list (see `notes`); a zone or continent key missing from the data JSON is one
  of those; `byZone` totals need not add up to `total`'s inns by data zone." The
  reviewer confirms this reading; if it rejects it, P2 keeps `collection` data-only and
  the book alone counts found inns.
- **`docs/data/forever.json`:** unchanged. Found inns aren't data.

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

**Adjustments to #163 under M1:** `Notes.lua` loses its own `GOSSIP_SHOW` frame;
`Sign.lua` calls `Notes:Seen()`, which reads the options first and returns what it found
(§3.2); `InnNotes.set` and `Notes:Set()` are added; the Share page's DRAFT description
stays. Names stay (`InnNotes`, `Notes`, `notes`): renaming buys nothing and touches a
reviewed PR. **Timing:** if the maintainer wants live inns in the first tag, #163 lands
before it, which **supersedes the 2026-11-04 entry's timing** (#157 "ships in the first
release after launch"). That is his decision; under a no-go, #163 keeps its current
timing.

### 3.9 Rejected alternatives (one line each)

- **Ship with the partial `Data/Inns` and no live inns:** Horde players can't sign at all.
- **Wait for the walk:** the walk is one person's play time; launch slips for weeks.
- **Recognize by `gossipOptionID`, option text, position or NPC name:** unstable or
  localized ([platform-forever.md](../platform-forever.md#addons-and-the-api)).
- **Sign without a map read:** an unplaceable inn can't be shown, counted or exported
  usefully.
- **A found-inn list inside the ledger's saved table:** schema bump and migration, and
  one bad note would lock the ledger.
- **Sync options C, D, E:** [§3.4](#34-sync).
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
- **Wire format:** unchanged (`H1`/`W1`/`E1`). Rule 16 accepts more on the receiving
  side (B); nothing new is sent.
- **Runtime only:** `memo.tried` (session); `Notes:Set()`'s cached set (session).
- **Export:** v1 stays. `notes` as #163 defines it; under P2 the `collection` note of
  §3.7. export-format.md and export.md say both.
- **`docs/data/forever.json`:** unchanged.
- **Docs the child tickets update:** architecture.md (Signing flow step 2: "or found";
  Security model → Known IDs only: "or an innkeeper this player's own client
  recognized"); sync-ledger.md §5.1 rule 2 and 16, §3.3 (`tried`), §5.1a
  (`newWantMemo`); sync-glue.md §3.3.1 (`deps.found`); sign.md §3.2, §3.3, §3.8, §3.9;
  collection-cosmetics.md §3.3, §3.8 (`found`); book.md §3.2–§3.5; export-format.md
  Notes; platform-forever.md checklist ([§9](#9-in-client-checks)); status.md;
  decisions.md (one entry per decision the maintainer makes, plus *Rule 16 accepts
  innkeepers the player found* with §3.4's rejected options); `CHANGELOG.md`.

## 5. Security notes

**Flag for the reviewer: security-level review of §3.4 (rule 16, `ctx.found`,
`decideWant`), the found set's construction, and every new client read.**

- **Untrusted input stays untrusted.** Nothing a peer sends can add to the found set.
  The set is built only from this client's own `GOSSIP_SHOW` reads of a creature GUID
  plus the binder icon plus a readable map chain. A test asserts that after any
  sequence of hostile messages the notes record and the set are unchanged.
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
  iterates it or writes to it, so a huge or hostile table can't cost work or leak.
- **`memo.tried`:** keyed by resolved sender GUID, bounded at 1 000 keys, session only.
  It only removes asks: a hostile peer churning its digest gets new pairs, still under
  the per-peer cap of 2 WANTs per 10 minutes. A hostile peer can stop us re-asking it,
  which costs only its own entries. It can't affect asks to anyone else.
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
- **Scope:** creature GUIDs only, so a game object is never found; `IsResting()` still
  gates signing ([§3.1.3](#313-false-positives)).
- **Quiet failure:** every handler guarded; debug lines carry our codes and integer NPC
  IDs only.

## 6. Test plan

Per child ticket ([§8](#8-recommendation-size-and-child-tickets)); busted, fixed times,
hostile stand-ins as in [sync-ledger.md §5.2](sync-ledger.md#52-hidden-secret-values-and-identity),
coverage floors unchanged (95% `SyncProtocol`, 90% `InnNotes`, `SignFlow`,
`Collection`, `Cosmetics`, `BookView`).

**T1 (#163 adjusted):** #163's tests, plus: `InnNotes.set` → exactly the valid unknown
NPC IDs as `true`, fresh table each call, `{}` for a damaged or newer record, at most
200 keys from a 1 000-item tampered record; `Notes:Seen()` returns `found` for a new and
an already-noted innkeeper, `innkeeper` without `found` at the cap, with a read-only
record, with no map chain and with a hidden clock, neither for a vendor; the options are
read before the record; `Notes` has no event frame of its own; `Notes:Set()` is rebuilt
after `"added"` and after the prune.

**T2 (signing):**
- `SignFlow`: `innAt` finds a listed inn, a found inn, neither; a found set that's a
  string, a raising table or a stand-in counts as empty; a found NPC that `Data/Inns`
  lists (stale set) resolves as listed. `check` order: `cannot_record` only when
  `unrecorded`, and after `readonly`, before `clock`; every existing case unchanged.
  `commit` at a found inn → `"added"` and an entry with the NPC ID; the NPC changed to a
  different found inn mid-compose → `changed`; `too_soon` at a found inn in the same
  week; `innName` under N1: one found inn, two in one zone (` (2)` by `(t, npc)`), an
  unreadable or unsafe zone name (a `|`, a control byte, a right-to-left override, 65
  bytes, a hidden stand-in) → `An unlisted inn`.
- **Round trip:** an entry signed at a found inn, through `encodeEntries`, into a peer's
  `receive` that found the same NPC → stored; into one that didn't → `rejected`.
- `Sign.lua` under the stub: an unknown innkeeper (binder icon, readable chain) → note
  written, both buttons shown, Sign opens the composer, commit adds the entry; the same
  innkeeper again → no second note, buttons shown; the icon as a string → no buttons; no
  chain (a dungeon's `nil`) → buttons, click prints the `cannot_record` line; the record
  at 200 → the same; a vendor → no buttons, `GetOptions` called but nothing written; a
  listed innkeeper → `GetOptions` not called; `Notes:Seen` raising → buttons hidden at an
  unknown innkeeper, still shown at a listed one, one debug line; nothing is sent by
  signing but `WindowChanged`; no gossip action stub called.

**T3 (sync), hostile cases named:**
- Rule 2: `ctx.found` a string, a number, a raising table → `"ctx"`; `nil` → accepted
  (old behavior).
- Rule 16: an entry at a found NPC → added; at an unknown NPC → rejected, its four
  siblings kept; `found[npc] = 1`, `"true"`, a table → not found; a found set with
  10 000 junk keys (strings, `NaN` stand-ins, floats) → only exact integer hits; the set
  unchanged after `receive` (deep compare) and never iterated (a `__pairs`/`__index`
  spy that never fires).
- **Flooding:** one signer sends 200 entries at 40 found NPCs over 10 minutes → at most
  40 stored, the rate limiter drops the excess, the weekly rule rejects repeats; 40
  signers at one found NPC → the per-inn cap of 150 holds; the total cap holds.
- **Relayed and forged:** A sends B's entry at a found inn → stored under A only; an
  entry at a found NPC with an unknown phrase or seal → rejected.
- **Replay:** the same ENTRIES 1 000 times → storage unchanged.
- `decideWant` with `tried`: same pair → ask (since = newest held), ask (since = 0), then
  `nil` forever; a new pair → asks again; another peer unaffected; 1 001 keys → cleared;
  `FoundChanged` clears it; the per-peer cap still binds when pairs churn; every existing
  `decideWant` test passes (with `tried` in the memo shape).
- **Harness** (`spec/helpers/sync_harness.lua`): two clients, A signs at a found NPC,
  B hasn't found it → B asks at most twice for that window, then stops (count the
  WANTs over 10 simulated HELLO rounds); B finds it → within two rounds B holds A's
  entry; a third client on an "older" ctx (no `found`) keeps asking at most twice per
  10 minutes.
- `Sync`: `deps.found` raising or returning junk → `ctx.found = {}` and the message is
  still processed; `realDeps.found` returns `ns.Notes:Set()`.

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

**T6 (export):** an export with own entries at found inns and `notes` round-trips
through the test-only decoder; under P2 `collection` counts them and `byZone` holds the
found zone; the privacy walk still passes; `GOLDEN_F` unchanged (no found inns in F).

## 7. Acceptance criteria

Overall (each child ticket checks its own part):
- [ ] The maintainer's answers to [Open questions](#open-questions-maintainer) are in
      decisions.md, and this spec's Status says which options were chosen.
- [ ] An unknown innkeeper is recognized only by a creature GUID, the binder icon as the
      number `132052` and a readable map chain; every hidden or unreadable value fails
      closed as §3.1.1 says.
- [ ] Found inns live in #163's notes record (≤ 200, first wins, no eviction, pruned when
      the data lists the NPC); the ledger's schema stays 1.
- [ ] A player can sign at a found inn with every check of sign.md §3.3 (plus
      `cannot_record`), and the entry is a normal own entry.
- [ ] Under B, rule 16 accepts an entry at an inn the receiver lists or found, and
      nothing else; the found set is never written from peer data; caps, rate limits,
      the own-signature rule and the wire format are unchanged.
- [ ] `decideWant` asks about one `(count, digest)` at most twice per session.
- [ ] Under P2, found inns count in `signed`, `total`, their places and `inns n`, never
      make a place complete, and earn no place rule; with no `found` every result is
      unchanged.
- [ ] The book shows found inns (tree or section, as chosen) with the chosen fallback
      name; no client text is stored, sent or exported.
- [ ] export-format.md documents entries at found inns, `notes`, and (P2) the
      `collection` counts; the format stays v1.
- [ ] Every test of §6 exists and passes; `busted`, `luacheck .`, `check-apis.sh`,
      `check-libs.sh`, `check-links.sh`, coverage and the data JSON check are green.
- [ ] The reviewer did a security-level review of §3.4 and §5 and tried hostile input of
      its own (forged IDs, floods, junk found sets, digest churn).
- [ ] §9's checks are on the platform-forever.md checklist and in status.md's in-client
      batch.

## 8. Recommendation, size and child tickets

**Recommendation: go, with B for sync, P2 for counting, N1 for the name (DRAFT), and M1
for #157,** in the first tag. It turns the walk from a launch blocker into polish
(names, aliases, completeness marks), gives Horde players a working AddOn at launch, and
keeps the security model's core rule in a narrower but still own-observation form. The
risky parts are named: the icon's raw type is unverified (if it's wrong, recognition
fails closed and the AddOn behaves as today); a non-inn binder NPC would be scope creep
the data can't take back (§3.1.3); P2's `collection` reading needs the reviewer's
agreement (§3.7); sync between two live players is still untested in the client.

**Smaller variants**, in the order they cut:
1. **A instead of B:** signatures at found inns stay local until the data lists the inn.
   Drops T3's rule-16 half (keeps `tried`). About one session less.
2. **P1 instead of P2:** found inns count nowhere and sit on a shelf. Drops T4, shrinks
   T5. About one session less.
3. **No-go:** #163 keeps its timing; launch waits on the walk.

**Rough size (B + P2):** about **5–6 agent sessions** after the maintainer answers,
roughly 1 500–2 000 changed lines including tests. Each ticket is one session:

| Ticket | What | Size | Depends on |
|---|---|---|---|
| **T1** `feat` `area:ledger` | Land #163 adjusted for M1 (§3.8): rebase on `dev`, `Notes:Seen()` reads options first, returns its result and is called from `Sign.lua`, no own frame, `InnNotes.set` / `Notes:Set()` | S | maintainer: M1 and timing |
| **T2** `feat` `area:ui` | Signing at found inns (§3.3): `SignFlow` `found` dep, `innAt`, `cannot_record`, `innName` with the fallback name, `Sign.lua`'s `GOSSIP_SHOW` order, the Read button, map-name reads | M | T1; maintainer: N1–N4 |
| **T3** `feat` `area:sync` (security) | `memo.tried` in `decideWant` (§3.4.2) and, under B, `ctx.found` and rule 16 (§3.4.1), `Sync`'s `deps.found` and `FoundChanged`; architecture.md's security model amended | M | T1 (set); lands **with or before** T2's release (else repeated asks) |
| **T4** `feat` `area:ledger` | P2: `found` in `Collection.progress` and `Cosmetics.unlocked`, every caller passes it (§3.5) | M | T1; maintainer: P1/P2 |
| **T5** `feat` `area:ui` | The book (§3.6): found inns in the tree (or the shelf), inn pages, stamps, client names, layout checks | M | T2, T4 (P2) |
| **T6** `docs` `area:export` | export-format.md and export.md for entries at found inns and (P2) `collection`; CHANGELOG; status.md | S | T4 |

T3's `tried` half is worth landing even under a no-go: it fixes the repeated asks
between AddOn versions with different `Data/Inns`.

## 9. In-client checks

Needs the live client (a maintainer gate). Items 1–3 are new client facts this spec
relies on; none blocks building (the stub stands in), but items 1 and 2 must pass before
the release leans on the feature.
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

## Assumptions (listed for the maintainer)

- **Signing requires talking to the innkeeper**, so everyone who signed an inn has
  found it; B's crossing paths therefore reach almost everyone who'd see the page.
- **200 found inns per character** is far above Forever's innkeepers that the data
  doesn't list; the cap never bites in honest play.
- **Found inns are per character,** like the ledger and the export.
- **A found inn is open to the finder** (you can only talk to innkeepers your faction
  may use); the recorded `faction` only decides openness if a character's faction
  changes or the file is edited.
- **No camp or other rest area has a creature with the binder option**; if one does,
  §3.1.3 applies.
- **The data still wins:** a `Data/Inns` record for a found NPC replaces the note's
  zone, name and grouping at the next login.

## Open questions (maintainer)

1. **Go, no-go or a smaller variant** ([§8](#8-recommendation-size-and-child-tickets))?
   Recommended: go, in the first tag.
2. **#157's timing:** land #163 before the first tag as this feature's base (M1,
   superseding the 2026-11-04 timing), or keep it for the release after?
3. **The fallback name** ([§3.3.1](#331-the-fallback-name-draft-the-maintainers)): N1
   `An inn in <zone>` (recommended DRAFT), N2 `<town> Inn`, N3 the innkeeper's name, or
   N4 `An unlisted inn`? And the wording of the `cannot_record` line.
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
8. **#157's own open questions** carry over unchanged: notes in every export or opt-in
   (recommended: every export), and the Share page's DRAFT description.
