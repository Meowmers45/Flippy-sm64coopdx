-- Flippy's homing pies (Toontown "tart" prop model) and their impacts.
-- Press Y while on the ground near an enemy/object to throw a pie that homes
-- toward the nearest enemy (or nearby breakable/ground-poundable object).
-- The pie hurts normal enemies, damages Bowser, breaks breakable objects and
-- sends out a ground-pound shockwave that triggers nearby ground-pound-only
-- objects (blue coin switches, whomps, wooden posts, water pillars, etc.).

local TWO_PI = math.pi * 2.0
local TOON_PIE_BUTTON_Y = CONT_Y or 0x0080

local TOON_PIE_LAUNCH_SPEED = 22.0       -- forward units/frame at release (1.57x faster than the old 14)
local TOON_PIE_LAUNCH_UP_SPEED = 11.0    -- upward units/frame at release (diagonal upward arch)
local TOON_PIE_MAX_SPEED = 32.0          -- units/frame while homing
local TOON_PIE_STEER = 3.2               -- velocity steering acceleration per frame
local TOON_PIE_GRAVITY = 0.42            -- downward acceleration per frame with no target nearby
local TOON_PIE_MAX_FALL_SPEED = 10.0     -- slow terminal fall speed with no target nearby
local TOON_PIE_LIFETIME = 110            -- frames before expiring mid-air
local TOON_PIE_HIT_RADIUS = 28.0         -- pie collision radius
local TOON_PIE_HOMING_RANGE = 650.0      -- "nearby" enemy detection range
local TOON_PIE_BREAK_SPLASH_RADIUS = 170.0
local TOON_PIE_GROUND_POUND_RADIUS = 300.0
local TOON_PIE_GROUND_POUND_HEIGHT = 260.0
local TOON_PIE_COOLDOWN_FRAMES = 15

-- Numeric fallbacks match sm64coopdx's constants (used by the mock test harness).
local INTERACT_PLAYER = INTERACT_PLAYER or 0x80000000
local INTERACT_DAMAGE = INTERACT_DAMAGE or 0x00000008
local INTERACT_KOOPA = INTERACT_KOOPA or 0x00000080
local INTERACT_SPINY_WALKING = INTERACT_SPINY_WALKING or 0x00000100
local INTERACT_BREAKABLE = INTERACT_BREAKABLE or 0x00000200
local INTERACT_BOUNCE_TOP = INTERACT_BOUNCE_TOP or 0x00008000
local INTERACT_BULLY = INTERACT_BULLY or 0x00020000
local INTERACT_KOOPA_SHELL = INTERACT_KOOPA_SHELL or 0x00080000
local INTERACT_BOUNCE_TOP2 = INTERACT_BOUNCE_TOP2 or 0x00100000
local INTERACT_MR_BLIZZARD = INTERACT_MR_BLIZZARD or 0x00200000
local INTERACT_CLAM_OR_BUBBA = INTERACT_CLAM_OR_BUBBA or 0x04000000
local INTERACT_FLAME = INTERACT_FLAME or 0x00040000

local INT_STATUS_WAS_ATTACKED = INT_STATUS_WAS_ATTACKED or 0x00004000
local INT_STATUS_INTERACTED = INT_STATUS_INTERACTED or 0x00008000
local INT_STATUS_STOP_RIDING = INT_STATUS_STOP_RIDING or 0x00400000
local INT_STATUS_TOUCHED_BOB_OMB = INT_STATUS_TOUCHED_BOB_OMB or 0x00800000
local ATTACK_PUNCH = ATTACK_PUNCH or 1
local ATTACK_KICK_OR_TRIP = ATTACK_KICK_OR_TRIP or 2

local OBJ_FLAG_UPDATE_GFX_POS_AND_ANGLE = OBJ_FLAG_UPDATE_GFX_POS_AND_ANGLE or 1
local OBJ_LIST_DEFAULT = OBJ_LIST_DEFAULT or 8
local E_MODEL_NONE = E_MODEL_NONE or 0

local ID_BOWSER = id_bhvBowser or 72
local ID_BOWSER_BODY_ANCHOR = id_bhvBowserBodyAnchor or 73
local ID_BOWSER_TAIL_ANCHOR = id_bhvBowserTailAnchor or 85
local ID_BOBOMB = id_bhvBobomb or 54
local ID_BREAKABLE_BOX = id_bhvBreakableBox or 86
local ID_BREAKABLE_BOX_SMALL = id_bhvBreakableBoxSmall or 87
local ID_EXCLAMATION_BOX = id_bhvExclamationBox or 159
local ID_HIDDEN_OBJECT = id_bhvHiddenObject or 216
local ID_WF_BREAKABLE_WALL_LEFT = id_bhvWfBreakableWallLeft or 511
local ID_WF_BREAKABLE_WALL_RIGHT = id_bhvWfBreakableWallRight or 512
local ID_BLUE_COIN_SWITCH = id_bhvBlueCoinSwitch or 50
local ID_WATER_LEVEL_PILLAR = id_bhvWaterLevelPillar or 502
local ID_WOODEN_POST = id_bhvWoodenPost or 530
local ID_UNUSED_POUNDABLE_PLATFORM = id_bhvUnusedPoundablePlatform or 485
local ID_THI_TINY_ISLAND_TOP = id_bhvThiTinyIslandTop or 432
local ID_SMALL_WHOMP = id_bhvSmallWhomp or 384
local ID_WHOMP_KING_BOSS = id_bhvWhompKingBoss or 525
local ID_MIST_PARTICLE_SPAWNER = id_bhvMistParticleSpawner or 293

