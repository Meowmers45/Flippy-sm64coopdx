-- Runtime smooth skinning for the Toon models.
-- Every Toon model (dog plus the NPC species) shares the same 43-joint rig from
-- toon_anims.lua. Each joint has a GEO_ASM_EXT callback (toon_capture_N) that
-- records its current model matrix. After the skeleton is traversed,
-- toon_skin_update blends the rest vertices with those matrices and writes
-- per-object Vtx buffers referenced by a per-object copy of the body display
-- list, so multiple Toon players can each animate independently.
--
-- Engine note: all mod .lua files share one Lua state and bin callbacks resolve
-- as globals, so every species gets its own suffixed callback names
-- (toon_capture_N_<key>, toon_skin_update_<key>) and its own skin state.
-- The dog keeps the unsuffixed names (key = nil).

local JOINT_COUNT = 43

-- Skin data per species: dog -> TOON_SKIN_* globals, others -> TOON_SKIN_DATA[key].
local function skin_data_for(key)
    if key == nil then
        return {
            verts = TOON_SKIN_VERTS,
            records = TOON_SKIN_VTX_RECORDS,
            dl_name = TOON_SKIN_DL_NAME,
            dl_cmds = TOON_SKIN_DL_VTX_CMDS,
        }
    end
    local d = TOON_SKIN_DATA and TOON_SKIN_DATA[key]
    if not d then return nil end
    return {
        verts = d.verts,
        records = d.vtx_records,
        dl_name = d.dl_name,
        dl_cmds = d.dl_vtx_cmds,
    }
end

