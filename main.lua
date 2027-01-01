-- name: [CS] Flippy
-- description: A playable Flippy from Toontown Realms!\n\nDefault DNA: Flippy the dog (blue fur, black ears, tan muzzle, orange shirt, magenta-purple shorts, white gloves).\n\nAlso includes the HQ, exclusive and winter SOS Card Toons plus Aaron (NPC 2023) with their real Toontown DNA, plus Meowmers with an alternate outfit skin. Customize colors with Character Select palettes.\n\nFeatures converted Toontown animations, ported GravityWalker movement and smooth skinning.\n\nMod menu: Mario Jump Height (on by default), Uber Mode toggle and 1-8 health-point slider. Press L to toggle sprint (1.50x run), press X to toggle walk. Press Y to throw a homing Toontown pie at nearby enemies, Bowser, breakable objects and ground-pound-only objects.\n\n\\#59d1f3\\This Pack requires Character Select to use as a Library!

local TEXT_MOD_NAME = get_active_mod().name

-- Stops mod from loading if Character Select isn't on
if not _G.charSelectExists then
    djui_popup_create("\\#ffffdc\\\n"..TEXT_MOD_NAME.."\nRequires the Character Select Mod\nto use as a Library!\n\nPlease turn on the Character Select Mod\nand Restart the Room!", 6)
    return 0
end

-- Mod menu settings / controls
if hook_mod_menu_text then
    hook_mod_menu_text("Jump Height: Mario (disable below for Toontown)")
    hook_mod_menu_text("Sprint: press L to toggle (1.50x run speed)")
    hook_mod_menu_text("Walk: press X to toggle (slow walk)")
    hook_mod_menu_text("Homing Pie: press Y near enemies/objects to throw")
    hook_mod_menu_text("Uber Mode: cap health at 1-8 points when enabled")
end
if hook_mod_menu_checkbox then
    hook_mod_menu_checkbox("Mario Jump Height", true, function(index, value)
        if TOON_SET_MARIO_JUMP then TOON_SET_MARIO_JUMP(value) end
    end)
    hook_mod_menu_checkbox("Uber Mode", false, function(index, value)
        if TOON_SET_UBER_MODE then TOON_SET_UBER_MODE(value) end
    end)
end
if hook_mod_menu_slider then
    hook_mod_menu_slider("Uber Health Points", 4, 1, 8, function(index, value)
        if TOON_SET_UBER_HEALTH then TOON_SET_UBER_HEALTH(value) end
    end)
end

--- Load Models ---
-- Located in "actors/toon_geo.bin"
local E_MODEL_TOON = smlua_model_util_get_id("toon_geo")

-- NPC Toons (generated in toon_npcs.lua from the Toontown Realms source):
-- the HQ, exclusive and winter SOS Card toons (not the Field Office list), Aaron (NPC 2023), and Meowmers with an alternate-outfit costume.
-- Fields: SKIN = armColor, HAIR = headColor, SHOES = legColor,
-- SHIRT = shirt colour, CAP = sleeve colour, PANTS = bottom colour.
-- Optional pageColor overrides the Character Select UI/page colour, and altBody
-- adds a second palette preset for the alternate whole-body colour.
local TOON_NPCS = {}
local TOON_NPC_ALTS = {}
local E_MODEL_TOON_NPC = {}
local E_MODEL_TOON_NPC_ALT = {}

local function toon_parse_hex_color(hex)
    return {
        r = tonumber(hex:sub(1, 2), 16) or 255,
        g = tonumber(hex:sub(3, 4), 16) or 255,
        b = tonumber(hex:sub(5, 6), 16) or 255,
    }
end
-- Character Select background wall is tinted from the character's palette
-- shirt/pants colours. Full-colour clothing textures use white tints, which
-- would otherwise make the page wall white; override those pages with the
-- character's head/page colour while selected. Populated in
-- on_character_select_load after toon_npcs.lua has loaded.
local TOON_PAGE_WALL_COLORS = {}

