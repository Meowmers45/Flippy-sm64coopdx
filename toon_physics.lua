-- Toontown Realms physics port & animation controller for the Toon character.
-- Physics constants/behaviour are ported from otp/avatar/GravityWalker.py,
-- otp/otpbase/OTPGlobals.py, otp/avatar/LocalAvatar.py and toontown/toon/Toon.py.

local E_MODEL_TOON = smlua_model_util_get_id("toon_geo")

-- Every Toon model (Flippy + every generated NPC/alt costume model) gets the
-- same physics and moveset. TOON_NPC_MODEL_KEYS is generated in toon_npcs.lua.
local TOON_NPC_KEYS = _G.TOON_NPC_MODEL_KEYS or TOON_NPC_MODEL_KEYS or {
    "moe_zart", "barnacle_bessie", "clerk_clara", "julius_wheezer",
    "professor_pete", "lil_oldman", "sticky_lou", "meowmers",
}
local TOON_MODEL_IDS = { [E_MODEL_TOON] = true }
local TOON_MODEL_RIG = {}
for _, key in ipairs(TOON_NPC_KEYS) do
    local id = smlua_model_util_get_id("toon_" .. key .. "_geo")
    TOON_MODEL_IDS[id] = true
    TOON_MODEL_RIG[id] = key
end

-- Returns the converted animation info table for a player's model/rig.
-- Flippy uses the original global table; NPCs map to their shared body-rig clips.
local function toon_anim_info_for_model(m, clip)
    if m and clip then
        local p = _G.charSelect and _G.charSelect.gCSPlayers and _G.charSelect.gCSPlayers[m.playerIndex]
        local rig = p and TOON_MODEL_RIG[p.modelId]
        local tbl = rig and TOON_NPC_ANIM_INFO_BY_RIG and TOON_NPC_ANIM_INFO_BY_RIG[rig]
        if tbl then return tbl[clip] end
    end
    return TOON_REALMS_ANIM_INFO and TOON_REALMS_ANIM_INFO[clip]
end
local function toon_anim_table_for_rig(rig)
    if rig and TOON_NPC_ANIM_INFO_BY_RIG and TOON_NPC_ANIM_INFO_BY_RIG[rig] then
        return TOON_NPC_ANIM_INFO_BY_RIG[rig]
    end
    return TOON_REALMS_ANIM_INFO
end

-- Toontown raw character units -> SM64 world units:
--   raw * 34.85725812 (same model scale baked into toon_geo.bin / 0.25 root scale)
-- Toontown logic runs at 30 Hz in this port (SM64 area updates are 30 Hz).
local TOON_UNITS_PER_RAW = 34.85725812009392
local TOON_RAW_PER_FRAME = TOON_UNITS_PER_RAW / 30.0
local TWO_PI = math.pi * 2.0

-- Mod-menu options (registered in main.lua). Default: Mario jump height,
-- normal 8-wedge health, Uber Mode off (health-point slider defaults to 4).
TOON_SETTINGS = TOON_SETTINGS or {}
if TOON_SETTINGS.marioJump == nil then TOON_SETTINGS.marioJump = true end
if TOON_SETTINGS.uberMode == nil then TOON_SETTINGS.uberMode = false end
if TOON_SETTINGS.uberHealth == nil then TOON_SETTINGS.uberHealth = 4 end

function TOON_SET_MARIO_JUMP(enabled)
    TOON_SETTINGS.marioJump = enabled == true
end

local TOON_MAX_HEALTH = 0x880      -- vanilla full health (8 wedges)
local TOON_UBER_HEALTH_STEP = 0x100 -- one health wedge / health point

local function toon_local_mario()
    local list = _G.gMarioStates
    if type(list) ~= "table" then return nil end
    local localIndex = 0
    if list[0] ~= nil and list[0].playerIndex ~= nil then
        localIndex = list[0].playerIndex
    end
    return list[localIndex] or list[0]
end

local function toon_health_cap()
    local hp = tonumber(TOON_SETTINGS.uberHealth) or 4
    hp = math.floor(hp + 0.5)
    if hp < 1 then hp = 1 elseif hp > 8 then hp = 8 end
    if hp >= 8 then return TOON_MAX_HEALTH end
    return hp * TOON_UBER_HEALTH_STEP
end

-- Uber Mode: cap the local Toon's health at the selected number of health
-- points (1 through 8). Enabling the toggle or moving the slider refills the
-- selected amount; disabling restores the normal 8-wedge health bar.
function TOON_SET_UBER_MODE(enabled)
    TOON_SETTINGS.uberMode = enabled == true
    local m = toon_local_mario()
    if m ~= nil and m.health ~= nil then
        m.health = TOON_SETTINGS.uberMode and toon_health_cap() or TOON_MAX_HEALTH
    end
end

function TOON_SET_UBER_HEALTH(points)
    points = tonumber(points) or 4
    points = math.floor(points + 0.5)
    if points < 1 then points = 1 elseif points > 8 then points = 8 end
    TOON_SETTINGS.uberHealth = points
    if TOON_SETTINGS.uberMode then
        local m = toon_local_mario()
        if m ~= nil and m.health ~= nil then
            m.health = toon_health_cap()
        end
    end
end

-- Controller bit assignments (fallbacks if globals are unavailable in a test harness).
local TOON_BUTTON_X = CONT_X or 0x0040
local TOON_BUTTON_L = CONT_L or 0x0020
local TOON_BUTTON_Y = CONT_Y or 0x0080
local TOON_INPUT_Z_PRESSED = INPUT_Z_PRESSED or 0x8000
local TOON_ACT_CROUCH_SLIDE = ACT_CROUCH_SLIDE or 0x04808459

-- Swim animation/tilt: Toontown Toon.enterSwim() calls loop('swim') and
-- getGeomNode().setP(-89.0) (lay the toon horizontal, face down). Converting
-- Toontown raw (+Y forward, +Z up) to engine (+Z forward, +Y up) flips the X
-- pitch sign, so the equivalent SM64 rendered pitch is +89 degrees.
local TOON_SWIM_PITCH_ANGLE = math.floor(89.0 * 65536.0 / 360.0 + 0.5) -- 16202
local TOON_SWIM_ACTIONS = {}
local function toon_add_swim_action(actionId)
    if actionId ~= nil then TOON_SWIM_ACTIONS[actionId] = true end
end
toon_add_swim_action(ACT_WATER_IDLE)
toon_add_swim_action(ACT_WATER_ACTION_END)
toon_add_swim_action(ACT_HOLD_WATER_IDLE)
toon_add_swim_action(ACT_HOLD_WATER_ACTION_END)
toon_add_swim_action(ACT_BREASTSTROKE)
toon_add_swim_action(ACT_SWIMMING_END)
toon_add_swim_action(ACT_FLUTTER_KICK)
toon_add_swim_action(ACT_HOLD_BREASTSTROKE)
toon_add_swim_action(ACT_HOLD_SWIMMING_END)
toon_add_swim_action(ACT_HOLD_FLUTTER_KICK)
toon_add_swim_action(ACT_WATER_PLUNGE)
-- Being shot out of a cannon (and the Wing Cap flight entered directly from
-- the cannon shot) uses the same Toontown swim animation/tilt as underwater.
toon_add_swim_action(ACT_SHOT_FROM_CANNON)
-- ACT_WATER_ACTION_END / ACT_HOLD_WATER_ACTION_END wait for their animation to
-- finish before switching to ACT_WATER_IDLE / ACT_HOLD_WATER_IDLE. Preserve the
-- action's own character anim ID on these transitions (instead of -1) so the
-- engine still sees the clip end and exits the transition while playing swim.
local TOON_SWIM_END_ANIM_ID = {}
if ACT_WATER_ACTION_END ~= nil and CHAR_ANIM_WATER_ACTION_END ~= nil then
    TOON_SWIM_END_ANIM_ID[ACT_WATER_ACTION_END] = CHAR_ANIM_WATER_ACTION_END
end

-- GravityWalker / OTPGlobals constants (raw Toontown units, 30 Hz update rate).
-- CollisionHandlerGravity in Panda3D integrates exact constant-acceleration motion:
--   dz = v*dt - 0.5*g*dt*dt ; v' = v - g*dt
-- and records impact velocity as v' on the landing frame.
local TOON_DT = 1.0 / 30.0
local TOON_GRAVITY_RAW = 64.348           -- GravityWalker(gravity=64.348)
local TOON_HALF_GRAVITY_DT2_RAW = 0.5 * TOON_GRAVITY_RAW * TOON_DT * TOON_DT
local TOON_GRAVITY_PER_FRAME_RAW = TOON_GRAVITY_RAW * TOON_DT
local TOON_JUMP_SPEED_RAW = 24.0          -- OTPGlobals.ToonJumpForce
local TOON_FORWARD_SPEED_RAW = 20.0       -- OTPGlobals.ToonForwardSpeed = 16.0 * 1.50
local TOON_FORWARD_SLOW_SPEED_RAW = 6.0   -- OTPGlobals.ToonForwardSlowSpeed (walk button)
local TOON_SPRINT_FACTOR = 1.50           -- Sprint button (L): run speed x1.00 -> x1.50
local TOON_HARD_LANDING_IMPACT_RAW = -30.0 -- GravityWalker: impact < -30 -> jumpHardLand (1.0s land anim, 0.3s jump delay)
local TOON_SOFT_LANDING_IMPACT_RAW = -5.0  -- GravityWalker: impact < -5  -> jumpLand with 0.2s jump delay
local TOON_FORWARD_SPEED = TOON_FORWARD_SPEED_RAW * TOON_RAW_PER_FRAME -- SM64 units / frame
local TOON_SLOW_FORWARD_SPEED = TOON_FORWARD_SLOW_SPEED_RAW * TOON_RAW_PER_FRAME -- SM64 units / frame
local TOON_WALK_CUTOFF = 0.5              -- OTPGlobals.WalkCutOff
local TOON_RUN_CUTOFF = 8.0               -- OTPGlobals.RunCutOff

