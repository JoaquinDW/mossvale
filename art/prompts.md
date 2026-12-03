# Mossvale art prompts (v1, game direction)

Direction: painted isometric diorama tiles for a village board, semi-realistic game art, deep teal backdrop, wood-and-parchment UI.
Style anchor: `building_mill.png` (the first GPT Image tile). Every board tile was generated with it as the reference image;
each `*_ruined` tile used its own restored tile as reference so both states match exactly.
Icons were generated as transparent sheets (`art/source/sheets/`) and sliced locally with `tools/slice_sheet.py`.
Regenerate any asset with `tools/hf_generate.py` using the model, params, reference and prompt below.

Earlier rejected directions (cozy storybook, four style tests) are kept in `art/archive_cozy/` and `art/source/directions/`.

## ui_concept_gpt
- Model: `gpt_image_2_5` · params `["--aspect_ratio", "9:16", "--resolution", "1k", "--quality", "high"]` · reference upload: none
- Job `bde5382b-ef59-40b3-b97c-218bee28eb92` · 1.25 credits · file `art/source/directions/ui_concept_gpt.png`

> Concept mockup of a single portrait iPhone screen for a relaxing idle farming and village-restoration game. Top: a compact resource bar with a gold coin counter, a player level badge and a settings button, all with small painted icons. Middle and most of the screen: an isometric hex-tile map of a river valley, some tiles restored (mill, fields, cottages), some tiles in ruins with rubble and a small hammer marker, a tiny farmer figure on one tile. Lower part: a framed panel showing the current activity with a painted fish icon, the text 'Fishing · Mill Creek', level 12, a progress bar and a round 'Collect' button. Bottom: a navigation bar with five painted icons (Valley, Skills, Pantry, Villagers, Book). Style: polished mid-core mobile game UI, panels of dark wood and warm parchment with subtle gold trim, deep teal-green backdrop behind the map, chunky readable buttons, hand-painted icons, mature and premium, not childish, not dark, clean modern typography.

## tile_test_gpt
- Model: `gpt_image_2_5` · params `["--aspect_ratio", "1:1", "--resolution", "1k", "--quality", "high", "--background", "transparent"]` · reference upload: none
- Job `ec36127a-c0b2-4072-a7d6-89555a93049e` · 1.25 credits · file `art/source/directions/tile_test_gpt.png`

> A single isometric hexagonal map tile for a strategy and city-builder game, highly detailed hand-painted digital game art, semi-realistic, rich natural colours with good contrast, crisp readable details, viewed from above at a 30 degree isometric angle, the hexagon shows a thick layered earth and stone cross-section on its visible sides, like a floating diorama piece: a restored wooden watermill on a small creek with a turning water wheel, a sack of flour by the door, a little stone footpath. Transparent background, the tile centered, no text.

## building_garden_plots
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: cfa37de9-5468-42ad-9673-f14dae06756d
- Job `4b3ab600-b920-4124-9b70-6d54c7e835da` · 1.25 credits · file `art/generated/building_garden_plots.png`

> Isometric hexagonal map tile for a mobile village-building and idle farming game, in exactly the same rendering style, camera angle, scale, lighting and thick layered earth-and-stone base as the reference tile. Highly detailed hand-painted digital game art, semi-realistic, rich natural colours. Transparent background, the whole tile centered and fully visible, nothing outside the tile, no text. The tile shows: neat raised vegetable beds with cabbages, carrots and turnips, a small wooden potting shed, a gate, a scarecrow and a watering can

## building_footbridge
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: cfa37de9-5468-42ad-9673-f14dae06756d
- Job `71b53704-d70b-48e2-9c1a-07a68b3003ae` · 1.25 credits · file `art/generated/building_footbridge.png`

> Isometric hexagonal map tile for a mobile village-building and idle farming game, in exactly the same rendering style, camera angle, scale, lighting and thick layered earth-and-stone base as the reference tile. Highly detailed hand-painted digital game art, semi-realistic, rich natural colours. Transparent background, the whole tile centered and fully visible, nothing outside the tile, no text. The tile shows: a creek crossing the tile with a small arched stone footbridge over it, fresh mortar, flowers on the parapet, reeds on the banks

## building_workshop
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: cfa37de9-5468-42ad-9673-f14dae06756d
- Job `1a6b22fa-f23d-4683-bd4a-ce7a7b200e6e` · 1.25 credits · file `art/generated/building_workshop.png`

> Isometric hexagonal map tile for a mobile village-building and idle farming game, in exactly the same rendering style, camera angle, scale, lighting and thick layered earth-and-stone base as the reference tile. Highly detailed hand-painted digital game art, semi-realistic, rich natural colours. Transparent background, the whole tile centered and fully visible, nothing outside the tile, no text. The tile shows: a timber-framed carpenter's workshop with a big open door, sawhorses, stacked planks, a grindstone and a hanging sign

## building_stable
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: cfa37de9-5468-42ad-9673-f14dae06756d
- Job `a12fca3d-7f09-49c0-b681-6083e149d20e` · 1.25 credits · file `art/generated/building_stable.png`

> Isometric hexagonal map tile for a mobile village-building and idle farming game, in exactly the same rendering style, camera angle, scale, lighting and thick layered earth-and-stone base as the reference tile. Highly detailed hand-painted digital game art, semi-realistic, rich natural colours. Transparent background, the whole tile centered and fully visible, nothing outside the tile, no text. The tile shows: a wooden stable with a red tiled roof, a horse looking over a paddock fence, hay bales and a water trough

## building_bakery
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: cfa37de9-5468-42ad-9673-f14dae06756d
- Job `bdcbb68c-8444-42d7-8afe-b0549348ebe1` · 1.25 credits · file `art/generated/building_bakery.png`

> Isometric hexagonal map tile for a mobile village-building and idle farming game, in exactly the same rendering style, camera angle, scale, lighting and thick layered earth-and-stone base as the reference tile. Highly detailed hand-painted digital game art, semi-realistic, rich natural colours. Transparent background, the whole tile centered and fully visible, nothing outside the tile, no text. The tile shows: a stone village bakery with a round brick oven chimney puffing smoke, loaves in the window, a striped awning and flour sacks

## building_market
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: cfa37de9-5468-42ad-9673-f14dae06756d
- Job `c90d4a37-b2a0-44d3-aa92-7fb8b01f31a5` · 1.25 credits · file `art/generated/building_market.png`

> Isometric hexagonal map tile for a mobile village-building and idle farming game, in exactly the same rendering style, camera angle, scale, lighting and thick layered earth-and-stone base as the reference tile. Highly detailed hand-painted digital game art, semi-realistic, rich natural colours. Transparent background, the whole tile centered and fully visible, nothing outside the tile, no text. The tile shows: a small village market of four wooden stalls with striped awnings, crates of vegetables, flowers and fish

## building_apiary
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: cfa37de9-5468-42ad-9673-f14dae06756d
- Job `6b40fe35-4a92-403f-b9e0-7e1d1104bbd7` · 1.25 credits · file `art/generated/building_apiary.png`

> Isometric hexagonal map tile for a mobile village-building and idle farming game, in exactly the same rendering style, camera angle, scale, lighting and thick layered earth-and-stone base as the reference tile. Highly detailed hand-painted digital game art, semi-realistic, rich natural colours. Transparent background, the whole tile centered and fully visible, nothing outside the tile, no text. The tile shows: rows of painted wooden beehives among purple lavender, a small beekeeper's hut and buzzing bees

## building_smokehouse
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: cfa37de9-5468-42ad-9673-f14dae06756d
- Job `461e646e-ef96-48d3-b622-b7b4e076b0db` · 1.25 credits · file `art/generated/building_smokehouse.png`

> Isometric hexagonal map tile for a mobile village-building and idle farming game, in exactly the same rendering style, camera angle, scale, lighting and thick layered earth-and-stone base as the reference tile. Highly detailed hand-painted digital game art, semi-realistic, rich natural colours. Transparent background, the whole tile centered and fully visible, nothing outside the tile, no text. The tile shows: a stone smokehouse with a tall chimney and thin blue smoke, fish hanging under the eaves and a stacked woodpile