--- Load Textures ---
-- Located in "textures/toon_icon*.tex"
local TEX_TOON_LIFE_ICON = get_texture_info("toon_icon")
local TEX_TOON_NPC_LIFE_ICON = {}

--- Voice ---
-- All sound files are located in "sound" folder. Each Toontown species has
-- its own six AV_<species> dialogue clips (short/med/long/question/exclaim/howl)
-- plus the shared emotion clips.
local function make_toon_voicetable(species)
    local short = 'toon_' .. species .. '_short.ogg'
    local med = 'toon_' .. species .. '_med.ogg'
    local long = 'toon_' .. species .. '_long.ogg'
    local question = 'toon_' .. species .. '_question.ogg'
    local exclaim = 'toon_' .. species .. '_exclaim.ogg'
    local howl = 'toon_' .. species .. '_howl.ogg'
    return {
        [CHAR_SOUND_OKEY_DOKEY] =        short,
        [CHAR_SOUND_LETS_A_GO] =         exclaim,
        [CHAR_SOUND_GAME_OVER] =         long,
        [CHAR_SOUND_PUNCH_YAH] =         short,
        [CHAR_SOUND_PUNCH_WAH] =         med,
        [CHAR_SOUND_PUNCH_HOO] =         exclaim,
        [CHAR_SOUND_YAH_WAH_HOO] =       {short, med, exclaim},
        [CHAR_SOUND_HOOHOO] =            med,
        [CHAR_SOUND_YAHOO_WAHA_YIPPEE] = {long, exclaim},
        [CHAR_SOUND_UH] =                short,
        [CHAR_SOUND_UH2] =               med,
        [CHAR_SOUND_UH2_2] =             med,
        [CHAR_SOUND_DOH] =               short,
        [CHAR_SOUND_OOOF] =              short,
        [CHAR_SOUND_OOOF2] =             short,
        [CHAR_SOUND_HAHA] =              'toon_laugh.ogg',
        [CHAR_SOUND_HAHA_2] =            'toon_laugh.ogg',
        [CHAR_SOUND_YAHOO] =             long,
        [CHAR_SOUND_WHOA] =              'toon_surprise.ogg',
        [CHAR_SOUND_EEUH] =              med,
        [CHAR_SOUND_WAAAOOOW] =          howl,
        [CHAR_SOUND_TWIRL_BOUNCE] =      exclaim,
        [CHAR_SOUND_GROUND_POUND_WAH] =  short,
        [CHAR_SOUND_WAH2] =              exclaim,
        [CHAR_SOUND_HRMM] =              med,
        [CHAR_SOUND_HERE_WE_GO] =        exclaim,
        [CHAR_SOUND_SO_LONGA_BOWSER] =   long,
        [CHAR_SOUND_ATTACKED] =          short,
        [CHAR_SOUND_PANTING] =           med,
        [CHAR_SOUND_PANTING_COLD] =      question,
        [CHAR_SOUND_ON_FIRE] =           howl,
        [CHAR_SOUND_IMA_TIRED] =         question,
        [CHAR_SOUND_YAWNING] =           long,
        [CHAR_SOUND_SNORING1] =          short,
        [CHAR_SOUND_SNORING2] =          med,
        [CHAR_SOUND_SNORING3] =          short,
        [CHAR_SOUND_COUGHING1] =         short,
        [CHAR_SOUND_COUGHING2] =         short,
        [CHAR_SOUND_COUGHING3] =         short,
        [CHAR_SOUND_DYING] =             long,
        [CHAR_SOUND_DROWNING] =          question,
        [CHAR_SOUND_MAMA_MIA] =          long,
    }
end

