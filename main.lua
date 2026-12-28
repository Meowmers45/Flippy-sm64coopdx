-- name: [CS] Flippy
-- description: A playable Flippy from Toontown Realms!\n\nDefault DNA: Flippy the dog (blue fur, black ears, tan muzzle, orange shirt, magenta-purple shorts, white gloves).\n\nCustomize colors with Character Select palettes.\n\nFeatures converted Toontown animations, ported GravityWalker movement and smooth skinning.\n\nMod menu: Mario Jump Height checkbox. Press L to toggle sprint (1.50x run), press X to toggle walk. Press Y to throw a homing Toontown pie at nearby enemies, Bowser, breakable objects and ground-pound-only objects.\n\n\\#59d1f3\\This Pack requires Character Select to use as a Library!

local TEXT_MOD_NAME = get_active_mod().name

-- Stops mod from loading if Character Select isn't on
if not _G.charSelectExists then
    djui_popup_create("\\#ffffdc\\\n"..TEXT_MOD_NAME.."\nRequires the Character Select Mod\nto use as a Library!\n\nPlease turn on the Character Select Mod\nand Restart the Room!", 6)
    return 0
end

-- Mod menu settings / controls
if hook_mod_menu_text then
    hook_mod_menu_text("Jump Height: Toontown (enable below for Mario)")
    hook_mod_menu_text("Sprint: press L to toggle (1.50x run speed)")
    hook_mod_menu_text("Walk: press X to toggle (slow walk)")
    hook_mod_menu_text("Homing Pie: press Y near enemies/objects to throw")
end
if hook_mod_menu_checkbox then
    hook_mod_menu_checkbox("Mario Jump Height", false, function(index, value)
        if TOON_SET_MARIO_JUMP then TOON_SET_MARIO_JUMP(value) end
    end)
end

--- Load Models ---
-- Located in "actors/toon_geo.bin"
local E_MODEL_TOON = smlua_model_util_get_id("toon_geo")

--- Load Textures ---
-- Located in "textures/toon_icon.tex"
local TEX_TOON_LIFE_ICON = get_texture_info("toon_icon")

--- Voice ---
-- All sound files are located in "sound" folder (Toontown dog voice clips)
local VOICETABLE_TOON = {
    [CHAR_SOUND_OKEY_DOKEY] =        'toon_dog_short.ogg',
    [CHAR_SOUND_LETS_A_GO] =         'toon_dog_exclaim.ogg',
    [CHAR_SOUND_GAME_OVER] =         'toon_dog_long.ogg',
    [CHAR_SOUND_PUNCH_YAH] =         'toon_dog_short.ogg',
    [CHAR_SOUND_PUNCH_WAH] =         'toon_dog_med.ogg',
    [CHAR_SOUND_PUNCH_HOO] =         'toon_dog_exclaim.ogg',
    [CHAR_SOUND_YAH_WAH_HOO] =       {'toon_dog_short.ogg', 'toon_dog_med.ogg', 'toon_dog_exclaim.ogg'},
    [CHAR_SOUND_HOOHOO] =            'toon_dog_med.ogg',
    [CHAR_SOUND_YAHOO_WAHA_YIPPEE] = {'toon_dog_long.ogg', 'toon_dog_exclaim.ogg'},
    [CHAR_SOUND_UH] =                'toon_dog_short.ogg',
    [CHAR_SOUND_UH2] =               'toon_dog_med.ogg',
    [CHAR_SOUND_UH2_2] =             'toon_dog_med.ogg',
    [CHAR_SOUND_DOH] =               'toon_dog_short.ogg',
    [CHAR_SOUND_OOOF] =              'toon_dog_short.ogg',
    [CHAR_SOUND_OOOF2] =             'toon_dog_short.ogg',
    [CHAR_SOUND_HAHA] =              'toon_laugh.ogg',
    [CHAR_SOUND_HAHA_2] =            'toon_laugh.ogg',
    [CHAR_SOUND_YAHOO] =             'toon_dog_long.ogg',
    [CHAR_SOUND_WHOA] =              'toon_surprise.ogg',
    [CHAR_SOUND_EEUH] =              'toon_dog_med.ogg',
    [CHAR_SOUND_WAAAOOOW] =          'toon_dog_howl.ogg',
    [CHAR_SOUND_TWIRL_BOUNCE] =      'toon_dog_exclaim.ogg',
    [CHAR_SOUND_GROUND_POUND_WAH] =  'toon_dog_short.ogg',
    [CHAR_SOUND_WAH2] =              'toon_dog_exclaim.ogg',
    [CHAR_SOUND_HRMM] =              'toon_dog_med.ogg',
    [CHAR_SOUND_HERE_WE_GO] =        'toon_dog_exclaim.ogg',
    [CHAR_SOUND_SO_LONGA_BOWSER] =   'toon_dog_long.ogg',
    [CHAR_SOUND_ATTACKED] =          'toon_dog_short.ogg',
    [CHAR_SOUND_PANTING] =           'toon_dog_med.ogg',
    [CHAR_SOUND_PANTING_COLD] =      'toon_dog_question.ogg',
    [CHAR_SOUND_ON_FIRE] =           'toon_dog_howl.ogg',
    [CHAR_SOUND_IMA_TIRED] =         'toon_dog_question.ogg',
    [CHAR_SOUND_YAWNING] =           'toon_dog_long.ogg',
    [CHAR_SOUND_SNORING1] =          'toon_dog_short.ogg',
    [CHAR_SOUND_SNORING2] =          'toon_dog_med.ogg',
    [CHAR_SOUND_SNORING3] =          'toon_dog_short.ogg',
    [CHAR_SOUND_COUGHING1] =         'toon_dog_short.ogg',
    [CHAR_SOUND_COUGHING2] =         'toon_dog_short.ogg',
    [CHAR_SOUND_COUGHING3] =         'toon_dog_short.ogg',
    [CHAR_SOUND_DYING] =             'toon_dog_long.ogg',
    [CHAR_SOUND_DROWNING] =          'toon_dog_question.ogg',
    [CHAR_SOUND_MAMA_MIA] =          'toon_dog_long.ogg'
}