## building_greenhouse
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: cfa37de9-5468-42ad-9673-f14dae06756d
- Job `fab32b05-21c0-4686-9962-520f3f83011a` · 1.25 credits · file `art/generated/building_greenhouse.png`

> Isometric hexagonal map tile for a mobile village-building and idle farming game, in exactly the same rendering style, camera angle, scale, lighting and thick layered earth-and-stone base as the reference tile. Highly detailed hand-painted digital game art, semi-realistic, rich natural colours. Transparent background, the whole tile centered and fully visible, nothing outside the tile, no text. The tile shows: a Victorian glass greenhouse with white iron frames, full of green plants, melons and flowers, a small herb garden

## building_lighthouse_dock
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: cfa37de9-5468-42ad-9673-f14dae06756d
- Job `0a03018a-48c1-4803-bbe2-20bfcfda21f1` · 1.25 credits · file `art/generated/building_lighthouse_dock.png`

> Isometric hexagonal map tile for a mobile village-building and idle farming game, in exactly the same rendering style, camera angle, scale, lighting and thick layered earth-and-stone base as the reference tile. Highly detailed hand-painted digital game art, semi-realistic, rich natural colours. Transparent background, the whole tile centered and fully visible, nothing outside the tile, no text. The tile shows: half of the tile is calm lake water with a wooden dock, a small white lighthouse with a lit lamp at the end, two rowing boats

## building_festival_square
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: cfa37de9-5468-42ad-9673-f14dae06756d
- Job `6b7a2ef8-cfdb-4d6d-ad00-2d419f72e41e` · 1.25 credits · file `art/generated/building_festival_square.png`

> Isometric hexagonal map tile for a mobile village-building and idle farming game, in exactly the same rendering style, camera angle, scale, lighting and thick layered earth-and-stone base as the reference tile. Highly detailed hand-painted digital game art, semi-realistic, rich natural colours. Transparent background, the whole tile centered and fully visible, nothing outside the tile, no text. The tile shows: a cobbled village square decorated for a festival with lanterns, colourful bunting, a long table under a big tree and a small stage

## zone_garden_plots
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: cfa37de9-5468-42ad-9673-f14dae06756d
- Job `4a4ed27b-9e21-4a7c-9921-e757448490b5` · 1.25 credits · file `art/generated/zone_garden_plots.png`

> Isometric hexagonal map tile for a mobile village-building and idle farming game, in exactly the same rendering style, camera angle, scale, lighting and thick layered earth-and-stone base as the reference tile. Highly detailed hand-painted digital game art, semi-realistic, rich natural colours. Transparent background, the whole tile centered and fully visible, nothing outside the tile, no text. The tile shows: open farm fields: a golden wheat field, rows of vegetables and a scarecrow, a hedge along the edge

## zone_mill_creek
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: cfa37de9-5468-42ad-9673-f14dae06756d
- Job `e116c82b-5900-4606-bfce-4bd8f8ae1c8e` · 1.25 credits · file `art/generated/zone_mill_creek.png`

> Isometric hexagonal map tile for a mobile village-building and idle farming game, in exactly the same rendering style, camera angle, scale, lighting and thick layered earth-and-stone base as the reference tile. Highly detailed hand-painted digital game art, semi-realistic, rich natural colours. Transparent background, the whole tile centered and fully visible, nothing outside the tile, no text. The tile shows: a clear creek with mossy stones, reeds, a small wooden fishing jetty with a bucket and a fishing rod

## zone_old_woods
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: cfa37de9-5468-42ad-9673-f14dae06756d
- Job `4553e944-429c-4f65-8af8-f46da0f0a81b` · 1.25 credits · file `art/generated/zone_old_woods.png`

> Isometric hexagonal map tile for a mobile village-building and idle farming game, in exactly the same rendering style, camera angle, scale, lighting and thick layered earth-and-stone base as the reference tile. Highly detailed hand-painted digital game art, semi-realistic, rich natural colours. Transparent background, the whole tile centered and fully visible, nothing outside the tile, no text. The tile shows: a dense old oak forest with a woodcutter's stump, an axe, stacked logs, mushrooms and berry bushes

## zone_quarry
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: cfa37de9-5468-42ad-9673-f14dae06756d
- Job `b4f34c7a-e375-429d-8e28-86845f2b7929` · 1.25 credits · file `art/generated/zone_quarry.png`

> Isometric hexagonal map tile for a mobile village-building and idle farming game, in exactly the same rendering style, camera angle, scale, lighting and thick layered earth-and-stone base as the reference tile. Highly detailed hand-painted digital game art, semi-realistic, rich natural colours. Transparent background, the whole tile centered and fully visible, nothing outside the tile, no text. The tile shows: a grey stone quarry pit with copper streaks, a mine cart on rails and a small wooden crane

## zone_farmhouse_kitchen
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: cfa37de9-5468-42ad-9673-f14dae06756d
- Job `46469541-59ed-40c9-abb7-01ecbbb7ea9c` · 1.25 credits · file `art/generated/zone_farmhouse_kitchen.png`

> Isometric hexagonal map tile for a mobile village-building and idle farming game, in exactly the same rendering style, camera angle, scale, lighting and thick layered earth-and-stone base as the reference tile. Highly detailed hand-painted digital game art, semi-realistic, rich natural colours. Transparent background, the whole tile centered and fully visible, nothing outside the tile, no text. The tile shows: the player's home: a cosy stone farmhouse with a smoking chimney, a kitchen garden and a woodpile

## zone_meadow_corral
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: cfa37de9-5468-42ad-9673-f14dae06756d
- Job `f8a3f4ca-8b3e-480a-b09e-26e1a920296f` · 1.25 credits · file `art/generated/zone_meadow_corral.png`

> Isometric hexagonal map tile for a mobile village-building and idle farming game, in exactly the same rendering style, camera angle, scale, lighting and thick layered earth-and-stone base as the reference tile. Highly detailed hand-painted digital game art, semi-realistic, rich natural colours. Transparent background, the whole tile centered and fully visible, nothing outside the tile, no text. The tile shows: a green meadow with a wooden corral, fluffy sheep, a cow, hens and a small shed

## tile_forest
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: cfa37de9-5468-42ad-9673-f14dae06756d
- Job `8fa27abf-ad48-433a-85c3-421871326bcb` · 1.25 credits · file `art/generated/tile_forest.png`

> Isometric hexagonal map tile for a mobile village-building and idle farming game, in exactly the same rendering style, camera angle, scale, lighting and thick layered earth-and-stone base as the reference tile. Highly detailed hand-painted digital game art, semi-realistic, rich natural colours. Transparent background, the whole tile centered and fully visible, nothing outside the tile, no text. The tile shows: a dense pine and fir forest

## tile_lake
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: cfa37de9-5468-42ad-9673-f14dae06756d
- Job `0bc3e7c5-18b0-4c39-a238-0ab20a019fff` · 1.25 credits · file `art/generated/tile_lake.png`

> Isometric hexagonal map tile for a mobile village-building and idle farming game, in exactly the same rendering style, camera angle, scale, lighting and thick layered earth-and-stone base as the reference tile. Highly detailed hand-painted digital game art, semi-realistic, rich natural colours. Transparent background, the whole tile centered and fully visible, nothing outside the tile, no text. The tile shows: a calm blue lake with lily pads and reeds on one shore

## tile_hills
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: cfa37de9-5468-42ad-9673-f14dae06756d
- Job `57f59178-fedf-4064-b450-14af8c4941fe` · 1.25 credits · file `art/generated/tile_hills.png`

> Isometric hexagonal map tile for a mobile village-building and idle farming game, in exactly the same rendering style, camera angle, scale, lighting and thick layered earth-and-stone base as the reference tile. Highly detailed hand-painted digital game art, semi-realistic, rich natural colours. Transparent background, the whole tile centered and fully visible, nothing outside the tile, no text. The tile shows: rocky hills with grey boulders, heather and a few small pines

