# Mossvale (working name)

A cozy, offline-first idle game for iPhone: restore a forgotten valley by farming, fishing, foraging and cooking. Progress keeps going while the app is closed.

## Layout

| Path | What it is |
|---|---|
| `Packages/MossvaleEngine` | Pure Swift game engine (no UI): content loading, deterministic tick/offline simulation, XP, seeded drops, crafting queue, requests, buildings, goals/suggestions, projections. |
| `Packages/MossvaleEngine/Sources/MossvaleEngine/Content/*.json` | **All game content**, versioned (`manifest.json`): skills, zones, 125 items, 108 activities (45 recipes), XP table, 12 buildings, 6 villagers, 40 requests, 7 collection pages, cosmetics, villager gifts (`gifts.json`), equipment (`gear.json`: slots, rarities, stat ranges, 16 craftable bases), the talent tree (`talents.json`: 5 branches, tiers, keystones), the garden beds (`garden.json`: grow times, fresh window, golden harvests, bed prices and upgrades), the kitchen (`kitchen.json`: stove dishes, cooking times and portions, the just-right window, stove prices and upgrades, and the order board's size, pay and waits), villager stories (`stories.json`: an arc per villager and a scene before and after each request), the fishing cast (`fishing.json`: target size, needle speed, catch size, cooldown), balance knobs. English + Spanish inline. |
| `App/` | SwiftUI app (iOS 17+): screens, GameStore, SwiftData save, StoreKit 2, notifications, sound/haptics. |
| `Widgets/` | WidgetKit: Home Screen (small/medium) and Lock Screen (circular/rectangular/inline). |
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

Debug aids: add the launch argument `-MVDebugAwayHours 5` to pretend the app was closed for 5 hours (shows the "While you were away" sheet), `-MVAnimatorGallery` to see every skill's activity vignette at once, `-MVDebugGift marisol` (a villager, or a gift id such as `tomas_keepsake`) to leave a gift at the door, `-MVDebugMoment footbridge` to replay a building's restoration moment, `-MVDebugReveal 1` to show the workshop reveal for your best piece when opening Gear & stats, `-MVDebugPro 1` to turn Pro on (second worker) without StoreKit, `-MVDebugCast 1` to clear the fishing-cast cooldown, `-MVDebugKitchen 1` to open the stoves and the order board (restores the first two buildings, adds 60 turnips), or `-MVResetTours 1` to see the guided tours again (Tomás's spotlight cards: the intro on a new game, then the farm, Crafts and Villagers on first visit).

Sounds: the UI sounds (all but `sfx_tap.wav`) and the seamless ambience loops come from `/usr/bin/python3 tools/synth_sfx.py`, which synthesizes them (no samples, no licences).

## The valley map

The Valley tab is one painted map (`map_valley`, generated from `art/source/jobs_valley.json`). Building and work-area spots, and each villager's walking path, are fractions of the painting in `ValleyLayout` (`App/Sources/Views/Home/ValleyMapView.swift`): regenerate the map and re-place them. Restored buildings show in colour; the rest are greyed, the next one to restore with a hammer and the ones further ahead with a padlock. Clouds only part on the way in. Villager walkers come from `sheet_villagers_full` (sliced with `tools/slice_sheet.py`, prefix `walker_`).

## Music and sound

Two music loops play under the game: `music_farm` everywhere except the Valley, `music_valley` there, crossfading on tab changes and ducking while a sheet is open (Settings → Music turns them off). They were generated with Sonilo Music (`tools/hf_audio.py`), then trimmed and made seamless by crossfading the tail into the head. Harvesting plays `sfx_harvest` once per bed, a step higher each time along a pentatonic scale (`Feedback.harvestNote`). To keep the simulator quiet during checks, launch with `-mv.music '<false/>' -mv.uiSounds '<false/>' -mv.ambient '<false/>'`.

## Engine tests and the balance simulation

```bash
cd Packages/MossvaleEngine && swift test
```

85 tests: content integrity and bilingual coverage, the farmer never grows crops or cooks dishes (those only come from beds and stoves), determinism (same seed → same result; chunked == single advance), offline cap (12h / 24h Pro), clock-backwards protection (time debt), craft queue and fallback, auto-refill when feed runs out, requests, buildings and stages, tools, mastery, collection pages, save migration, summary and projections, villager gifts (rates, cooldown, keepsakes, chunked == single advance, old saves), equipment (drop rate, rolled lines, equip/salvage, crafting cost, stats sheet, full bag), talents (points, ranks, tiers, respec, effects on offline cap / bag / gifts / drops), garden beds (seeds, crops just grow with nothing to tend, fresh vs late harvests, no withering, golden rate and determinism, buying and upgrading beds, old saves), kitchen stoves and orders (ingredients, pots just cook with nothing to tend, just right vs late, nothing burns, buying and upgrading stoves, deterministic orders that only ask for what can be made and pay better than selling, delivering, swapping, old saves), villager stories (every request is a bilingual chapter, guest speakers already live in the valley), the fishing cast (better casts land more, harder fish are harder, cooldown, old saves).

`BalanceSimulationTests` plays a free player for 30 days (5 check-ins a day) and writes `docs/balance_report.md` with time-to-milestone for every building, skill decade, request, page, tool and activity unlock, plus unlock spacing. It asserts: Garden Plots restored in the first session, 6–11 buildings by day 30 (finale in month two), and 90% of unlock gaps within 40 active minutes.

## Content pipeline

- Small edits (a line of dialogue, a price, a new request): edit the JSON directly and bump `contentVersion` in `manifest.json`.
- Economy-wide rebalancing: edit the effort model in `tools/gen_content.py`, run `python3 tools/gen_content.py Packages/MossvaleEngine/Sources/MossvaleEngine/Content`, then run `swift test` and read the balance report. (Re-running the generator overwrites the generated JSON; `garden.json`, `kitchen.json`, `stories.json` and `fishing.json` are written by hand and left alone. The generator reads `garden.json` and `kitchen.json` to set crop and dish XP, prices and request sizes from bed grow times and pot portions. Crops and dishes are station activities (`"station": "garden"` / `"stove"`): the farmer never runs them, and a crop you have no seed for can be planted once for free. The farmer's actions run at a human pace (`SLOW` in the generator), so every quantity in buildings and requests is sized to what you can really gather.)
- Art lives in `art/generated/` by scheme name: board tiles `building_<id>.png` + `building_<id>_ruined.png`, `zone_<id>.png`, `tile_<name>.png`; `item_<id>.png`, `ui_<name>.png`, `skill_<id>.png`, `villager_<id>.png`, `char_*.png`, `pet_<id>.png`. Run `python3 tools/import_art.py` after adding or replacing files. Missing art falls back to placeholders automatically.
- The valley board layout is data: `Content/board.json` (offset hex rows of `building:`, `zone:` and `tile:` cells).
- Generating art: `python3 tools/hf_generate.py jobs.json` (checks real costs first and refuses to pass the 150-credit cap); icon sheets are sliced with `.venv-art/bin/python tools/slice_sheet.py`.

## Before shipping

- Set `DEVELOPMENT_TEAM` in `Config/Brand.xcconfig`.
- iCloud backup: add the iCloud (CloudKit) capability with `ICLOUD_CONTAINER`, the Push Notifications capability and the `remote-notification` background mode, then set `ENABLE_ICLOUD = YES`. Until then saves are local-only (the toggle is there, the sync is off).
- Create the in-app purchases in App Store Connect with the IDs in `Brand.Product` (`<bundle id>.pro`, `.cosmetic.autumn`, `.cosmetic.meadow`, `.tip.small/medium/large`).
- Verify that the name is available (App Store, trademarks, domains) before launch. Renaming = `APP_DISPLAY_NAME` + `BUNDLE_ID` in the xcconfig.
- Audio: UI sounds and two ambient loops come from Seed Audio (`tools/hf_audio.py`); zones without their own loop use the farm loop. Replace any file in `App/Resources/Audio` keeping its name.