-- Vanilla SM64 jump/gravity values used when "Mario Jump Height" is enabled.
local TOON_MARIO_JUMP_BASE = 42.0             -- ACT_JUMP: vel[1] = 42 + forwardVel * 0.25
local TOON_MARIO_DOUBLE_JUMP_BASE = 52.0      -- ACT_DOUBLE_JUMP: vel[1] = 52 + forwardVel * 0.25
local TOON_MARIO_JUMP_FWD_MULT = 0.25
local TOON_MARIO_GRAVITY_PER_FRAME = 4.0      -- SM64 gravity, units / frame^2
local TOON_MARIO_MAX_FALL_SPEED = 75.0        -- SM64 terminal fall speed, units / frame
local TOON_MARIO_GRAVITY_RAW = TOON_MARIO_GRAVITY_PER_FRAME / (TOON_UNITS_PER_RAW * TOON_DT * TOON_DT)
local TOON_MARIO_HARD_LANDING_IMPACT = -55.0  -- units/frame (normal Mario jump lands around -42..-48)
local TOON_MARIO_SOFT_LANDING_IMPACT = -8.0   -- units/frame
local TOON_TURN_RATIO = 1.0 - 0.6         -- 1 - TURN_SMOOTHING^(dt*SMOOTH_TURN_RATE) at 30 Hz
local TOON_JUMP_DELAY_HARD = 9            -- startJumpDelay(0.3)
local TOON_JUMP_DELAY_SOFT = 6            -- startJumpDelay(0.2)
local TOON_HARD_LAND_ANIM_FRAMES = 30     -- jumpLandAnimFix(1.0)
local TOON_PUNCH_FRAMES = 14              -- ~0.47s responsive punch action
local TOON_PUNCH_ACTIVE_END = 9           -- frames whose MARIO_PUNCHING flag can hit next frame
local TOON_PUNCH_ANIM_RATE = 4.5          -- speed up Toontown right-hand-start gesture for punch
local TOON_PIE_ANIM_RATE = 4.5            -- play speed for Toontown pie-throw clip
local TOON_PIE_RELEASE_FRAME = 81         -- converted clip frame where Flippy's arm swings forward and releases the pie
local TOON_SHOCK_FRAMES = 20              -- brief enemy-shock stun before recovering to idle (~0.67s)

local toonStates = {}
local TOON_TRACKED_ACTIONS = {
    [ACT_IDLE] = true,
    [ACT_WALKING] = true,
    [ACT_JUMP] = true,
    [ACT_FREEFALL] = true,
    [ACT_PUNCHING] = true,
    [ACT_MOVE_PUNCHING] = true,
}

local function toon_get_state(m)
    local idx = m.playerIndex or 0
    local st = toonStates[idx]
    if not st then
        st = {
            initialized = false,
            lastPrevAction = nil,
            animClip = nil,
            animFrame = 0.0,
            jumpDelay = 0,
            landTimer = 0,
            landClip = nil,
            airKind = 0, -- 0 = walked off/fell, 1 = idle jump, 2 = running jump
            airActive = false,
            airJumpsUsed = 0, -- double jump used this airtime (resets on ground)
            vyRaw = 0.0, -- Toontown vertical velocity in raw units/second
            lastVelY = 0.0, -- last vertical displacement written to m.vel.y (detect external bounces)
            walkOn = false, -- toggled with X
            sprintOn = false, -- toggled with L
            prevButtons = 0, -- controller buttonDown last frame for edge detection
            punchFrame = 0, -- active custom punch frame
            pieThrowActive = false, -- playing the pie-throw windup/throw animation
            pieThrowReleased = false, -- pie has been released at the throw frame
            shockTimer = 0, -- custom ACT_SHOCKED / ACT_WATER_SHOCKED stun timer
            swimTilted = false, -- rendered swim model pitch applied this action
        }
        toonStates[idx] = st
    end
    return st
end

-- Clear transient jump/land state after a vanilla action (doors, damage, cutscenes, etc.).
local function toon_check_external_transition(m, st)
    local prev = m.prevAction or 0
    if st.initialized and not TOON_TRACKED_ACTIONS[prev] and st.lastPrevAction ~= prev then
        st.animClip = nil
        st.animFrame = 0.0
        st.jumpDelay = 0
        st.landTimer = 0
        st.landClip = nil
        st.airKind = 0
        st.airActive = false
        st.airJumpsUsed = 0
        st.vyRaw = 0.0
        st.lastVelY = 0.0
        st.pieThrowActive = false
        st.pieThrowReleased = false
        st.swimTilted = false
    end
    st.lastPrevAction = prev
    st.initialized = true
end

local function toon_is_toon_character(m)
    if not _G.charSelect or not _G.charSelect.gCSPlayers then return false end
    local p = _G.charSelect.gCSPlayers[m.playerIndex]
    if not p or not TOON_MODEL_IDS[p.modelId] then return false end
    return true
end

local function toon_is_active_player(m)
    if not toon_is_toon_character(m) then return false end
    local p = _G.charSelect.gCSPlayers[m.playerIndex]
    if p.movesetToggle == false then return false end
    return true
end

local function toon_wrap_s16(x)
    x = x & 0xFFFF
    if x >= 0x8000 then x = x - 0x10000 end
    return x
end

local function toon_turn_toward(current, target)
    local d = toon_wrap_s16(target - current)
    local step = d * TOON_TURN_RATIO
    if step >= 0 then step = math.floor(step + 0.5) else step = math.ceil(step - 0.5) end
    return toon_wrap_s16(current + step)
end

-- GravityWalker modern controls: camera-relative stick vector, linear analog magnitude.
local function toon_read_input(m)
    local ctrl = m.controller
    local mag = 0.0
    if ctrl then
        mag = (ctrl.stickMag or 0.0) / 64.0
        if mag > 1.0 then mag = 1.0 end
    end
    if mag <= 0.0 then
        return 0.0, m.faceAngle.y
    end
    return mag, m.intendedYaw or m.faceAngle.y
end

-- Dialog boxes / engine freeze suppress movement and game actions for the local player.
-- (We read the stick directly from the controller for Toontown analog movement, so
-- we must explicitly respect this instead of relying on m.input/intendedMag alone.)
local function toon_dialog_active()
    if type(get_dialog_id) == "function" then
        local dialogId = get_dialog_id()
        local none = DIALOG_NONE
        if none == nil then none = -1 end
        if dialogId ~= nil and dialogId ~= none then return true end
    end
    return false
end

local function toon_input_locked(m)
    if toon_dialog_active() then return true end
    if m.freeze and m.freeze > 0 then return true end
    return false
end

-- Sprint (L) and walk (X) are toggles: pressing the button flips the mode on/off.
-- Turning one on turns the other off (walking and sprinting are mutually exclusive).
local function toon_update_toggles(m, st, locked)
    local ctrl = m.controller
    local down = (ctrl and ctrl.buttonDown) or 0
    local pressed = (ctrl and ctrl.buttonPressed) or 0
    local prev = st.prevButtons or 0
    local newlyPressed = pressed | (down & ~prev)
    if not locked and newlyPressed ~= 0 then
        if (newlyPressed & TOON_BUTTON_X) ~= 0 then
            st.walkOn = not st.walkOn
            if st.walkOn then st.sprintOn = false end
        elseif (newlyPressed & TOON_BUTTON_L) ~= 0 then
            st.sprintOn = not st.sprintOn
            if st.sprintOn then st.walkOn = false end
        end
    end
    st.prevButtons = down
    local yPressed = (not locked) and ((newlyPressed & TOON_BUTTON_Y) ~= 0) or false
    return st.walkOn == true, st.sprintOn == true, yPressed
end

local function toon_use_mario_jump()
    return TOON_SETTINGS ~= nil and TOON_SETTINGS.marioJump == true
end

local function toon_gravity_raw()
    if toon_use_mario_jump() then return TOON_MARIO_GRAVITY_RAW end
    return TOON_GRAVITY_RAW
end

-- Z on a slope starts Mario's crouch-slide action so the Toon slides downhill
-- with SM64's slide physics. Flat ground is excluded; floor class thresholds
-- match vanilla mario_floor_is_slope (slippery/slide floors need less slope).
local function toon_floor_allows_z_slide(m)
    if m == nil or m.floor == nil then return false end
    if type(mario_floor_is_slope) == "function" then
        return mario_floor_is_slope(m) ~= 0
    end
    local normal = m.floor.normal
    local ny = normal and normal.y
    if ny == nil then return false end
    local floorClass = 0
    if type(mario_get_floor_class) == "function" then
        floorClass = mario_get_floor_class(m) or 0
    end
    if floorClass == (SURFACE_CLASS_VERY_SLIPPERY or 0x0013) then return ny <= 0.9961947 end
    if floorClass == (SURFACE_CLASS_SLIPPERY or 0x0014) then return ny <= 0.9848077 end
    if floorClass == (SURFACE_CLASS_NOT_SLIPPERY or 0x0015) then return ny <= 0.9396926 end
    return ny <= 0.9659258 -- default: ~15 degree slope
end

