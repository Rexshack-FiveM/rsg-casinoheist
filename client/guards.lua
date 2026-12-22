-- Security. One player's game makes the guards, the server checks and removes them. Each guard is run by the game that owns them, and
-- every player's game watches whether the guards can see or hear that player.
local group = select(2, AddRelationshipGroup('RSG_CASINO_GUARD'))
SetRelationshipBetweenGroups(0, group, group)
local G = Config.Guards
local tasks = {}  -- [net] = what this game told the guard to do
local seen = 0.0  -- 0 to 1: how sure the guards are that somebody is there

local function entity(net)
    if net and NetworkDoesNetworkIdExist(net) then
        local ent = NetworkGetEntityFromNetworkId(net)
        if ent ~= 0 and DoesEntityExist(ent) then return ent end
    end
end

local function hostile(on)
    SetRelationshipBetweenGroups(on and 5 or 3, group, `PLAYER`)
    SetRelationshipBetweenGroups(on and 5 or 3, `PLAYER`, group)
end
hostile(false)

local function arm(ped)
    SetEntityAsMissionEntity(ped, true, true)
    SetPedRelationshipGroupHash(ped, group)
    SetPedDropsWeaponsWhenDead(ped, false)
    SetPedMoney(ped, 0)
    SetPedMaxHealth(ped, 200)
    SetEntityHealth(ped, G.health)
    SetPedSuffersCriticalHits(ped, true)
    GiveWeaponToPed(ped, joaat(G.weapons[math.random(#G.weapons)]), 250, false, true)
    SetPedAccuracy(ped, G.accuracy)
    SetPedCombatAttributes(ped, 5, true)  -- fights armed people
    SetPedCombatAttributes(ped, 46, true) -- never gives up
    SetPedFleeAttributes(ped, 0, false)
    SetPedCombatRange(ped, 0)
    SetBlockingOfNonTemporaryEvents(ped, true)
end

---------------------------------------------------------------- making them
RegisterNetEvent('rsg-casinoheist:client:host', function(d)
    local s = Heist.scene
    if not s then return end
    local ents = {}
    for i = 1, d.count do
        local name, at
        if d.wave == 0 then name, at = Casino.guards[i][1], Casino.guards[i][2][1]
        else name, at = i % 3 == 0 and 's_m_m_highsec_03' or 's_m_y_westsec_02', Casino.reinforcements[d.wave][i] end
        local model = Heist.model(name)
        local ped = model and Heist.scene == s and CreatePed(26, model, at.x, at.y, at.z, d.wave == 0 and #Casino.guards[i][2] == 1 and at.w or math.random(0, 359) + 0.0, true, true) or 0
        if ped ~= 0 then
            ents[#ents + 1] = ped
            arm(ped)
            SetPedCombatMovement(ped, i % 2 + 1) -- half of them hold their ground, the others come closer
        end
    end
    local nets = {}
    for i, e in ipairs(ents) do
        local tries = 0
        while not NetworkGetEntityIsNetworked(e) and tries < 40 do NetworkRegisterEntityAsNetworked(e) Wait(25) tries = tries + 1 end
        nets[i] = NetworkGetNetworkIdFromEntity(e)
    end
    Wait(300)
    if #ents == d.count and Callback.await('guards', d.id, d.wave, nets) then return end
    for _, e in ipairs(ents) do if DoesEntityExist(e) then DeleteEntity(e) end end -- the server did not take them: nothing stays behind
end)

---------------------------------------------------------------- running them
local function target(ped)
    local pos, best, gap = GetEntityCoords(ped), nil, nil
    for _, id in ipairs(GetActivePlayers()) do
        local p = GetPlayerPed(id)
        local d = p ~= 0 and not IsPedDeadOrDying(p, true) and #(GetEntityCoords(p) - pos)
        if d and d < 70.0 and (not gap or d < gap) then best, gap = p, d end
    end
    return best, gap
end

local function patrol(ped, net, spec)
    local route = spec and Casino.guards[spec] and Casino.guards[spec][2]
    if not route then return end
    local t = tasks[net]
    if not t then
        t = { at = #route > 1 and 2 or 1 }
        tasks[net] = t
        if #route == 1 then
            TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_GUARD_STAND', 0, true)
            return
        end
    elseif #route == 1 then
        return
    end
    local p = route[t.at]
    if #(vector2(p.x, p.y) - vector2(GetEntityCoords(ped).x, GetEntityCoords(ped).y)) < 1.5 then
        if not t.wait then t.wait = GetGameTimer() + math.random(3000, 7000) end
        if GetGameTimer() < t.wait then return end
        t.at, t.wait, t.sent = t.at % #route + 1, nil, nil
        p = route[t.at]
    end
    if not t.sent or GetGameTimer() - t.sent > 25000 then
        t.sent = GetGameTimer()
        TaskFollowNavMeshToCoord(ped, p.x, p.y, p.z + 1.0, 1.0, -1, 0.5, 0, 0.0)
    end
end

CreateThread(function()
    local wasAlarm
    while true do
        Wait(1000)
        local h = Heist.scene and Heist.now
        if h and h.state == 'in' then
            if h.alarm ~= wasAlarm then
                wasAlarm = h.alarm
                hostile(h.alarm)
                if h.alarm then Heist.alarmAt = GetGameTimer() end
            end
            local attack = h.alarm and GetGameTimer() - (Heist.alarmAt or 0) > (h.approach == 'loud' and G.seconds or 1) * 1000
            for _, g in ipairs(h.guards) do
                local ped = entity(g.net)
                if ped and not IsPedDeadOrDying(ped, true) and NetworkHasControlOfEntity(ped) then
                    if attack then
                        if not IsPedInCombat(ped, 0) then
                            local t, gap = target(ped)
                            if t then
                                SetBlockingOfNonTemporaryEvents(ped, false)
                                ClearPedTasks(ped)
                                if gap > 25.0 then TaskGoToEntity(ped, t, 2500, 8.0, 2.5, 0.0, 0) else TaskCombatPed(ped, t, 0, 16) end
                            end
                        end
                    elseif not h.alarm then
                        patrol(ped, g.net, g.spec)
                    end
                end
            end
        elseif wasAlarm or next(tasks) then
            wasAlarm, tasks = nil, {}
            hostile(false)
        end
    end
end)

---------------------------------------------------------------- being seen or heard (quiet, until the alarm goes off)
local LIMIT = math.cos(math.rad(G.angle))
-- How fast a guard notices this player, as a part of the full measure for each second. 0: they cannot see them.
local function notices(ped, me, pos)
    local at = GetEntityCoords(ped)
    local gap = #(at - pos)
    if gap > G.sight or math.abs(at.z - pos.z) > 2.5 then return 0.0 end
    local f, dir = GetEntityForwardVector(ped), (pos - at) / math.max(gap, 0.01)
    if gap > 1.5 and f.x * dir.x + f.y * dir.y < LIMIT then return 0.0 end
    if not HasEntityClearLosToEntity(ped, me, 17) then return 0.0 end
    return (1.0 + 4.0 * (1.0 - gap / G.sight)) / G.notice * (GetPedStealthMovement(me) and 0.6 or 1.0)
end

-- A shot only counts in the picture it is fired in, so it is looked for in every one of them.
local shot = false
local function sneaking()
    local h = Heist.scene and Heist.now
    return h and h.state == 'in' and h.approach == 'quiet' and not h.alarm and h or nil
end
CreateThread(function()
    while true do
        if sneaking() then
            local me = PlayerPedId()
            if IsPedShooting(me) and not IsPedCurrentWeaponSilenced(me) then shot = true end
            Wait(0)
        else
            shot = false
            Wait(1000)
        end
    end
end)

CreateThread(function()
    local shown = false
    while true do
        local wait = 1000
        local h = sneaking()
        if h and not Heist.dead() then
            wait = 100
            local me = PlayerPedId()
            local pos, most, heard = GetEntityCoords(me), 0.0, false
            local loud = shot
            shot = false
            for _, g in ipairs(h.guards) do
                local ped = entity(g.net)
                if ped and not IsPedDeadOrDying(ped, true) then
                    most = math.max(most, notices(ped, me, pos))
                    if loud and #(GetEntityCoords(ped) - pos) < G.hearing then heard = true end
                    if IsPedInCombat(ped, me) then heard = true end
                end
            end
            seen = most > 0 and math.min(1.0, seen + most * 0.1) or math.max(0.0, seen - 0.04)
            if seen > 0 then
                shown = true
                Heist.extra({ { L('panel_seen'), math.floor(seen * 100) .. '%' } })
                Heist.panel()
            elseif shown then
                shown = false
                Heist.extra(nil)
            end
            if seen >= 1.0 or heard then
                Heist.notify(heard and 'heard' or 'spotted', 'warn')
                Callback.await('alarm')
                seen, wait = 0.0, 1000
            end
        elseif seen > 0 or shown then
            seen, shown = 0.0, false
            Heist.extra(nil)
        end
        Wait(wait)
    end
end)
