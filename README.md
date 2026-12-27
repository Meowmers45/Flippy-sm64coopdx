# Flippy (Toon) for SM64 Coop DX

A playable Toon character mod for [SM64 Coop DX](https://github.com/coop-deluxe/sm64coopdx), ported from [Toontown Realms](https://github.com/ttoff/toontown-realms).

The default appearance is **Flippy**, using Flippy's Toon DNA: blue fur, black ears, tan muzzle, orange shirt, `desat_shorts_10` shorts, and white gloves. The Toon is fully customizable through the [Character Select Coop](https://github.com/Squishy6094/character-select-coop) character/palette system.

## Features

- Playable Toon model with 20 animated parts, based on the Toontown Realms Toon rig.
- Character Select Coop integration with palette presets (Flippy default, Mint, Sunset, Bubblegum, Midnight) and full color customization.
- **35 converted Toontown animations** — neutral, walk, run, jumps, leaps, landings, wave, duck, victory dance, and more — converted directly from Toontown Realms animation data to SM64 bone-translation animation data (no Mario or template animation data).
- **Ported Toontown `GravityWalker` physics**:
  - Toontown forward/reverse speeds (20 / 10 raw units per second)
  - Toontown jump speed and gravity (24 raw/s jump, 64.348 raw/s² gravity, exact lifter integration)
  - Toontown smooth turning (`1 - 0.6^(dt * 30)`)
  - Speed-matched walk/run animation playback
  - Separate standing and running jump/leap animations
  - Soft and hard landing detection, landing animations, jump delays, and landing poses
- Works for local and networked Toon players.
- Toontown dog voice clips.

## Requirements

- [SM64 Coop DX](https://github.com/coop-deluxe/sm64coopdx)
- [Character Select Coop](https://github.com/Squishy6094/character-select-coop) (required library dependency)

## Installation

1. Clone or download this repository into your SM64 Coop DX `mods` folder so that `main.lua` is at:

   ```
   mods/Flippy-sm64coopdx/main.lua
   ```

   For example:

   ```bash
   git clone https://github.com/Meowmers45/Flippy-sm64coopdx.git
   ```

   Then move the cloned `Flippy-sm64coopdx` folder into the SM64 Coop DX `mods/` directory.

2. Enable **Character Select Coop** and **Flippy (Toon)** in the mod menu.

3. Restart the room / game, then select **Toon** from the Character Select character list.

## Customization

- Pick the **Toon** character in Character Select and edit its palette colors.
- Built-in presets:
  - **Flippy** (default): blue fur, black ears, tan muzzle, orange shirt, `desat_shorts_10` magenta shorts, white gloves
  - **Mint**
  - **Sunset**
  - **Bubblegum**
  - **Midnight**
- Ears are rendered black using a dedicated unlit texture, matching Flippy's reference.

## Animations and physics notes

- Animation timing preserves Toontown's 24 fps clips at SM64's 30 Hz update rate, with a sub-frame animation clock for Toontown-style playback rates and held landing poses.
- Physics uses the Toontown raw-unit scale (`34.85725812009392` SM64 world units per raw Toontown unit), 30 Hz integration, and Toontown's landing thresholds:
  - Hard landing: impact velocity below `-30` raw/s
  - Soft landing: impact velocity below `-5` raw/s
- Vanilla actions such as doors, cannons, warps, cutscenes, and damage temporarily take over and restore Toontown physics cleanly afterward.

## Credits

- **Toontown Realms** (`ttoff`) — Toon model, textures, DNA, animations, GravityWalker physics, and voice clips
- **Character Select Coop** and **character-select-template** — character selection and palette integration
- **SM64 Coop DX** — modding API and game
- Toontown and its characters are the property of their respective owners. This is a non-commercial fan project.