-- Applies one of our converted Toontown clips to marioObj and advances its own
-- sub-frame clock (Toontown clip timing is preserved at 30 Hz).
local function toon_set_anim(m, clip, rate)
    local info = toon_anim_info_for_model(m, clip)
    if not info then return end
    local st = toon_get_state(m)
    if st.animClip ~= clip then
        st.animClip = clip
        st.animFrame = 0.0
    end
    local total = info.frames
    if not total or total <= 0 then return end
    local frame = st.animFrame or 0.0
    if info.loop then
        -- Looping clips keep their sub-frame phase across the wrap. Do not clamp
        -- fractional positions inside the last frame (e.g. 19.5 of 20), or slow
        -- playback rates (< 1) can get stuck at the last frame forever.
        frame = frame % total
        if frame < 0.0 then frame = frame + total end
    else
        if frame < 0.0 then frame = 0.0 end
        if frame > total - 1 then frame = total - 1 end
    end
    local frameInt = math.floor(frame)
    if frameInt < 0 then frameInt = 0 end
    if frameInt > total - 1 then frameInt = total - 1 end
    local gfx = m.marioObj and m.marioObj.header and m.marioObj.header.gfx
    if gfx then
        local animInfo = gfx.animInfo
        smlua_anim_util_set_animation(m.marioObj, info.name)
        animInfo.animID = -1 -- keep Character Select from replacing our custom clip with its fallback table
        animInfo.animFrame = frameInt
        animInfo.animFrameAccelAssist = frameInt * 65536
        animInfo.animAccel = 0
        animInfo.animTimer = get_area_update_counter()
    end
    local nextFrame = frame + (rate or 1.0)
    if info.loop then
        nextFrame = nextFrame % total
        if nextFrame < 0.0 then nextFrame = nextFrame + total end
    elseif nextFrame > total - 1 then
        nextFrame = total - 1
    end
    st.animFrame = nextFrame
    return frameInt
end

-- Toon.setSpeed locomotion selection using actual movement speed (raw units/s).
local function toon_set_locomotion_anim(m, st, speedUnits)
    local speedRaw = speedUnits / TOON_RAW_PER_FRAME
    if st.landTimer > 0 and st.landClip then
        toon_set_anim(m, st.landClip, 1.0)
    elseif speedRaw >= TOON_RUN_CUTOFF then
        toon_set_anim(m, "run", speedRaw / TOON_FORWARD_SPEED_RAW)
    elseif speedRaw > TOON_WALK_CUTOFF then
        toon_set_anim(m, "walk", speedRaw / 10.0) -- Toon.setSpeed: rate = forwardSpeed / ToonReverseSpeed
    else
        toon_set_anim(m, "neutral", 1.0)
    end
end

-- Applies GravityWalker modern-control horizontal velocity + smooth turn toward movement.
-- Walk (X) forces Toontown's slow forward speed; Sprint (L) scales run speed by 1.50x.
local function toon_apply_horizontal(m, mag, yaw, walking, sprinting)
    local speedUnits = 0.0
    if mag > 0.0 then
        if walking then
            speedUnits = TOON_SLOW_FORWARD_SPEED * mag
        else
            speedUnits = TOON_FORWARD_SPEED * mag
            if sprinting then speedUnits = speedUnits * TOON_SPRINT_FACTOR end
        end
        local rad = yaw * (TWO_PI / 65536.0)
        m.vel.x = math.sin(rad) * speedUnits
        m.vel.z = math.cos(rad) * speedUnits
        m.faceAngle.y = toon_turn_toward(m.faceAngle.y, yaw)
    else
        m.vel.x = 0.0
        m.vel.z = 0.0
    end
    m.forwardVel = speedUnits
    m.slideVelX = m.vel.x
    m.slideVelZ = m.vel.z
    m.faceAngle.x = 0
    m.faceAngle.z = 0
    return speedUnits
end

local function toon_horizontal_distance(m, prevX, prevZ)
    local dx = m.pos.x - prevX
    local dz = m.pos.z - prevZ
    return math.sqrt(dx * dx + dz * dz)
end

local function toon_ground_action(m)
    local st = toon_get_state(m)
    toon_check_external_transition(m, st)
    st.airJumpsUsed = 0
    if st.jumpDelay > 0 then st.jumpDelay = st.jumpDelay - 1 end
    if st.landTimer > 0 then st.landTimer = st.landTimer - 1 end

    local locked = toon_input_locked(m)
    local walking, sprinting, yPressed = toon_update_toggles(m, st, locked)

    -- Dialog box / game freeze: stop all movement and actions, idle in place.
    if locked then
        st.pieThrowActive = false
        st.pieThrowReleased = false
        if m.action ~= ACT_IDLE then
            set_mario_action(m, ACT_IDLE, 0)
        end
        toon_apply_horizontal(m, 0.0, m.faceAngle.y, false, false)
        m.vel.y = 0.0
        perform_ground_step(m)
        toon_set_locomotion_anim(m, st, 0.0)
        return 0
    end

    if mario_check_object_grab(m) ~= 0 then return 0 end

    local mag, yaw = toon_read_input(m)
    local jumpHeld = (m.input & INPUT_A_DOWN) ~= 0
    local punchPressed = (m.input & INPUT_B_PRESSED) ~= 0
    local zPressed = ((m.input or 0) & TOON_INPUT_Z_PRESSED) ~= 0

    -- Z on a steep-enough slope: enter the crouch-slide action (driven by
    -- toon_slide_action below) so the Toon slides downhill like Mario.
    if zPressed and toon_floor_allows_z_slide(m) then
        st.pieThrowActive = false
        st.pieThrowReleased = false
        toon_apply_horizontal(m, mag, yaw, walking, sprinting)
        m.slideYaw = m.faceAngle.y
        m.vel.y = 0.0
        set_mario_action(m, TOON_ACT_CROUCH_SLIDE, 0)
        return 0
    end

    -- Toontown GravityWalker: jump when grounded and mayJump (jump delay after landings).
    if jumpHeld and st.jumpDelay <= 0 then
        st.airKind = (st.animClip == nil or st.animClip == "neutral") and 1 or 2
        st.pieThrowActive = false
        st.pieThrowReleased = false
        st.landTimer = 0
        st.landClip = nil
        st.airActive = true
        st.airJumpsUsed = 0
        local marioJump = toon_use_mario_jump()
        set_mario_action(m, ACT_JUMP, 0)
        -- set_mario_action(ACT_JUMP) installs Mario's jump; replace horizontal/vertical
        -- values with the selected Toontown or Mario jump integration below.
        local speedUnits = toon_apply_horizontal(m, mag, yaw, walking, sprinting)
        if marioJump then
            -- SM64 ACT_JUMP: vel[1] = 42 + forwardVel * 0.25 (units/frame).
            local jumpUnitsFrame = TOON_MARIO_JUMP_BASE + speedUnits * TOON_MARIO_JUMP_FWD_MULT
            st.vyRaw = jumpUnitsFrame / TOON_RAW_PER_FRAME
        else
            st.vyRaw = TOON_JUMP_SPEED_RAW
        end
        local gravityRaw = toon_gravity_raw()
        local dispRaw = st.vyRaw * TOON_DT - 0.5 * gravityRaw * TOON_DT * TOON_DT
        m.vel.y = dispRaw * TOON_UNITS_PER_RAW
        local step = perform_air_step(m, 0)
        st.vyRaw = st.vyRaw - gravityRaw * TOON_DT
        if marioJump and st.vyRaw < (-TOON_MARIO_MAX_FALL_SPEED / TOON_RAW_PER_FRAME) then
            st.vyRaw = -TOON_MARIO_MAX_FALL_SPEED / TOON_RAW_PER_FRAME
        end
        if st.vyRaw > 0.0 and m.vel.y <= 0.0 then st.vyRaw = 0.0 end
        if step == AIR_STEP_HIT_LAVA_WALL then
            st.vyRaw = 0.0
            st.airActive = false
            m.vel.x, m.vel.y, m.vel.z = 0.0, 0.0, 0.0
            set_mario_action(m, ACT_LAVA_BOOST, 0)
            return 0
        end
        toon_set_anim(m, (st.airKind == 1) and "jump-zhang" or "leap_zhang", 1.0)
        play_character_sound(m, CHAR_SOUND_YAH_WAH_HOO)
        st.lastVelY = m.vel.y
        return 0
    end

    -- Y: start the Toontown windup/throw gesture; the pie itself is spawned
    -- once the animation reaches the release frame (TOON_PIE_RELEASE_FRAME).
    if yPressed and not st.pieThrowActive then
        st.pieThrowActive = true
        st.pieThrowReleased = false
    end

    -- Punch / grab: transition into the vanilla punch actions, which we drive with
    -- toon_punch_action so object attacks and grabbing use the engine interactions.
    if punchPressed then
        st.pieThrowActive = false
        st.pieThrowReleased = false
        local movingAction = (m.action == ACT_WALKING) or (mag > 0.0)
        st.punchFrame = 0
        m.vel.y = 0.0
        if movingAction then
            set_mario_action(m, ACT_MOVE_PUNCHING, 0)
        else
            set_mario_action(m, ACT_PUNCHING, 0)
        end
        return 0
    end

    local wantAction = (mag > 0.0) and ACT_WALKING or ACT_IDLE
    if m.action ~= wantAction then
        set_mario_action(m, wantAction, 0)
    end

    toon_apply_horizontal(m, mag, yaw, walking, sprinting)
    m.vel.y = 0.0

    local prevX, prevZ = m.pos.x, m.pos.z
    local startY = m.pos.y
    local step = perform_ground_step(m)
    local movedUnits = toon_horizontal_distance(m, prevX, prevZ)

    -- Vanilla act_walking calls push_or_sidle_wall when its ground step hits a
    -- wall. That sets MARIO_UNKNOWN_31, which pushable metal boxes check before
    -- allowing themselves to be pushed. Our custom ground action performs its
    -- own step, so replicate the wall-push notification here.
    if step == GROUND_STEP_HIT_WALL then
        push_or_sidle_wall(m, { x = prevX, y = startY, z = prevZ })
    end

    if step == GROUND_STEP_LEFT_GROUND then
        st.airKind = 0
        st.airActive = true
        st.airJumpsUsed = 0
        st.pieThrowActive = false
        st.pieThrowReleased = false
        st.vyRaw = 0.0 -- lifter current_velocity is zeroed while standing on the ground
        st.lastVelY = 0.0
        m.vel.y = 0.0
        set_mario_action(m, ACT_FREEFALL, 0)
        toon_set_locomotion_anim(m, st, movedUnits)
        return 0
    end

    if st.pieThrowActive then
        local shown = toon_set_anim(m, "pie-throw", TOON_PIE_ANIM_RATE) or 0
        if not st.pieThrowReleased and shown >= TOON_PIE_RELEASE_FRAME then
            st.pieThrowReleased = true
            if type(TOON_PIE_TRY_THROW) == "function" then
                TOON_PIE_TRY_THROW(m)
            end
        end
        local info = toon_anim_info_for_model(m, "pie-throw")
        local lastFrame = info and info.frames and (info.frames - 1) or 113
        if shown >= lastFrame then
            st.pieThrowActive = false
            st.pieThrowReleased = false
        end
    else
        toon_set_locomotion_anim(m, st, movedUnits)
    end
    return 0
