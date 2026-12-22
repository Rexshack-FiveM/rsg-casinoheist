-- Outside the casino: the planner and their page, the map, the way in, the buyer and the police.
local AT = Casino.planner.at
local npc, zone, opening
local plannerBlip, goalBlip, policeBlip, goalKey

---------------------------------------------------------------- the page and the mouse
local function closePage()
    if not Heist.pageOpen then return end
    Heist.pageOpen = false
    SetNuiFocusKeepInput(false)
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end

local function atPlanner(range)
    local pos = GetEntityCoords(PlayerPedId())
    return #(vector2(pos.x, pos.y) - vector2(AT.x, AT.y)) < range and math.abs(pos.z - AT.z) < 4.0
end

-- Keeps push-to-talk working while the page has the mouse: the game ignores every other control meanwhile.
local function hold()
    Heist.pageOpen = true
    SetNuiFocus(true, true)
    SetNuiFocusKeepInput(true)
    CreateThread(function()
        while Heist.pageOpen do
            DisableAllControlActions(0)
            EnableControlAction(0, 249, true)
            if Heist.dead() or not atPlanner(4.0) then closePage() end
            Wait(0)
        end
    end)
end

local function talk()
    local ped = PlayerPedId()
    if opening or Heist.pageOpen or Heist.busy or Heist.dead() or IsPedInAnyVehicle(ped, false) or IsPauseMenuActive() then return end
    opening = true
    local res = Heist.call('open')
    opening = false
    if not res then return end
    if npc then PlayPedAmbientSpeechNative(npc, 'GENERIC_HI', 'SPEECH_PARAMS_FORCE') end
    hold()
    SendNUIMessage({ action = 'open', labels = LocaleTable(), data = res })
end

for _, name in ipairs({ 'plan', 'join', 'quit', 'kick' }) do
    RegisterNUICallback(name, function(d, cb)
        cb(Heist.pageOpen and Callback.await(name, type(d) == 'table' and d.value or nil) or { ok = false, err = 'err_generic' })
    end)
end
RegisterNUICallback('close', function(_, cb) cb({}) closePage() end)

---------------------------------------------------------------- the planner. Every game has its own copy
local function removeNpc()
    if not npc then return end
    if zone and GetResourceState('rsg-target') == 'started' then exports['rsg-target']:removeLocalEntity(npc, { 'casinoheist_talk' }) end
    if DoesEntityExist(npc) then DeleteEntity(npc) end
    npc, zone = nil, nil
end

