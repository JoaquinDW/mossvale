# Higgsfield credit log (v1 budget: 150 credits)

Costs checked with `higgsfield generate cost` on 2026-11-30:
- nano_banana_flash (Nano Banana 2): 1.5 cr @1k, 2 cr @2k
- recraft_v4_1 (Recraft V4.1): 1.25 cr standard, 2.5 cr vector

| # | Asset | Model | Res | Credits | Running total |
|---|-------|-------|-----|---------|---------------|
| 1 | keyart_valley (style anchor) | nano_banana_flash | 2k 16:9 | 2 | 2 |
| 2 | appicon_option_a | recraft_v4_1 standard | 1k 1:1 | 1.25 | 3.25 |
| 3 | appicon_option_b (anchor ref) | nano_banana_flash | 1k 1:1 | 1.5 | 4.75 |

**Spent so far: 4.75 / 150 credits.** Further generation is paused until the style anchor and icon direction are approved.

## Planned batch (pending approval), all with `keyart_valley.png` as the reference image

| Priority | Assets | Model / settings | Est. credits |
|---|---|---|---|
| 2 | App icon: 1–2 more options in the anchor style | nano_banana_flash 1k 1:1 | 3 |
| 3 | Farmer: front view + 2 small activity poses (`char_farmer_idle`, `char_farmer_fish`, `char_farmer_farm`) | nano_banana_flash 1k | 4.5 |
| 4 | 6 zone headers (`zone_*`) | nano_banana_flash 2k 16:9 | 12 |
| 5 | Item icon sheets: 125 items as 8 sheets of 4×4 on flat cream, sliced locally (`item_*`) | nano_banana_flash 2k 1:1 | 16 |
| 6 | 6 villager portraits (`villager_*`) | nano_banana_flash 1k 1:1 | 9 |
| 7 | 12 restored buildings (`building_*`; ruined state is done in code) | nano_banana_flash 1k 4:3 | 18 |
| – | Retries/re-rolls reserve | | ~15 |
| | **Total planned** | | **~78 (≈ 83 with spend so far)** |

## History
| Phase | What | Credits |
|---|---|---|
| 1 | Cozy storybook anchor + 2 icon options | 4.75 |
| 2 | Cozy batch 1 (farmer, 6 zones, crops sheet) — direction later rejected | 16 |
| 3 | Cozy batch 2, stopped on request; already-submitted jobs were charged | 26 |
| 4 | Four style tests (editorial, painterly, folk print, poster) | 6 |
| 5 | Game-direction tests: 6-tile sheet, 1 GPT tile, UI concept | 4.5 |
| 6 | Game art: 11 restored buildings, 6 zones, 4 decor tiles, 10 icon sheets, farmer, helper, 3 pets, 6 villagers, app icon | 49.5 |
| 7 | 12 ruined building tiles (each from its restored tile) | 15 |
| 8 | Audio: 4 UI sounds × 2 takes + 3 ambient loops (Seed Audio, priced by prompt length; estimate with a dummy prompt said 0.1 each) | 12.3 |
| 9 | Activity vignettes: 8 skill scenes (GPT Image 2.5 medium 1k, 0.5 each) + 1 sheet of 8 farmer work poses (2k medium, 0.75) | 4.75 |
| 10 | Equipment icons: 16 gear pieces in one sheet (GPT Image 2.5, 2k medium) | 0.75 |
| 11 | Garden: 6 bed stages (empty, sown, sprouts, young, grown, dry) + seed packet, watering can, basket in one sheet (GPT Image 2.5, 2k medium) | 0.75 |
| 12 | Kitchen: 6 hearth-and-pot stages (cold, simmer, cooking, boiling over, just right, keeping warm) + wooden spoon, order board, order note in one sheet (GPT Image 2.5, 2k medium) | 0.75 |
| 13 | Farm scene: one tall painted homestead background for the Farm screen (GPT Image 2.5, 2k medium, 9:16) | 0.75 |
| 14 | Fishing cast (budget raised to 200 for it): dock scene at golden hour (GPT Image 2.5, 2k high, 2.25), four cast poses of the farmer from behind and nine water effects (2k medium, 0.75 each); seven Seed Audio takes for cast, plop, reel, catch and perfect (7.40) | 11.15 |
| 15 | Valley map: one painted 2:3 overworld of the whole valley for the Valley tab (GPT Image 2.5, 4k high, 3.25) and six full-body walking villagers in one transparent sheet (1k high, 1.25) | 4.50 |
| 16 | Music and swipe sounds: two 60 s Sonilo Music loops (farm, valley; 3.75 each), two takes of the harvest note, a cloud whoosh and a parchment rustle (Seed Audio, 5.10) | 12.60 |
| 17 | Planting and cooking sounds: seeds into soil, ingredients into the pot, ladling out, stirring (Seed Audio, one take each) | 4.10 |
| | **Total** | **174.15 / 200** |

Account balance went 557.88 → 423.83 (134.05) before phase 9. Per-job detail: `art/source/log.jsonl`. Remaining: 25.85 (cap raised from 150 to 200 for the fishing cast).
Costs checked with `higgsfield generate cost`: GPT Image 2.5 high 1k = 1.25, 2k medium = 0.75; Nano Banana 2 1k = 1.5, 2k = 2.