end

local function toon_air_action(m)
    local st = toon_get_state(m)
    toon_check_external_transition(m, st)
    st.pieThrowActive = false
    st.pieThrowReleased = false
    if st.jumpDelay > 0 then st.jumpDelay = st.jumpDelay - 1 end

    local locked = toon_input_locked(m)
    local walking, sprinting = toon_update_toggles(m, st, locked)
    local mag, yaw
    if locked then
        mag, yaw = 0.0, m.faceAngle.y
    else
        mag, yaw = toon_read_input(m)
    end
    local marioJump = toon_use_mario_jump()
    local gravityRaw = toon_gravity_raw()

    local currentVelY = m.vel.y or 0.0
    if not st.airActive then
        -- If we entered a vanilla air action (e.g. bounce/cannon), adopt current vertical speed.
        st.airActive = true
        st.vyRaw = currentVelY / TOON_RAW_PER_FRAME
        if m.action == ACT_JUMP then
            st.airKind = (st.animClip == nil or st.animClip == "neutral") and 1 or 2
        else
            st.airKind = 0
        end
    elseif st.lastVelY ~= nil and math.abs(currentVelY - st.lastVelY) > 0.25 then
        -- Engine interaction changed vertical velocity this frame (e.g. bouncing
        -- off an enemy sets m.vel.y = 30 / 80 in bounce_off_object). Adopt it so
        -- the Toontown lifter integration continues upward with the bounce.
        local prevVelY = st.lastVelY or 0.0
        st.vyRaw = currentVelY / TOON_RAW_PER_FRAME
        if currentVelY > 0.0 then
            if st.airKind == 0 then
                st.airKind = 1
            end
            -- Stomping an enemy sends out a ground-pound shockwave near Flippy.
            if currentVelY - prevVelY > 5.0 and type(TOON_PIE_GROUND_POUND_NEARBY) == "function" then
                TOON_PIE_GROUND_POUND_NEARBY(m.pos.x, m.pos.y, m.pos.z, 300.0)
            end
        end
    end

    local speedUnits = toon_apply_horizontal(m, mag, yaw, walking, sprinting)

    -- Double jump: a fresh jump-button press in mid-air gives one extra jump
    -- per airtime. It matches the current jump mode (Mario double jump speed
    -- or the ported Toontown jump force) and transitions back to ACT_JUMP.
    if not locked and ((m.input & INPUT_A_PRESSED) ~= 0) and (st.airJumpsUsed or 0) < 1 then
        st.airJumpsUsed = (st.airJumpsUsed or 0) + 1
        st.airActive = true
        if st.airKind == 0 then st.airKind = 1 end
        if marioJump then
            local jumpUnitsFrame = TOON_MARIO_DOUBLE_JUMP_BASE + speedUnits * TOON_MARIO_JUMP_FWD_MULT
            st.vyRaw = jumpUnitsFrame / TOON_RAW_PER_FRAME
        else
            st.vyRaw = TOON_JUMP_SPEED_RAW
        end
        set_mario_action(m, ACT_JUMP, 0)
        play_character_sound(m, CHAR_SOUND_HOOHOO)
    end

    local prevX, prevZ = m.pos.x, m.pos.z

    -- Vanilla Mario terminal fall speed cap (units/frame -> raw/second).
    if marioJump then
        local maxFallRaw = -TOON_MARIO_MAX_FALL_SPEED / TOON_RAW_PER_FRAME
        if st.vyRaw < maxFallRaw then st.vyRaw = maxFallRaw end
    end

    -- CollisionHandlerGravity step: exact displacement for this frame at st.vyRaw.
    local dispRaw = st.vyRaw * TOON_DT - 0.5 * gravityRaw * TOON_DT * TOON_DT
    m.vel.y = dispRaw * TOON_UNITS_PER_RAW
    local step = perform_air_step(m, 0) -- Toontown has no ledge grab/hang
    local movedUnits = toon_horizontal_distance(m, prevX, prevZ)

    -- Lifter applies gravity after computing the displacement and reports the post-gravity velocity as impact.
    local nextVyRaw = st.vyRaw - gravityRaw * TOON_DT
    if marioJump then
        local maxFallRaw = -TOON_MARIO_MAX_FALL_SPEED / TOON_RAW_PER_FRAME
        if nextVyRaw < maxFallRaw then nextVyRaw = maxFallRaw end
    end

    if step == AIR_STEP_LANDED then
        local impactRaw = nextVyRaw
        st.vyRaw = 0.0
        st.airActive = false
        st.airJumpsUsed = 0
        st.lastVelY = 0.0
        local isHard, isSoft
        if marioJump then
            local impactUnitsFrame = impactRaw * TOON_RAW_PER_FRAME
            isHard = impactUnitsFrame < TOON_MARIO_HARD_LANDING_IMPACT
            isSoft = impactUnitsFrame < TOON_MARIO_SOFT_LANDING_IMPACT
        else
            isHard = impactRaw < TOON_HARD_LANDING_IMPACT_RAW
            isSoft = impactRaw < TOON_SOFT_LANDING_IMPACT_RAW
        end
        if isHard then
            st.landClip = (st.airKind == 2) and "leap_zend" or "jump-zend"
            st.landTimer = TOON_HARD_LAND_ANIM_FRAMES
            st.jumpDelay = TOON_JUMP_DELAY_HARD
        elseif isSoft then
            st.landClip = nil
            st.landTimer = 0
            st.jumpDelay = TOON_JUMP_DELAY_SOFT
        else
            st.landClip = nil
            st.landTimer = 0
            st.jumpDelay = 0
        end
        st.airKind = 0
        m.vel.y = 0.0
        set_mario_action(m, (mag > 0.0) and ACT_WALKING or ACT_IDLE, 0)
        m.forwardVel = movedUnits / TOON_RAW_PER_FRAME
        m.slideVelX = m.vel.x
        m.slideVelZ = m.vel.z
        if st.landTimer > 0 and st.landClip then
            toon_set_anim(m, st.landClip, 1.0)
        else
            toon_set_locomotion_anim(m, st, movedUnits)
        end
        return 0
    elseif step == AIR_STEP_HIT_LAVA_WALL then
        st.vyRaw = 0.0
        st.airActive = false
        st.airJumpsUsed = 0
        st.lastVelY = 0.0
        m.vel.x = 0.0
        m.vel.y = 0.0
        m.vel.z = 0.0
        set_mario_action(m, ACT_LAVA_BOOST, 0)
        return 0
    end

    st.vyRaw = nextVyRaw
    -- Ceiling collision zeroes m.vel[1] inside perform_air_step; stop upward velocity too.
    if st.vyRaw > 0.0 and m.vel.y <= 0.0 then
        st.vyRaw = 0.0
    end

    if st.airKind == 1 then
        toon_set_anim(m, "jump-zhang", 1.0)
    elseif st.airKind == 2 then
        toon_set_anim(m, "leap_zhang", 1.0)
    else
        -- Walking off a ledge keeps the Toontown locomotion animation while falling.
        toon_set_locomotion_anim(m, st, movedUnits)
    end
    st.lastVelY = m.vel.y
    return 0
end

