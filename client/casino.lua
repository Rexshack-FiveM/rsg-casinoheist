-- Inside the casino: the doors, the lift, the vault door and the way out. Everything here is local; every player inside builds their own.
local V = Casino.vaultDoor
local WALL = `ch_prop_ch_vault_wall_damage`
local SWIPE = 'anim_heist@hs3f@ig3_cardswipe@male@'
local SOUNDS = 'DLC_HEIST3/CASINO_HEIST_FINALE_GENERAL_01'
local ALARM = { 'AZ_H3_Casino_Alarm_Zone_01_Exterior', 'AZ_H3_Casino_Alarm_Zone_02_Interior' }

---------------------------------------------------------------- doors of the map
local function door(id, model, pos, locked)
    local hash = joaat('rsg_casinoheist_' .. id)
    if not IsDoorRegisteredWithSystem(hash) then AddDoorToSystem(hash, joaat(model), pos.x, pos.y, pos.z, false, false, false) end
    if locked then
        DoorSystemSetHoldOpen(hash, false)
        DoorSystemSetOpenRatio(hash, 0.0, false, true)
    end
    DoorSystemSetDoorState(hash, locked and 1 or 0, false, true)
    if not locked then DoorSystemSetHoldOpen(hash, true) end
end
local ORDER = { gate1 = 1, gate2 = 2, door = 3, fuse = 4, vault = 5 }
local function doors(h)
    local at = ORDER[h.stage] or 1
    for i, m in ipairs(Casino.mantrap) do
        for j, d in ipairs(m.doors) do door(('mantrap_%d_%d'):format(i, j), d[1], d[2], at <= i) end
    end
    for i, g in ipairs(Casino.gates) do door('gate_' .. i, g[1], g[2], not h.gates[i]) end
end
local function forgetDoors()
    local function off(id)
        local hash = joaat('rsg_casinoheist_' .. id)
        if IsDoorRegisteredWithSystem(hash) then RemoveDoorFromSystem(hash) end
    end
    for i, m in ipairs(Casino.mantrap) do for j in ipairs(m.doors) do off(('mantrap_%d_%d'):format(i, j)) end end
    for i in ipairs(Casino.gates) do off('gate_' .. i) end
end

local function alarmSound(on)
    for _, zone in ipairs(ALARM) do SetAmbientZoneStatePersistent(zone, on, true) end
end

