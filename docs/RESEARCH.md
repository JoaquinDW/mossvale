# Reference research (short)

Sources: App Store listings, all screenshots, and top reviews (US store, viewed 2026-11-30) for Melvor Idle, Harpagia, Idle Slayer, Lootfiend, IdleMMO, Farm RPG and Tiny Harvest, plus two lifetime-purchase paywalls from the Appllama library (Gentler Streak, Habit Tracker).

## What keeps players returning
- **A rich "welcome back" ledger.** Melvor, Harpagia and Idle Slayer all lead their offline pitch with a full summary screen ("you were gone ~12 hours… you gained…"). It is the reward moment, and it's what their screenshots sell.
- **Skill list with level and a bar on every row** (Melvor, Farm RPG, IdleMMO). Players scan it like a to-do list.
- **Collections with "?" silhouettes** (Farm RPG Museum: "Crops 11/16"). Empty slots pull people in.
- **A place, not only a list.** Tiny Harvest (map with labelled buildings, a "Today: 4 things need you" card) and IdleMMO (a painted header for each skill) feel warmer than all-text UIs.
- **Steady content and a dev who is visibly present** (Harpagia, Farm RPG, Tiny Harvest reviews).
- **Battery praise is a selling point:** "open nearly an hour… lost only 2% battery" (Harpagia review).
- **Accessibility earns loyalty:** a blind Farm RPG player plays daily with VoiceOver.

## What makes them quit
- **Retroactive paywalls:** a Melvor review is angry that skills already trained were later locked behind $10.
- **Mid-game slowdown, then gems as the fix** (Harpagia's 2-star review: offline progress becomes "meaningless", gems feel mandatory, and premium doesn't remove ad auras).
- **Energy plus popups** (Lootfiend: "you need energy to play", "Hey buy this special priced thing", forced dual-class play). Tiny Harvest still shows "−1 Energy" when fishing.
- **Hand-holding tutorials** and confusing navigation (IdleMMO equipment can't be changed from the character screen).
- **Dark, dense, text-only screens** (Melvor, Harpagia): efficient, but with no sense of place.

## What Mossvale takes from this (as principles, not designs)
1. The "While you were away" sheet is the hero screen: items, levels, rare finds, the next unlock, and **one** suggested next step with a button.
2. Every screen shows the next goal: the skill's next unlock, the next building, the next collection silhouette.
3. Offline progress is worth the same as online progress, up to a generous cap. No energy and no gems.
4. Pro is a one-time purchase that adds convenience (a second slot, 24h cap, cosmetics). It never locks content you already have. It's offered from the second slot and from Settings, never as a launch popup.
5. A light, paper-toned UI with painted headers on every zone and activity, so it feels like a place rather than a bank screen.
6. Low power: no timers or animation while idle, and system-drawn progress bars (`ProgressView(timerInterval:)`).
7. Short onboarding (3 steps), with the first action already running when it ends.
8. VoiceOver labels on everything from day one.