-- Palette slot mapping for the Toon model:
--   PANTS   = shorts
--   SHIRT   = shirt
--   GLOVES  = gloves (hands)
--   SHOES  = unused (kept white)
--   HAIR   = unused (kept white)
--   SKIN   = fur / skin (head, neck, arms, legs, feet)
--   CAP    = sleeves
--   EMBLEM = muzzle
local PALETTE_TOON_FLIPPY = {
    [PANTS]  = "b53c70", -- magenta clothes color (Flippy's shorts)
    [SHIRT]  = "fd7b2b", -- orange clothes color
    [GLOVES] = "ffffff", -- white gloves
    [SHOES]  = "ffffff",
    [HAIR]   = "ffffff",
    [SKIN]   = "59d1f3", -- light blue fur (Toontown color 17)
    [CAP]    = "fd7b2b", -- orange sleeves
    [EMBLEM] = "d0aa82"  -- tan muzzle
}

local PALETTE_TOON_MINT = {
    [PANTS]  = "59d1f3",
    [SHIRT]  = "fee552",
    [GLOVES] = "ffffff",
    [SHOES]  = "ffffff",
    [HAIR]   = "ffffff",
    [SKIN]   = "3ebd83",
    [CAP]    = "fee552",
    [EMBLEM] = "d0aa82"
}

local PALETTE_TOON_SUNSET = {
    [PANTS]  = "8b48bf",
    [SHIRT]  = "ffffff",
    [GLOVES] = "ffffff",
    [SHOES]  = "ffffff",
    [HAIR]   = "ffffff",
    [SKIN]   = "fd7b2b",
    [CAP]    = "ffffff",
    [EMBLEM] = "d0aa82"
}

local PALETTE_TOON_BUBBLEGUM = {
    [PANTS]  = "fee552",
    [SHIRT]  = "ffffff",
    [GLOVES] = "ffffff",
    [SHOES]  = "ffffff",
    [HAIR]   = "ffffff",
    [SKIN]   = "f7b0b2",
    [CAP]    = "6fe7d5",
    [EMBLEM] = "d0aa82"
}

local PALETTE_TOON_MIDNIGHT = {
    [PANTS]  = "91732a",
    [SHIRT]  = "ffffff",
    [GLOVES] = "ffffff",
    [SHOES]  = "ffffff",
    [HAIR]   = "ffffff",
    [SKIN]   = "4954b9",
    [CAP]    = "6fe7d5",
    [EMBLEM] = "d0aa82"
}

local function on_character_select_load()
    -- Adds the customizable Flippy to the Character Select Menu
    local TOON_CHAR = _G.charSelect.character_add(
        "Flippy", -- Character Name
        "A playable Flippy from Toontown Realms!\nDefault DNA: Flippy the dog (blue fur, black ears, tan muzzle, orange shirt, purple shorts, white gloves).\n\nUse Character Select palettes to customize colors:\nPANTS = shorts, SHIRT = shirt, GLOVES = gloves, SKIN = fur/skin, CAP = sleeves, EMBLEM = muzzle.", -- Description/Info
        "Toontown Realms / Flippy DNA", -- Credits
        "59d1f3", -- Menu Color
        E_MODEL_TOON, -- Character Model
        CT_MARIO, -- Override Character
        TEX_TOON_LIFE_ICON, -- Life Icon
        1 -- Camera Scale
    )

    -- Adds converted Toontown Realms animations (all clips registered in toon_anims.lua)
    if _G.charSelect.character_add_animations and TOON_BUILD_ANIM_TABLE then
        _G.charSelect.character_add_animations(E_MODEL_TOON, TOON_BUILD_ANIM_TABLE())
    end

    -- Adds dog voice clips to the Toon
    _G.charSelect.character_add_voice(E_MODEL_TOON, VOICETABLE_TOON)

    -- Palette presets (default is Flippy's DNA)
    _G.charSelect.character_add_palette_preset(E_MODEL_TOON, PALETTE_TOON_FLIPPY, "Flippy")
    _G.charSelect.character_add_palette_preset(E_MODEL_TOON, PALETTE_TOON_MINT, "Mint")
    _G.charSelect.character_add_palette_preset(E_MODEL_TOON, PALETTE_TOON_SUNSET, "Sunset")
    _G.charSelect.character_add_palette_preset(E_MODEL_TOON, PALETTE_TOON_BUBBLEGUM, "Bubblegum")
    _G.charSelect.character_add_palette_preset(E_MODEL_TOON, PALETTE_TOON_MIDNIGHT, "Midnight")

    -- Gives the character a category in the menu
    _G.charSelect.character_set_category(TOON_CHAR, TEXT_MOD_NAME)

    -- Adds credits to the credits menu
    _G.charSelect.credit_add(TEXT_MOD_NAME, "Toontown Realms (ttoff)", "Toon models, textures, DNA, converted animations, GravityWalker physics & Flippy default appearance")
    _G.charSelect.credit_add(TEXT_MOD_NAME, "Squishy6094", "Character Select Coop & char-select-template")
    _G.charSelect.credit_add(TEXT_MOD_NAME, "coop-deluxe", "sm64coopdx")
end

-- Waits until the API is fully loaded before adding chars, just to be safe
hook_event(HOOK_ON_MODS_LOADED, on_character_select_load)
