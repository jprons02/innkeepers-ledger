# Status

> **Summary:** where the project stands right now, what's next, and what's waiting on the
> maintainer. A snapshot, rewritten each session; history lives in git and
> [decisions.md](decisions.md).
> **Read when:** every session, first thing after `CLAUDE.md`.

**Updated:** 2026-12-02 (**v1.0.0 is published** on CurseForge, Wago and GitHub with
54 inns; #167 becomes the first update; the crowd-sourcing questions are below)

## Current state

- **v1.0.0 is live (2026-12-02, decisions.md).** Released through #175 (security review
  in its body), tagged `v1.0.0` on `main` (6e7ceaf), and approved in the `release`
  environment. The packager uploaded `InnkeepersLedger-v1.0.0-forever.zip` to CurseForge
  (`1721704`) and Wago (`n6VYeONd`) as game version 1.60.1 release, and to a GitHub
  release; all three reported success. So the TOC's `16001` maps to Forever on both
  sites. **The IDs are now frozen:** inn, zone/map, seal, phrase and cosmetic IDs.
  Names, towns and factions can still change in an update.
- **The code:** Phase 1 of [kickoff.md](kickoff.md) is done (every pure
  module and the sync glue, tested and security-reviewed); signing (#96), 8 phrase voices
  (#100), the book (#106) and the composer work in the client, the last two as DRAFT
  looks. Seen in the client on 2026-10-11 and 10-12: every tab, the inn page, the
  composer on both lines, every voice's conjunction strip (decisions.md 2026-10-11,
  2026-10-12, now in the October archive).
- **`Data/Inns` holds 54 inns** (21 Alliance, 22 Horde, 11 for both; 41 zones, seals
  101..141). **Twelve are confirmed in the client** (Calmbreeze Inn from the beta; eleven
  Alliance inns from the live probe, read 2026-11-06..30: four named by the client, seven
  `Unknown inn of <town>`; [platform-forever.md](platform-forever.md), the Collect item).
  **42 come from public NPC lists** and read `Unknown inn of <the list's town>` (decisions.md
  2026-12-01): their towns, factions and twelve of their zones' map IDs are unverified;
  the map IDs shipped frozen in v1.0.0 (a wrong one is now a migration, not an edit).
  The walk (#12) confirms each inn as before.
  Nothing is marked `complete`, so place rules stay locked and the book shows "1 of
  32+" for an Alliance player (fails closed, #110/#118). The Inns tab's list now runs to
  several pages, each repeating its continent heading; the seals list to five (7 each).
- **Live signatures:** one, at the Auberdine inn (2026-11-13; entry, two-part owner name
  and empty `earned` as designed, [platform-forever.md](platform-forever.md), the
  signing item). The 2026-11-27..30 sessions talked to the three new innkeepers before
  the AddOn knew them, so nothing new was signed. The live client's `Data/Inns.lua` was
  replaced on 2026-12-01 (54 inns, matching `dev`), so all of them can be signed from the
  next login.
- **Probe read through 2026-11-30 07:56** (196 NPCs in `npcs`; the `log` holds
  2026-11-27..30). The next read starts after that time.
- **`Data/*` is published as JSON (#156, on `dev`):** `docs/data/forever.json`, written
  by `scripts/data-json.lua`; CI fails when it's stale
  ([specs/data-json.md](specs/data-json.md)). **Regenerate and commit it with every
  `Data/*` change.**
- **The dev harness** (#139, [testing.md](testing.md#testing-posture)) screenshots and
  measures the UI in the client; each round needs the maintainer's `/reload`s. Its last
  round (2026-10-12) ran clean. Layout checks in busted (#140) use a measured 0.6 em
  text width.
- **Releasing:** `main` = `dev` = v1.0.0 (2026-12-02). The next release starts a new
  `## Unreleased` section in `CHANGELOG.md`, renamed to `## vX.Y.Z` at the tag
  ([CONTRIBUTING.md → Releasing](../CONTRIBUTING.md#releasing)). **CI:** eight required
  checks on `ubuntu-24.04`, green. The release run warns that `actions/checkout`'s pinned
  SHA targets Node.js 20 (forced onto Node 24, works); see Follow-ups.

## After launch

Releases now follow the gates: an agent prepares the release PR with its security review,
and the maintainer tags and approves `publish` (or asks an agent to, as on 2026-12-02).
1. **Sync between two players (maintainer + a friend, first):** nobody has tried it in a
   client. In a party, each signs at an inn and opens `/ledger` to look for the other's
   signature. If it fails, it's the first fix.
2. **The walk (maintainer, live client):** talk to every innkeeper you pass (the probe
   logs each), and note per zone whether you've seen every inn in it. Visit Calmbreeze
   Inn early: it shows whether live kept the beta's IDs.
3. **Agent, as inns arrive:** read the probe's `npcs` table from disk, fill `Data/Inns`,
   regenerate the JSON, mark the zones the maintainer calls complete, check names
   against the inn page's limits
   ([book.md §3.11.1](specs/book.md#3111-frames-and-the-look-draft)); then a release PR.
   New inns and zones get new IDs; existing IDs never change.
4. **#167 (signing at any innkeeper,
   [specs/live-inns.md](specs/live-inns.md)) is the first update's candidate**, about 6
   agent sessions (T1..T6, its §8) once the maintainer answers its Open questions. Its
   §9 check 8 (no camp exposes a binder creature) blocks the release that ships it.

## Next step

- **#167 waits on the maintainer** (the spec's eight Open questions, below). On a go:
  file T1..T6 from [live-inns.md §8](specs/live-inns.md#8-recommendation-size-and-child-tickets)
  as `ready` tickets (T1 lands PR #163 adjusted; T3 is the security-sensitive sync
  change), record the answers in decisions.md (superseding 2026-11-04's #157 timing if
  answered so), and start T1. On a no-go, After launch steps 1–3 stand. #12 waits on the walk.
  Otherwise pick from Follow-ups (the encounter hold first), checking decisions.md first.
- **When the maintainer reports a walk:** read the `npcs` table (not the `log`, which
  rolls over at 3 000 entries) of `WTF/Account/<account>/SavedVariables/!ILProbe.lua`
  under the live client folder; an innkeeper is the NPC whose gossip options include
  *Make this inn your home.* (icon 132052). Then After launch step 3, and copy the new
  `Data/Inns.lua` into the live client's `Interface/AddOns/InnkeepersLedger/Data/` so
  the maintainer can sign there before the next release (WoW closed, or a `/reload`).
  Also read `InnkeepersLedger.lua` beside the log: its `own` list shows what was signed. Both name the character: summarize into
  the docs, never commit them.
- **The harness in live:** `deploy.sh` and `results.sh` default to the beta folder; pass
  the live client's folder (or set `ILDEV_CLIENT`). ILDev isn't installed there yet;
  `deploy.sh` installs it. The maintainer's steps per round: `/reload` (the book tour,
  ~15 s); at an innkeeper with gossip open, `/ildev run composer` (~20 s); `/reload`
  again. Don't deploy mid-round; a request runs once (testing.md, the two traps).

## Client access

**Live since 2026-11-04.** Client `World of Warcraft\_forever_` (build 1.60.1.70755 at
launch, 70938 by 2026-11-13), with the probe and `dev`'s AddOn installed on 2026-11-04;
its `Data/Inns.lua` last replaced on 2026-12-01 (54 inns), so it matches v1.0.0's
shipped files except the TOC's unfilled `@project-version@`
([platform-forever.md](platform-forever.md)). If the maintainer installs the published
build through an addon manager, it replaces that folder; copying `dev` files in later
overwrites the managed copy until the next update. The beta client
(`_classic_beta_`) is closed.

## Open questions (maintainer to decide)

None block work; DRAFTs ship until answered.
- **Crowd-sourced inns (the maintainer's idea; recommendations given in session):**
  - Where players report a missing or wrong inn: (a) comments on the CurseForge/Wago
    pages, or (b) one repo link on those pages. Never in the AddOn, per policy.
  - Whether a report needs a second reporter before it's added.
  - The two reward achievements: for reporting an inn the data lacks.
- **Signing at any innkeeper (#167):** the eight questions in
  [live-inns.md → Open questions](specs/live-inns.md#open-questions-maintainer): go /
  no-go / smaller variant (recommended: go, as the first update; v1.0.0 shipped
  without it); land #163 in the same update; the fallback name (answered 2026-11-30: `Unknown inn of <zone>`); whether found
  inns count (recommended: in totals and `inns n`, never place rules); where the book
  shows them; sync of peers' signatures at inns you found (recommended: accept); a chat
  line on finding one (recommended: none); and what the export carries of your notes
  (recommended: only notes an exported entry references).
- **Which zones to mark complete:** your call from the walk. The `"+"` wording is DRAFT.
- **The book** ([book.md → Open questions](specs/book.md#open-questions-maintainer)) and
  **the composer** ([sign.md → Open questions](specs/sign.md#open-questions-maintainer)):
  - **Tabs:** under the book (the player frame and the Issue Reporter covered them in the
    beta) or inside it, e.g. along the top beside Close?
  - **Spine:** two ribbons (as built) or one (`SetTexCoord(~0.123, 1, 0, 1)` on the right
    cover)?
  - **Inner padding:** right-hand numbers and Use buttons too close to the border?
  - **Small screens:** the book is 976 wide (a 5:4 screen at scale 1 gives 960). Shrink,
    scale or accept?
  - **Conjunction strip:** 6 buttons, 3 a row, Hearthside's 7 page; or three rows of
    three (22 taller)? 4 a row is out (labels measured).
  - **Inn page rows:** headings 30 high, others 64. Fine, or tighter?
- **Inn names:** seven inns are `Unknown inn of <town>` until the client shows a real
  name (decisions.md 2026-11-30). If you see an inn's name in the game (a sign, the
  minimap, a quest), tell an agent where, and it can be checked in the probe.
- **Export (#64):** as in its spec's Open questions. (Phrase wording #62 and the
  cosmetic catalog #63 were answered 2026-11-14: as drafted.)

## Waiting on the maintainer

**In the client** (#12): the walk, signing at each inn as you pass (the first live
signature is in; tell an agent after a session so the probe's `npcs` table is read for
new innkeepers); the unticked
[platform-forever.md checklist](platform-forever.md#verification-checklist-needs-a-forever-client-beta-until-2026-10-21-or-launch-2026-11-04)
items (the mouse wheel on the composer lists; the rest of the signing checks; a second
character in a party for round-trips, `UnitFullName("partyN")` and cross-realm names,
#119/#128; a guild round-trip and one dungeon run). Sign at Southshore, Theramore and
Nijel's Point when next there (the live client knows them now). **For #167, if it's a
go:** [live-inns.md §9](specs/live-inns.md#9-in-client-checks)'s checks; check 8 (a
camp of every tier exposes no creature with *Make this inn your home.*) is
release-blocking, and checks 1–2 (the icon's type; the binder option at your current
home inn) must pass before the release depends on the feature.

## Follow-ups

- **Encounter lockdown (low):** mid-encounter, addon messages fail (`WHISPER` returns
  `11`, `PARTY` returns `0` and is dropped; platform-forever.md, the instance item).
  `Sync` holds sends in combat, which covered all 7 encounters seen; a player out of
  combat mid-encounter (dead) would lose sends. If wanted: hold on `ENCOUNTER_START`
  until `ENCOUNTER_END` too (a new event pair for the API allow-list).
- **Book redraws aren't coalesced** (2–6 ms per ENTRIES on a capped ledger); a timer is
  ruled out, so any fix waits for a client measurement. DRAFT wording: the `continent`
  rule's "0 of 1" fallback has no "+".
- **CI runners:** pinned to `ubuntu-24.04` (#117); move on purpose before GitHub retires
  it. If coverage nears its 30 min timeout, raise it. If GraphQL fails, use `gh api`
  ([CONTRIBUTING.md](../CONTRIBUTING.md#branches-and-pull-requests)).
- **Node 20 actions (low):** the v1.0.0 release run warned that the pinned
  `actions/checkout` SHA targets Node.js 20 (GitHub forces it onto Node 24 and it
  works). Re-pin to a Node 24 release by SHA in every workflow before GitHub drops the
  fallback (security-checklist.md item 12).
- **Revisit once in groups:** server-clock jumps; other AddOns' traffic; group-map rescan
  budget; a dropped `C_Timer.After`; export build time; weekly reset rows for live regions.
- **Name hardening, if wanted (low, #119 review):** stacked combining marks, strong RTL
  letters and blank-rendering symbols (U+1D159) still pass (sync-ledger.md §5.2a).
- **Code tidy (low):** `Phrase`'s load-time asserts; `Ledger`'s quadratic load-time cap
  pass on a tampered file; `Sign.lua`'s `listField` builds a full `view()` per click;
  `scripts/data-json.lua`'s "not in the TOC" error has no test (#156 review).
- **Cosmetics after v1 (#63's answers):** continent seals, a "home inn" reward for
  re-signing one inn over many weeks, a distinct badge kind. None is ticketed.
- Delete GitHub's default labels (maintainer call). Archive [kickoff.md](kickoff.md) at v1.