-- Enemy shock stun: vanilla act_shocked only advances actionTimer when
-- set_character_animation(CHAR_ANIM_SHOCKED) returns to frame 0. Toontown
-- clips mapped there are long/non-looping, so vanilla could keep actionTimer
-- at 1 forever and leave Flippy permanently frozen. Drive the stun ourselves
-- with a fixed duration, a looping cringe clip, vanilla air/floor handling,
-- and a guaranteed recovery (with brief invincibility) at the end.
local function toon_shock_action(m, inWater)
    local st = toon_get_state(m)
    -- set_mario_action resets actionTimer to 0 on entry (including re-shocks).
    if (m.actionTimer or 0) == 0 then
        st.shockTimer = 0
        st.animClip = nil
        st.animFrame = 0.0
        st.jumpDelay = 0
        st.landTimer = 0
        st.landClip = nil
        st.airKind = 0
        st.airActive = false
        st.airJumpsUsed = 0
        st.vyRaw = 0.0
        st.lastVelY = 0.0
        st.punchFrame = 0
        st.pieThrowActive = false
        st.pieThrowReleased = false
    end
    st.shockTimer = (st.shockTimer or 0) + 1
    m.actionTimer = st.shockTimer
    m.flags = (m.flags or 0) | MARIO_METAL_SHOCK
    toon_set_anim(m, "cringe", 1.0)
    m.vel.x = 0.0
    m.vel.z = 0.0
    m.forwardVel = 0.0
    m.slideVelX = 0.0
    m.slideVelZ = 0.0
    if inWater then
        m.vel.y = 0.0
        m.actionArg = 1
        if type(perform_water_step) == "function" then
            perform_water_step(m)
        end
    elseif m.actionArg == 0 then
        -- Shocked in midair: drop to the floor like vanilla act_shocked.
        if perform_air_step(m, 1) == AIR_STEP_LANDED then
            m.actionArg = 1
        end
    else
        stop_and_set_height_to_floor(m)
    end
    if st.shockTimer >= TOON_SHOCK_FRAMES and (inWater or m.actionArg ~= 0) then
        m.flags = (m.flags or 0) & ~MARIO_METAL_SHOCK
        m.invincTimer = 30
        st.shockTimer = 0
        m.actionTimer = 0
        local lowHealth = (m.health or 0x800) < 0x100
        if inWater then
            set_mario_action(m, lowHealth and ACT_WATER_DEATH or ACT_WATER_IDLE, 0)
        else
            set_mario_action(m, lowHealth and ACT_ELECTROCUTION or ACT_IDLE, 0)
        end
    end
    return 0
end

-- Responsive Toon punch: uses vanilla ACT_PUNCHING / ACT_MOVE_PUNCHING so engine
-- interactions (attack flags, object hits, grabbable pickup) work, but drives the
-- animation/timing ourselves with a fast Toontown gesture instead of the long
-- 64-frame right-hand-start clip.
local function toon_punch_action(m)
    local st = toon_get_state(m)
    toon_check_external_transition(m, st)
    if st.jumpDelay > 0 then st.jumpDelay = st.jumpDelay - 1 end
    if st.landTimer > 0 then st.landTimer = st.landTimer - 1 end

    local locked = toon_input_locked(m)
    toon_update_toggles(m, st, locked)
    local frame = (st.punchFrame or 0) + 1
    st.punchFrame = frame
    local flags = m.flags or 0

    if locked or frame > TOON_PUNCH_FRAMES then
        st.punchFrame = 0
        m.flags = flags & ~MARIO_PUNCHING
        st.animClip = nil
        st.animFrame = 0.0
        toon_apply_horizontal(m, 0.0, m.faceAngle.y, false, false)
        m.vel.y = 0.0
        set_mario_action(m, ACT_IDLE, 0)
        return 0
    end

    -- Keep actionArg < 2 and the attack window active for engine interactions.
    m.actionArg = 0
    toon_apply_horizontal(m, 0.0, m.faceAngle.y, false, false)
    m.vel.y = 0.0
    toon_set_anim(m, "right-hand-start", TOON_PUNCH_ANIM_RATE)
    if frame == 1 then
        play_character_sound(m, CHAR_SOUND_PUNCH_YAH)
    end

    -- Grabbing: vanilla interactions mark grabbable objects in front of us; pick
    -- them up immediately and enter vanilla holding (walk/jump/throw work).
    if mario_check_object_grab(m) ~= 0 then
        mario_grab_used_object(m)
        st.punchFrame = 0
        m.flags = flags & ~MARIO_PUNCHING
        if m.heldObj ~= nil then
            if m.marioBodyState then
                if m.usedObj and m.usedObj.oInteractionSubtype and (m.usedObj.oInteractionSubtype & 0x4) ~= 0 then
                    m.marioBodyState.grabPos = GRAB_POS_HEAVY_OBJ or 2
                else
                    m.marioBodyState.grabPos = GRAB_POS_LIGHT_OBJ or 1
                end
            end
            st.animClip = nil
            st.animFrame = 0.0
            set_mario_action(m, ACT_HOLD_IDLE, 0)
        end
        return 0
    end

    if frame >= 1 and frame <= TOON_PUNCH_ACTIVE_END then
        m.flags = flags | MARIO_PUNCHING
    else
        m.flags = flags & ~MARIO_PUNCHING
    end

    local step = perform_ground_step(m)
    if step == GROUND_STEP_LEFT_GROUND then
        st.punchFrame = 0
        m.flags = flags & ~MARIO_PUNCHING
        st.airKind = 0
        st.airActive = true
        st.vyRaw = 0.0
        st.lastVelY = 0.0
        set_mario_action(m, ACT_FREEFALL, 0)
    end
    return 0
end

-- Slope slide: uses SM64's slide physics (update_sliding) while crouched,
-- entered from the ground action by pressing Z on a steep-enough slope. Keeps
-- Toontown's looping clip/animation control and returns straight to the normal
-- ground action when stopped (or jumps out with A).
local TOON_GROUND_STEP_HIT_WALL = GROUND_STEP_HIT_WALL or 2
local TOON_SLIDE_STOP_SPEED = 4.0
local function toon_slide_action(m)
    local st = toon_get_state(m)
    toon_check_external_transition(m, st)
    st.airJumpsUsed = 0
    if st.jumpDelay > 0 then st.jumpDelay = st.jumpDelay - 1 end
    if st.landTimer > 0 then st.landTimer = st.landTimer - 1 end

    local locked = toon_input_locked(m)
    toon_update_toggles(m, st, locked)

    local function exit_slide()
        m.forwardVel = 0.0
        m.slideVelX, m.slideVelZ = 0.0, 0.0
        m.vel.x, m.vel.y, m.vel.z = 0.0, 0.0, 0.0
        local mag = toon_read_input(m)
        set_mario_action(m, (mag > 0.0) and ACT_WALKING or ACT_IDLE, 0)
        return 0
    end

    local function jump_from_slide()
        local speed = math.sqrt((m.vel.x or 0.0) * (m.vel.x or 0.0) + (m.vel.z or 0.0) * (m.vel.z or 0.0))
        local jumpUnitsFrame
        if toon_use_mario_jump() then
            jumpUnitsFrame = TOON_MARIO_JUMP_BASE + speed * TOON_MARIO_JUMP_FWD_MULT
        else
            jumpUnitsFrame = TOON_JUMP_SPEED_RAW * TOON_RAW_PER_FRAME
        end
        st.airKind = 2
        st.airActive = false -- air action adopts m.vel.y as the launch speed
        st.airJumpsUsed = 0
        st.landTimer = 0
        st.landClip = nil
        st.pieThrowActive = false
        st.pieThrowReleased = false
        m.vel.y = jumpUnitsFrame
        set_mario_action(m, ACT_JUMP, 0)
        play_character_sound(m, CHAR_SOUND_YAH_WAH_HOO)
        return 0
    end

    if locked then return exit_slide() end
    local input = m.input or 0
    if (input & INPUT_A_PRESSED) ~= 0 then return jump_from_slide() end

    local stopped = false
    if type(update_sliding) == "function" then
        stopped = update_sliding(m, TOON_SLIDE_STOP_SPEED) ~= 0
    end
    local sx = m.slideVelX or 0.0
    local sz = m.slideVelZ or 0.0
    local speed = math.sqrt(sx * sx + sz * sz)
    if stopped or (not toon_floor_allows_z_slide(m) and speed < TOON_SLIDE_STOP_SPEED) then
        return exit_slide()
    end

    if type(align_with_floor) == "function" then align_with_floor(m) end
    local step = perform_ground_step(m)
    if step == GROUND_STEP_LEFT_GROUND then
        st.airKind = 0
        st.airActive = true
        st.airJumpsUsed = 0
        st.pieThrowActive = false
        st.pieThrowReleased = false
        st.vyRaw = 0.0
        st.lastVelY = 0.0
        m.vel.y = 0.0
        set_mario_action(m, ACT_FREEFALL, 0)
        return 0
    end
    if step == TOON_GROUND_STEP_HIT_WALL then
        return exit_slide()
    end

    if type(play_sound) == "function" and SOUND_MOVING_TERRAIN_SLIDE ~= nil then
        play_sound(SOUND_MOVING_TERRAIN_SLIDE + (m.terrainSoundAddend or 0),
            { x = m.pos.x, y = m.pos.y, z = m.pos.z })
    end
    toon_set_anim(m, "duck", 1.0)
    st.lastVelY = 0.0
    return 0
end

-- ACTION_HOOK_CONTINUE_EXECUTION = -1 lets vanilla actions run for non-Toon players.
local function toon_hook_ground(m)
    if not toon_is_active_player(m) then return -1 end
    return toon_ground_action(m)
end

local function toon_hook_air(m)
    if not toon_is_active_player(m) then return -1 end
    return toon_air_action(m)
end

local function toon_hook_punch(m)
    if not toon_is_active_player(m) then return -1 end
    return toon_punch_action(m)
end

local function toon_hook_slide(m)
    if not toon_is_active_player(m) then return -1 end
    return toon_slide_action(m)
end

local function toon_hook_shock(m)
    -- Recover shock even if the custom moveset toggle is off; otherwise the
    -- Toon's non-looping Character Select shock animation would freeze vanilla.
    if not toon_is_toon_character(m) then return -1 end
    return toon_shock_action(m, false)
end

local function toon_hook_water_shock(m)
    if not toon_is_toon_character(m) then return -1 end
    return toon_shock_action(m, true)
end

-- Vertical motion is integrated in toon_air_action with Toontown's lifter math,
-- so engine gravity is suppressed for active Toon air actions.
local function toon_hook_gravity(m)
    if not toon_is_active_player(m) then return -1 end
    return 0
end

