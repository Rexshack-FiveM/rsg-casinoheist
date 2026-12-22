-- In the vault: the trolleys, bags that were dropped, and the gas.
local DICT = 'anim@heists@ornate_bank@grab_cash'
local gas -- { fx }: the particles while it is on
local bags = {}

---------------------------------------------------------------- trolleys: a full one, and the animation that empties it stopped at what is left
local function show(s, i, left)
    local obj = s.trolleys and s.trolleys[i]
    if not obj or not DoesEntityExist(obj) or s.shown[i] == left then return end
    s.shown[i] = left
    if left >= 1000 then return end
    if not IsEntityPlayingAnim(obj, DICT, 'cart_cash_dissapear', 3) then PlayEntityAnim(obj, 'cart_cash_dissapear', DICT, 1000.0, false, true, false, 0.0, 0) end
    SetEntityAnimCurrentTime(obj, DICT, 'cart_cash_dissapear', math.min(0.99, 1.0 - left / 1000))
    SetEntityAnimSpeed(obj, DICT, 'cart_cash_dissapear', 0.0)
end

local function grab(s, i)
    Heist.doing(function()
        local ped, obj = PlayerPedId(), s.trolleys[i]
        if not obj or not DoesEntityExist(obj) then return Heist.notify('err_generic', 'error') end
        if not Heist.dict(DICT) then return Heist.notify('err_generic', 'error') end
        local prop = Heist.model(Casino.trolleyModels[Heist.now.loot][2])
        local bagModel = Heist.model('hei_p_m_bag_var22_arm_s')
        local res = Heist.call('grab', i)
        if not res then return end
        SetCurrentPedWeapon(ped, `WEAPON_UNARMED`, true)
        s.grabbing = i
        local pos, rot = GetEntityCoords(obj), GetEntityRotation(obj, 2)
        local from, start = 1.0 - res.left / 1000, GetGameTimer()
        local function make(model, attach)
            if not model then return end
            local o = CreateObject(model, pos.x, pos.y, pos.z - 3.0, false, false, false)
            SetModelAsNoLongerNeeded(model)
            SetEntityCollision(o, false, false)
            if attach then
                AttachEntityToEntity(o, ped, GetPedBoneIndex(ped, 60309), 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, false, false, false, false, 0, true)
                SetEntityVisible(o, false, false)
            end
            return o
        end
        local bag, hand = make(bagModel), make(prop, true)
        local scene = CreateSynchronizedScene(pos.x, pos.y, pos.z, rot.x, rot.y, rot.z, 2)
        TaskSynchronizedScene(ped, scene, DICT, 'grab', 4.0, -4.0, 13, 16, 1000.0, 0)
        if bag then PlaySynchronizedEntityAnim(bag, scene, 'bag_grab', DICT, 1000.0, -1000.0, 0, 1000.0) end
        PlaySynchronizedEntityAnim(obj, scene, 'cart_cash_dissapear', DICT, 1000.0, -4.0, 0, 1000.0)
        SetSynchronizedScenePhase(scene, from)
        s.shown[i] = nil
        local stopped = false
        while true do
            Wait(0)
            Heist.help('prompt_grabbing')
            for _, c in ipairs({ 24, 25, 22, 23, 30, 31, 38, 73, 140, 141, 142 }) do DisableControlAction(0, c, true) end
            if hand then
                if HasAnimEventFired(ped, `CASH_APPEAR`) then SetEntityVisible(hand, true, false) end
                if HasAnimEventFired(ped, `RELEASE_CASH_DESTROY`) then SetEntityVisible(hand, false, false) end
            end
            local part = from + (GetGameTimer() - start) / (Config.TrolleySeconds * 1000)
            Heist.extra({ { L('panel_trolley'), math.max(0, math.floor((1 - part) * 100)) .. '%' } })
            if part >= 1.0 then break end
            local h = Heist.now
            if Heist.scene ~= s or Heist.dead() or IsPedRagdoll(ped) or not h or h.state ~= 'in' or IsDisabledControlJustPressed(0, 73) then stopped = true break end
            -- The server ended it (the gas, or it was empty a moment earlier). Its first message after `grab` names this player.
            local t = h.trolleys[i]
            if GetGameTimer() - start > 2000 and t and t.by ~= GetPlayerServerId(PlayerId()) then break end
        end
        Callback.await('stop')
        Heist.extra(nil)
        for _, o in pairs({ bag or 0, hand or 0 }) do if o ~= 0 and DoesEntityExist(o) then DeleteEntity(o) end end
        if DoesEntityExist(obj) then StopSynchronizedEntityAnim(obj, -1000.0, true) end
        s.grabbing = nil
        if not Heist.dead() then ClearPedTasks(ped) end
        if Heist.scene == s then
            local h = Heist.now
            if h and h.trolleys[i] then show(s, i, h.trolleys[i].left) end
            if not stopped then Heist.notify('trolley_empty', 'success') end
        end
    end)