---------------------------------------------------------------- things that stand in the casino
function Heist.place(s, name, pos, heading)
    local model = Heist.model(name)
    if not model or Heist.scene ~= s then return end
    local obj = CreateObjectNoOffset(model, pos.x, pos.y, pos.z, false, false, false)
    SetModelAsNoLongerNeeded(model)
    if obj == 0 then return end
    SetEntityRotation(obj, 0.0, 0.0, heading or 0.0, 2, true)
    FreezeEntityPosition(obj, true)
    SetEntityInvincible(obj, true)
    s.objects[#s.objects + 1] = obj
    return obj
end

local function room(obj, id)
    RetainEntityInInterior(obj, id)
    ForceRoomForEntity(obj, id, `Vault_RM`)
end

-- The vault door: the closed one, and the two parts and the rest that the blast leaves.
local function buildVault(s, h)
    local id = GetInteriorAtCoords(V.pos.x, V.pos.y, V.pos.z)
    CreateModelHide(V.pos.x, V.pos.y, V.pos.z, 25.0, WALL, true)
    local found = GetClosestObjectOfType(V.pos.x, V.pos.y, V.pos.z, 1.5, joaat(V.model), false, false, false)
    if found ~= 0 then s.door, s.own = found, true else s.door = Heist.place(s, V.model, V.pos, V.closed) end
    if not s.door then return end
    FreezeEntityPosition(s.door, true)
    if id ~= 0 then room(s.door, id) end
    if h.approach == 'loud' then
        s.parts = { Heist.place(s, 'ch_des_heist3_vault_01', vector3(2499.7, -238.5, -70.0)), Heist.place(s, 'ch_des_heist3_vault_02', vector3(2499.7, -238.5, -70.0)) }
        s.rest = Heist.place(s, 'ch_des_heist3_vault_end', V.pos)
        for _, obj in pairs({ s.parts[1] or 0, s.parts[2] or 0, s.rest or 0 }) do
            if obj ~= 0 then
                if id ~= 0 then room(obj, id) end
                SetEntityVisible(obj, false, false)
                SetEntityCompletelyDisableCollision(obj, false, false)
            end
        end
    end
end

local function hideDoor(s)
    if not s.door then return end
    SetEntityVisible(s.door, false, false)
    SetEntityCompletelyDisableCollision(s.door, false, false)
end

-- The blast is only a picture and a sound: no explosion is made, so nobody is hurt and the anti-cheat has nothing to look at.
local function blast(s)
    s.opened = true
    local dict = 'anim_heist@hs3f@ig8_vault_door_explosion@'
    local react = 'anim_heist@hs3f@ig8_vault_explosive_react@left@male@'
    local anim, fx = Heist.dict(dict), Heist.ptfx('cut_hs3f')
    RequestScriptAudioBank(SOUNDS, false, -1)
    if Heist.scene ~= s then return end
    hideDoor(s)
    Heist.clearBombs()
    if anim and s.parts[1] and s.parts[2] then
        local scene = CreateSynchronizedScene(Casino.interior.x, Casino.interior.y, Casino.interior.z, 0.0, 0.0, 0.0, 2)
        for i, obj in ipairs(s.parts) do
            SetEntityVisible(obj, true, false)
            PlaySynchronizedEntityAnim(obj, scene, 'explosion_vault_0' .. i, dict, 1000.0, 8.0, 0, 1000.0)
        end
        SetSynchronizedScenePhase(scene, 0.056)
    end
    if s.rest then SetEntityCompletelyDisableCollision(s.rest, true, false) end
    if fx then
        UseParticleFxAsset('cut_hs3f')
        StartParticleFxNonLoopedAtCoord('cut_hs3f_exp_vault', 2505.0, -238.5, -70.5, 0.0, 0.0, 0.0, 1.0, false, false, false)
    end
    PlaySoundFromCoord(-1, 'vault_door_explosion', V.pos.x, V.pos.y, V.pos.z, 'dlc_ch_heist_finale_sounds', false, 0, false)
    Wait(220)
    RemoveModelHide(V.pos.x, V.pos.y, V.pos.z, 25.0, WALL, false)
    local gap = #(GetEntityCoords(PlayerPedId()) - V.pos)
    if gap < 40.0 then ShakeGameplayCam('LARGE_EXPLOSION_SHAKE', 0.5) end
    if gap < 14.0 and not Heist.dead() and Heist.dict(react) then
        TaskPlayAnim(PlayerPedId(), react, 'player_react_explosive', 8.0, -8.0, -1, 1048576, 0.0, false, false, false)
    end
    Wait(4000)
    if Heist.scene == s then
        for _, obj in pairs(s.parts) do SetEntityVisible(obj, false, false) end
        if s.rest then SetEntityVisible(s.rest, true, false) end
    end
    RemoveAnimDict(dict)
    RemoveAnimDict(react)
    RemoveNamedPtfxAsset('cut_hs3f')
    ReleaseNamedScriptAudioBank(SOUNDS)
end

local function swing(s)
    s.opened = true
    if not s.door then return end
    local steps, from = 300, V.closed
    for i = 1, steps do
        if Heist.scene ~= s or not DoesEntityExist(s.door) then return end
        local t = i / steps
        SetEntityRotation(s.door, 0.0, 0.0, from + (V.open - from) * (t * t * (3 - 2 * t)), 2, true)
        Wait(15)
    end
end

local function openVault(s, h)
    if s.opened then return end
    if h.approach == 'loud' and s.parts then blast(s) elseif h.approach == 'loud' then s.opened = true hideDoor(s) else swing(s) end
end

---------------------------------------------------------------- what can be used
local function stage(...)
    local h = Heist.now
    if not h or h.state ~= 'in' then return false end
    for _, name in ipairs({ ... }) do if h.stage == name then return true end end
    return false
end
Heist.stage = stage

local function swipe(n, pad)
    Heist.doing(function()
        local ped, p = PlayerPedId(), Casino.mantrap[n].pads[pad]
        SetCurrentPedWeapon(ped, `WEAPON_UNARMED`, true)
        local heading = GetHeadingFromVector_2d(p.x - GetEntityCoords(ped).x, p.y - GetEntityCoords(ped).y)
        TaskAchieveHeading(ped, heading, 500)
        Wait(500)
        local card
        if Heist.dict(SWIPE) then
            local model = Heist.model('ch_prop_vault_key_card_01a')
            if model then
                card = CreateObject(model, GetEntityCoords(ped), false, false, false)
                AttachEntityToEntity(card, ped, GetPedBoneIndex(ped, 28422), 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, false, false, false, false, 2, true)
                SetModelAsNoLongerNeeded(model)
            end
            TaskPlayAnim(ped, SWIPE, 'success_var01', 4.0, -4.0, 3700, 0, 0.0, false, false, false)
        end
        Wait(1600)
        local res = not Heist.dead() and Heist.call('swipe', pad)
        if res then
            PlaySoundFrontend(-1, res.wait and 'NAV_UP_DOWN' or 'Hack_Success', res.wait and 'HUD_FRONTEND_DEFAULT_SOUNDSET' or 'DLC_HEIST_BIOLAB_PREP_HACKING_SOUNDS', true)
            if res.wait then Heist.notify('swipe_wait', 'info', Config.SwipeSeconds) end
        end
        Wait(1200)
        if card and DoesEntityExist(card) then DeleteEntity(card) end
        StopAnimTask(ped, SWIPE, 'success_var01', 4.0)
        RemoveAnimDict(SWIPE)
    end)
end

local function lift(to)
    Heist.doing(function()
        Heist.fade(true)
        Heist.put(to.x, to.y, to.z, to.w)
        Wait(600)
        Heist.fade(false)
    end)
end

-- Outside the entrance, a step away from the door.
function Heist.outside(entrance)
    local d = Casino.entrances[entrance].door
    local a = math.rad(d.w)
    Heist.put(d.x - math.sin(a), d.y + math.cos(a), d.z, d.w)
end

local function exit(name)
    Heist.doing(function()
        Heist.fade(true)
        if Heist.call('exit', name) then
            Heist.clear()
            Heist.outside(name)
        end
        Heist.fade(false)
    end)
end

local function addSpots(s)
    local function add(name, spot) s.spots[#s.spots + 1] = name Heist.addSpot(name, spot) end
    local reach, here = Config.Reach, function() return stage('gate1', 'gate2', 'door', 'fuse', 'vault') end
    for name, e in pairs(Casino.entrances) do
        local p = e.inside[1]
        add('exit_' .. name, { pos = vector3(p.x, p.y, p.z + 1.0), radius = 1.2, dist = 2.5, label = 'target_exit', prompt = 'prompt_exit', icon = 'fa-solid fa-door-open', can = here, act = function() exit(name) end })
    end
    for from, to in pairs({ up = 'down', down = 'up' }) do
        local p = Casino.lift[from]
        add('lift_' .. from, { pos = vector3(p.x, p.y, p.z + 1.0), radius = 1.0, dist = reach, label = 'target_lift_' .. to, prompt = 'prompt_lift_' .. to, icon = 'fa-solid fa-elevator', can = here,
            act = function() lift(Casino.lift[to]) end })
    end
    for n, m in ipairs(Casino.mantrap) do
        for pad, p in ipairs(m.pads) do
            add(('pad_%d_%d'):format(n, pad), { pos = p, radius = 0.4, dist = reach, label = 'target_swipe', prompt = 'prompt_swipe', icon = 'fa-solid fa-id-card',
                can = function() return stage('gate' .. n) end, act = function() swipe(n, pad) end })
        end
    end
    for n, p in ipairs(V.locks) do
        local quiet = Heist.now.approach == 'quiet'
        add('lock_' .. n, { pos = vector3(p.x + 0.5, p.y, p.z), radius = 0.6, dist = reach, label = quiet and 'target_drill' or 'target_plant', prompt = quiet and 'prompt_drill' or 'prompt_plant',
            icon = quiet and 'fa-solid fa-screwdriver-wrench' or 'fa-solid fa-bomb', can = function() return stage('door') and not Heist.now.locks[n] end,
            act = function() if quiet then Heist.drill(n) else Heist.plant(n) end end })
    end
    for n, g in ipairs(Casino.gates) do
        add('gate_' .. n, { pos = g[3], radius = 0.4, dist = reach, label = 'target_hack', prompt = 'prompt_hack', icon = 'fa-solid fa-fingerprint',
            can = function() return stage('vault') and not Heist.now.gates[n] end, act = function() Heist.hack(n) end })
    end
end

---------------------------------------------------------------- in and out
function Heist.clear()
    local s = Heist.scene
    Heist.scene = nil
    Heist.extra(nil)
    Heist.stopVault()
    if not s then return end
    for _, name in ipairs(s.spots) do Heist.removeSpot(name) end
    for _, obj in ipairs(s.objects) do if DoesEntityExist(obj) then DeleteEntity(obj) end end
    if s.own and DoesEntityExist(s.door) then -- a door that was there already goes back to how it was
        SetEntityVisible(s.door, true, false)
        SetEntityCompletelyDisableCollision(s.door, true, false)
        SetEntityRotation(s.door, 0.0, 0.0, V.closed, 2, true)
    end
    RemoveModelHide(V.pos.x, V.pos.y, V.pos.z, 25.0, WALL, false)
    forgetDoors()
    alarmSound(false)
    StopGameplayCamShaking(true)
end

-- Called with a black screen, after the server moved the player to the world of the heist.
function Heist.enter(h, no, approach)
    h.at = GetGameTimer()
    local s = { objects = {}, spots = {}, approach = approach }
    Heist.now, Heist.scene = h, s
    local id = GetInteriorAtCoords(Casino.interior.x, Casino.interior.y, Casino.interior.z)
    if id ~= 0 then
        PinInteriorInMemory(id)
        for _, set in ipairs({ 'Set_Vault_Door', 'Set_Vault_Door_Broken' }) do -- the door is an object of its own here
            if IsInteriorEntitySetActive(id, set) then DeactivateInteriorEntitySet(id, set) end
        end
        ActivateInteriorEntitySet(id, 'Set_Vault_Dressing')
        RefreshInterior(id)
        local limit = GetGameTimer() + 6000
        while not IsInteriorReady(id) and GetGameTimer() < limit do Wait(50) end
    end
    local e = Casino.entrances[approach]
    local p = e.inside[(no - 1) % #e.inside + 1]
    Heist.put(p.x, p.y, p.z, e.heading)
    if Heist.scene ~= s then return end -- put outside meanwhile
    doors(h)
    buildVault(s, h)
    if Heist.scene ~= s then return end
    addSpots(s)
    Heist.buildTrolleys(s, h)
    CreateThread(function() Callback.await('ready') end)
end

AddEventHandler('rsg-casinoheist:client:changed', function(h)
    local s = Heist.scene
    if not s then return end
    if not h or h.state ~= 'in' then return end -- `left` or the way out cleans up
    doors(h)
    if h.alarm and not s.alarm then s.alarm = true alarmSound(true) end
    if h.stage == 'vault' and not s.opened then CreateThread(function() openVault(s, h) end) end
end)

-- The server took the player out. entrance: put them outside of it; nil: they are somewhere else already.
RegisterNetEvent('rsg-casinoheist:client:left', function(entrance)
    if entrance and Casino.entrances[entrance] then
        Heist.fade(true)
        Heist.clear()
        Heist.outside(entrance)
        Heist.fade(false)
    else
        Heist.clear()
        if IsScreenFadedOut() then Heist.fade(false) end
    end
end)

-- Back at the character screen.
AddEventHandler('rsg-core:client:dataChanged', function(data) if not data then Heist.clear() end end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() or not Heist.scene then return end
    local d, ped = Casino.entrances[Heist.scene.approach].door, PlayerPedId()
    Heist.clear()
    FreezeEntityPosition(ped, false)
    SetEntityCoords(ped, d.x, d.y, d.z, false, false, false, false)
    DoScreenFadeIn(500)
end)