-- Vanilla SM64 actions (moveset toggle off, and held-object actions such as
-- ACT_HOLD_WALKING which stay vanilla even with the moveset on) still get their
-- rendered clips replaced by Character Select with our converted Toontown
-- walking/running clips. Vanilla uses large animation accelerations for these
-- actions (e.g. forwardVel / 4), which makes our short Toontown clips spin far
-- too fast. Rescale animAccel to the same speed-based playback rates the custom
-- Toontown moveset uses (walk: rawSpeed / 10, run: rawSpeed / 20).
local TOON_ANIM_ACCEL_ONE = 0x10000
local TOON_VANILLA_WALK_ANIMS = {}
local TOON_VANILLA_RUN_ANIMS = {}
local function toon_mark_vanilla_loco_anim(set, animId)
    if animId ~= nil then set[animId] = true end
end
toon_mark_vanilla_loco_anim(TOON_VANILLA_WALK_ANIMS, CHAR_ANIM_WALKING)
toon_mark_vanilla_loco_anim(TOON_VANILLA_WALK_ANIMS, CHAR_ANIM_TIPTOE)
toon_mark_vanilla_loco_anim(TOON_VANILLA_WALK_ANIMS, CHAR_ANIM_START_TIPTOE)
toon_mark_vanilla_loco_anim(TOON_VANILLA_WALK_ANIMS, CHAR_ANIM_WALK_WITH_LIGHT_OBJ)
toon_mark_vanilla_loco_anim(TOON_VANILLA_WALK_ANIMS, CHAR_ANIM_SLOW_WALK_WITH_LIGHT_OBJ)
toon_mark_vanilla_loco_anim(TOON_VANILLA_WALK_ANIMS, CHAR_ANIM_WALK_WITH_HEAVY_OBJ)
toon_mark_vanilla_loco_anim(TOON_VANILLA_RUN_ANIMS, CHAR_ANIM_RUNNING)
toon_mark_vanilla_loco_anim(TOON_VANILLA_RUN_ANIMS, CHAR_ANIM_RUNNING_UNUSED)
toon_mark_vanilla_loco_anim(TOON_VANILLA_RUN_ANIMS, CHAR_ANIM_RUN_WITH_LIGHT_OBJ)

local function toon_fix_vanilla_locomotion_anim_speed(m)
    local gfx = m.marioObj and m.marioObj.header and m.marioObj.header.gfx
    local animInfo = gfx and gfx.animInfo
    if not animInfo then return end
    local animId = animInfo.animID
    if animId == nil then return end
    local isRun = TOON_VANILLA_RUN_ANIMS[animId] == true
    local isWalk = TOON_VANILLA_WALK_ANIMS[animId] == true
    if not isRun and not isWalk then return end

    local speedUnits = m.forwardVel or 0.0
    if speedUnits < 0.0 then speedUnits = -speedUnits end
    local intended = m.intendedMag or 0.0
    if intended > speedUnits then speedUnits = intended end
    local speedRaw = speedUnits / TOON_RAW_PER_FRAME
    local rate
    if isRun then
        rate = speedRaw / TOON_FORWARD_SPEED_RAW
    else
        rate = speedRaw / 10.0
    end
    if rate < 0.0625 then rate = 0.0625 end
    animInfo.animAccel = math.floor(rate * TOON_ANIM_ACCEL_ONE + 0.5)
end

-- Per-frame post-action hook: keep Uber Mode health capped (including after
-- respawns/healing), and handle swim animation model orientation.
local function toon_on_mario_update(m)
    if m == nil then return end
    if TOON_SETTINGS ~= nil and TOON_SETTINGS.uberMode and toon_is_toon_character(m) then
        local localIndex = 0
        local list = _G.gMarioStates
        if type(list) == "table" and list[0] ~= nil and list[0].playerIndex ~= nil then
            localIndex = list[0].playerIndex
        end
        if (m.playerIndex or 0) == localIndex and m.health ~= nil then
            local cap = toon_health_cap()
            if m.health > cap then m.health = cap end
        end
    end

    if not toon_is_toon_character(m) then return end
    -- Normalize vanilla walk/run/hold-object clips in all modes. Active Toon
    -- custom actions set animID = -1, so this only affects vanilla actions
    -- (including holding an object, which is not hooked by the custom moveset).
    toon_fix_vanilla_locomotion_anim_speed(m)
    local st = toon_get_state(m)
    local gfx = m.marioObj and m.marioObj.header and m.marioObj.header.gfx
    local swimInfo = toon_anim_info_for_model(m, "swim")
    local action = m.action or 0
    local playSwim = TOON_SWIM_ACTIONS[action] == true
        or (action == ACT_FLYING and (m.actionArg or 0) == 0) -- Wing Cap flight entered from a cannon shot
    if playSwim and swimInfo ~= nil then
        -- Underwater / cannon flight: loop the converted Toontown swim clip
        -- and tilt the rendered toon like Toon.enterSwim(). Keep the swim
        -- animation running while stationary in water (including the engine's
        -- water-action-end transition into idle).
        toon_set_anim(m, "swim", 1.0)
        if gfx and gfx.animInfo then
            local swimAnimID = TOON_SWIM_END_ANIM_ID[action]
            if action == ACT_HOLD_WATER_ACTION_END then
                swimAnimID = ((m.actionArg or 0) == 0)
                    and CHAR_ANIM_WATER_ACTION_END_WITH_OBJ
                    or CHAR_ANIM_STOP_GRAB_OBJ_WATER
            end
            if swimAnimID ~= nil then
                gfx.animInfo.animID = swimAnimID
            end
        end
        if gfx and gfx.angle then
            gfx.angle.x = TOON_SWIM_PITCH_ANGLE
            gfx.angle.y = (m.faceAngle and m.faceAngle.y) or gfx.angle.y
            gfx.angle.z = 0
        end
        st.swimTilted = true
    elseif st.swimTilted then
        -- Swim animation ended: remove only our pitch if the action did not
        -- already overwrite the rendered angle.
        st.swimTilted = false
        if gfx and gfx.angle and gfx.angle.x == TOON_SWIM_PITCH_ANGLE then
            gfx.angle.x = 0
        end
    end
end

if hook_event ~= nil and HOOK_MARIO_UPDATE ~= nil then
    hook_event(HOOK_MARIO_UPDATE, toon_on_mario_update)
end

hook_mario_action(ACT_IDLE, { every_frame = toon_hook_ground })
hook_mario_action(ACT_WALKING, { every_frame = toon_hook_ground })
hook_mario_action(ACT_JUMP, { every_frame = toon_hook_air, gravity = toon_hook_gravity })
hook_mario_action(ACT_FREEFALL, { every_frame = toon_hook_air, gravity = toon_hook_gravity })
hook_mario_action(ACT_PUNCHING, { every_frame = toon_hook_punch })
hook_mario_action(ACT_MOVE_PUNCHING, { every_frame = toon_hook_punch })
if ACT_CROUCH_SLIDE ~= nil then
    hook_mario_action(ACT_CROUCH_SLIDE, { every_frame = toon_hook_slide })
end
if ACT_SHOCKED ~= nil then
    hook_mario_action(ACT_SHOCKED, { every_frame = toon_hook_shock })
end
if ACT_WATER_SHOCKED ~= nil then
    hook_mario_action(ACT_WATER_SHOCKED, { every_frame = toon_hook_water_shock })
end