local SOUND_ACTION_HIT_2 = SOUND_ACTION_HIT_2 or 0
local SOUND_ACTION_THROW = SOUND_ACTION_THROW or 0
local SOUND_OBJ_STOMPED = SOUND_OBJ_STOMPED or 0
local SOUND_OBJ2_BOWSER_ROAR = SOUND_OBJ2_BOWSER_ROAR or 0
local SOUND_OBJ_BOWSER_DEFEATED = SOUND_OBJ_BOWSER_DEFEATED or 0
local SOUND_GENERAL_SWITCH_DOOR_OPEN = SOUND_GENERAL_SWITCH_DOOR_OPEN or 0
local SOUND_GENERAL_POUND_WOOD_POST = SOUND_GENERAL_POUND_WOOD_POST or 0
local SOUND_GENERAL_ACTIVATE_CAP_SWITCH = SOUND_GENERAL_ACTIVATE_CAP_SWITCH or 0
local SOUND_OBJ_WHOMP_LOWPRIO = SOUND_OBJ_WHOMP_LOWPRIO or 0
local SOUND_ENV_WATER_DRAIN = SOUND_ENV_WATER_DRAIN or 0

local E_MODEL_TOON_PIE = smlua_model_util_get_id and smlua_model_util_get_id("toon_pie_geo") or nil
local E_MODEL_TOON_SPLAT_TEXT = smlua_model_util_get_id and smlua_model_util_get_id("toon_splat_text_geo") or nil
local E_MODEL_TOON_SPLAT_BLOB = smlua_model_util_get_id and smlua_model_util_get_id("toon_splat_blob_geo") or nil