local function make_skin(key)
    -- Resolve data lazily: the engine loads files alphabetically, so
    -- toon_skin.lua runs before toon_skin_data.lua. Callbacks still need to
    -- exist immediately, but skin data is only read once gameplay runs.
    local data = nil
    local function get_data()
        if data == nil then data = skin_data_for(key) end
        return data
    end

    local CAP = {}
    for i = 1, JOINT_COUNT do CAP[i] = {} end
    local W = {}
    for i = 1, JOINT_COUNT do W[i] = {} end
    local QX, QY, QZ = {}, {}, {}
    local UPDATE_RECORDS = nil
    local OBJ_DATA = {}
    local OBJ_ID_BY_KEY = {}
    local OBJ_NEXT_ID = 0

    local function capture_bone(i, idx)
        local m = gMatStack[idx]
        if not m then return end
        local c = CAP[i]
        c[1]=m.m00 c[2]=m.m01 c[3]=m.m02
        c[4]=m.m10 c[5]=m.m11 c[6]=m.m12
        c[7]=m.m20 c[8]=m.m21 c[9]=m.m22
        c[10]=m.m30 c[11]=m.m31 c[12]=m.m32
    end

    local function build_update_records(d)
        local out = {}
        if not d.records then return out end
        for name, ids in pairs(d.records) do
            out[#out+1] = { name = name, ids = ids }
        end
        return out
    end

    local function get_obj_key()
        local obj = geo_get_current_object()
        if obj and obj._pointer then return tostring(obj._pointer) end
        return "global"
    end

    -- Dog keeps its original (unprefixed) vtx/DL names; species add a key tag
    -- so the engine's global name lookup never collides across species.
    local prefix = key and ("toon_skin_" .. key .. "_") or "toon_skin_"
    local dlprefix = key and ("toon_skin_dl_" .. key .. "_") or "toon_skin_dl_"

    local function create_obj_data(id)
        local data = get_data()
        if not data or not data.records then return nil end
        local template = gfx_get_from_name(data.dl_name or "toon_body_skin_dl")
        if not template then return nil end
        local d = { vtx = {}, dl = nil }
        for name, ids in pairs(data.records) do
            local src = vtx_get_from_name(name)
            if src then
                local count = vtx_get_count(src)
                local v = vtx_create(prefix .. id .. "_" .. name, count)
                if v then
                    vtx_copy(v, src, count)
                    d.vtx[name] = v
                end
            end
        end
        local len = gfx_get_length(template)
        local dl = gfx_create(dlprefix .. id, len)
        if dl then
            gfx_copy(dl, template, len)
            if data.dl_cmds then
                for i = 1, #data.dl_cmds do
                    local e = data.dl_cmds[i]
                    local v = d.vtx[e.name]
                    if v then
                        local cmd = gfx_get_command(dl, e.idx)
                        if cmd then gfx_set_command(cmd, "gsSPVertex(%v, %i, 0)", v, e.n) end
                    end
                end
            end
            d.dl = dl
        end
        return d
    end

    local function get_obj_data(objkey)
        local id = OBJ_ID_BY_KEY[objkey]
        if not id then
            OBJ_NEXT_ID = OBJ_NEXT_ID + 1
            id = OBJ_NEXT_ID
            OBJ_ID_BY_KEY[objkey] = id
        end
        local d = OBJ_DATA[id]
        if not d then
            d = create_obj_data(id)
            if not d then return nil end
            OBJ_DATA[id] = d
        end
        return d
    end

    local function delete_obj_data(obj)
        if not obj or not obj._pointer then return end
        local objkey = tostring(obj._pointer)
        local id = OBJ_ID_BY_KEY[objkey]
        if not id then return end
        local d = OBJ_DATA[id]
        if d then
            if d.dl then gfx_delete(d.dl) end
            for _, v in pairs(d.vtx) do vtx_delete(v) end
        end
        OBJ_DATA[id] = nil
        OBJ_ID_BY_KEY[objkey] = nil
    end

    if hook_event and HOOK_ON_OBJECT_UNLOAD then
        hook_event(HOOK_ON_OBJECT_UNLOAD, delete_obj_data)
    end

    local function update(node, matStackIndex)
        local data = get_data()
        if not data or not data.verts then return end
        if UPDATE_RECORDS == nil then UPDATE_RECORDS = build_update_records(data) end
        local rm = gMatStack[matStackIndex]
        if not rm then return end
        local objData = get_obj_data(get_obj_key())
        if not objData then return end
        if cast_graph_node and objData.dl then
            local dlNode = cast_graph_node(node.next)
            if dlNode then dlNode.displayList = objData.dl end
        end
        -- invert root affine matrix (row-vector convention: translation in row 3)
        local a11,a12,a13 = rm.m00, rm.m01, rm.m02
        local a21,a22,a23 = rm.m10, rm.m11, rm.m12
        local a31,a32,a33 = rm.m20, rm.m21, rm.m22
        local r30,r31,r32 = rm.m30, rm.m31, rm.m32
        local det = a11*(a22*a33-a23*a32) - a12*(a21*a33-a23*a31) + a13*(a21*a32-a22*a31)
        if det > -1e-9 and det < 1e-9 then return end
        local id = 1.0 / det
        local i11 = (a22*a33-a23*a32)*id
        local i12 = -(a12*a33-a13*a32)*id
        local i13 = (a12*a23-a13*a22)*id
        local i21 = -(a21*a33-a23*a31)*id
        local i22 = (a11*a33-a13*a31)*id
        local i23 = -(a11*a23-a13*a21)*id
        local i31 = (a21*a32-a22*a31)*id
        local i32 = -(a11*a32-a12*a31)*id
        local i33 = (a11*a22-a12*a21)*id
        local it0 = -(r30*i11 + r31*i21 + r32*i31)
        local it1 = -(r30*i12 + r31*i22 + r32*i32)
        local it2 = -(r30*i13 + r31*i23 + r32*i33)
        -- W[j] = boneMatrix * inverse(rootMatrix)
        for j = 1, JOINT_COUNT do
            local s = CAP[j]; local w = W[j]
            local s00,s01,s02 = s[1],s[2],s[3]
            local s10,s11,s12 = s[4],s[5],s[6]
            local s20,s21,s22 = s[7],s[8],s[9]
            local s30,s31,s32 = s[10],s[11],s[12]
            w[1] = s00*i11 + s01*i21 + s02*i31
            w[2] = s00*i12 + s01*i22 + s02*i32
            w[3] = s00*i13 + s01*i23 + s02*i33
            w[4] = s10*i11 + s11*i21 + s12*i31
            w[5] = s10*i12 + s11*i22 + s12*i32
            w[6] = s10*i13 + s11*i23 + s12*i33
            w[7] = s20*i11 + s21*i21 + s22*i31
            w[8] = s20*i12 + s21*i22 + s22*i32
            w[9] = s20*i13 + s21*i23 + s22*i33
            w[10] = s30*i11 + s31*i21 + s32*i31 + it0
            w[11] = s30*i12 + s31*i22 + s32*i32 + it1
            w[12] = s30*i13 + s31*i23 + s32*i33 + it2
        end
        local VERTS = data.verts
        for vi = 1, #VERTS do
            local v = VERTS[vi]
            local dx,dy,dz,jj,ww = v[1],v[2],v[3],v[4],v[5]
            local m = W[jj]
            local qx = ww*(dx*m[1] + dy*m[4] + dz*m[7] + m[10])
            local qy = ww*(dx*m[2] + dy*m[5] + dz*m[8] + m[11])
            local qz = ww*(dx*m[3] + dy*m[6] + dz*m[9] + m[12])
            ww = v[10]
            if ww ~= 0 then
                dx,dy,dz,jj = v[6],v[7],v[8],v[9]
                m = W[jj]
                qx = qx + ww*(dx*m[1] + dy*m[4] + dz*m[7] + m[10])
                qy = qy + ww*(dx*m[2] + dy*m[5] + dz*m[8] + m[11])
                qz = qz + ww*(dx*m[3] + dy*m[6] + dz*m[9] + m[12])
                ww = v[15]
                if ww ~= 0 then
                    dx,dy,dz,jj = v[11],v[12],v[13],v[14]
                    m = W[jj]
                    qx = qx + ww*(dx*m[1] + dy*m[4] + dz*m[7] + m[10])
                    qy = qy + ww*(dx*m[2] + dy*m[5] + dz*m[8] + m[11])
                    qz = qz + ww*(dx*m[3] + dy*m[6] + dz*m[9] + m[12])
                end
            end
            QX[vi],QY[vi],QZ[vi] = qx,qy,qz
        end
        for r = 1, #UPDATE_RECORDS do
            local rec = UPDATE_RECORDS[r]
            local vtx = objData.vtx[rec.name]
            if vtx then
                local ids = rec.ids
                for k = 1, #ids do
                    local vid = ids[k]
                    vtx.x = QX[vid]
                    vtx.y = QY[vid]
                    vtx.z = QZ[vid]
                    vtx = vtx_get_next_vertex(vtx)
                end
            end
        end
    end

    -- Callback names the bins reference: toon_capture_N[_key], toon_skin_update[_key].
    local sfx = key and ("_" .. key) or ""
    for i = 1, JOINT_COUNT do
        local name = "toon_capture_" .. i .. sfx
        _G[name] = function(node, idx) capture_bone(i, idx) end
    end
    _G["toon_skin_update" .. sfx] = update
end

-- Dog (unsuffixed names) plus every generated NPC/alt-costume build key.
make_skin(nil)
for _, k in ipairs(_G.TOON_NPC_MODEL_KEYS or TOON_NPC_MODEL_KEYS or {
    "moe_zart", "barnacle_bessie", "clerk_clara", "julius_wheezer",
    "professor_pete", "lil_oldman", "sticky_lou", "meowmers",
}) do
    make_skin(k)
end