--- Character Select animation table (all clips are converted Toontown BAM animations from toon_anims.lua) ---
function TOON_BUILD_ANIM_TABLE(rig_key)
    local animTable = {}
    local infoTable = toon_anim_table_for_rig(rig_key)
    local function mapAnim(charAnimID, clip)
        if charAnimID == nil then return end
        local info = infoTable and infoTable[clip]
        if info then
            animTable[charAnimID] = info.name
        end
    end

    mapAnim(_G.charSelect.CS_ANIM_MENU, "neutral")

    -- 0..3
    mapAnim(CHAR_ANIM_SLOW_LEDGE_GRAB, "jump-zstart")
    mapAnim(CHAR_ANIM_FALL_OVER_BACKWARDS, "conked")
    mapAnim(CHAR_ANIM_BACKWARD_AIR_KB, "conked")
    mapAnim(CHAR_ANIM_DYING_ON_BACK, "conked")

    -- 4..7
    mapAnim(CHAR_ANIM_BACKFLIP, "jump-back-right")
    mapAnim(CHAR_ANIM_CLIMB_UP_POLE, "run")
    mapAnim(CHAR_ANIM_GRAB_POLE_SHORT, "right-hand")
    mapAnim(CHAR_ANIM_GRAB_POLE_SWING_PART1, "right-hand")

    -- 8..11
    mapAnim(CHAR_ANIM_GRAB_POLE_SWING_PART2, "right-hand")
    mapAnim(CHAR_ANIM_HANDSTAND_IDLE, "neutral")
    mapAnim(CHAR_ANIM_HANDSTAND_JUMP, "jump-zhang")
    mapAnim(CHAR_ANIM_START_HANDSTAND, "jump-back-right")

    -- 12..15
    mapAnim(CHAR_ANIM_RETURN_FROM_HANDSTAND, "neutral")
    mapAnim(CHAR_ANIM_IDLE_ON_POLE, "neutral")
    mapAnim(CHAR_ANIM_A_POSE, "neutral")
    mapAnim(CHAR_ANIM_SKID_ON_GROUND, "sidestep-left")

    -- 16..19
    mapAnim(CHAR_ANIM_STOP_SKID, "sidestep-left")
    mapAnim(CHAR_ANIM_CROUCH_FROM_FAST_LONGJUMP, "duck")
    mapAnim(CHAR_ANIM_CROUCH_FROM_SLOW_LONGJUMP, "duck")
    mapAnim(CHAR_ANIM_FAST_LONGJUMP, "leap_zhanglong")

    -- 20..23
    mapAnim(CHAR_ANIM_SLOW_LONGJUMP, "leap_zhang")
    mapAnim(CHAR_ANIM_AIRBORNE_ON_STOMACH, "leap_z")
    mapAnim(CHAR_ANIM_WALK_WITH_LIGHT_OBJ, "walk")
    mapAnim(CHAR_ANIM_RUN_WITH_LIGHT_OBJ, "run")

    -- 24..27
    mapAnim(CHAR_ANIM_SLOW_WALK_WITH_LIGHT_OBJ, "walk")
    mapAnim(CHAR_ANIM_SHIVERING_WARMING_HAND, "cringe")
    mapAnim(CHAR_ANIM_SHIVERING_RETURN_TO_IDLE, "cringe")
    mapAnim(CHAR_ANIM_SHIVERING, "cringe")

    -- 28..31
    mapAnim(CHAR_ANIM_CLIMB_DOWN_LEDGE, "duck")
    mapAnim(CHAR_ANIM_CREDITS_WAVING, "wave")
    mapAnim(CHAR_ANIM_CREDITS_LOOK_UP, "neutral")
    mapAnim(CHAR_ANIM_CREDITS_RETURN_FROM_LOOK_UP, "neutral")

    -- 32..35
    mapAnim(CHAR_ANIM_CREDITS_RAISE_HAND, "right-point")
    mapAnim(CHAR_ANIM_CREDITS_LOWER_HAND, "neutral")
    mapAnim(CHAR_ANIM_CREDITS_TAKE_OFF_CAP, "right-hand-start")
    mapAnim(CHAR_ANIM_CREDITS_START_WALK_LOOK_UP, "walk")

    -- 36..39
    mapAnim(CHAR_ANIM_CREDITS_LOOK_BACK_THEN_RUN, "run")
    mapAnim(CHAR_ANIM_FINAL_BOWSER_RAISE_HAND_SPIN, "victory-dance")
    mapAnim(CHAR_ANIM_FINAL_BOWSER_WING_CAP_TAKE_OFF, "leap_zhanglong")
    mapAnim(CHAR_ANIM_CREDITS_PEACE_SIGN, "give-props")

    -- 40..43
    mapAnim(CHAR_ANIM_STAND_UP_FROM_LAVA_BOOST, "neutral")
    mapAnim(CHAR_ANIM_FIRE_LAVA_BURN, "angry")
    mapAnim(CHAR_ANIM_WING_CAP_FLY, "leap_zhanglong")
    mapAnim(CHAR_ANIM_HANG_ON_OWL, "right-hand")

    -- 44..47
    mapAnim(CHAR_ANIM_LAND_ON_STOMACH, "conked")
    mapAnim(CHAR_ANIM_AIR_FORWARD_KB, "cringe")
    mapAnim(CHAR_ANIM_DYING_ON_STOMACH, "conked")
    mapAnim(CHAR_ANIM_SUFFOCATING, "cringe")

    -- 48..51
    mapAnim(CHAR_ANIM_COUGHING, "cringe")
    mapAnim(CHAR_ANIM_THROW_CATCH_KEY, "leap_zstart")
    mapAnim(CHAR_ANIM_DYING_FALL_OVER, "conked")
    mapAnim(CHAR_ANIM_IDLE_ON_LEDGE, "neutral")

    -- 52..55
    mapAnim(CHAR_ANIM_FAST_LEDGE_GRAB, "jump-zstart")
    mapAnim(CHAR_ANIM_HANG_ON_CEILING, "duck")
    mapAnim(CHAR_ANIM_PUT_CAP_ON, "right-hand-start")
    mapAnim(CHAR_ANIM_TAKE_CAP_OFF_THEN_ON, "right-hand")

    -- 56..59
    mapAnim(CHAR_ANIM_QUICKLY_PUT_CAP_ON, "right-hand")
    mapAnim(CHAR_ANIM_HEAD_STUCK_IN_GROUND, "conked")
    mapAnim(CHAR_ANIM_GROUND_POUND_LANDING, "duck")
    mapAnim(CHAR_ANIM_TRIPLE_JUMP_GROUND_POUND, "jump-zstart")

    -- 60..63
    mapAnim(CHAR_ANIM_START_GROUND_POUND, "duck")
    mapAnim(CHAR_ANIM_GROUND_POUND, "duck")
    mapAnim(CHAR_ANIM_BOTTOM_STUCK_IN_GROUND, "conked")
    mapAnim(CHAR_ANIM_IDLE_WITH_LIGHT_OBJ, "neutral")

    -- 64..67
    mapAnim(CHAR_ANIM_JUMP_LAND_WITH_LIGHT_OBJ, "leap_zstart")
    mapAnim(CHAR_ANIM_JUMP_WITH_LIGHT_OBJ, "jump-zhang")
    mapAnim(CHAR_ANIM_FALL_LAND_WITH_LIGHT_OBJ, "leap_zstart")
    mapAnim(CHAR_ANIM_FALL_WITH_LIGHT_OBJ, "jump-zhang")

    -- 68..71
    mapAnim(CHAR_ANIM_FALL_FROM_SLIDING_WITH_LIGHT_OBJ, "jump-zhang")
    mapAnim(CHAR_ANIM_SLIDING_ON_BOTTOM_WITH_LIGHT_OBJ, "sidestep-left")
    mapAnim(CHAR_ANIM_STAND_UP_FROM_SLIDING_WITH_LIGHT_OBJ, "neutral")
    mapAnim(CHAR_ANIM_RIDING_SHELL, "duck")

    -- 72..75
    mapAnim(CHAR_ANIM_WALKING, "walk")
    mapAnim(CHAR_ANIM_FORWARD_FLIP, "leap_zhanglong")
    mapAnim(CHAR_ANIM_JUMP_RIDING_SHELL, "jump-zhang")
    mapAnim(CHAR_ANIM_LAND_FROM_DOUBLE_JUMP, "jump-zend")

    -- 76..79
    mapAnim(CHAR_ANIM_DOUBLE_JUMP_FALL, "jump-zhang")
    mapAnim(CHAR_ANIM_SINGLE_JUMP, "jump-zhang")
    mapAnim(CHAR_ANIM_LAND_FROM_SINGLE_JUMP, "jump-zend")
    mapAnim(CHAR_ANIM_AIR_KICK, "jump-back-right")

    -- 80..83
    mapAnim(CHAR_ANIM_DOUBLE_JUMP_RISE, "jump-zhang")
    mapAnim(CHAR_ANIM_START_FORWARD_SPINNING, "leap_zhanglong")
    mapAnim(CHAR_ANIM_THROW_LIGHT_OBJECT, "leap_zstart")
    mapAnim(CHAR_ANIM_FALL_FROM_SLIDE_KICK, "jump-zhang")

    -- 84..87
    mapAnim(CHAR_ANIM_BEND_KNESS_RIDING_SHELL, "duck")
    mapAnim(CHAR_ANIM_LEGS_STUCK_IN_GROUND, "conked")
    mapAnim(CHAR_ANIM_GENERAL_FALL, "jump-zhang")
    mapAnim(CHAR_ANIM_GENERAL_LAND, "jump-zend")

    -- 88..91
    mapAnim(CHAR_ANIM_BEING_GRABBED, "cringe")
    mapAnim(CHAR_ANIM_GRAB_HEAVY_OBJECT, "leap_zstart")
    mapAnim(CHAR_ANIM_SLOW_LAND_FROM_DIVE, "jump-zend")
    mapAnim(CHAR_ANIM_FLY_FROM_CANNON, "leap_zhanglong")

    -- 92..95
    mapAnim(CHAR_ANIM_MOVE_ON_WIRE_NET_RIGHT, "sidestep-left")
    mapAnim(CHAR_ANIM_MOVE_ON_WIRE_NET_LEFT, "sidestep-left")
    mapAnim(CHAR_ANIM_MISSING_CAP, "neutral")
    mapAnim(CHAR_ANIM_PULL_DOOR_WALK_IN, "walk")

    -- 96..99
    mapAnim(CHAR_ANIM_PUSH_DOOR_WALK_IN, "walk")
    mapAnim(CHAR_ANIM_UNLOCK_DOOR, "press-button")
    mapAnim(CHAR_ANIM_START_REACH_POCKET, "leap_zstart")
    mapAnim(CHAR_ANIM_REACH_POCKET, "leap_zstart")

    -- 100..103
    mapAnim(CHAR_ANIM_STOP_REACH_POCKET, "neutral")
    mapAnim(CHAR_ANIM_GROUND_THROW, "leap_zstart")
    mapAnim(CHAR_ANIM_GROUND_KICK, "leap_zstart")
    mapAnim(CHAR_ANIM_FIRST_PUNCH, "right-hand-start")

    -- 104..107
    mapAnim(CHAR_ANIM_SECOND_PUNCH, "right-hand")
    mapAnim(CHAR_ANIM_FIRST_PUNCH_FAST, "right-hand-start")
    mapAnim(CHAR_ANIM_SECOND_PUNCH_FAST, "right-hand")
    mapAnim(CHAR_ANIM_PICK_UP_LIGHT_OBJ, "leap_zstart")

    -- 108..111
    mapAnim(CHAR_ANIM_PUSHING, "press-button")
    mapAnim(CHAR_ANIM_START_RIDING_SHELL, "duck")
    mapAnim(CHAR_ANIM_PLACE_LIGHT_OBJ, "leap_zstart")
    mapAnim(CHAR_ANIM_FORWARD_SPINNING, "leap_zhanglong")

    -- 112..115
    mapAnim(CHAR_ANIM_BACKWARD_SPINNING, "leap_zhanglong")
    mapAnim(CHAR_ANIM_BREAKDANCE, "victory-dance")
    mapAnim(CHAR_ANIM_RUNNING, "run")
    mapAnim(CHAR_ANIM_RUNNING_UNUSED, "run")

    -- 116..119
    mapAnim(CHAR_ANIM_SOFT_BACK_KB, "conked")
    mapAnim(CHAR_ANIM_SOFT_FRONT_KB, "cringe")
    mapAnim(CHAR_ANIM_DYING_IN_QUICKSAND, "conked")
    mapAnim(CHAR_ANIM_IDLE_IN_QUICKSAND, "conked")

    -- 120..123
    mapAnim(CHAR_ANIM_MOVE_IN_QUICKSAND, "cringe")
    mapAnim(CHAR_ANIM_ELECTROCUTION, "conked")
    mapAnim(CHAR_ANIM_SHOCKED, "cringe")
    mapAnim(CHAR_ANIM_BACKWARD_KB, "conked")

    -- 124..127
    mapAnim(CHAR_ANIM_FORWARD_KB, "cringe")
    mapAnim(CHAR_ANIM_IDLE_HEAVY_OBJ, "neutral")
    mapAnim(CHAR_ANIM_STAND_AGAINST_WALL, "neutral")
    mapAnim(CHAR_ANIM_SIDESTEP_LEFT, "sidestep-left")

    -- 128..131
    mapAnim(CHAR_ANIM_SIDESTEP_RIGHT, "jump-back-right")
    mapAnim(CHAR_ANIM_START_SLEEP_IDLE, "neutral")
    mapAnim(CHAR_ANIM_START_SLEEP_SCRATCH, "neutral")
    mapAnim(CHAR_ANIM_START_SLEEP_YAWN, "neutral")

    -- 132..135
    mapAnim(CHAR_ANIM_START_SLEEP_SITTING, "conked")
    mapAnim(CHAR_ANIM_SLEEP_IDLE, "neutral")
    mapAnim(CHAR_ANIM_SLEEP_START_LYING, "conked")
    mapAnim(CHAR_ANIM_SLEEP_LYING, "conked")

    -- 136..139
    mapAnim(CHAR_ANIM_DIVE, "leap_z")
    mapAnim(CHAR_ANIM_SLIDE_DIVE, "leap_z")
    mapAnim(CHAR_ANIM_GROUND_BONK, "conked")
    mapAnim(CHAR_ANIM_STOP_SLIDE_LIGHT_OBJ, "duck")

    -- 140..143
    mapAnim(CHAR_ANIM_SLIDE_KICK, "sidestep-left")
    mapAnim(CHAR_ANIM_CROUCH_FROM_SLIDE_KICK, "duck")
    mapAnim(CHAR_ANIM_SLIDE_MOTIONLESS, "sidestep-left")
    mapAnim(CHAR_ANIM_STOP_SLIDE, "duck")

    -- 144..147
    mapAnim(CHAR_ANIM_FALL_FROM_SLIDE, "jump-zhang")
    mapAnim(CHAR_ANIM_SLIDE, "sidestep-left")
    mapAnim(CHAR_ANIM_TIPTOE, "walk")
    mapAnim(CHAR_ANIM_TWIRL_LAND, "jump-zend")

    -- 148..151
    mapAnim(CHAR_ANIM_TWIRL, "leap_zhanglong")
    mapAnim(CHAR_ANIM_START_TWIRL, "leap_zhang")
    mapAnim(CHAR_ANIM_STOP_CROUCHING, "duck")
    mapAnim(CHAR_ANIM_START_CROUCHING, "duck")

    -- 152..155
    mapAnim(CHAR_ANIM_CROUCHING, "duck")
    mapAnim(CHAR_ANIM_CRAWLING, "duck")
    mapAnim(CHAR_ANIM_STOP_CRAWLING, "duck")
    mapAnim(CHAR_ANIM_START_CRAWLING, "duck")

    -- 156..159
    mapAnim(CHAR_ANIM_SUMMON_STAR, "give-props")
    mapAnim(CHAR_ANIM_RETURN_STAR_APPROACH_DOOR, "walk")
    mapAnim(CHAR_ANIM_BACKWARDS_WATER_KB, "cringe")
    mapAnim(CHAR_ANIM_SWIM_WITH_OBJ_PART1, "swim")

    -- 160..163
    mapAnim(CHAR_ANIM_SWIM_WITH_OBJ_PART2, "swim")
    mapAnim(CHAR_ANIM_FLUTTERKICK_WITH_OBJ, "swim")
    mapAnim(CHAR_ANIM_WATER_ACTION_END_WITH_OBJ, "swim")
    mapAnim(CHAR_ANIM_STOP_GRAB_OBJ_WATER, "swim")

    -- 164..167
    mapAnim(CHAR_ANIM_WATER_IDLE_WITH_OBJ, "swim")
    mapAnim(CHAR_ANIM_DROWNING_PART1, "conked")
    mapAnim(CHAR_ANIM_DROWNING_PART2, "conked")
    mapAnim(CHAR_ANIM_WATER_DYING, "conked")

    -- 168..171
    mapAnim(CHAR_ANIM_WATER_FORWARD_KB, "cringe")
    mapAnim(CHAR_ANIM_FALL_FROM_WATER, "jump-zhang")
    mapAnim(CHAR_ANIM_SWIM_PART1, "swim")
    mapAnim(CHAR_ANIM_SWIM_PART2, "swim")

    -- 172..175
    mapAnim(CHAR_ANIM_FLUTTERKICK, "swim")
    mapAnim(CHAR_ANIM_WATER_ACTION_END, "swim")
    -- Underwater punch/grab states wait on is_anim_at_end(); use short
    -- non-looping clips so the grab action cannot loop forever underwater.
    mapAnim(CHAR_ANIM_WATER_PICK_UP_OBJ, "leap_zstart")
    mapAnim(CHAR_ANIM_WATER_GRAB_OBJ_PART2, "leap_zstart")

    -- 176..179
    mapAnim(CHAR_ANIM_WATER_GRAB_OBJ_PART1, "leap_zstart")
    mapAnim(CHAR_ANIM_WATER_THROW_OBJ, "leap_zstart")
    mapAnim(CHAR_ANIM_WATER_IDLE, "swim")
    mapAnim(CHAR_ANIM_WATER_STAR_DANCE, "victory-dance")

    -- 180..183
    mapAnim(CHAR_ANIM_RETURN_FROM_WATER_STAR_DANCE, "victory-dance")
    mapAnim(CHAR_ANIM_GRAB_BOWSER, "right-hand-start")
    mapAnim(CHAR_ANIM_SWINGING_BOWSER, "pie-throw")
    mapAnim(CHAR_ANIM_RELEASE_BOWSER, "right-hand")

    -- 184..187
    mapAnim(CHAR_ANIM_HOLDING_BOWSER, "right-hand")
    mapAnim(CHAR_ANIM_HEAVY_THROW, "leap_zstart")
    mapAnim(CHAR_ANIM_WALK_PANTING, "walk")
    mapAnim(CHAR_ANIM_WALK_WITH_HEAVY_OBJ, "walk")

    -- 188..191
    mapAnim(CHAR_ANIM_TURNING_PART1, "walk")
    mapAnim(CHAR_ANIM_TURNING_PART2, "walk")
    mapAnim(CHAR_ANIM_SLIDEFLIP_LAND, "jump-zend")
    mapAnim(CHAR_ANIM_SLIDEFLIP, "jump-back-right")

    -- 192..195
    mapAnim(CHAR_ANIM_TRIPLE_JUMP_LAND, "jump-zend")
    mapAnim(CHAR_ANIM_TRIPLE_JUMP, "leap_zhang")
    mapAnim(CHAR_ANIM_FIRST_PERSON, "neutral")
    mapAnim(CHAR_ANIM_IDLE_HEAD_LEFT, "neutral")

    -- 196..199
    mapAnim(CHAR_ANIM_IDLE_HEAD_RIGHT, "neutral")
    mapAnim(CHAR_ANIM_IDLE_HEAD_CENTER, "neutral")
    mapAnim(CHAR_ANIM_HANDSTAND_LEFT, "neutral")
    mapAnim(CHAR_ANIM_HANDSTAND_RIGHT, "neutral")

    -- 200..203
    mapAnim(CHAR_ANIM_WAKE_FROM_SLEEP, "neutral")
    mapAnim(CHAR_ANIM_WAKE_FROM_LYING, "neutral")
    mapAnim(CHAR_ANIM_START_TIPTOE, "walk")
    mapAnim(CHAR_ANIM_SLIDEJUMP, "leap_zhang")

    -- 204..207
    mapAnim(CHAR_ANIM_START_WALLKICK, "jump-back-right")
    mapAnim(CHAR_ANIM_STAR_DANCE, "victory-dance")
    mapAnim(CHAR_ANIM_RETURN_FROM_STAR_DANCE, "victory-dance")
    mapAnim(CHAR_ANIM_FORWARD_SPINNING_FLIP, "leap_zhanglong")

    -- 208..208
    mapAnim(CHAR_ANIM_TRIPLE_JUMP_FLY, "leap_zhang")

    -- Safe fallback for any remaining CharacterAnimID: show the Toon's neutral pose.
    setmetatable(animTable, {
        __index = function(_, key)
            if type(key) == "number" and key >= 0 and key < CHAR_ANIM_MAX then
                local info = infoTable and infoTable["neutral"]
                return info and info.name or nil
            end
            return nil
        end,
    })
    return animTable
end