end

function Heist.buildTrolleys(s, h)
    local places, model = Casino.trolleys[h.layout], Casino.trolleyModels[h.loot]
    Heist.dict(DICT) -- kept until the player is out
    s.trolleys, s.shown = {}, {}
    for i, p in ipairs(places) do
        s.trolleys[i] = Heist.place(s, model[1], p, p.w)
        if Heist.scene ~= s then return end
        local name = 'trolley_' .. i
        s.spots[#s.spots + 1] = name
        Heist.addSpot(name, { pos = vector3(p.x, p.y, p.z + 0.9), radius = 0.8, dist = Config.Reach, label = 'target_grab', prompt = 'prompt_grab', icon = 'fa-solid fa-hand',
            can = function()
                local t = Heist.stage('vault') and Heist.now.trolleys[i]
                return t and t.left > 0 and not t.by or false
            end, act = function() grab(s, i) end })
        if h.trolleys[i] then show(s, i, h.trolleys[i].left) end
    end
end

---------------------------------------------------------------- bags of members who were knocked out
local function dropBag(id)
    local b = bags[id]
    bags[id] = nil
    Heist.removeSpot('bag_' .. id)
    if b.obj and DoesEntityExist(b.obj) then DeleteEntity(b.obj) end
end
local function showBags(h)
    local list = {}
    for _, b in ipairs(h.bags) do
        list[b.id] = true
        if bags[b.id] and #(bags[b.id].pos - b.pos) > 0.5 then dropBag(b.id) end
        if not bags[b.id] then
            local new = { pos = b.pos }
            bags[b.id] = new
            Heist.addSpot('bag_' .. b.id, { pos = vector3(b.pos.x, b.pos.y, b.pos.z - 0.6), radius = 0.7, dist = Config.Reach, label = 'target_bag', prompt = 'prompt_bag', icon = 'fa-solid fa-sack-dollar',
                can = function() return Heist.now ~= nil and Heist.now.state == 'in' end, act = function() Heist.doing(function() Heist.call('bag', b.id) end) end })
            CreateThread(function()
                local model = Heist.model('prop_cs_heist_bag_02')
                if not model or bags[b.id] ~= new then return end
                new.obj = CreateObject(model, b.pos.x, b.pos.y, b.pos.z - 0.9, false, false, false)
                PlaceObjectOnGroundProperly(new.obj)
                FreezeEntityPosition(new.obj, true)
                SetEntityCollision(new.obj, false, false)
                SetModelAsNoLongerNeeded(model)
            end)
        end
    end
    local gone = {}
    for id in pairs(bags) do if not list[id] then gone[#gone + 1] = id end end
    for _, id in ipairs(gone) do dropBag(id) end
end

---------------------------------------------------------------- the gas
local function stopGas()
    if not gas then return end
    for _, fx in ipairs(gas.fx) do StopParticleFxLooped(fx, false) end
    gas = nil
    RemoveNamedPtfxAsset('scr_ch_finale')
end
local function startGas(s)
    local g = { fx = {} }
    gas = g
    if Heist.ptfx('scr_ch_finale') and gas == g then
        for _, p in ipairs(Casino.gas) do
            UseParticleFxAsset('scr_ch_finale')
            g.fx[#g.fx + 1] = StartParticleFxLoopedAtCoord('scr_ch_finale_poison_gas', p[1].x, p[1].y, p[1].z, 0.0, 0.0, p[2], 1.0, false, false, false, false)
        end
        UseParticleFxAsset('scr_ch_finale')
        local haze = StartParticleFxLoopedAtCoord('scr_ch_finale_vault_haze', 2527.0, -238.5, -71.8, 0.0, 0.0, 0.0, 1.0, false, false, false, false)
        SetParticleFxLoopedEvolution(haze, 'fill', 1.0, false)
        g.fx[#g.fx + 1] = haze
    end
    while gas == g and Heist.scene == s do
        Wait(1000)
        local ped = PlayerPedId()
        local pos = GetEntityCoords(ped)
        if not Heist.dead() and pos.x > Casino.vault.x and #(pos - Casino.vault.centre) < Casino.vault.radius then ApplyDamageToPed(ped, Config.GasDamage, false) end
    end
end

function Heist.stopVault()
    stopGas()
    local list = {}
    for id in pairs(bags) do list[#list + 1] = id end
    for _, id in ipairs(list) do dropBag(id) end
    RemoveAnimDict(DICT)
end

AddEventHandler('rsg-casinoheist:client:changed', function(h)
    local s = Heist.scene
    if not s or not h or h.state ~= 'in' then return end
    for i, t in ipairs(h.trolleys) do if s.trolleys and s.grabbing ~= i then show(s, i, t.left) end end
    showBags(h)
    if h.gas and not gas then CreateThread(function() startGas(s) end) end
end)