local VOICETABLE_TOON_BY_SPECIES = {
    dog = make_toon_voicetable("dog"),
    cat = make_toon_voicetable("cat"),
    duck = make_toon_voicetable("duck"),
    rabbit = make_toon_voicetable("rabbit"),
    mouse = make_toon_voicetable("mouse"),
    horse = make_toon_voicetable("horse"),
    monkey = make_toon_voicetable("monkey"),
    bear = make_toon_voicetable("bear"),
    pig = make_toon_voicetable("pig"),
}
local VOICETABLE_TOON = VOICETABLE_TOON_BY_SPECIES.dog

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
    -- toon_npcs.lua is loaded alphabetically after main.lua, so resolve the
    -- generated NPC definitions/models/icons here, when all mod files exist.
    TOON_NPCS = TOON_NPC_DEFINITIONS or _G.TOON_NPC_DEFINITIONS or {}
    TOON_NPC_ALTS = TOON_NPC_ALT_COSTUMES or _G.TOON_NPC_ALT_COSTUMES or {}
    for k in pairs(TOON_PAGE_WALL_COLORS) do TOON_PAGE_WALL_COLORS[k] = nil end
    for _, npc in ipairs(TOON_NPCS) do
        E_MODEL_TOON_NPC[npc.key] = smlua_model_util_get_id("toon_" .. npc.key .. "_geo")
        TEX_TOON_NPC_LIFE_ICON[npc.key] = get_texture_info("toon_icon_" .. npc.key)
        if npc.pageColor then
            TOON_PAGE_WALL_COLORS[E_MODEL_TOON_NPC[npc.key]] = toon_parse_hex_color(npc.pageColor)
        end
    end
    for _, alt in ipairs(TOON_NPC_ALTS) do
        E_MODEL_TOON_NPC_ALT[alt.key] = smlua_model_util_get_id("toon_" .. alt.key .. "_geo")
        if alt.pageColor then
            TOON_PAGE_WALL_COLORS[E_MODEL_TOON_NPC_ALT[alt.key]] = toon_parse_hex_color(alt.pageColor)
        end
    end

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

    -- NPC Toons: same moveset and animation code as Flippy, each built from
    -- its own Toontown DNA model/rig/palette and using its species voice.
    local TOON_NPC_CHAR_NUM = {}
    local TOON_NPC_BY_KEY = {}
    for _, npc in ipairs(TOON_NPCS) do
        TOON_NPC_BY_KEY[npc.key] = npc
        local model = E_MODEL_TOON_NPC[npc.key]
        local charNum = _G.charSelect.character_add(
            npc.name,
            "A playable " .. npc.name .. " from Toontown Realms.\nBuilt from this NPC's real Toontown DNA (species, body/leg size, shorts or skirt, clothing textures and colours).\nSame moveset as Flippy.",
            "Toontown Realms / NPC DNA",
            npc.pageColor or npc.hair or npc.skin,
            model,
            CT_MARIO,
            TEX_TOON_NPC_LIFE_ICON[npc.key],
            1
        )
        TOON_NPC_CHAR_NUM[npc.key] = charNum
        if _G.charSelect.character_add_animations and TOON_BUILD_ANIM_TABLE then
            _G.charSelect.character_add_animations(model, TOON_BUILD_ANIM_TABLE(npc.key))
        end
        _G.charSelect.character_add_voice(model, VOICETABLE_TOON_BY_SPECIES[npc.species] or VOICETABLE_TOON)
        _G.charSelect.character_add_palette_preset(model, {
            [PANTS] = npc.pants, [SHIRT] = npc.shirt, [GLOVES] = "ffffff",
            [SHOES] = npc.shoes, [HAIR] = npc.hair, [SKIN] = npc.skin,
            [CAP] = npc.cap, [EMBLEM] = "ffffff",
        }, npc.name)
        if npc.altBody then
            _G.charSelect.character_add_palette_preset(model, {
                [PANTS] = npc.pants, [SHIRT] = npc.shirt, [GLOVES] = "ffffff",
                [SHOES] = npc.altBody, [HAIR] = npc.altBody, [SKIN] = npc.altBody,
                [CAP] = npc.cap, [EMBLEM] = "ffffff",
            }, npc.name .. " Alt")
        end
        if _G.charSelect.character_set_category and charNum ~= nil then
            _G.charSelect.character_set_category(charNum, TEXT_MOD_NAME)
        end
    end

    -- Alternate outfit skins are Character Select costumes sharing their base
    -- character's slot, with their own model, textures, palette and voice.
    for _, alt in ipairs(TOON_NPC_ALTS) do
        local base = TOON_NPC_BY_KEY[alt.baseKey]
        local baseCharNum = TOON_NPC_CHAR_NUM[alt.baseKey]
        local altModel = E_MODEL_TOON_NPC_ALT[alt.key]
        if base and baseCharNum and altModel and _G.charSelect.character_add_costume then
            local costumeNum = _G.charSelect.character_add_costume(
                baseCharNum,
                alt.name,
                alt.description,
                alt.credit,
                alt.pageColor,
                altModel,
                CT_MARIO,
                TEX_TOON_NPC_LIFE_ICON[alt.baseKey],
                1
            )
            if costumeNum then
                if _G.charSelect.character_add_animations and TOON_BUILD_ANIM_TABLE then
                    _G.charSelect.character_add_animations(altModel, TOON_BUILD_ANIM_TABLE(alt.key))
                end
                _G.charSelect.character_add_voice(altModel, VOICETABLE_TOON_BY_SPECIES[base.species] or VOICETABLE_TOON)
                _G.charSelect.character_add_palette_preset(altModel, {
                    [PANTS] = alt.palette.pants, [SHIRT] = alt.palette.shirt, [GLOVES] = alt.palette.gloves,
                    [SHOES] = alt.palette.shoes, [HAIR] = alt.palette.hair, [SKIN] = alt.palette.skin,
                    [CAP] = alt.palette.cap, [EMBLEM] = alt.palette.emblem,
                }, alt.name)
            end
        end
    end

    -- Meowmers' Character Select page wall uses her head colour instead of
    -- the white shirt/pants tint required by her full-colour clothing textures.
    if _G.charSelect.hook_render_in_menu then
        local TOON_PAGE_OPTIONS_OFFSET_MAX = 210
        local toon_page_options_offset = 0
        local toon_page_menu_offset_x = 0
        local toon_page_menu_offset_y = 0
        local function toon_page_button_analog(buttonDown, negInput, posInput)
            local num = 0
            if negInput and (buttonDown & negInput) ~= 0 then num = num - 127 end
            if posInput and (buttonDown & posInput) ~= 0 then num = num + 127 end
            return num
        end
        local function toon_update_page_menu_offsets()
            -- Mirror Character Select's menu panning so the wall/graffiti redraw
            -- stays aligned with its sliding background.
            local c = _G.charSelect.controller
            if c then
                local analogX = toon_page_button_analog(c.buttonDown or 0, L_CBUTTONS, R_CBUTTONS)
                local analogY = toon_page_button_analog(c.buttonDown or 0, U_CBUTTONS, D_CBUTTONS)
                local extX = c.extStickX or 0
                local extY = c.extStickY or 0
                local rawX = (extX ~= 0 and extX or analogX) * 0.1
                local rawY = (extY ~= 0 and -extY or analogY) * 0.1
                toon_page_menu_offset_x = toon_page_menu_offset_x * 0.8 + rawX * 0.2
                toon_page_menu_offset_y = toon_page_menu_offset_y * 0.8 + rawY * 0.2
            end
        end
        _G.charSelect.hook_render_in_menu(function()
            toon_update_page_menu_offsets()
            local optionsOpen = _G.charSelect.is_options_open and _G.charSelect.is_options_open()
            local optionsTarget = optionsOpen and TOON_PAGE_OPTIONS_OFFSET_MAX or 0
            toon_page_options_offset = toon_page_options_offset * 0.9 + optionsTarget * 0.1
            if optionsOpen then return end
            local charNum = _G.charSelect.character_get_current_number and _G.charSelect.character_get_current_number()
            if charNum == nil then return end
            local alt = _G.charSelect.character_get_current_costume and _G.charSelect.character_get_current_costume() or nil
            local charTable = _G.charSelect.character_get_current_table and _G.charSelect.character_get_current_table(charNum, alt)
            local model = charTable and charTable.model
            local color = model and TOON_PAGE_WALL_COLORS[model]
            if not color then return end

            local TEX_WALL_LEFT = get_texture_info("char_select_wall_left")
            local TEX_WALL_RIGHT = get_texture_info("char_select_wall_right")
            if not TEX_WALL_LEFT or not TEX_WALL_RIGHT then return end

            -- Mirror Character Select's widescreen N64 layout calculation.
            djui_hud_set_resolution(RESOLUTION_DJUI)
            local djuiWidth = djui_hud_get_screen_width()
            local djuiHeight = djui_hud_get_screen_height()
            djui_hud_set_resolution(RESOLUTION_N64)
            local width = math.max(djuiWidth * (240 / djuiHeight), 320)
            local height = 240
            local widthScale = math.max(width, 320) / 320
            local wallScale = 0.4 * widthScale
            local wallMiddle = width * (0.35 - ((toon_page_options_offset - TOON_PAGE_OPTIONS_OFFSET_MAX * 0.5) / TOON_PAGE_OPTIONS_OFFSET_MAX) * 0.3)
            local x = wallMiddle - TEX_WALL_LEFT.width * wallScale * 0.5 - toon_page_menu_offset_x
            local y = height * 0.42 - TEX_WALL_LEFT.height * wallScale * 0.5 - toon_page_menu_offset_y
            -- Character Select wraps djui_hud_set_scissor on engine versions < 43
            -- to compensate for widescreen N64 coordinates. Use the same
            -- conversion here, otherwise the right-side 3D preview is clipped
            -- on widescreen displays.
            local scissorRight = width * 0.7
            if VERSION_NUMBER ~= nil and VERSION_NUMBER < 43 then
                local n64ScreenWidth = djui_hud_get_screen_width()
                if n64ScreenWidth and n64ScreenWidth > 0 then
                    scissorRight = scissorRight * (320 / n64ScreenWidth)
                end
            end
            djui_hud_set_scissor(0, 0, scissorRight, height)
            djui_hud_set_color(color.r, color.g, color.b, 255)
            djui_hud_render_texture(TEX_WALL_LEFT, x, y, wallScale, wallScale)
            djui_hud_render_texture(TEX_WALL_RIGHT, x, y, wallScale, wallScale)

            local graffiti = nil
            if _G.charSelect.character_get_graffiti then
                graffiti = _G.charSelect.character_get_graffiti(charNum)
            end
            if not graffiti then
                graffiti = get_texture_info("char_select_graffiti_default")
            end
            if graffiti and graffiti.width and graffiti.width > 0 then
                local gw = 120 / graffiti.width
                local gh = 120 / graffiti.width
                djui_hud_set_color(255, 255, 255, 150)
                djui_hud_render_texture(graffiti,
                    wallMiddle - graffiti.width * 0.5 * gw - toon_page_menu_offset_x,
                    height * 0.5 - graffiti.height * 0.5 * gh - toon_page_menu_offset_y,
                    gw, gh)
            end
            djui_hud_set_color(255, 255, 255, 255)
        end, true)
    end

    -- Gives the character a category in the menu
    _G.charSelect.character_set_category(TOON_CHAR, TEXT_MOD_NAME)

    -- Adds credits to the credits menu
    _G.charSelect.credit_add(TEXT_MOD_NAME, "Toontown Realms (ttoff)", "Toon models, textures, DNA, converted animations, GravityWalker physics & Flippy default appearance")
    _G.charSelect.credit_add(TEXT_MOD_NAME, "Squishy6094", "Character Select Coop & char-select-template")
    _G.charSelect.credit_add(TEXT_MOD_NAME, "coop-deluxe", "sm64coopdx")
end

-- Waits until the API is fully loaded before adding chars, just to be safe
hook_event(HOOK_ON_MODS_LOADED, on_character_select_load)