local function makeNpc()
    local model = Heist.model(Casino.planner.model)
    if not model then return end
    local ok, z = GetGroundZFor_3dCoord(AT.x, AT.y, AT.z + 1.0, false)
    local ped = CreatePed(26, model, AT.x, AT.y, ok and z or AT.z, AT.w, false, false)
    SetModelAsNoLongerNeeded(model)
    if ped == 0 then return end
    SetEntityAsMissionEntity(ped, true, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetEntityInvincible(ped, true)
    SetPedCanRagdoll(ped, false)
    FreezeEntityPosition(ped, true)
    TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_STAND_MOBILE', 0, true)
    npc = ped
end

CreateThread(function()
    if Config.PlannerBlip then
        plannerBlip = Heist.blip(AT, Config.PlannerBlip, 'blip_planner')
        SetBlipAsShortRange(plannerBlip, true)
    end
    while true do
        local wait = 1000
        if npc and (not Heist.loggedIn or not atPlanner(80.0) or not DoesEntityExist(npc)) then removeNpc() end
        if Heist.loggedIn and not npc and atPlanner(60.0) then makeNpc() end
        if npc and Heist.useTarget() then
            if not zone then
                zone = true
                exports['rsg-target']:addLocalEntity(npc, { { name = 'casinoheist_talk', label = L('target_talk'), icon = 'fa-solid fa-vault', distance = 2.5,
                    canInteract = function() return not Heist.pageOpen end, onSelect = function() CreateThread(talk) end } })
            end
        elseif npc and not Heist.pageOpen and atPlanner(2.5) and not IsPedInAnyVehicle(PlayerPedId(), false) then
            wait = 0
            Heist.help('prompt_talk')
            if IsControlJustPressed(0, 38) then CreateThread(talk) end
        end
        Wait(wait)
    end
end)
-- A restarted rsg-target has forgotten the planner; the loop above adds them again.
AddEventHandler('onClientResourceStop', function(res) if res == 'rsg-target' then zone = nil end end)

---------------------------------------------------------------- the way in
local function enter(approach)
    Heist.fade(true)
    ClearPedTasksImmediately(PlayerPedId())
    local res = Heist.call('cross')
    if res then Heist.enter(res.heist, res.no, approach) end
    Heist.fade(false)
end
RegisterNetEvent('rsg-casinoheist:client:go', function(approach)
    closePage()
    local limit = GetGameTimer() + 5000
    while Heist.busy and GetGameTimer() < limit do Wait(50) end
    Heist.doing(enter, approach)
end)

local function start(approach)
    Heist.doing(function()
        local ped, pad = PlayerPedId(), Casino.entrances[approach].keypad
        TaskTurnPedToFaceCoord(ped, pad.x, pad.y, pad.z, 600)
        Wait(600)
        Heist.call('start')
    end)
end

for name, e in pairs(Casino.entrances) do
    Heist.addSpot('enter_' .. name, { pos = vector3(e.door.x, e.door.y, e.door.z + 1.0), radius = 1.4, dist = 2.5, label = 'target_enter', prompt = 'prompt_enter', icon = 'fa-solid fa-door-open',
        can = function() local h = Heist.now return h ~= nil and h.state == 'plan' and h.leader and h.approach == name and not IsPedInAnyVehicle(PlayerPedId(), false) end,
        act = function() start(name) end })
end

---------------------------------------------------------------- the map: the entrance while planning, the buyer afterwards
local buyer
local function goal(h)
    local key, pos, label
    if h and h.state == 'plan' then key, pos, label = 'in_' .. h.approach, Casino.entrances[h.approach].door, 'blip_entrance'
    elseif h and h.state == 'out' and h.buyer then key, pos, label = 'buyer', h.buyer, 'blip_buyer' end
    buyer = key == 'buyer' and pos or nil
    if key == goalKey then return end
    goalKey = key
    Heist.unblip(goalBlip)
    goalBlip = nil
    if not key then return end
    goalBlip = Heist.blip(pos, { sprite = key == 'buyer' and 500 or 1, colour = 47, scale = 0.9 }, label)
    if key == 'buyer' then
        SetBlipRoute(goalBlip, true)
        SetBlipRouteColour(goalBlip, 47)
    end
end

CreateThread(function()
    while true do
        local wait = 1000
        if buyer and not Heist.dead() then
            local gap = #(GetEntityCoords(PlayerPedId()) - buyer)
            if gap < 60.0 then
                wait = 0
                DrawMarker(1, buyer.x, buyer.y, buyer.z - 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 5.0, 5.0, 1.0, 45, 212, 191, 110, false, false, 2, false, nil, nil, false)
                if gap < Config.BuyerDistance and not Heist.busy then
                    Heist.help('prompt_deliver')
                    if IsControlJustPressed(0, 38) then
                        CreateThread(function() Heist.doing(function() Heist.call('deliver') end) end)
                        Wait(500)
                    end
                end
            end
        end
        Wait(wait)
    end
end)

RegisterNetEvent('rsg-casinoheist:client:waypoint', function(approach)
    local d = Casino.entrances[approach] and Casino.entrances[approach].door
    if d then SetNewWaypoint(d.x, d.y) end
end)

AddEventHandler('rsg-casinoheist:client:changed', function(h)
    goal(h)
    if Heist.pageOpen then -- somebody joined or left: the page is read again
        CreateThread(function()
            Wait(150)
            local res = Heist.pageOpen and Callback.await('open')
            if res and res.ok and Heist.pageOpen then SendNUIMessage({ action = 'data', data = res }) end
        end)
    end
end)

---------------------------------------------------------------- police
RegisterNetEvent('rsg-casinoheist:client:police', function()
    exports['rsg-core']:Notify({ description = L('police_alert'), type = 'warn', icon = 'shield' })
    if not Config.Police.blip then return end
    Heist.unblip(policeBlip)
    local b = Heist.blip(Casino.entrances.loud.door, Config.Police.blip, 'blip_alarm')
    policeBlip = b
    SetTimeout(Config.Police.blip.seconds * 1000, function() Heist.unblip(b) if policeBlip == b then policeBlip = nil end end)
end)

AddEventHandler('rsg-core:client:dataChanged', function(data)
    if data then return end
    closePage()
    Heist.unblip(policeBlip)
end)
AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    closePage()
    removeNpc()
    Heist.unblip(plannerBlip) Heist.unblip(goalBlip) Heist.unblip(policeBlip)
end)