-- Toontown sound effects (loaded from this mod's sound/ folder).
local TOON_PIE_THROW_SOUND = nil
local TOON_PIE_HIT_SOUND = nil
if type(audio_sample_load) == "function" then
    TOON_PIE_THROW_SOUND = audio_sample_load("toon_pie_throw.mp3")
    TOON_PIE_HIT_SOUND = audio_sample_load("toon_pie_hit.ogg")
end

-- Toontown "splat-tart" billboard effect: 10 frames at 24 fps, prop scale 0.3.
local TOON_SPLAT_PROP_SCALE = 0.3
local TOON_SPLAT_LAST_FRAME = 12 -- 13 frames at 30 fps ~= 10 frames at 24 fps
local TOON_SPLAT_TEXT_X = { 0.9973, 1.0497, 1.1898, 1.3913, 1.6271, 1.8727, 2.1060, 2.3040, 2.4423, 2.4928 }
local TOON_SPLAT_TEXT_Y = { 1.0000, 1.0252, 1.0922, 1.1890, 1.3042, 1.4240, 1.5369, 1.6335, 1.7017, 1.7284 }
local TOON_SPLAT_BLOB_X = { 0.7947, 1.6114, 2.3544, 3.0178, 3.5971, 4.0845, 4.4742, 4.7616, 4.9416, 5.0057 }
local TOON_SPLAT_BLOB_Y = { 0.7928, 1.4674, 2.0742, 2.6127, 3.0798, 3.4695, 3.7766, 3.9999, 4.1371, 4.1831 }

local PIE_DATA = {}
local pieCooldowns = {}
local bhvToonPie = nil
local bhvToonSplat = nil

local function wrap_s16(x)
    x = x & 0xFFFF
    if x >= 0x8000 then x = x - 0x10000 end
    return x
end

local function yaw_from_dir(dx, dz)
    local ang = math.atan(dx, dz)
    return wrap_s16(math.floor(ang * 32768.0 / math.pi + 0.5))
end

local function sound_pos()
    return gGlobalSoundSource or { x = 0, y = 0, z = 0 }
end

local function obj_pointer(o)
    if o == nil then return nil end
    if o._pointer ~= nil then return tostring(o._pointer) end
    return tostring(o)
end

local function obj_alive(o)
    if o == nil then return false end
    local flags = o.activeFlags
    if flags == nil then return true end
    return flags ~= 0 -- ACTIVE_FLAG_DEACTIVATED == 0
end

local function behavior_is(o, id)
    if o == nil or id == nil then return false end
    if type(obj_has_behavior_id) ~= "function" then return false end
    return obj_has_behavior_id(o, id) ~= 0
end

local function is_player_object(o)
    local it = o.oInteractType or 0
    return (it & INTERACT_PLAYER) ~= 0
end

local function is_bowser(o)
    return behavior_is(o, ID_BOWSER)
end

local function is_bobomb(o)
    return behavior_is(o, ID_BOBOMB)
end

local is_ground_poundable_only
local is_enemy

local function is_breakable(o)
    if not obj_alive(o) then return false end
    if (o.oHeldState or 0) ~= 0 then return false end
    if behavior_is(o, ID_BREAKABLE_BOX) or behavior_is(o, ID_BREAKABLE_BOX_SMALL) then return true end
    if behavior_is(o, ID_EXCLAMATION_BOX) then return (o.oAction or 0) == 2 end
    if behavior_is(o, ID_HIDDEN_OBJECT) then
        return (o.oBehParams2ndByte or 0) == 0 and (o.oAction or 0) == 1
    end
    if behavior_is(o, ID_WF_BREAKABLE_WALL_LEFT) or behavior_is(o, ID_WF_BREAKABLE_WALL_RIGHT) then
        return (o.oBreakableWallForce or 0) == 0
    end
    if (is_bowser(o) or is_bobomb(o) or is_ground_poundable_only(o)) then return false end
    local it = o.oInteractType or 0
    if (it & INTERACT_BREAKABLE) ~= 0 and not is_enemy(o) then return true end
    return false
end

is_ground_poundable_only = function(o)
    if not obj_alive(o) then return false end
    if behavior_is(o, ID_BLUE_COIN_SWITCH) then return true end
    if behavior_is(o, ID_WATER_LEVEL_PILLAR) then return true end
    if behavior_is(o, ID_WOODEN_POST) then return true end
    if behavior_is(o, ID_UNUSED_POUNDABLE_PLATFORM) then return true end
    if behavior_is(o, ID_THI_TINY_ISLAND_TOP) then return true end
    if behavior_is(o, ID_SMALL_WHOMP) then return true end
    if behavior_is(o, ID_WHOMP_KING_BOSS) then return true end
    return false
end

local ENEMY_INTERACT_MASK = INTERACT_DAMAGE | INTERACT_KOOPA | INTERACT_SPINY_WALKING
    | INTERACT_BOUNCE_TOP | INTERACT_BULLY | INTERACT_KOOPA_SHELL
    | INTERACT_BOUNCE_TOP2 | INTERACT_MR_BLIZZARD | INTERACT_CLAM_OR_BUBBA
    | INTERACT_FLAME

is_enemy = function(o)
    if not obj_alive(o) then return false end
    if (o.oHeldState or 0) ~= 0 then return false end
    if behavior_is(o, ID_BOWSER) then return true end
    if behavior_is(o, ID_BOWSER_BODY_ANCHOR) or behavior_is(o, ID_BOWSER_TAIL_ANCHOR) then return false end
    if is_bobomb(o) then return true end
    local it = o.oInteractType or 0
    return (it & ENEMY_INTERACT_MASK) ~= 0 and not is_player_object(o)
end

local function object_center(o)
    local h = o.hitboxHeight or 60
    local down = o.hitboxDownOffset or 0
    return (o.oPosX or 0), (o.oPosY or 0) - down + h * 0.5, (o.oPosZ or 0)
end

local function dist3(x1, y1, z1, x2, y2, z2)
    local dx, dy, dz = x2 - x1, y2 - y1, z2 - z1
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

local function collect_objects()
    local out = {}
    if type(obj_get_first) ~= "function" or type(obj_get_next) ~= "function" then return out end
    for list = 0, 12 do
        local o = obj_get_first(list)
        local guard = 0
        while o ~= nil and guard < 500 do
            out[#out + 1] = o
            o = obj_get_next(o)
            guard = guard + 1
        end
    end
    return out
end

local function is_target_kind(o)
    return is_enemy(o) or is_breakable(o) or is_ground_poundable_only(o)
end

local function pick_target(objs, preferredKey, px, py, pz, range)
    local pref = nil
    local bestEnemy, bestEnemyDist = nil, nil
    local bestBreak, bestBreakDist = nil, nil
    local bestPound, bestPoundDist = nil, nil

    for i = 1, #objs do
        local o = objs[i]
        if obj_alive(o) and not is_player_object(o) then
            local enemy = is_enemy(o)
            local breakable = (not enemy) and is_breakable(o)
            local pound = (not enemy and not breakable) and is_ground_poundable_only(o)
            if enemy or breakable or pound then
                local cx, cy, cz = object_center(o)
                local d = dist3(px, py, pz, cx, cy, cz)
                local eff = d - math.min(o.hitboxRadius or 40, 300) * 0.5
                if eff < 0 then eff = 0 end
                local key = obj_pointer(o)
                if preferredKey ~= nil and key == preferredKey and eff <= range * 1.6 then
                    pref = o
                end
                if eff <= range then
                    if enemy then
                        if bestEnemy == nil or d < bestEnemyDist then bestEnemy, bestEnemyDist = o, d end
                    elseif breakable then
                        if bestBreak == nil or d < bestBreakDist then bestBreak, bestBreakDist = o, d end
                    elseif pound then
                        if bestPound == nil or d < bestPoundDist then bestPound, bestPoundDist = o, d end
                    end
                end
            end
        end
    end
    if pref ~= nil then return pref, true end
    if bestEnemy ~= nil then return bestEnemy, true end
    if bestBreak ~= nil then return bestBreak, false end
    if bestPound ~= nil then return bestPound, false end
    return nil, false
end

local function spawn_mist_at(x, y, z)
    if type(spawn_non_sync_object) == "function" and ID_MIST_PARTICLE_SPAWNER ~= nil then
        spawn_non_sync_object(ID_MIST_PARTICLE_SPAWNER, E_MODEL_NONE, x, y, z, nil)
    end
end

local function try_send(o)
    if type(network_send_object) == "function" and o ~= nil and o.oSyncID ~= nil and o.oSyncID ~= 0 then
        network_send_object(o, true)
    end
end

local function play_audio_at(sample, x, y, z, volume)
    if sample ~= nil and type(audio_sample_play) == "function" then
        audio_sample_play(sample, { x = x or 0.0, y = y or 0.0, z = z or 0.0 }, volume or 1.0)
        return true
    end
    return false
end

local function play_sound_at(sound, x, y, z)
    if type(play_sound) == "function" then
        local pos
        if x ~= nil then
            pos = { x = x, y = y or 0.0, z = z or 0.0 }
        else
            pos = sound_pos()
        end
        play_sound(sound, pos)
    end
end

local function sample_splat_table(tbl, f)
    local last = #tbl
    if f <= 0 then return tbl[1] end
    if f >= last - 1 then return tbl[last] end
    local i = math.floor(f) + 1
    local frac = f - math.floor(f)
    return tbl[i] + (tbl[i + 1] - tbl[i]) * frac
end

local function splat_scales(is_text, frame)
    local max_frame = #TOON_SPLAT_TEXT_X - 1
    local f = math.max(0.0, math.min(max_frame, (frame / TOON_SPLAT_LAST_FRAME) * max_frame))
    if is_text then
        return TOON_SPLAT_PROP_SCALE * sample_splat_table(TOON_SPLAT_TEXT_X, f),
               TOON_SPLAT_PROP_SCALE * sample_splat_table(TOON_SPLAT_TEXT_Y, f)
    end
    return TOON_SPLAT_PROP_SCALE * sample_splat_table(TOON_SPLAT_BLOB_X, f),
           TOON_SPLAT_PROP_SCALE * sample_splat_table(TOON_SPLAT_BLOB_Y, f)
end

local function splat_is_text(obj)
    if type(obj_has_model_extended) ~= "function" or E_MODEL_TOON_SPLAT_TEXT == nil then return false end
    return obj_has_model_extended(obj, E_MODEL_TOON_SPLAT_TEXT) ~= 0
end

local function remove_splat(obj)
    if type(obj_mark_for_deletion) == "function" then
        obj_mark_for_deletion(obj)
    else
        obj.activeFlags = 0
    end
end

function bhv_toon_splat_init(obj)
    obj.oFlags = (obj.oFlags or 0) | OBJ_FLAG_UPDATE_GFX_POS_AND_ANGLE
    obj.oInteractType = 0
    obj.oInteractionSubtype = 0
    obj.oDrawingDistance = 4000
    obj.oGravity = 0.0
    obj.oFriction = 0.0
    obj.oBounciness = 0.0
    obj.oDragStrength = 0.0
    obj.oBuoyancy = 0.0
    obj.oIntangibleTimer = 0
    obj.oTimer = 0
    if type(obj_set_billboard) == "function" then obj_set_billboard(obj) end
    local sx, sy = splat_scales(splat_is_text(obj), 0)
    if type(obj_set_gfx_scale) == "function" then
        obj_set_gfx_scale(obj, sx, sy, 1.0)
    end
end

function bhv_toon_splat_loop(obj)
    if not obj_alive(obj) then return end
    if type(obj_set_billboard) == "function" then obj_set_billboard(obj) end
    local t = obj.oTimer or 0
    if t > TOON_SPLAT_LAST_FRAME then
        remove_splat(obj)
        return
    end
    local sx, sy = splat_scales(splat_is_text(obj), t)
    if type(obj_set_gfx_scale) == "function" then
        obj_set_gfx_scale(obj, sx, sy, 1.0)
    elseif obj.header and obj.header.gfx and obj.header.gfx.scale then
        local sc = obj.header.gfx.scale
        sc.x, sc.y, sc.z = sx, sy, 1.0
    end
    -- sm64coopdx automatically increments oTimer after every behavior loop.
end

bhvToonSplat = hook_behavior(nil, OBJ_LIST_DEFAULT, true, bhv_toon_splat_init, bhv_toon_splat_loop, "bhvToonSplat")
TOON_SPLAT_BEHAVIOR_ID = bhvToonSplat
TOON_SPLAT_TEXT_MODEL_ID = E_MODEL_TOON_SPLAT_TEXT
TOON_SPLAT_BLOB_MODEL_ID = E_MODEL_TOON_SPLAT_BLOB

local function spawn_splat_at(x, y, z)
    if type(spawn_non_sync_object) ~= "function" or bhvToonSplat == nil then return end
    if E_MODEL_TOON_SPLAT_BLOB ~= nil then
        spawn_non_sync_object(bhvToonSplat, E_MODEL_TOON_SPLAT_BLOB, x, y, z, nil)
    end
    if E_MODEL_TOON_SPLAT_TEXT ~= nil then
        spawn_non_sync_object(bhvToonSplat, E_MODEL_TOON_SPLAT_TEXT, x, y, z, nil)
    end
end

local function hurt_bowser(o)
    if behavior_is(o, ID_BOWSER_BODY_ANCHOR) or behavior_is(o, ID_BOWSER_TAIL_ANCHOR) then return false end
    local action = o.oAction or 0
    if action == 4 then return false end
    if (o.oHeldState or 0) ~= 0 then return false end
    local health = o.oHealth or 1
    health = health - 1
    if health < 0 then health = 0 end
    o.oHealth = health
    if health <= 0 then
        o.oAction = 4 -- bowser_act_dead
        o.oSubAction = 0
        o.oTimer = 0
        o.oBowserUnkF8 = 0
        o.oBowserEyesShut = 1
        o.oForwardVel = 0.0
        o.oVelY = 0.0
        play_sound_at(SOUND_OBJ_BOWSER_DEFEATED or 0)
    else
        o.oAction = 12 -- bowser_act_hit_mine reaction
        o.oSubAction = 0
        o.oTimer = 0
        o.oBowserUnkF8 = 0
        o.oBowserEyesShut = 1
        play_sound_at(SOUND_OBJ2_BOWSER_ROAR or 0)
    end
    try_send(o)
    return true
end

local function attack_object_with_pie(o)
    if is_bowser(o) then return hurt_bowser(o) end
    if is_bobomb(o) then
        o.oInteractStatus = INT_STATUS_INTERACTED | INT_STATUS_TOUCHED_BOB_OMB
        try_send(o)
        return true
    end
    o.oInteractStatus = ATTACK_PUNCH | INT_STATUS_INTERACTED | INT_STATUS_WAS_ATTACKED
    try_send(o)
    return true
end

local function break_object(o)
    if not obj_alive(o) then return false end
    if behavior_is(o, ID_BREAKABLE_BOX_SMALL) then
        -- breakable_box_small requires the kick/trip attack bits + stop riding
        o.oInteractStatus = ATTACK_KICK_OR_TRIP | INT_STATUS_INTERACTED | INT_STATUS_WAS_ATTACKED | INT_STATUS_STOP_RIDING
        try_send(o)
        return true
    end
    if behavior_is(o, ID_WF_BREAKABLE_WALL_LEFT) or behavior_is(o, ID_WF_BREAKABLE_WALL_RIGHT) then
        o.oBreakableWallForce = 1
        try_send(o)
        return true
    end
    -- breakable_box, exclamation box, hidden breakable box, generic INTERACT_BREAKABLE
    o.oInteractStatus = ATTACK_PUNCH | INT_STATUS_INTERACTED | INT_STATUS_WAS_ATTACKED
    try_send(o)
    return true
end

local function trigger_ground_pound(o)
    if not obj_alive(o) then return false end
    if behavior_is(o, ID_BLUE_COIN_SWITCH) then
        if (o.oAction or 0) == 0 then
            o.oAction = 1
            o.oVelY = -20.0
            o.oGravity = 0.0
            play_sound_at(SOUND_GENERAL_SWITCH_DOOR_OPEN)
            spawn_mist_at(o.oPosX, (o.oPosY or 0) + 80.0, o.oPosZ)
            try_send(o)
            return true
        end
        return false
    end
    if behavior_is(o, ID_WATER_LEVEL_PILLAR) then
        if (o.oAction or 0) == 0 then
            o.oAction = 1
            play_sound_at(SOUND_ENV_WATER_DRAIN)
            spawn_mist_at(o.oPosX, (o.oPosY or 0) + 80.0, o.oPosZ)
            try_send(o)
            return true
        end
        return false
    end
    if behavior_is(o, ID_WOODEN_POST) then
        -- Wooden posts allow three ground pounds (-45 + -20 each, down to
        -- -190); don't stop at offset 0, only once fully pounded.
        if (o.oWoodenPostOffsetY or 0) > -190.0 and (o.oWoodenPostMarioPounding or 0) == 0 then
            o.oWoodenPostMarioPounding = 1
            o.oWoodenPostSpeedY = -70.0
            play_sound_at(SOUND_GENERAL_POUND_WOOD_POST)
            spawn_mist_at(o.oPosX, (o.oPosY or 0) + 30.0, o.oPosZ)
            try_send(o)
            return true
        end
        return false
    end
    if behavior_is(o, ID_UNUSED_POUNDABLE_PLATFORM) then
        if (o.oAction or 0) == 0 then
            o.oAction = 1
            spawn_mist_at(o.oPosX, (o.oPosY or 0) + 30.0, o.oPosZ)
            play_sound_at(SOUND_ACTION_HIT_2)
            try_send(o)
            return true
        end
        return false
    end
    if behavior_is(o, ID_THI_TINY_ISLAND_TOP) then
        if (o.oAction or 0) == 0 then
            o.oAction = 1
            spawn_mist_at(o.oPosX, (o.oPosY or 0) + 30.0, o.oPosZ)
            play_sound_at(SOUND_GENERAL_ACTIVATE_CAP_SWITCH)
            try_send(o)
            return true
        end
        return false
    end
    if behavior_is(o, ID_SMALL_WHOMP) or behavior_is(o, ID_WHOMP_KING_BOSS) then
        if (o.oAction or 0) == 6 and (o.oSubAction or 0) == 0 then
            local king = behavior_is(o, ID_WHOMP_KING_BOSS) or (o.oBehParams2ndByte or 0) ~= 0
            if king then
                local health = (o.oHealth or 1) - 1
                if health < 0 then health = 0 end
                o.oHealth = health
                if health <= 0 then
                    o.oAction = 8
                    o.oSubAction = 0
                else
                    o.oSubAction = 1
                    o.oWhompShakeVal = 0
                end
                play_sound_at(SOUND_OBJ_WHOMP_LOWPRIO)
                spawn_mist_at(o.oPosX, (o.oPosY or 0) + 80.0, o.oPosZ)
            else
                o.oNumLootCoins = 5
                if type(obj_spawn_loot_yellow_coins) == "function" then
                    obj_spawn_loot_yellow_coins(o, 5, 20.0)
                elseif type(obj_spawn_yellow_coins) == "function" then
                    obj_spawn_yellow_coins(o, 5)
                end
                o.oAction = 8
                play_sound_at(SOUND_OBJ_WHOMP_LOWPRIO)
                spawn_mist_at(o.oPosX, (o.oPosY or 0) + 80.0, o.oPosZ)
            end
            try_send(o)
            return true
        end
        return false
    end
    return false
end

local function within_radius(o, x, y, z, horizontalRadius, verticalRange)
    if not obj_alive(o) then return false end
    local cx, cy, cz = object_center(o)
    local dx, dz = cx - x, cz - z
    local hd = math.sqrt(dx * dx + dz * dz)
    local maxRad = horizontalRadius + math.min(o.hitboxRadius or 40, 200) * 0.5
    if hd > maxRad then return false end
    if math.abs(cy - y) > verticalRange then return false end
    return true
end

local function remove_pie(o)
    if type(obj_mark_for_deletion) == "function" then
        obj_mark_for_deletion(o)
    else
        o.activeFlags = 0
    end
end

local function pie_disappear(o, data, ix, iy, iz)
    if data ~= nil then
        if data.disappeared then return end
        data.disappeared = true
        data.done = true
    end
    spawn_mist_at(ix, iy, iz)
    spawn_splat_at(ix, iy, iz)
    if not play_audio_at(TOON_PIE_HIT_SOUND, ix, iy, iz, 1.0) then
        play_sound_at(SOUND_ACTION_HIT_2, ix, iy, iz)
    end
    remove_pie(o)
end

local function pie_impact(o, data, ix, iy, iz, directObj)
    if data ~= nil and data.done then return end
    if data ~= nil then data.done = true end

    if directObj ~= nil and obj_alive(directObj) then
        if is_enemy(directObj) then
            attack_object_with_pie(directObj)
        elseif is_breakable(directObj) then
            break_object(directObj)
        end
    end

    local objs = collect_objects()
    local directKey = obj_pointer(directObj)
    for i = 1, #objs do
        local obj = objs[i]
        if obj ~= o and obj_alive(obj) and not is_player_object(obj) then
            local key = obj_pointer(obj)
            if is_ground_poundable_only(obj) and within_radius(obj, ix, iy, iz, TOON_PIE_GROUND_POUND_RADIUS, TOON_PIE_GROUND_POUND_HEIGHT) then
                trigger_ground_pound(obj)
            end
            if key ~= directKey and is_breakable(obj) and within_radius(obj, ix, iy, iz, TOON_PIE_BREAK_SPLASH_RADIUS, 200.0) then
                break_object(obj)
            end
        end
    end

    -- Floor hits place the splat slightly above the ground so it stays visible.
    local effectY = iy
    if directObj == nil then effectY = iy + 45.0 end
    pie_disappear(o, data, ix, effectY, iz)
end

local function pie_hits(o, px, py, pz)
    local cx, cy, cz = object_center(o)
    local rad = o.hitboxRadius or 40
    if rad < 40 then rad = 40 end
    if is_ground_poundable_only(o) and rad < 110 then rad = 110 end
    local baseY = (o.oPosY or 0) - (o.hitboxDownOffset or 0)
    local topY = baseY + math.max(o.hitboxHeight or 60, 60)
    if py < baseY - TOON_PIE_HIT_RADIUS or py > topY + TOON_PIE_HIT_RADIUS then return false end
    local dx, dz = px - cx, pz - cz
    local reach = rad + TOON_PIE_HIT_RADIUS
    return (dx * dx + dz * dz) <= (reach * reach)
end

local function is_pie_target(o)
    return is_enemy(o) or is_breakable(o) or is_ground_poundable_only(o)
end

local function find_impact_object(o, objs, px, py, pz)
    local best, bestD = nil, nil
    for i = 1, #objs do
        local obj = objs[i]
        if obj ~= o and obj_alive(obj) and not is_player_object(obj) and is_pie_target(obj) then
            if pie_hits(obj, px, py, pz) then
                local cx, cy, cz = object_center(obj)
                local d = dist3(px, py, pz, cx, cy, cz)
                if best == nil or d < bestD then best, bestD = obj, d end
            end
        end
    end
    return best
end

function bhv_toon_pie_init(obj)
    obj.oFlags = (obj.oFlags or 0) | OBJ_FLAG_UPDATE_GFX_POS_AND_ANGLE
    obj.oInteractType = 0
    obj.oInteractionSubtype = 0
    obj.oDrawingDistance = 4000
    obj.oGravity = 0.0
    obj.oFriction = 0.0
    obj.oBounciness = 0.0
    obj.oDragStrength = 0.0
    obj.oBuoyancy = 0.0
    obj.oIntangibleTimer = 0
    if type(network_init_object) == "function" and obj.oSyncID ~= nil and obj.oSyncID ~= 0 then
        network_init_object(obj, true, nil)
    end
end

function bhv_toon_pie_loop(obj)
    if not obj_alive(obj) then return end
    local key = obj_pointer(obj)
    local data = PIE_DATA[key]
    if data == nil then
        data = { ownerIndex = 0, age = 0, targetKey = nil, spin = 0, done = false, disappeared = false }
        PIE_DATA[key] = data
    end
    if data.done then return end
    data.age = data.age + 1
    local px = obj.oPosX or 0.0
    local py = obj.oPosY or 0.0
    local pz = obj.oPosZ or 0.0
    if data.age > TOON_PIE_LIFETIME then
        pie_disappear(obj, data, px, py, pz)
        return
    end
    local vx = obj.oVelX or 0.0
    local vy = obj.oVelY or 0.0
    local vz = obj.oVelZ or 0.0

    local objs = collect_objects()
    local target = pick_target(objs, data.targetKey, px, py, pz, TOON_PIE_HOMING_RANGE)
    data.targetKey = obj_pointer(target)

    if target ~= nil then
        local tx, ty, tz = object_center(target)
        local dx, dy, dz = tx - px, ty - py, tz - pz
        local d = math.sqrt(dx * dx + dy * dy + dz * dz)
        if d > 0.001 then
            local speed = math.sqrt(vx * vx + vy * vy + vz * vz)
            if speed < TOON_PIE_LAUNCH_SPEED then speed = TOON_PIE_LAUNCH_SPEED end
            if speed > TOON_PIE_MAX_SPEED then speed = TOON_PIE_MAX_SPEED end
            local dvx, dvy, dvz = dx / d * speed, dy / d * speed, dz / d * speed
            local ax, ay, az = dvx - vx, dvy - vy, dvz - vz
            local amag = math.sqrt(ax * ax + ay * ay + az * az)
            if amag > TOON_PIE_STEER then
                local s = TOON_PIE_STEER / amag
                ax, ay, az = ax * s, ay * s, az * s
            end
            vx, vy, vz = vx + ax, vy + ay, vz + az
            local ns = math.sqrt(vx * vx + vy * vy + vz * vz)
            if ns > TOON_PIE_MAX_SPEED then
                local s = TOON_PIE_MAX_SPEED / ns
                vx, vy, vz = vx * s, vy * s, vz * s
            end
        end
    else
        -- No target nearby: keep arcing forward while slowly falling to the ground.
        vy = vy - TOON_PIE_GRAVITY
        if vy < -TOON_PIE_MAX_FALL_SPEED then
            vy = -TOON_PIE_MAX_FALL_SPEED
        end
    end

    local nx = px + vx
    local ny = py + vy
    local nz = pz + vz
    obj.oPosX, obj.oPosY, obj.oPosZ = nx, ny, nz
    obj.oVelX, obj.oVelY, obj.oVelZ = vx, vy, vz

    if vx ~= 0.0 or vz ~= 0.0 then
        local yaw = yaw_from_dir(vx, vz)
        obj.oMoveAngleYaw = yaw
        obj.oFaceAngleYaw = yaw
    end
    data.spin = wrap_s16((data.spin or 0) + 0x1400)
    obj.oFaceAngleRoll = data.spin
    obj.oFaceAnglePitch = 0

    -- While homing onto a target, ignore every collision except that target
    -- (including floor and other objects). Once no target is available, normal
    -- object/floor collisions resume.
    local hitObj = nil
    if target ~= nil then
        if pie_hits(target, nx, ny, nz) then hitObj = target end
    else
        hitObj = find_impact_object(obj, objs, nx, ny, nz)
    end
    if hitObj ~= nil then
        pie_impact(obj, data, nx, ny, nz, hitObj)
        return
    end

    -- Floor impact: triggers the nearby ground-pound/breakable shockwave.
    -- Ignored while the pie is homing onto a target.
    if target == nil and type(find_floor_height) == "function" then
        local floorH = find_floor_height(nx, ny, nz)
        if floorH ~= nil and floorH > -10000 and ny <= floorH + 8.0 and ny >= floorH - 100.0 then
            pie_impact(obj, data, nx, floorH, nz, nil)
            return
        end
    end

    if vx == 0.0 and vy == 0.0 and vz == 0.0 then
        pie_disappear(obj, data, nx, ny, nz)
    end
end

bhvToonPie = hook_behavior(nil, OBJ_LIST_DEFAULT, true, bhv_toon_pie_init, bhv_toon_pie_loop, "bhvToonPie")
TOON_PIE_BEHAVIOR_ID = bhvToonPie
TOON_PIE_MODEL_ID = E_MODEL_TOON_PIE

-- Trigger ground-pound-only objects near a stomp/impact position.
function TOON_PIE_GROUND_POUND_NEARBY(x, y, z, radius)
    local r = radius or TOON_PIE_GROUND_POUND_RADIUS
    local objs = collect_objects()
    local any = false
    for i = 1, #objs do
        local obj = objs[i]
        if obj_alive(obj) and is_ground_poundable_only(obj)
            and within_radius(obj, x, y, z, r, TOON_PIE_GROUND_POUND_HEIGHT) then
            if trigger_ground_pound(obj) then any = true end
        end
    end
    return any
end

function TOON_PIE_TRY_THROW(m)
    if m == nil or m.marioObj == nil then return false end
    -- Only the owning client spawns the synchronized pie. Remote player states
    -- also run the action hooks, so without this every client would spawn its
    -- own copy of the same throw (one pie per player in the room).
    local idx = m.playerIndex or 0
    local localIndex = 0
    if type(gMarioStates) == "table" and gMarioStates[0] ~= nil and gMarioStates[0].playerIndex ~= nil then
        localIndex = gMarioStates[0].playerIndex
    end
    if idx ~= localIndex then return false end
    local frame = 0
    if type(get_area_update_counter) == "function" then frame = get_area_update_counter() or 0 end
    local last = pieCooldowns[idx]
    if last ~= nil and frame - last < TOON_PIE_COOLDOWN_FRAMES then return false end

    local yaw = (m.faceAngle and m.faceAngle.y) or 0
    local rad = yaw * TWO_PI / 65536.0
    local fx, fz = math.sin(rad), math.cos(rad)
    local sx = (m.pos.x or 0) + fx * 45.0
    local sy = (m.pos.y or 0) + 95.0
    local sz = (m.pos.z or 0) + fz * 45.0

    local objs = collect_objects()
    local target = pick_target(objs, nil, sx, sy, sz, TOON_PIE_HOMING_RANGE)
    -- Always launch diagonally forward and upward. If a target is in range,
    -- flight steering homes in on it; otherwise the pie follows this arc and
    -- slowly falls to the ground.
    local vx, vy, vz = fx * TOON_PIE_LAUNCH_SPEED, TOON_PIE_LAUNCH_UP_SPEED, fz * TOON_PIE_LAUNCH_SPEED

    if E_MODEL_TOON_PIE == nil or bhvToonPie == nil then return false end

    local function setup(o)
        o.oPosX, o.oPosY, o.oPosZ = sx, sy, sz
        o.oVelX, o.oVelY, o.oVelZ = vx, vy, vz
        o.oFaceAngleYaw = yaw
        o.oMoveAngleYaw = yaw
        o.oFaceAnglePitch = 0
        o.oFaceAngleRoll = 0
        o.oFlags = (o.oFlags or 0) | OBJ_FLAG_UPDATE_GFX_POS_AND_ANGLE
        o.oInteractType = 0
        o.oGravity = 0.0
    end

    local pieObj = nil
    if type(spawn_sync_object) == "function" then
        pieObj = spawn_sync_object(bhvToonPie, E_MODEL_TOON_PIE, sx, sy, sz, setup)
    end
    if pieObj == nil and type(spawn_non_sync_object) == "function" then
        pieObj = spawn_non_sync_object(bhvToonPie, E_MODEL_TOON_PIE, sx, sy, sz, setup)
    end
    if pieObj == nil then return false end

    PIE_DATA[obj_pointer(pieObj)] = {
        ownerIndex = idx,
        age = 0,
        targetKey = obj_pointer(target),
        spin = 0,
        done = false,
        disappeared = false,
    }
    pieCooldowns[idx] = frame
    if not play_audio_at(TOON_PIE_THROW_SOUND, sx, sy, sz, 1.0) then
        play_sound_at(SOUND_ACTION_THROW, sx, sy, sz)
    end
    return true
end

if hook_event ~= nil and HOOK_ON_OBJECT_UNLOAD ~= nil then
    hook_event(HOOK_ON_OBJECT_UNLOAD, function(o)
        if o ~= nil then
            local key = obj_pointer(o)
            if key ~= nil then PIE_DATA[key] = nil end
        end
    end)
end