## tile_meadow
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: cfa37de9-5468-42ad-9673-f14dae06756d
- Job `62a94805-9940-4524-a80f-b0f14dcdc402` · 1.25 credits · file `art/generated/tile_meadow.png`

> Isometric hexagonal map tile for a mobile village-building and idle farming game, in exactly the same rendering style, camera angle, scale, lighting and thick layered earth-and-stone base as the reference tile. Highly detailed hand-painted digital game art, semi-realistic, rich natural colours. Transparent background, the whole tile centered and fully visible, nothing outside the tile, no text. The tile shows: a wildflower meadow with tall grass and a single old tree

## sheet_crops
- Model: `gpt_image_2_5` · params `{"quality": "medium", "resolution": "2k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: none
- Job `3d3b02f2-8e74-4ec7-b31b-b852bf27b816` · 0.75 credits · file `art/source/sheets/sheet_crops.png`

> A sheet of 16 game item icons arranged in an evenly spaced 4 by 4 grid on a transparent background. Premium hand-painted mobile game inventory icons: semi-realistic, rich colours, soft top-left lighting, a subtle dark outline, each a single object centered in its own cell with empty space around it, no overlap, no frames, no grid lines, no text, no numbers. Row 1 left to right: a turnip, a carrot, a potato, a sheaf of wheat. Row 2 left to right: a green cabbage, a brown onion, a strawberry, a red tomato. Row 3 left to right: an orange pumpkin, an ear of sweetcorn, a bulb of garlic, a sprig of lavender. Row 4 left to right: a sunflower head, a pale moonmelon with silvery crescent markings, a cluster of golden honeyberries, a smooth grey creek pebble.

## sheet_fish
- Model: `gpt_image_2_5` · params `{"quality": "medium", "resolution": "2k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: none
- Job `1d55761d-7b5f-4c17-9e49-a0c131928568` · 0.75 credits · file `art/source/sheets/sheet_fish.png`

> A sheet of 16 game item icons arranged in an evenly spaced 4 by 4 grid on a transparent background. Premium hand-painted mobile game inventory icons: semi-realistic, rich colours, soft top-left lighting, a subtle dark outline, each a single object centered in its own cell with empty space around it, no overlap, no frames, no grid lines, no text, no numbers. Row 1 left to right: a tiny silver minnow, a striped perch, a speckled brook trout, a grey chub. Row 2 left to right: a mirror carp, a long river eel, a green pike, a whiskered catfish. Row 3 left to right: a pink-silver salmon, a round orange-blue sunfish, a dark-green lake bass, a translucent glassfin fish. Row 4 left to right: a dark fish with a glowing lantern lure, a piece of bleached driftwood, a white hen feather, a golden block of beeswax.

## sheet_forage
- Model: `gpt_image_2_5` · params `{"quality": "medium", "resolution": "2k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: none
- Job `6ec8b30f-c273-49e8-98a9-7011649c2f28` · 0.75 credits · file `art/source/sheets/sheet_forage.png`

> A sheet of 16 game item icons arranged in an evenly spaced 4 by 4 grid on a transparent background. Premium hand-painted mobile game inventory icons: semi-realistic, rich colours, soft top-left lighting, a subtle dark outline, each a single object centered in its own cell with empty space around it, no overlap, no frames, no grid lines, no text, no numbers. Row 1 left to right: a sprig of wild mint, a cluster of blackberries, a nettle stem, three hazelnuts. Row 2 left to right: golden chanterelle mushrooms, creamy elderflower clusters, wild garlic leaves with white flowers, heart-shaped wood sorrel leaves. Row 3 left to right: two pinecones, a black truffle, a clump of moss with dewdrops, a pale glowing star-shaped flower. Row 4 left to right: a four-leaf clover, a tiny ring of fairy mushrooms, a striped owl feather, a golden piece of amber resin.

## sheet_timber_stone
- Model: `gpt_image_2_5` · params `{"quality": "medium", "resolution": "2k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: none
- Job `ce9e6320-31d3-4639-9aba-cc998420f7f3` · 0.75 credits · file `art/source/sheets/sheet_timber_stone.png`

> A sheet of 16 game item icons arranged in an evenly spaced 4 by 4 grid on a transparent background. Premium hand-painted mobile game inventory icons: semi-realistic, rich colours, soft top-left lighting, a subtle dark outline, each a single object centered in its own cell with empty space around it, no overlap, no frames, no grid lines, no text, no numbers. Row 1 left to right: a pine log, a white birch log, an oak log, a willow log. Row 2 left to right: a reddish maple log, a cedar log, a silvery-barked log, a grey field stone. Row 3 left to right: a lump of clay, copper ore with green streaks, a lump of coal, rusty iron ore. Row 4 left to right: a clear quartz crystal, silver ore, a purple amethyst cluster, a pale glowing moonstone.

## sheet_animal_materials
- Model: `gpt_image_2_5` · params `{"quality": "medium", "resolution": "2k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: none
- Job `5ec416ad-65b8-44b9-90d6-a072c4b01871` · 0.75 credits · file `art/source/sheets/sheet_animal_materials.png`

> A sheet of 16 game item icons arranged in an evenly spaced 4 by 4 grid on a transparent background. Premium hand-painted mobile game inventory icons: semi-realistic, rich colours, soft top-left lighting, a subtle dark outline, each a single object centered in its own cell with empty space around it, no overlap, no frames, no grid lines, no text, no numbers. Row 1 left to right: a brown egg, a skein of cream wool, a glass bottle of milk, a small clay jug of goat milk. Row 2 left to right: a jar of honey, a white angora wool skein, a pale blue duck egg, a lustrous pearl. Row 3 left to right: a spiral fossil shell, a star-shaped glowing glass shard, a golden egg, a stack of pale pine planks. Row 4 left to right: a coil of green twine, a terracotta brick, a copper ingot, a stack of dark oak planks.

## sheet_dishes
- Model: `gpt_image_2_5` · params `{"quality": "medium", "resolution": "2k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: none
- Job `c3e59b0b-ca4b-4223-b3ea-e35d258b163e` · 0.75 credits · file `art/source/sheets/sheet_dishes.png`

> A sheet of 16 game item icons arranged in an evenly spaced 4 by 4 grid on a transparent background. Premium hand-painted mobile game inventory icons: semi-realistic, rich colours, soft top-left lighting, a subtle dark outline, each a single object centered in its own cell with empty space around it, no overlap, no frames, no grid lines, no text, no numbers. Row 1 left to right: a bowl of turnip soup, grilled minnows on a plate, a cup of mint tea, a baked potato with butter. Row 2 left to right: a grilled trout on a plate, a jar of blackberry jam, a round loaf of country bread, a herb omelette on a plate. Row 3 left to right: a bowl of mushroom stew, a golden fish pie, a slice of carrot cake, a smoked eel on a board. Row 4 left to right: a honey cake, salmon with tomato and garlic on a plate, a pumpkin pie, a wheel of cheese.

## sheet_feast_materials
- Model: `gpt_image_2_5` · params `{"quality": "medium", "resolution": "2k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: none
- Job `765bed6c-f67b-4e73-b7a7-041ea504bfb1` · 0.75 credits · file `art/source/sheets/sheet_feast_materials.png`

> A sheet of 9 game item icons arranged in an evenly spaced 3 by 3 grid on a transparent background. Premium hand-painted mobile game inventory icons: semi-realistic, rich colours, soft top-left lighting, a subtle dark outline, each a single object centered in its own cell with empty space around it, no overlap, no frames, no grid lines, no text, no numbers. Row 1 left to right: a festival feast platter with pie, cake and cheese, a sack of flour, a short section of wooden garden fence. Row 2 left to right: an iron ingot, a pane of glass in a wooden frame, a folded piece of woven cloth. Row 3 left to right: a silver ingot, a lit beeswax candle, a glass lantern with iron frame.

## sheet_tools
- Model: `gpt_image_2_5` · params `{"quality": "medium", "resolution": "2k", "aspect_ratio": "5:4", "background": "transparent"}` · reference upload: none
- Job `fca6cc0f-9c5c-484a-b102-d64ff78a50dd` · 0.75 credits · file `art/source/sheets/sheet_tools.png`

> A sheet of 20 game item icons arranged in an evenly spaced 5 by 4 grid on a transparent background. Premium hand-painted mobile game inventory icons: semi-realistic, rich colours, soft top-left lighting, a subtle dark outline, each a single object centered in its own cell with empty space around it, no overlap, no frames, no grid lines, no text, no numbers. Row 1 left to right: a wooden hoe, a wooden fishing rod, a woven basket, a wooden axe, a wooden pickaxe. Row 2 left to right: a copper hoe, a fishing rod with copper fittings, a basket with copper rim, a copper axe, a copper pickaxe. Row 3 left to right: an iron hoe, a fishing rod with iron reel, a basket with iron rim, an iron axe, an iron pickaxe. Row 4 left to right: a silver hoe, a fishing rod with silver reel, a basket with silver rim, a silver axe, a silver pickaxe.

## sheet_ui
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "2k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: none
- Job `9bf21c3b-24ba-42dd-9a25-c50cdababecb` · 2.25 credits · file `art/source/sheets/sheet_ui.png`

> A sheet of 16 game item icons arranged in an evenly spaced 4 by 4 grid on a transparent background. Premium hand-painted mobile game inventory icons: semi-realistic, rich colours, soft top-left lighting, a subtle dark outline, each a single object centered in its own cell with empty space around it, no overlap, no frames, no grid lines, no text, no numbers. Row 1 left to right: an emblem of a small green river valley with mountains, a leather backpack with tools, a wicker basket of apples and vegetables, two friendly villager busts side by side. Row 2 left to right: a leather-bound book with a golden leaf emblem, a gold coin embossed with a wheat sheaf, a bronze gear, a hammer. Row 3 left to right: a red heart, a golden star, a sand hourglass, a green crystal with an upward arrow. Row 4 left to right: an iron padlock, a wrapped gift box, a rolled parchment scroll with a seal, an open treasure chest with sparkles.

## sheet_skills
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "2k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: none
- Job `ded9dca2-38ab-4c3c-a7a6-d66850832db9` · 2.25 credits · file `art/source/sheets/sheet_skills.png`

> A sheet of 9 game item icons arranged in an evenly spaced 3 by 3 grid on a transparent background. Premium hand-painted mobile game inventory icons: semi-realistic, rich colours, soft top-left lighting, a subtle dark outline, each a single object centered in its own cell with empty space around it, no overlap, no frames, no grid lines, no text, no numbers. Row 1 left to right: a hoe crossed with a green sprout, a fishing rod with a hooked fish, a mushroom with berries and a leaf. Row 2 left to right: an axe stuck in a log, a pickaxe on a chunk of ore, a copper cooking pot with steam. Row 3 left to right: a hammer crossed with a saw, a sheep's head with a ball of wool, a farmer silhouette with a plus sign.

## char_farmer_idle
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "2:3", "background": "transparent"}` · reference upload: none
- Job `23b71991-59c6-4530-bf8a-3389e8713e0b` · 1.25 credits · file `art/generated/char_farmer_idle.png`

> Full-body game character in the same hand-painted semi-realistic mobile game art style as premium village-building games, three-quarter view, standing on nothing, transparent background, centered, no text. A young adult farmer with a straw hat, rolled sleeves, a moss-green work jacket, brown trousers and boots, a canvas satchel, confident friendly expression.

## char_helper_idle
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "2:3", "background": "transparent"}` · reference upload: none
- Job `11afb0c4-7797-4d6c-be43-7b994a74e616` · 1.25 credits · file `art/generated/char_helper_idle.png`

> Full-body game character in the same hand-painted semi-realistic mobile game art style as premium village-building games, three-quarter view, standing on nothing, transparent background, centered, no text. A cheerful farm helper in their twenties with a flat cap, a rust-orange knitted vest over a linen shirt, carrying a wooden crate of vegetables.

## pet_otter
- Model: `gpt_image_2_5` · params `{"quality": "medium", "resolution": "1k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: none
- Job `9fbcc31a-5d24-4201-8544-ed5f9f331d08` · 0.5 credits · file `art/generated/pet_otter.png`

> A game companion pet icon: a small river otter sitting up, hand-painted semi-realistic mobile game art, centered, transparent background, no text.

## pet_hedgehog
- Model: `gpt_image_2_5` · params `{"quality": "medium", "resolution": "1k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: none
- Job `dba1877d-bb79-48cf-9664-2e78be46b183` · 0.5 credits · file `art/generated/pet_hedgehog.png`

> A game companion pet icon: a small hedgehog, hand-painted semi-realistic mobile game art, centered, transparent background, no text.

## pet_sheepdog_pup
- Model: `gpt_image_2_5` · params `{"quality": "medium", "resolution": "1k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: none
- Job `97b128e3-b91a-47c7-82bf-b77ce2497fae` · 0.5 credits · file `art/generated/pet_sheepdog_pup.png`

> A game companion pet icon: a black-and-white sheepdog puppy sitting, hand-painted semi-realistic mobile game art, centered, transparent background, no text.

## villager_tomas
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1"}` · reference upload: none
- Job `0b3409f4-650f-4e7d-9cea-f6bfde5d732b` · 1.25 credits · file `art/generated/villager_tomas.png`

> Character portrait for a villager card in a premium mobile village-building game, head and shoulders, hand-painted semi-realistic game art, warm lighting, softly painted muted teal-green background, no frame, no text. Tomás, an elderly miller, kind wrinkled face, short white beard, flat cap, flour-dusted brown waistcoat.

## villager_marisol
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1"}` · reference upload: none
- Job `cf1b388a-f4f1-4a51-970a-9efa30cd8723` · 1.25 credits · file `art/generated/villager_marisol.png`

> Character portrait for a villager card in a premium mobile village-building game, head and shoulders, hand-painted semi-realistic game art, warm lighting, softly painted muted teal-green background, no frame, no text. Marisol, a young fisherwoman, windswept dark wavy hair, freckles, mustard-yellow oilskin coat, knitted cap, adventurous smile.

## villager_wren
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1"}` · reference upload: none
- Job `1122a0bb-9037-463a-8904-b4b3a5b80ec7` · 1.25 credits · file `art/generated/villager_wren.png`

> Character portrait for a villager card in a premium mobile village-building game, head and shoulders, hand-painted semi-realistic game art, warm lighting, softly painted muted teal-green background, no frame, no text. Wren, a curious twelve-year-old herbalist girl, curly red hair with leaves in it, canvas satchel with herbs.

## villager_bram
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1"}` · reference upload: none
- Job `97c4f667-dc61-4c7c-82c6-9e13a75c8dd3` · 1.25 credits · file `art/generated/villager_bram.png`

> Character portrait for a villager card in a premium mobile village-building game, head and shoulders, hand-painted semi-realistic game art, warm lighting, softly painted muted teal-green background, no frame, no text. Bram, a broad middle-aged blacksmith with brown skin, short dark beard, leather apron, rolled sleeves, gruff but kind eyes.

## villager_odile
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1"}` · reference upload: none
- Job `150733b6-d4dc-4915-8545-f38f548ee609` · 1.25 credits · file `art/generated/villager_odile.png`

> Character portrait for a villager card in a premium mobile village-building game, head and shoulders, hand-painted semi-realistic game art, warm lighting, softly painted muted teal-green background, no frame, no text. Odile, a cheerful plump baker in her fifties, rosy cheeks, flour on her nose, headscarf, laughing.

## villager_hollis
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1"}` · reference upload: none
- Job `0f1daeca-ea0a-4a37-99e0-a83888be31d8` · 1.25 credits · file `art/generated/villager_hollis.png`

> Character portrait for a villager card in a premium mobile village-building game, head and shoulders, hand-painted semi-realistic game art, warm lighting, softly painted muted teal-green background, no frame, no text. Hollis, a tall quiet older shepherd, long grey hair tied back, weathered face, thick wool scarf, gentle eyes.

## appicon
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1"}` · reference upload: cfa37de9-5468-42ad-9673-f14dae06756d
- Job `1ddcc60f-b2c2-4c1f-b7e5-bc5dc690a0f2` · 1.25 credits · file `art/generated/appicon.png`

> iOS app icon artwork, square, full bleed, no rounded corners, no text: the restored watermill hex tile from the reference, large and centered, on a deep teal-green background with a soft golden glow behind it. Same hand-painted game art style.

## building_garden_plots_ruined
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: 067681df-648f-4a4a-a677-9f6427313a01
- Job `eda7dd8b-9c73-410f-a3ba-84229492c3a9` · 1.25 credits · file `art/generated/building_garden_plots_ruined.png`

> The exact same isometric map tile as the reference image, same camera angle, same size, same layered earth-and-stone base and same hand-painted game art style, but abandoned and in ruins for many years: beds overgrown with weeds, broken shed with a collapsed roof, fallen gate and a toppled scarecrow, rubble and broken planks, weeds, ivy and moss overgrowing everything, muted and slightly desaturated, no people. Transparent background, the whole tile centered and fully visible, no text.

## building_footbridge_ruined
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: fa24c706-2672-4f6f-9a5c-b54ab4a634da
- Job `e901a9ab-0910-4fbf-8929-9fc692d5aa20` · 1.25 credits · file `art/generated/building_footbridge_ruined.png`

> The exact same isometric map tile as the reference image, same camera angle, same size, same layered earth-and-stone base and same hand-painted game art style, but abandoned and in ruins for many years: the stone footbridge collapsed in the middle with stones fallen into the creek, rubble and broken planks, weeds, ivy and moss overgrowing everything, muted and slightly desaturated, no people. Transparent background, the whole tile centered and fully visible, no text.

## building_workshop_ruined
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: c2785b3b-a8d4-4473-bbb7-3e61c8790b0c
- Job `caa7aa6a-4aad-4f4f-914c-e0b90a0e1425` · 1.25 credits · file `art/generated/building_workshop_ruined.png`

> The exact same isometric map tile as the reference image, same camera angle, same size, same layered earth-and-stone base and same hand-painted game art style, but abandoned and in ruins for many years: workshop roof caved in, broken walls, rotten planks and a rusted saw, rubble and broken planks, weeds, ivy and moss overgrowing everything, muted and slightly desaturated, no people. Transparent background, the whole tile centered and fully visible, no text.

## building_mill_ruined
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: 616da4c7-3713-41f7-b1be-fa7fa9a3f5b4
- Job `4e9611a7-e61d-4dbe-aedc-78309e494022` · 1.25 credits · file `art/generated/building_mill_ruined.png`

> The exact same isometric map tile as the reference image, same camera angle, same size, same layered earth-and-stone base and same hand-painted game art style, but abandoned and in ruins for many years: the mill roof collapsed, the water wheel broken and stopped, rubble and broken planks, weeds, ivy and moss overgrowing everything, muted and slightly desaturated, no people. Transparent background, the whole tile centered and fully visible, no text.

## building_stable_ruined
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: be30d67e-ce3c-4396-b6a8-3c739d3c1ecb
- Job `052ec785-3e24-439f-9dd7-16171f3a7098` · 1.25 credits · file `art/generated/building_stable_ruined.png`

> The exact same isometric map tile as the reference image, same camera angle, same size, same layered earth-and-stone base and same hand-painted game art style, but abandoned and in ruins for many years: stable roof fallen in, broken fences, empty paddock with old straw, rubble and broken planks, weeds, ivy and moss overgrowing everything, muted and slightly desaturated, no people. Transparent background, the whole tile centered and fully visible, no text.

## building_bakery_ruined
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: 3c8e7b58-2687-4f5e-bda8-08cb246b3a55
- Job `95170a9e-115d-4055-9291-ec1bbf8508c2` · 1.25 credits · file `art/generated/building_bakery_ruined.png`

> The exact same isometric map tile as the reference image, same camera angle, same size, same layered earth-and-stone base and same hand-painted game art style, but abandoned and in ruins for many years: bakery roof collapsed, the oven chimney cracked and crumbling, torn awning, rubble and broken planks, weeds, ivy and moss overgrowing everything, muted and slightly desaturated, no people. Transparent background, the whole tile centered and fully visible, no text.

## building_market_ruined
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: 27cb0e70-5c7d-41ec-853b-8c0c5a931e5f
- Job `f8455dd3-cd7f-47c8-b36a-5c999a6189dc` · 1.25 credits · file `art/generated/building_market_ruined.png`

> The exact same isometric map tile as the reference image, same camera angle, same size, same layered earth-and-stone base and same hand-painted game art style, but abandoned and in ruins for many years: market stalls collapsed, torn faded awnings and broken crates, rubble and broken planks, weeds, ivy and moss overgrowing everything, muted and slightly desaturated, no people. Transparent background, the whole tile centered and fully visible, no text.

## building_apiary_ruined
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: f17a7a82-285f-4822-ac2b-81d98895524f
- Job `2a81c523-63c0-477b-a1d0-d1d2a6f0b15d` · 1.25 credits · file `art/generated/building_apiary_ruined.png`

> The exact same isometric map tile as the reference image, same camera angle, same size, same layered earth-and-stone base and same hand-painted game art style, but abandoned and in ruins for many years: toppled and broken beehives, wild overgrown lavender, hut falling apart, rubble and broken planks, weeds, ivy and moss overgrowing everything, muted and slightly desaturated, no people. Transparent background, the whole tile centered and fully visible, no text.

## building_smokehouse_ruined
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: 414ea5db-dc47-4a70-a7ed-94bdce98734b
- Job `84960c40-cc74-4700-8378-70ecee322ed3` · 1.25 credits · file `art/generated/building_smokehouse_ruined.png`

> The exact same isometric map tile as the reference image, same camera angle, same size, same layered earth-and-stone base and same hand-painted game art style, but abandoned and in ruins for many years: smokehouse walls crumbling, chimney broken, cold and empty, rubble and broken planks, weeds, ivy and moss overgrowing everything, muted and slightly desaturated, no people. Transparent background, the whole tile centered and fully visible, no text.

## building_greenhouse_ruined
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: 815eb6d6-53d9-46be-8eea-333c06a443dc
- Job `5a623cf4-62e8-48ef-a7b9-285dc0798951` · 1.25 credits · file `art/generated/building_greenhouse_ruined.png`

> The exact same isometric map tile as the reference image, same camera angle, same size, same layered earth-and-stone base and same hand-painted game art style, but abandoned and in ruins for many years: greenhouse glass shattered and frames bent, plants dead or wildly overgrown, rubble and broken planks, weeds, ivy and moss overgrowing everything, muted and slightly desaturated, no people. Transparent background, the whole tile centered and fully visible, no text.

## building_lighthouse_dock_ruined
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: fbb947ca-ac27-4d63-87ca-e8087bc5d41d
- Job `70b23ce4-9a9f-4f8c-a493-72e26d48ea60` · 1.25 credits · file `art/generated/building_lighthouse_dock_ruined.png`

> The exact same isometric map tile as the reference image, same camera angle, same size, same layered earth-and-stone base and same hand-painted game art style, but abandoned and in ruins for many years: the lighthouse dark with broken windows, the dock planks missing, a sunken rowing boat, rubble and broken planks, weeds, ivy and moss overgrowing everything, muted and slightly desaturated, no people. Transparent background, the whole tile centered and fully visible, no text.

## building_festival_square_ruined
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "1:1", "background": "transparent"}` · reference upload: 1a892754-e634-4542-88fe-554a31191ff5
- Job `ea10319f-8951-4a6b-9b8a-bdd8dcc893a1` · 1.25 credits · file `art/generated/building_festival_square_ruined.png`

> The exact same isometric map tile as the reference image, same camera angle, same size, same layered earth-and-stone base and same hand-painted game art style, but abandoned and in ruins for many years: the square cracked and overgrown, the long table broken, torn bunting and fallen lanterns, rubble and broken planks, weeds, ivy and moss overgrowing everything, muted and slightly desaturated, no people. Transparent background, the whole tile centered and fully visible, no text.

## Activity vignettes (phase 9)

Eight painted skill scenes, each cropped to a circle behind the farmer in the activity panel (reference: `zone_mill_creek.png`), and one sheet of eight work poses of the farmer (reference: `char_farmer_idle.png`), sliced with `tools/slice_poses.py`. Jobs: `art/source/jobs_vignettes.json`.

### vignette_farming

> Square close-up scene painting used as the round background of a small activity vignette in a mobile idle farming game. Seen from a low three-quarter angle, like a camera standing a few metres away. Full bleed, the painting fills the whole square, no border, no frame, no hex tile, no earth base, no people, no animals unless stated, no text. Keep the right third of the picture as open, plain ground where a character will be drawn later, and put the work spot described below in the centre-left. Edges can be simple because the image will be cropped to a circle. Highly detailed hand-painted digital game art, semi-realistic, rich natural colours, soft warm daylight, in exactly the same painting style, palette and level of detail as the reference image. The scene: the work spot is a freshly hoed bed of dark soil with a few young turnip leaves sprouting, a wooden fence and green hedge behind, grass around.

### vignette_fishing

> Square close-up scene painting used as the round background of a small activity vignette in a mobile idle farming game. Seen from a low three-quarter angle, like a camera standing a few metres away. Full bleed, the painting fills the whole square, no border, no frame, no hex tile, no earth base, no people, no animals unless stated, no text. Keep the right third of the picture as open, plain ground where a character will be drawn later, and put the work spot described below in the centre-left. Edges can be simple because the image will be cropped to a circle. Highly detailed hand-painted digital game art, semi-realistic, rich natural colours, soft warm daylight, in exactly the same painting style, palette and level of detail as the reference image. The scene: the work spot is the clear water of a creek filling the left half, gentle ripples, reeds and mossy stones at the water edge, a grassy bank on the right.

### vignette_foraging

> Square close-up scene painting used as the round background of a small activity vignette in a mobile idle farming game. Seen from a low three-quarter angle, like a camera standing a few metres away. Full bleed, the painting fills the whole square, no border, no frame, no hex tile, no earth base, no people, no animals unless stated, no text. Keep the right third of the picture as open, plain ground where a character will be drawn later, and put the work spot described below in the centre-left. Edges can be simple because the image will be cropped to a circle. Highly detailed hand-painted digital game art, semi-realistic, rich natural colours, soft warm daylight, in exactly the same painting style, palette and level of detail as the reference image. The scene: the work spot is a lush berry bush and wild herbs with a few mushrooms at its foot, at the edge of a sunlit forest, ferns behind.

### vignette_woodcutting

> Square close-up scene painting used as the round background of a small activity vignette in a mobile idle farming game. Seen from a low three-quarter angle, like a camera standing a few metres away. Full bleed, the painting fills the whole square, no border, no frame, no hex tile, no earth base, no people, no animals unless stated, no text. Keep the right third of the picture as open, plain ground where a character will be drawn later, and put the work spot described below in the centre-left. Edges can be simple because the image will be cropped to a circle. Highly detailed hand-painted digital game art, semi-realistic, rich natural colours, soft warm daylight, in exactly the same painting style, palette and level of detail as the reference image. The scene: the work spot is a wide tree stump with a log standing on it ready to be split, a few wood chips on the ground, tall trunks of an old forest behind.

### vignette_mining

> Square close-up scene painting used as the round background of a small activity vignette in a mobile idle farming game. Seen from a low three-quarter angle, like a camera standing a few metres away. Full bleed, the painting fills the whole square, no border, no frame, no hex tile, no earth base, no people, no animals unless stated, no text. Keep the right third of the picture as open, plain ground where a character will be drawn later, and put the work spot described below in the centre-left. Edges can be simple because the image will be cropped to a circle. Highly detailed hand-painted digital game art, semi-realistic, rich natural colours, soft warm daylight, in exactly the same painting style, palette and level of detail as the reference image. The scene: the work spot is a large grey boulder with streaks of copper ore, small rock chips on the ground, the wall of a stone quarry behind.

### vignette_cooking

> Square close-up scene painting used as the round background of a small activity vignette in a mobile idle farming game. Seen from a low three-quarter angle, like a camera standing a few metres away. Full bleed, the painting fills the whole square, no border, no frame, no hex tile, no earth base, no people, no animals unless stated, no text. Keep the right third of the picture as open, plain ground where a character will be drawn later, and put the work spot described below in the centre-left. Edges can be simple because the image will be cropped to a circle. Highly detailed hand-painted digital game art, semi-realistic, rich natural colours, soft warm daylight, in exactly the same painting style, palette and level of detail as the reference image. The scene: the work spot is a black iron cooking pot hanging over a small crackling campfire on a ring of stones, a rustic farmhouse kitchen wall with shelves of jars behind.

### vignette_crafting

> Square close-up scene painting used as the round background of a small activity vignette in a mobile idle farming game. Seen from a low three-quarter angle, like a camera standing a few metres away. Full bleed, the painting fills the whole square, no border, no frame, no hex tile, no earth base, no people, no animals unless stated, no text. Keep the right third of the picture as open, plain ground where a character will be drawn later, and put the work spot described below in the centre-left. Edges can be simple because the image will be cropped to a circle. Highly detailed hand-painted digital game art, semi-realistic, rich natural colours, soft warm daylight, in exactly the same painting style, palette and level of detail as the reference image. The scene: the work spot is a sturdy wooden workbench with an anvil-like block, a few planks and tools on it, a timber workshop wall with hanging tools behind.

### vignette_husbandry

> Square close-up scene painting used as the round background of a small activity vignette in a mobile idle farming game. Seen from a low three-quarter angle, like a camera standing a few metres away. Full bleed, the painting fills the whole square, no border, no frame, no hex tile, no earth base, no people, no animals unless stated, no text. Keep the right third of the picture as open, plain ground where a character will be drawn later, and put the work spot described below in the centre-left. Edges can be simple because the image will be cropped to a circle. Highly detailed hand-painted digital game art, semi-realistic, rich natural colours, soft warm daylight, in exactly the same painting style, palette and level of detail as the reference image. The scene: the work spot is a patch of straw-covered ground with two brown hens pecking and a wooden feed trough, a small red chicken coop and fence behind.

### sheet_farmer_poses

> Character sprite sheet for a mobile idle farming game: the SAME young farmer as the reference image (straw hat, green work jacket, white shirt, brown trousers, boots, canvas shoulder bag), drawn eight times in a clean 4 columns by 2 rows grid, each pose centred in its cell, full body from hat to boots, all at the same scale, every pose turned in three-quarter view facing LEFT, with generous empty space between poses. Transparent background, no ground, no shadows, no props other than the tool, no text, no labels. Highly detailed hand-painted digital game art, semi-realistic, rich natural colours, soft warm daylight, in exactly the same painting style, palette and level of detail as the reference image. Row 1, left to right: 1) hoeing the soil, both hands on a long wooden hoe raised over the shoulder; 2) fishing, holding a bamboo fishing rod forward with both hands, the line hanging down; 3) foraging, crouching with one knee down, reaching forward with one hand, a wicker basket on the other arm; 4) woodcutting, swinging a wood axe raised high above the shoulder with both hands. Row 2, left to right: 5) mining, a pickaxe raised high with both hands; 6) cooking, stirring with a long wooden spoon held in front at waist height; 7) crafting, a carpenter's hammer raised in one hand, the other hand forward as if holding a plank; 8) feeding animals, scattering grain from a small sack with one hand thrown forward.

## Equipment icons (phase 10)

One 4×4 sheet sliced into `gear_<base>.png` (`tools/slice_sheet.py --prefix gear_`). Job: `art/source/jobs_gear.json`.

> A sheet of 16 game equipment icons arranged in an evenly spaced 4 by 4 grid on a transparent background. Premium hand-painted mobile game inventory icons: semi-realistic, rich colours, soft top-left lighting, a subtle dark outline, each a single object centered in its own cell with empty space around it, no overlap, no frames, no grid lines, no text, no numbers. Row 1 left to right: a woven straw sun hat with a dark ribbon, a fisherman's knitted cap with a small hook pinned to it, a miner's leather helmet with a small brass lamp, a tall white chef's toque. Row 2 left to right: a pair of green canvas gardening gloves, a pair of quilted red oven mitts, a pair of sturdy brown leather work gloves, a pair of cream knitted wool gloves. Row 3 left to right: a pair of carved wooden clogs, a pair of tall dark green rubber wading boots, a pair of laced brown hiking boots, a pair of heavy steel-toed work boots. Row 4 left to right: a smooth polished river stone on a leather cord, a pressed four-leaf clover in a small glass locket, a golden honey-drop amulet with a tiny bee, a pale glowing moonstone pendant on a silver chain.

## Garden beds (phase 11)

One 3×3 sheet sliced into `bed_<stage>.png` (empty, seeded, sprout, young, grown, dry; `--prefix bed_ --size 400`) and `ui_seed_packet`, `ui_watering_can`, `ui_basket`. Job: `art/source/jobs_garden.json`.

> A sheet of 9 game assets arranged in an evenly spaced 3 by 3 grid on a transparent background. Premium hand-painted cozy farming mobile game art: semi-realistic, rich warm colours, soft top-left lighting, a subtle dark outline, each a single object centered in its own cell with empty space around it, no overlap, no frames, no grid lines, no text, no numbers. The first six cells show THE SAME small square raised garden bed, seen from the front and slightly above (three-quarter view): a sturdy frame of weathered warm-brown wooden planks with corner posts, filled with rich dark tilled soil in neat furrows; identical size, angle and frame in all six, only the soil and plants change. Row 1 left to right: the bed with empty freshly tilled dark soil; the same bed with a few pale seeds lying in small dimples in the furrows; the same bed with tiny bright green two-leaf sprouts in rows. Row 2 left to right: the same bed with small young leafy green plants in rows; the same bed with lush full grown leafy green plants filling it; the same bed with dry pale cracked soil and small wilting drooping sprouts that need water. Row 3 left to right: a paper seed packet with a folded top and a few seeds spilling out; a small green metal watering can with a few water drops from the spout; a woven wicker harvest basket, empty.

## Kitchen stoves and order board (phase 12)

One 3×3 sheet sliced into `stove_<stage>.png` (cold, simmer, cooking, boiling, perfect, warm; `--prefix stove_ --size 400`, stray steam from the row below trimmed off `cold` and `simmer`) and `ui_spoon`, `ui_order_board`, `ui_order_note`. Job: `art/source/jobs_kitchen.json`.

> A sheet of 9 game assets arranged in an evenly spaced 3 by 3 grid on a transparent background. Premium hand-painted cozy farming mobile game art: semi-realistic, rich warm colours, soft top-left lighting, a subtle dark outline, each a single object centered in its own cell with empty space around it, no overlap, no frames, no grid lines, no text, no numbers. The first six cells show THE SAME small rustic stone-and-brick cooking hearth with a black cast-iron cooking pot sitting on it, seen from the front and slightly above (three-quarter view); identical size, angle, hearth and pot in all six, only the fire, the pot contents and the steam change. Row 1 left to right: the hearth cold with grey ash and an empty clean pot; the same hearth with a small fire and the pot gently simmering with a thin wisp of steam; the same hearth with a strong fire and the pot cooking with steady steam. Row 2 left to right: the same hearth with a big fire and the pot boiling over, frothy bubbles spilling down its side and puffs of steam; the same hearth with glowing embers and the pot full of a delicious golden stew with rich swirling aromatic steam and a soft warm glow; the same hearth with only faint red embers and the pot of stew with a lid resting on it, a single small curl of steam, keeping warm. Row 3 left to right: a long wooden cooking spoon; a small wooden village notice board on two posts with three paper notes pinned to it; a single paper note pinned with a red pin, with a few lines of scribbles and a tiny drawing of a bowl.

## Farm scene (phase 13)

One 9:16 painting, `scene_farm.png`, behind the Farm screen (imported as JPEG, 2400 px tall). Job: `art/source/jobs_farm_scene.json`.

> A tall vertical background painting for a cozy farming mobile game, premium hand-painted style: semi-realistic, rich warm colours, soft late-afternoon light from the top left, gentle painterly texture, calm and uncluttered. Seen from slightly above, looking across a small homestead in a green valley. Top fifth: soft sky with a few warm clouds and distant blue-green hills with tiny far-away cottages and pine trees. Upper middle: a small stone-and-timber farmhouse with a red-brown roof and a thin curl of chimney smoke on the left, a wooden barn on the right, both small and set back. The whole middle half of the picture is a wide, open, gently sloping meadow of short soft green grass with a faint dirt path winding through it, almost empty, low in detail and low in contrast, so game interface panels can sit on top of it. Bottom fifth: a low wooden fence, a few flowers, a wooden crate and a lantern at the edges, darker and softly shaded. No people, no animals, no text, no letters, no frames, no interface elements.

## Fishing cast (phase 14)

Scene `scene_fishing.png` (reference `zone_mill_creek.png`), four poses sliced with `tools/slice_poses.py` into `angler_ready/windup/throw/reel` (reference `char_farmer_idle.png`), nine effects sliced into `fx_*` (`--prefix fx_ --size 400`). Rod tips measured on the sliced poses are in `CastView.rodTip`. Job: `art/source/jobs_fishing.json`. Sounds from `tools/hf_audio.py` (takes kept in `art/source/audio`; chosen takes trimmed and normalised into `App/Resources/Audio`: cast_2, plop_1, reel_1, catch_1, perfect_1).

### scene_fishing

> A tall vertical background painting for the fishing scene of a cozy farming mobile game, in exactly the same hand-painted style, palette and level of detail as the reference image: semi-realistic, rich warm colours, soft painterly texture. Golden late-afternoon light. The camera stands just behind and slightly above someone at the end of a wooden fishing dock, looking straight out across a wide, calm millpond. Bottom fifth: the end of a weathered wooden dock seen from above, warm planks running away from the viewer, a coiled rope, a small bait tin and an old lantern at the left and right edges, the centre of the planks left clear. The middle half: open calm water receding in perspective toward the horizon, gently rippled, deep teal near the dock turning golden with sky reflections further away, soft sparkles of light, a few lily pads only at the far left and right edges, the centre of the water clear and uncluttered. Top quarter: the far bank with tall reeds, a weeping willow, a small stone watermill with a wheel, soft green hills and a warm sky with a few clouds. No people, no animals, no boats, no fishing line, no text, no frame.

### sheet_cast_poses

> Character sprite sheet for a mobile farming game: the SAME young farmer as the reference image (straw hat, green work jacket, white shirt, brown trousers, boots, canvas shoulder bag), drawn four times in a clean 2 by 2 grid, each pose centred in its cell, full body from hat to boots, all at exactly the same scale, with generous empty space between poses. Every pose is seen FROM BEHIND, the back of the farmer toward the viewer, facing away into the picture, standing on the spot, holding a long thin bamboo fishing rod with a small reel, and NO fishing line. Row 1, left: ready, both hands holding the rod forward and up at about 45 degrees. Row 1, right: wind-up, the rod swung far back over the right shoulder, body twisted, weight on the back foot. Row 2, left: cast follow-through, both arms stretched forward, the rod pointing far forward and up, weight on the front foot. Row 2, right: reeling in, the rod held up and bent with tension, one hand turning the reel. Transparent background, no ground, no shadows, no water, no text, no labels. Hand-painted digital game art, semi-realistic, rich natural colours, warm golden light, in exactly the same painting style and detail as the reference image.

### sheet_fishing_fx

> A sheet of 9 game effect assets arranged in an evenly spaced 3 by 3 grid on a transparent background. Premium hand-painted cozy farming mobile game art: semi-realistic, rich warm colours, soft top-left lighting, each a single object centred in its own cell with empty space around it, no overlap, no frames, no grid lines, no text. Row 1 left to right: a classic round fishing bobber float, red top half and white bottom half with a thin dark band and a short antenna, side view; a lively white and pale-blue water splash crown bursting upward with droplets; a single thin bright ripple ring on water seen in perspective as a flat wide ellipse. Row 2 left to right: the dark soft shadow of a fish seen from above under water, blurry and elongated; a burst of golden sparkles and small four-pointed stars; an arc of small water droplets flying to the right. Row 3 left to right: a small wooden fishing reel with brass fittings; a glowing golden ring of light seen in perspective as a flat wide ellipse; a green lily pad with one pink water-lily flower.

## map_valley
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "4k", "aspect_ratio": "2:3"}` · references: `art/generated/scene_farm.png`
- Job `?` · 3.25 credits

> A tall illustrated world map of a small river valley village for a cozy farming mobile game, in the same premium hand-painted style as the reference: semi-realistic, rich warm natural colours, soft late-afternoon light from the top left, gentle painterly texture. Seen from high above at a three-quarter isometric angle, like a detailed game overworld you can scroll around. North is at the top. Every place is clearly separated by grass, paths and trees so each one is easy to tell apart. Layout: Top left: a dense ancient forest of huge old oaks with a mossy clearing and a woodcutter's stump. Top right: a rocky hillside quarry with cut grey stone, a mine cart on rails and a crane. Top centre: a calm blue lake with reeds and a small stone lighthouse on a wooden pier with fishing boats. A clear creek flows from the lake down through the middle of the map towards the bottom left. On the creek, upper middle left: a timber watermill with a turning wheel. Just below it, a small arched stone footbridge over the creek. Right of the footbridge, a timber-framed carpenter's workshop with stacked planks. Centre of the map: a round village square with a big old tree, bunting and benches; right of it a small market of four stalls with striped awnings; above the square a stone bakery with a round brick oven chimney and a curl of smoke. By the creek bank in the middle left: a small wooden smokehouse with a stone chimney and fish racks. Lower right: a glass greenhouse with a white frame, and next to it a meadow of lavender with a row of wooden beehives. Lower left: a red-roofed wooden stable with a fenced paddock, a horse, sheep and cows grazing in a meadow. Bottom centre: the player's stone-and-timber farmhouse with a kitchen garden of raised vegetable beds, a scarecrow and a small orchard. Winding dirt paths connect every place to the village square. Edges: soft forest and hills fading out. No people, no text, no letters, no labels, no icons, no frames, no interface elements.

## sheet_villagers_full
- Model: `gpt_image_2_5` · params `{"quality": "high", "resolution": "1k", "aspect_ratio": "3:2", "background": "transparent"}` · references: `art/generated/villager_tomas.png`, `art/generated/villager_marisol.png`, `art/generated/villager_wren.png`, `art/generated/villager_bram.png`, `art/generated/villager_odile.png`, `art/generated/villager_hollis.png`
- Job `?` · 1.25 credits

> A character sheet of six small full-body villagers for a cozy farming mobile game, in exactly the same hand-painted semi-realistic style, faces and clothes as the six reference portraits, in the same order. Each character stands alone, full body from head to boots, slightly turned to the right as if walking, relaxed and friendly, evenly spaced on an even 3 by 2 grid with plenty of empty space around each one so they never touch. Top row, left to right: the old miller with a flat cap, grey beard and brown waistcoat (reference 1); the young fisherwoman with a yellow raincoat and teal knitted beanie (reference 2); the young herbalist girl with curly red hair full of leaves, a green vest and a satchel of herbs (reference 3). Bottom row, left to right: the burly blacksmith with a leather apron (reference 4); the cheerful baker woman with a headscarf, apron and a basket of bread (reference 5); the quiet old shepherd with long grey hair, a thick wool scarf and a crook (reference 6). Transparent background, no ground, no shadows on the ground, no text, no labels.

## music_farm_1
- Model: `sonilo_music` · params `{"duration": 60}` · 3.75 credits · file `art/source/audio/music_farm_1.m4a`

> A gentle, cheerful acoustic loop for a cozy farming game's home screen: plucked nylon guitar and soft accordion over a light upright bass, a little glockenspiel sparkle now and then, warm and homely, unhurried 86 BPM, F major, rustic European countryside feel, no vocals, only a soft shaker for rhythm, steady energy from start to end so it can loop.

## music_valley_1
- Model: `sonilo_music` · params `{"duration": 60}` · 3.75 credits · file `art/source/audio/music_valley_1.m4a`

> A calm, airy exploration theme for a painted valley map in a cozy game: soft sustained string pads, a wooden flute melody with gentle vibrato, light harp arpeggios, peaceful and a little wistful, slow 72 BPM, D minor turning to F major, no vocals, no percussion, even dynamics so it can loop.

## sfx_harvest_1
- Model: `seed_audio` · params `{"format": "wav", "sample_rate": "44100"}` · 1.5 credits · file `art/source/audio/sfx_harvest_1.wav`

> One soft bright pluck-and-bell note, like a glockenspiel struck with a felt mallet over a tiny harp pluck, warm and round, a single clear pitch, quick attack and short gentle decay, about half a second, no music, no voice.

## sfx_harvest_2
- Model: `seed_audio` · params `{"format": "wav", "sample_rate": "44100"}` · 1.5 credits · file `art/source/audio/sfx_harvest_2.wav`

> One soft bright pluck-and-bell note, like a glockenspiel struck with a felt mallet over a tiny harp pluck, warm and round, a single clear pitch, quick attack and short gentle decay, about half a second, no music, no voice.

## sfx_clouds_1
- Model: `seed_audio` · params `{"format": "wav", "sample_rate": "44100"}` · 1.2 credits · file `art/source/audio/sfx_clouds_1.wav`

> A soft airy whoosh of clouds parting with a light breeze, a gentle rising swish and a faint magical shimmer at the end, about one and a half seconds, no music, no voice.

## sfx_sheet_1
- Model: `seed_audio` · params `{"format": "wav", "sample_rate": "44100"}` · 0.9 credits · file `art/source/audio/sfx_sheet_1.wav`

> A soft paper rustle of a parchment card being unfolded on a wooden table, short and gentle, about half a second, no music, no voice.

## sfx_plant_1
- Model: `seed_audio` · params `{"format": "wav", "sample_rate": "44100"}` · 1.0 credits · file `art/source/audio/sfx_plant_1.wav`

> Seeds sprinkled into soft garden soil and a gentle pat of the earth with a hand, close and natural, about half a second, no music, no voice.

## sfx_pot_in_1
- Model: `seed_audio` · params `{"format": "wav", "sample_rate": "44100"}` · 1.1 credits · file `art/source/audio/sfx_pot_in_1.wav`

> Chopped vegetables tumbling into a big pot of warm water with a soft splash and the first gentle bubbles, cozy kitchen, about one second, no music, no voice.

## sfx_pot_out_1
- Model: `seed_audio` · params `{"format": "wav", "sample_rate": "44100"}` · 1.1 credits · file `art/source/audio/sfx_pot_out_1.wav`

> A wooden ladle scooping hot stew into a clay bowl with a soft clink and a little puff of steam, warm and satisfying, about one second, no music, no voice.

## sfx_stir_1
- Model: `seed_audio` · params `{"format": "wav", "sample_rate": "44100"}` · 0.9 credits · file `art/source/audio/sfx_stir_1.wav`

> A wooden spoon stirring a thick bubbling stew in an iron pot, a few slow rounds, cozy and close, about one second, no music, no voice.
