# Skiedude Custom Addon

Personal World of Warcraft: Forever addon featuring controller-first custom radial menus, a Shaman Call of the Elements totem manager, extended max camera zoom, ammo & free bag slot counters, bold cooldown timers, and World Map flight path & zone level pins.

## Features & Commands (`/ski`)

- **Controller-Friendly Settings & Main Menu Shortcut (`Main Menu -> Skiedude Addon` or `/ski options`)**
  - Direct shortcut on the Escape / Start Main Menu that opens a full D-Pad/Stick-navigable Settings window (`[D-Pad]` Move, `[A]` Toggle/Click, `[B]` Close) with checkboxes for every module, scale/zoom adjusters, macro pick-up, Radial Editor, Totem Wheel, and **Reload UI**.
- **Custom Controller Radial Menus (`/ski radial`)**
  - Create custom 8+1 circular radial wheels styled to match WoW Forever's native controller flyouts.
  - Full spatial D-Pad navigation in the editor for Steam Deck / handheld play.
  - Place radials directly onto your normal controller action bar slots (`Put on Action Bar`) with yellow flyout triangle indicators, locked camera while aiming, uninterrupted Left Stick running, and Right Stick release-to-cast.
- **Shaman Totem Manager (`/ski totems`)**
  - Draggable, scalable 4-element HUD bar showing your active **Call of the Elements** totems and live world totem countdown timers (`/ski totems scale <0.5-2.0>`, `/ski totems lock`, `/ski totems reset`).
  - Mouse-free controller Radial Totem Wheel to swap Fire, Earth, Water, and Air totems for Call of the Elements / Ancestors / Spirits (`/ski totems macro` puts an opener macro on your controller bar).
- **Extended Max Camera Zoom (`/ski zoom [1.0-4.0]`)**
  - Unlocks `cameraDistanceMaxZoomFactor` up to `4.0x` past the native `2.0x` UI slider cap.
- **Cross Party Frames (`Main Menu -> Skiedude Addon` or `/ski party`)**
  - Toggleable layout that rearranges Blizzard's built-in **Raid-Style Party Frames** (`CompactPartyFrameMember1..5`) into a controller LB + D-Pad cross (Player above Top; `Up = Party 1`, `Right = Party 2`, `Down = Party 3`, `Left = Party 4`) with D-Pad direction badges — preserving native class colors, power bars, and combat-safe dispellable-only debuffs!
- **Quest Tracker Sort by Level (`Main Menu -> Skiedude Addon` or `/ski quests`)**
  - Automatically keeps Blizzard's default quest tracker sorted by quest level (lowest level on top, alphabetical tie-breaker) while preserving manual/auto watch types and your super-tracked quest.
- **Global Auto Eat & Drink Macro (`/ski food`, `/ski eat`)**
  - Automatically creates and updates an account-wide macro (`SCAEatDrink`) with your best food & water (prioritizing conjured mage food/water first, then plain food/water, then buff food) so one press eats and drinks simultaneously on any character.
- **HUD Counters (`/ski ammo`, `/ski bags`, `/ski lock`, `/ski reset`)**
  - Tracks equipped/bagged ammo and free general bag slots (excluding quivers and ammo pouches).
- **Cooldown Countdowns (`/ski cd [tenths|mmss|size]`)**
  - Bold, color-coded cooldown countdown text on action buttons.
- **World Map Flight Paths & Zone Levels (`/ski fp [all]`, `/ski levels`)**
  - Displays undiscovered (or all) flight path pins and level-colored zone ranges on the World Map.

## Syncing Radial Presets Across Devices (Desktop -> Steam Deck)

1. Build or tweak your custom radials in-game on your computer (`/ski radial`).
2. Click **Export Lua** in the editor (or run `/ski radial export`) and press `Ctrl+C` (Shift-click **Export Lua** or run `/ski radial export one` to export just the selected radial).
3. Paste the exported `ns.RadialPresets.<CLASS>` block into `Data.lua`, bump `## Version` in `sca.toc`, commit, tag (`git tag vX.Y.Z`), and push to GitHub.
4. Update via **WoWDeck** on your Steam Deck:
   - Fresh characters automatically load your committed class presets on login.
   - Existing characters can click **Load Presets** (or `/ski radial presets`) to pull in newly added presets without overwriting local Steam Deck edits (Shift-click **Load Presets** or run `/ski radial presets overwrite` to overwrite matching names).

## Installing on Steam Deck with WoWDeck

1. Open **WoWDeck** in Steam Deck Game Mode.
2. In **Install from URL**, enter **`skiedude/sca`** (or `https://github.com/skiedude/sca`).
3. Whenever a new `v*` tag is pushed, GitHub Actions automatically packages `sca-<tag>-forever.zip` (containing the `sca/` folder) and `release.json` (`flavor: "forever"`, `interface: 16001`) as a GitHub Release so WoWDeck can install and update it cleanly.
