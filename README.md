# Mossvale (working name)

A cozy, offline-first idle game for iPhone: restore a forgotten valley by farming, fishing, foraging and cooking. Progress keeps going while the app is closed.

## Layout

| Path | What it is |
|---|---|
| `Packages/MossvaleEngine` | Pure Swift game engine (no UI): content loading, deterministic tick/offline simulation, XP, seeded drops, crafting queue, requests, buildings, goals/suggestions, projections. |
| `Packages/MossvaleEngine/Sources/MossvaleEngine/Content/*.json` | **All game content**, versioned (`manifest.json`): skills, zones, 125 items, 108 activities (45 recipes), XP table, 12 buildings, 6 villagers, 40 requests, 7 collection pages, cosmetics, villager gifts (`gifts.json`), equipment (`gear.json`: slots, rarities, stat ranges, 16 craftable bases), the talent tree (`talents.json`: 5 branches, tiers, keystones), the garden beds (`garden.json`: grow times, fresh window, golden harvests, bed prices and upgrades), the kitchen (`kitchen.json`: stove dishes, cooking times and portions, the just-right window, stove prices and upgrades, and the order board's size, pay and waits), villager stories (`stories.json`: an arc per villager and a scene before and after each request), the fishing cast (`fishing.json`: target size, needle speed, catch size, cooldown), the farm's workbenches, pens and outings (`stations.json`: structures, their jobs, prices, posts, job lengths and paces), balance knobs. English + Spanish inline. |
| `App/` | SwiftUI app (iOS 17+): screens, GameStore, SwiftData save, StoreKit 2, notifications, sound/haptics. |
| `Widgets/` | WidgetKit: ready jobs and the next finish on the Home and Lock Screens. Tapping opens the farm summary. |
| `Shared/` | The snapshot the app writes for widgets (App Group). |
| `Config/Brand.xcconfig`, `App/Sources/Brand/` | **Branding single source of truth**: name and bundle IDs (xcconfig), palette and fonts (`Brand.swift`), all UI copy in EN/ES (`Copy.swift`, `{brand}` token). |
| `art/` | Higgsfield prompts (`prompts.md`), credit log (`CREDITS.md`), generated art (`generated/`), icon sheets and raw tiles (`source/`), rejected cozy direction (`archive_cozy/`). |
| `tools/` | `gen_content.py` (effort-based economy generator), `hf_generate.py` (budgeted Higgsfield batches), `slice_sheet.py` (icon sheets → icons), `slice_poses.py` (character pose sheets → pose sprites on one shared canvas), `import_art.py` (art → asset catalogs), `hf_audio.py` (Seed Audio sounds; raw takes in `art/source/audio`). |
| `docs/` | `RESEARCH.md` (reference study), `balance_report.md` (output of the 30-day simulation). |

## Build and run

```bash
xcodegen generate
```

```bash
open Mossvale.xcodeproj
```

Run the **Mossvale** scheme on an iPhone simulator. The scheme uses `App/Resources/Mossvale.storekit`, so the Pro purchase, cosmetics and tips can be tested locally.

Debug aids: add the launch argument `-MVDebugAwayHours 5` to pretend the app was closed for 5 hours (shows the "While you were away" sheet), `-MVAnimatorGallery` to see every skill's activity vignette at once, `-MVDebugGift marisol` (a villager, or a gift id such as `tomas_keepsake`) to leave a gift at the door, `-MVDebugMoment footbridge` to replay a building's restoration moment, `-MVDebugReveal 1` to show the workshop reveal for your best piece when opening Gear & stats, `-MVDebugPro 1` to turn Pro on without StoreKit, `-MVDebugCast 1` to clear the fishing-cast cooldown, `-MVDebugKitchen 1` to open the stoves and the order board (restores the first two buildings, adds 60 turnips), or `-MVResetTours 1` to see the guided tours again (Tomás's spotlight cards: the intro on a new game, then the farm and Villagers on first visit).

Sounds: the UI sounds (all but `sfx_tap.wav`) and the seamless ambience loops come from `/usr/bin/python3 tools/synth_sfx.py`, which synthesizes them (no samples, no licences).

## The farm: one mechanic

Everything the player makes happens on the Farm tab, in the same way: pick what to make, wait, collect. The tabs along the top are the farm's work areas: **Huerto** (beds), **Fogones** (stoves), **Taller** (workshop), **Corral** (animals), **Salidas** (fishing, foraging, logging, mining) and **Mejoras** (upgrades). There is no separate farmer or crafts screen; skill levels, gear and the talent tree live in the Profile.

Taller, Corral and Salidas are built from `stations.json`. Each **structure** (carpenter's bench, loom, kiln, forge, tool bench, coop, fold, dairy, hives, creek, dock, thicket, woodlot, quarry) unlocks with a skill level or a restored building, costs coins, and makes its own list of things. A structure has **posts**: one comes with it, more can be bought, and each post can be upgraded (+15% per level). A job is an activity plus a length (5 min, 30 min, 2 h, 8 h): longer jobs give more but a little less per minute, so the long ones are for before you leave. Materials are taken when the job starts (or "all you can" sizes the job to what you have), tools are made one at a time, and a job collected soon after it finishes gives +25%. Each family has its own pace (`pace` in `stations.json`), the main balance knob. The engine is `Stations.swift`; old saves load with no posts, and old farmer slots are cleared on load.

## The valley map

The Valley tab is one painted map (`map_valley`, generated from `art/source/jobs_valley.json`). Building and outing spots (fishing, woods, quarry: tapping one opens its Farm tab), and each villager's walking path, are fractions of the painting in `ValleyLayout` (`App/Sources/Views/Home/ValleyMapView.swift`): regenerate the map and re-place them. Restored buildings show in colour; the rest are greyed, the next one to restore with a hammer and the ones further ahead with a padlock. Clouds only part on the way in. Villager walkers come from `sheet_villagers_full` (sliced with `tools/slice_sheet.py`, prefix `walker_`).

## Music and sound

Two music loops play under the game: `music_farm` everywhere except the Valley, `music_valley` there, crossfading on tab changes and ducking while a sheet is open (Settings → Music turns them off). They were generated with Sonilo Music (`tools/hf_audio.py`), then trimmed and made seamless by crossfading the tail into the head. Harvesting plays `sfx_harvest` once per bed, a step higher each time along a pentatonic scale (`Feedback.harvestNote`). To keep the simulator quiet during checks, launch with `-mv.music '<false/>' -mv.uiSounds '<false/>' -mv.ambient '<false/>'`.

## Goals: follow something, come back to finish it

The farm's top bar follows one goal: the one the player pinned ("Follow this" on a building, a villager's request, the goal sheet, or a material in the pantry), or else the next building. It shows progress and the first thing missing; tapping it lists every material with what's there, a "Get" button that opens the farm area that makes it, when the work running now will cover it, and the button to restore or deliver once it can. `Plans.swift` holds the rules (`goalStatus`, `uses(of:)`, `goalItemsReadyAt`, counting chance finds such as creek pebbles at their expected amount); the pin is saved (and synced).

- Collecting by hand says what the item is for: "+3 Wild mint · Wren's order 3/7".
- When collecting makes the goal complete: "Now you can repair the Footbridge!".
- The away summary opens with the goal: do it now, collect and you can, what's missing (with Get), or when the running work brings the rest. A local notification fires when it does.
- Restorations leave a trace: a villager comes by with a line (`Content/moments.json`, hand-authored), and a building that opens a place offers "First outing: <place>".

## Gems (hard currency)

Coins stay the soft currency. **Gems** are the hard one: bought with real money, earned a few times in play, spent on things that save time or can't be had otherwise. All numbers live in `Content/gems.json`; the rules in `Gems.swift`.

- **Earned in play**: 15 to start (old saves get them once), +5 per Valley level, +5 per restored building, +3 per completed page of the Book.
- **Bought**: consumable packs `<bundle id>.gems.80 / .500 / .1200 / .2600` (add them in App Store Connect; `App/Resources/Mossvale.storekit` has them for testing from Xcode). A transaction is finished only after its gems are saved, so a crash or failed save credits it on the next launch; each transaction id is recorded in the save, so nothing is ever credited twice (not even after a cloud restore).
- **Spent on**: finishing a bed, stove or post now (tap it while it works; the cost grows with the time left, `remaining_minutes^0.75 / 3`, asked before spending more than 20), trading for coins (scaled by Valley level, better rate for bigger trades), and exclusive workshop gear (pick the piece; rare or epic guaranteed, at your level).
- The gem counter sits under the coins on the farm; tapping it opens the shop. Dev aid: `-MVDebugGems 500`.
- Art: `art/source/sheets/sheet_gems_b.png` sliced into `ui_gem`, the four pack images, coin piles, the two workshop boxes, `ui_finish_now`, and the Valley Keepers pieces (`ui_guardian_*`, `guardian_emblem`) for the coming membership.

## Developer tools

Settings › Developer: free gems and coins, Pro without buying it, and "finish every timer now". Shown in debug builds, and in any build (TestFlight, App Store) to accounts listed in the backend's `admins` table (`Backend/db/002_admins.sql`; the app asks `GET /v1/me`). Players never see it.

## The save game

The farm is written every few seconds to two places, and either one alone is enough to keep playing:

- the SwiftData store (in the App Group container; mirrored to the private iCloud database when `ENABLE_ICLOUD = YES`), and
- a plain-file vault in Application Support/Mossvale: `save.json` plus up to three older backups at least 15 minutes apart (`SaveVault.swift` in the engine).

Loading reads every copy and picks the readable one with the most progress. If the newest copy can't be read, an older one is used and the player is told. Copies that can't be read are moved to `Unreadable/` first, so nothing is ever written over them. If nothing can be read, or the save comes from a newer app, the game shows why (with Retry, Update, or Start over, which still keeps the old copies) instead of starting a new farm on top. Settings shows where the farm is kept, when it was last saved, any save error, "Save now" and "Export my farm". Each save carries a stable `playerID` (from the farm's seed and start date) and `savedAt`, so an account or cloud save can attach to it later.

### Account and cloud save (optional)

Settings › Account (and "I already have a farm" on the welcome screen) signs in with a code sent by email; no password. The farm is then copied to the cloud every ten minutes while playing and when the app goes to the background, and restored on a new iPhone. If the cloud has more progress than the phone, the player chooses which farm to keep (the other is kept aside). Deleting the account removes it and its cloud copy. The backend is Neon (Auth + Postgres + one Function); see `Backend/README.md`. `App/Sources/Services/Cloud.swift` is the client, `GameStore+Cloud.swift` the sync rules. Dev aids: `-MVDebugCloudSignup 1` signs in with a throwaway test account, `-MVDebugSettings 1` opens Settings.

Saves shipped by real versions live in `Tests/MossvaleEngineTests/Fixtures/`; a test loads and plays every one of them. Before a release, add the new format with `MV_WRITE_FIXTURE=save-v<N>-<date> swift test --filter testWriteFixture`.

## Engine tests and the balance simulation

```bash
cd Packages/MossvaleEngine && swift test
```

128 tests: goals (following, status with deposits, uses, letting go once done, when running work covers it, restoration lines), gems (welcome gift once, finish-now on beds/stoves/posts stays fresh, never spending what you don't have, exchange, guaranteed chest rarity and level, a purchase credited once even across a save round trip, gems earned in play), the save vault (backups spaced out and capped, the copy with the most progress wins, a broken newest copy falls back to a backup, unreadable copies are kept aside, saves from a newer app are refused, every shipped save still loads), content integrity and bilingual coverage, the farmer never grows crops or cooks dishes (those only come from beds and stoves), determinism (same seed → same result; chunked == single advance), offline cap (12h / 24h Pro), clock-backwards protection (time debt), craft queue and fallback, auto-refill when feed runs out, requests, buildings and stages, tools, mastery, collection pages, save migration, summary and projections, villager gifts (rates, cooldown, keepsakes, chunked == single advance, old saves), equipment (drop rate, rolled lines, equip/salvage, crafting cost, stats sheet, full bag), talents (points, ranks, tiers, respec, effects on offline cap / bag / gifts / drops), garden beds (seeds, crops just grow with nothing to tend, fresh vs late harvests, no withering, golden rate and determinism, buying and upgrading beds, old saves), kitchen stoves and orders (ingredients, pots just cook with nothing to tend, just right vs late, nothing burns, buying and upgrading stoves, deterministic orders that only ask for what can be made and pay better than selling, delivering, swapping, old saves), villager stories (every request is a bilingual chapter, guest speakers already live in the valley), the fishing cast (better casts land more, harder fish are harder, cooldown, old saves), the farm's structures (every activity has exactly one home, yield and the fresh bonus, long vs short jobs, materials taken at the start, tools one at a time, unlocking, buying posts and upgrades, old saves).

`BalanceSimulationTests` plays a free player for 30 days (5 check-ins a day) and writes `docs/balance_report.md` with time-to-milestone for every building, skill decade, request, page, tool and activity unlock, plus unlock spacing. The simulated player collects and restarts posts at each check-in, picking the longest job that fits until the next one. It asserts: Garden Plots restored in the first session, 6–11 buildings by day 30 (finale in month two), and 90% of unlock gaps within one check-in (240 minutes).

## Content pipeline

- Small edits (a line of dialogue, a price, a new request): edit the JSON directly and bump `contentVersion` in `manifest.json`.
- Economy-wide rebalancing: edit the effort model in `tools/gen_content.py`, run `python3 tools/gen_content.py Packages/MossvaleEngine/Sources/MossvaleEngine/Content`, then run `swift test` and read the balance report. (Re-running the generator overwrites the generated JSON; `garden.json`, `kitchen.json`, `stories.json` and `fishing.json` are written by hand and left alone. The generator reads `garden.json` and `kitchen.json` to set crop and dish XP, prices and request sizes from bed grow times and pot portions. Crops and dishes are station activities (`"station": "garden"` / `"stove"`): the farmer never runs them, and a crop you have no seed for can be planted once for free. The farmer's actions run at a human pace (`SLOW` in the generator), so every quantity in buildings and requests is sized to what you can really gather.)
- Art lives in `art/generated/` by scheme name: board tiles `building_<id>.png` + `building_<id>_ruined.png`, `zone_<id>.png`, `tile_<name>.png`; `item_<id>.png`, `ui_<name>.png`, `skill_<id>.png`, `villager_<id>.png`, `char_*.png`, `pet_<id>.png`. Run `python3 tools/import_art.py` after adding or replacing files. Missing art falls back to placeholders automatically.
- The valley board layout is data: `Content/board.json` (offset hex rows of `building:`, `zone:` and `tile:` cells).
- Generating art: `python3 tools/hf_generate.py jobs.json` (checks real costs first and refuses to pass the 150-credit cap); icon sheets are sliced with `.venv-art/bin/python tools/slice_sheet.py`.

## Before shipping

- Set `DEVELOPMENT_TEAM` in `Config/Brand.xcconfig`.
- iCloud backup: add the iCloud (CloudKit) capability with `ICLOUD_CONTAINER`, the Push Notifications capability and the `remote-notification` background mode, then set `ENABLE_ICLOUD = YES`. Until then saves stay on the device (with the file backups) and the iCloud switch is hidden.
- Create the in-app purchases in App Store Connect with the IDs in `Brand.Product` (`<bundle id>.pro`, `.cosmetic.autumn`, `.cosmetic.meadow`, `.tip.small/medium/large`).
- Verify that the name is available (App Store, trademarks, domains) before launch. Renaming = `APP_DISPLAY_NAME` + `BUNDLE_ID` in the xcconfig.
- Audio: UI sounds and two ambient loops come from Seed Audio (`tools/hf_audio.py`); zones without their own loop use the farm loop. Replace any file in `App/Resources/Audio` keeping its name.
