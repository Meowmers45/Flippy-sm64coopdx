# Flippy for SM64 Coop DX

A playable Flippy character mod for [SM64 Coop DX](https://github.com/coop-deluxe/sm64coopdx), ported from [Toontown Realms](https://github.com/ttoff/toontown-realms).

The character is **Flippy**, using Flippy's Toon DNA: blue fur, black ears, tan muzzle, orange shirt, `desat_shorts_10` shorts, and white gloves. Flippy is fully customizable through the [Character Select Coop](https://github.com/Squishy6094/character-select-coop) character/palette system. The mod also includes the HQ, exclusive, and winter SOS Card Toons (the Field Office list is intentionally excluded), Aaron (NPC 2023), and an alternate outfit costume for Meowmers.

## Features

- Playable Flippy model with a 43-joint skeleton and runtime Lua smooth vertex skinning, based on the Toontown Realms Toon rig (fingers, sleeves, shorts, legs and feet deform like the original Panda3D model).
- Character Select Coop integration with palette presets (Flippy default, Mint, Sunset, Bubblegum, Midnight) and full color customization.
- **36 converted Toontown animations** — neutral, walk, run, jumps, leaps, landings, wave, duck, victory dance, swimming, and more — converted directly from Toontown Realms animation data to SM64 bone-translation animation data (no Mario or template animation data).
- **Ported Toontown `GravityWalker` physics**:
  - Toontown forward/reverse speeds (20 / 10 raw units per second)
  - Toontown jump speed and gravity (24 raw/s jump, 64.348 raw/s² gravity, exact lifter integration)
  - Toontown smooth turning (`1 - 0.6^(dt * 30)`)
  - Speed-matched walk/run animation playback
  - Separate standing and running jump/leap animations
  - Soft and hard landing detection, landing animations, jump delays, and landing poses
- Works for local and networked Flippy players (each Flippy gets its own skinned vertex/display-list buffers).
- **Unique life icons**: Flippy and every playable NPC have their own Character Select life icon rendered from their actual head model/DNA colours.
- Toontown species voice clips — Flippy speaks the dog voice, and each NPC speaks its own species voice (dog, cat, duck, rabbit, mouse, horse, monkey, bear, or pig), using the original Toontown `AV_<species>_*.ogg` clips plus the shared laugh/surprise clips.
- **Character controls / mod menu options**:
  - **Jump height switch** in the mod menu: `Mario Jump Height` checkbox — **on by default** uses vanilla SM64 jump physics (jump velocity `42 + forwardVel * 0.25`, gravity `4.0` units/frame², terminal fall speed `75` units/frame); turn it off for the ported Toontown jump (24 raw/s jump force, 64.348 raw/s² gravity).
  - **Double jump**: press the jump button again while airborne to perform one extra jump per airtime. It uses SM64's double-jump launch speed (`52 + forwardVel * 0.25`) when Mario Jump Height is on, or the ported Toontown jump force when off, and resets on landing (including after walking/falling off a ledge).
  - **Uber Mode**: `Uber Mode` checkbox plus a `Uber Health Points` slider (1 through 8). When enabled, health is capped at the selected number of points (1-8 wedges) and refills on toggle/slider change; turning it off restores the normal 8-point health bar.
  - **Sprint (press L to toggle)**: pressing L turns sprint on/off; while on, running speed scales from x1.00 to x1.50 (20 -> 30 raw/s) with matching run animation playback rate.
  - **Walk (press X to toggle)**: pressing X turns slow walk on/off (Toontown's 6 raw/s walk speed with the walk animation). Turning walk on turns sprint off, and vice versa.
  - **Slope slide (press Z on a slope)**: when standing or walking on a floor steep enough to be a slope (vanilla `mario_floor_is_slope` thresholds, including slippery/slide surfaces), pressing Z enters SM64's crouch-slide action so Flippy slides downhill like Mario with vanilla slide physics, sounds, and recovery; flat or very gentle ground does nothing.
  - **Punch and grab**: B punches with a fast Toontown hand gesture (`right-hand-start`), hitting enemies/objects through SM64 interactions. Pressing B in front of a grabbable object grabs and holds it (walk/jump while holding, press B again to throw).
  - **Enemy bounce**: landing on an enemy bounces Flippy upward with the engine's stomp bounce; vertical physics adopts the bounce velocity. Stomping an enemy also sends out a ground-pound shockwave that triggers nearby ground-pound-only objects.
  - **Homing pies (press Y)**: pressing Y starts Flippy's Toontown `pie-throw` windup animation; when the animation reaches the actual overhand throw frame, he releases a faster homing pie using Toontown's `tart` prop model (scaled to 1.25x the size of Flippy's hand) with Toontown's pie-throw sound. The pie launches diagonally forward and upward (22 forward / 11 upward units per frame); with no target nearby it follows that arc and slowly falls to the ground under gentle gravity (0.42/frame, max fall speed 10). When a target is in range the pie homes onto it and ignores every collision except the target itself (it passes through floors, breakable objects, and other objects until it hits its target). The pie targets the nearest enemy or object and:
    - hurts normal enemies through the engine's attack interactions,
    - damages Bowser (reduces his health, plays his hurt/defeat reactions and defeats him when health reaches zero),
    - breaks breakable objects (breakable boxes, small breakable boxes, exclamation boxes, hidden breakable boxes, Whomp's Fortress breakable walls), and
    - creates a ground-pound shockwave that stomps nearby ground-pound-only objects (blue coin switches, wooden posts, water-level pillars, unused poundable platforms, THI tiny island tops, Whomps, and the Whomp King). Repeatable objects can be ground pounded more than once: each wooden post takes all three of its ground pounds from separate pies, respawning blue coin switches can be hit again, and the Whomp King can be hit on each slam cycle.
    - On every disappearance (impact or mid-air expiry), plays Toontown's tart hit sound, spawns the mist puff, and displays Toontown's animated `splat-tart` splat model (text + splatter), which always billboard-faces the camera and repeats on every pie — never only once per level.
  - **Swimming / cannon flight**: underwater/in-water swim actions (including water plunge and the water-action-end transitions while stopping/idling underwater), and being shot out of a cannon (`ACT_SHOT_FROM_CANNON`, plus Wing Cap flight entered directly from a cannon shot) play the converted Toontown `swim` loop and lay the rendered toon horizontal like Toontown's `Toon.enterSwim` (`geomNode.setP(-89)`); the tilt is only applied while the swim animation is playing and is removed when leaving the swim state. The swim animation keeps looping while stationary underwater instead of showing the neutral pose.
  - **Dialog lock**: while a dialog box is on screen (or the player is frozen), Flippy stops moving, jumping, punching, grabbing, and cannot toggle walk/sprint until the dialog closes.

## Playable Toontown Characters

The mod adds the **HQ, exclusive, and winter SOS Card Toons** (excluding the ones already present in the original eight, and deliberately excluding the Field Office `FOnpcFriends` list) plus **Aaron (NPC 2023)**, for **33 playable base NPC characters** in total (34 including Flippy), and gives **Meowmers** an alternate outfit skin. Every character is built from its actual Toontown DNA record (`NPCToons.py` / `ToonDNA.py`) — species head, body/leg size, body scale, shorts or skirt torso, clothing textures and colours. All characters share Flippy's moveset, controls, pies, physics and Character Select palette customization, and each speaks its own species voice.

The originally-added NPCs remain:

| Character | DNA head | Build / outfit | Arm/fur | Head/fur | Legs/feet | Shirt / sleeves | Bottom |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Moe Zart | Dog `dss` | Shorts, small torso + medium legs | `3ebd83` | `3ebd83` | `3ebd83` | `ee4448` | `dc686b` (`desat_shorts_2`) |
| Barnacle Bessie | Duck `fsl` | Skirt, long torso + long legs | `8cd253` | `8cd253` | `8cd253` | `8b48bf` | `b979db` (`tt_t_chr_avt_skirt_winter3`) |
| Clerk Clara | Rabbit `rll` | Skirt, medium torso + long legs | `ee4448` | `ee4448` | `ee4448` | `318fc5` | `ffffff` (`tt_t_chr_avt_skirt_winter1`) |
| Julius Wheezer | Mouse `mls` | Shorts, medium torso + medium legs | `318fc5` | `318fc5` | `318fc5` | `dc686b` | `a35b45` (`desat_shorts_1`) |
| Professor Pete | Cat `cll` | Shorts, medium torso + long legs | `318fc5` | `318fc5` | `318fc5` | `fee552` | `feb182` (`desat_shorts_2`) |
| Lil Oldman | Rabbit `rll` | Shorts, large torso + medium legs | `7661d2` | `7661d2` | `7661d2` | `8cd253` | `318fc5` (`desat_shorts_2`) |
| Sticky Lou | Mouse `mls` | Shorts, large torso + small legs | `b53c70` | `b53c70` | `b53c70` | `59d1f3` | `91732a` (`desat_shorts_1`) |
| Meowmers | Cat `css` | Skirt, medium torso + medium legs | `4c4c59` | `ffcb30` | `ffffff` | `ffffff` | `ffffff` (`4thJulySkirt1`) |

### SOS Card Toons added

- **HQnpcFriends**: Daffy Don, Madam Chuckle, Clerk Penny, Clerk Will, Stinky Ned, Nancy Gas, Sid Sonata, Barbara Seville, Franz Neckvein, Clumsy Ned, Mr. Freeze, Flim Flam, Soggy Nell, Soggy Bottom, Professor Guffaw, Clerk Ray, Doctor Drift, Sofie Squirt, Baker Bridget, Melody Wavers, Shelly Seaweed.
- **ExclusiveNpcFriends**: Kong.
- **WinterNpcFreinds**: Santa Paws, Professor Flake.

The Field Office list (`FOnpcFriends`: Phil Bettur, Emma Phatic, GiggleMesh, Anne Ville, Bud Erfingerz, J.S. Bark, Bea Sharpe, Otto Toon, Al Capella, Des Traction, Dee Version, Bo Nanapeel) is intentionally excluded and is not playable.

### Aaron (NPC 2023)

**Aaron** is NPC 2023 (his display name was missing from the localizer). He uses the source mouse DNA (`mss`, large shorts torso, medium legs) but with the requested custom outfit textures:
- Shirt: `cc_t_clth_shirt_pax_2026.png` (full-colour, white shirt tint)
- Sleeves: `cc_t_clth_shirt_pax_2026_sleeve.png` (full-colour, white sleeve tint)
- Shorts: `tt_t_chr_avt_shorts_vampire.jpg` (full-colour, white pants tint)

Its whole body colour is **`#536899`**, with a second Character Select palette preset named **"Aaron Alt"** using the alternate whole-body colour **`#357962`**. The custom outfit textures stay white-tinted in both presets so the requested shirt/sleeve/shorts art remains unchanged. Its Character Select page/UI colour is `536899`.

### Meowmers alternate outfit costume

Meowmers has an alternate skin registered as a **Character Select costume** (switch with Left / Right on Meowmers in Character Select). The costume uses its own model/textures with the requested outfit maps:
- `meowmers_shirt.png`
- `meowmers_sleeve.png`
- `meowmers_skirt.png`

It keeps Meowmers' yellow `ffcb30` head, black `4c4c59` arms and white legs, shares her cat voice and animation rig, has its own white clothing tint palette preset, and uses her yellow `ffcb30` Character Select page wall.

### Species heads, muzzles, ears and animations

Clothing textures also come from each NPC's DNA (`shirt_1` / `desat_shirt_*`, `tt_t_chr_avt_shirtSleeve_toonTask1`, skirts and shorts above). Moe keeps Flippy-style black dog ears; the other species' ears are tinted with their head colour, except monkey and horse ears which keep their baked source ear atlas texture (matching Toontown's `ToonHead.generateToonColor`). Meowmers uses its real source clothing (`shirt_1.png`, `tt_t_chr_avt_shirtSleeve_toonTask1.png`, `4thJulySkirt1.png`) and its canonical colours (custom `ffcb30` head, black arms, white legs); its NPCToons colour indices were corrected because the source tuple lists them in the wrong order. Because those three clothing maps are already full-colour textures, her shirt/sleeves/skirt tint colours are white so the original colours are preserved instead of being recoloured red. Her Character Select character colour and page wall use her yellow head colour `ffcb30` instead of the white clothing tint (the page wall hook mirrors Character Select's layout, menu panning/options offsets and legacy widescreen scissor scaling only while she is selected and the options panel is closed, so her right-side 3D preview is not clipped on widescreen displays). Each NPC's Character Select UI accent colour uses its head colour.

Each species also uses its own Toontown face parts instead of sharing one muzzle: the neutral muzzle atlas crop and baked BAM `ColorAttrib` are extracted per species (dog/cat/mouse tan muzzle, orange duck bill, rabbit two-tone muzzle, monkey/bear/horse neutral muzzle colours). Cats have their nose painted in their cat muzzle texture; mice get their separate mouse nose mesh/texture; rabbits get their buck-teeth mesh/texture; dogs keep the separate dark nose mesh. Because those muzzle textures already carry the true default colours, the NPCs' `EMBLEM` palette defaults to white (changing it still tints the muzzle).

To keep the mod compact, NPC animation clips are built once per unique Toontown torso/legs rig (13 shared rigs) in base Toontown scale, and each character's species body scale is applied as a root geo-layout scale. Each character still gets its own Character Select animation table, model, life icon, palette, voice, and physics/skinning callbacks; alternate costume models share their base character's rig clips. The shared animation arrays are base64-packed in `toon_npc_anims.lua` and decoded at load time, keeping the full 34-model mod comfortably under sm64coopdx's 35 MiB mod size limit.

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

2. Enable **Character Select Coop** and **Flippy** in the mod menu.

3. Restart the room / game, then select **Flippy** from the Character Select character list.

## Customization

- Pick the **Flippy** character in Character Select and edit its palette colors.
- Built-in presets:
  - **Flippy** (default): blue fur, black ears, tan muzzle, orange shirt, `desat_shorts_10` magenta shorts, white gloves
  - **Mint**
  - **Sunset**
  - **Bubblegum**
  - **Midnight**
- Ears are rendered black using a dedicated unlit texture, matching Flippy's reference.

## Animations and physics notes

- Animation timing preserves Toontown's 24 fps clips at SM64's 30 Hz update rate, with a sub-frame animation clock for Toontown-style playback rates and held landing poses. The converted `swim` clip is played while in SM64's water/swimming actions (including idle and water-action-end transitions), while flying out of a cannon, and when plunging into water, with the toon pitched +89° on the rendered model (the converted equivalent of Toontown's -89° geometry pitch) only while that swim animation is active.
- Physics uses the Toontown raw-unit scale (`34.85725812009392` SM64 world units per raw Toontown unit) and 30 Hz integration. Toontown jump mode uses Toontown's landing thresholds (hard landing below `-30` raw/s, soft landing below `-5` raw/s); Mario jump mode scales landing thresholds to its units/frame impact speeds so normal jumps still land softly.
- When Character Select's local moveset toggle is off, vanilla SM64 actions run with the converted Toon animations, but walking/running animation acceleration is rescaled every frame to the Toontown speed-based playback rates (walk: raw speed / 10, run: raw speed / 20) so the clips keep their normal speed instead of spinning at vanilla Mario's accelerated walk/run speed. The same scaling applies to tiptoe and carrying variants of those clips.
- The model's body (shorts, sleeves, arms, hands/fingers, legs and feet) is smoothly skinned at runtime in `toon_skin.lua` from the 43-joint skeleton animation; the head/eyes stay rigid to the head joint.
- Vanilla actions such as doors, cannons, warps, cutscenes, holding/throwing objects, and damage temporarily take over and restore Toontown physics cleanly afterward.
- Punching and grabbing use custom-driven vanilla punch actions with the Toontown `right-hand-start` gesture, so enemy/object hit detection and holding use the engine's normal interaction system while staying responsive.
- Underwater punch/grab states use short non-looping gesture clips (`leap_zstart`) instead of looping `right-hand`/`press-button` clips, so the water grab sequence finishes quickly and cannot loop forever.
- The geo layout includes a held-object hand node (`geo_switch_mario_hand_grab_pos`) under Flippy's right hand, so grabbed objects render in his hand and the engine's held-object last position (HOLP) tracks the hand for throwing and placing down.
- Enemy shocks use a brief stun with Flippy's looping `cringe` animation, metal-shock sparks, and guaranteed recovery (with 30 frames of invincibility) so Flippy never freezes in `ACT_SHOCKED`.
- The homing pie uses the Toontown Realms `tart` battle prop mesh/texture converted to a custom SM64 actor (`actors/toon_pie_geo.bin`, built at 1.25x hand scale) with a Lua behavior (`toon_pie.lua`) for homing, impact effects, Bowser damage, breakable-object breaking, and ground-pound shockwaves. The pie only spawns when Flippy's `pie-throw` animation reaches the throw pose (converted clip frame 81), not on the initial Y press. It launches diagonally forward/upward at 22/11 units per frame and falls slowly when no target is available; while homing it checks only its target collision and ignores floors and all other objects. The throw uses Toontown's `AA_pie_throw_only` sound (`sound/toon_pie_throw.mp3`), and every disappearance uses Toontown's tart hit sound (`sound/toon_pie_hit.ogg`) plus the camera-facing `splat-tart` effect (`actors/toon_splat_text_geo.bin` and `actors/toon_splat_blob_geo.bin`) animated from the original splat channel scales.

## Credits

- **Toontown Realms** (`ttoff`) — Toon model, textures, DNA, animations, GravityWalker physics, voice clips, the tart pie prop model/texture, the splat effect model/texture/animation, and the pie throw/hit sounds
- **Character Select Coop** and **character-select-template** — character selection and palette integration
- **SM64 Coop DX** — modding API and game
- Toontown and its characters are the property of their respective owners. This is a non-commercial fan project.
