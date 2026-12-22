-- What the other files share: messages, streaming, things to use, the panel, and the state the server sends.
Heist = { now = nil, scene = nil, busy = false } -- now: the heist as the server sees it; scene: what stands in the casino for this player
local spots, zones = {}, {}   -- [name] = { pos, radius, dist, label, prompt, icon, can, act }
local panelOn, extra = false, nil
Heist.loggedIn = exports['rsg-core']:GetPlayerData() ~= nil

function Heist.notify(key, kind, ...) exports['rsg-core']:Notify({ description = L(key, ...), type = kind, icon = 'lock' }) end

function Heist.help(key)
    BeginTextCommandDisplayHelp('STRING')
    AddTextComponentSubstringPlayerName(L(key))
    EndTextCommandDisplayHelp(0, false, true, -1)
end

-- Calls the server and shows what went wrong. Returns the answer, or nil.
function Heist.call(name, ...)
    local res = Callback.await(name, ...)
    if res and res.ok then return res end
    if res and res.arg then Heist.notify(res.err, 'error', res.arg) else Heist.notify(res and res.err or 'err_generic', 'error') end
end

local function load(request, loaded, name, ms)
    local limit = GetGameTimer() + ms
    request(name)
    while not loaded(name) and GetGameTimer() < limit do Wait(10) end
    return loaded(name)
end
function Heist.model(name)
    local hash = joaat(name)
    return IsModelInCdimage(hash) and load(RequestModel, HasModelLoaded, hash, 8000) and hash or nil
end
function Heist.dict(name) return load(RequestAnimDict, HasAnimDictLoaded, name, 5000) end
function Heist.ptfx(name) return load(RequestNamedPtfxAsset, HasNamedPtfxAssetLoaded, name, 4000) end

function Heist.dead() return IsEntityDead(PlayerPedId()) end

function Heist.fade(out)
    if out then DoScreenFadeOut(500) else DoScreenFadeIn(700) end
    local limit = GetGameTimer() + 1500
    while GetGameTimer() < limit and not (out and IsScreenFadedOut() or not out and IsScreenFadedIn()) do Wait(0) end
end

-- Puts the player somewhere and waits until there is a floor.
function Heist.put(x, y, z, heading)
    local ped = PlayerPedId()
    RequestCollisionAtCoord(x, y, z)
    FreezeEntityPosition(ped, true)
    SetEntityCoords(ped, x, y, z, false, false, false, false)
    SetEntityHeading(ped, heading)
    SetGameplayCamRelativeHeading(0.0)
    local limit = GetGameTimer() + 8000
    while not HasCollisionLoadedAroundEntity(ped) and GetGameTimer() < limit do Wait(50) end
    FreezeEntityPosition(ped, false)
end

-- Runs fn while nothing else can be used, and never leaves the player stuck when it fails.
function Heist.doing(fn, ...)
    if Heist.busy or Heist.dead() then return end
    Heist.busy = true
    local ok, err = pcall(fn, ...)
    Heist.busy = false
    if not ok then print(('^1[rsg-casinoheist] %s^0'):format(tostring(err))) end
end

function Heist.blip(pos, cfg, key)
    local b = AddBlipForCoord(pos.x, pos.y, pos.z)
    SetBlipSprite(b, cfg.sprite)
    SetBlipColour(b, cfg.colour)
    SetBlipScale(b, cfg.scale)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(L(key))
    EndTextCommandSetBlipName(b)
    return b
end
function Heist.unblip(b) if b and DoesBlipExist(b) then RemoveBlip(b) end end

---------------------------------------------------------------- panel
local GOAL = { gate1 = 'stage_gate1', gate2 = 'stage_gate2', fuse = 'stage_fuse', vault = 'stage_vault' }
local function clock(s) return ('%d:%02d'):format(s // 60, s % 60) end
local function money(n) return '$' .. tostring(n) end

function Heist.left(key) -- seconds left of a time the server gave with the last message
    local h = Heist.now
    return h and h[key] and math.max(0, h[key] - (GetGameTimer() - h.at) // 1000) or nil
end

-- Extra rows from the other files: { { label, value }, ... } or nil.
function Heist.extra(rows) extra = rows end

function Heist.panel()
    local h = Heist.now
    if not h or h.state == 'cross' or IsPauseMenuActive() or Heist.pageOpen then
        if panelOn then SendNUIMessage({ action = 'hide' }) panelOn = false end
        return
    end
    panelOn = true
    local rows, status = {}, nil
    if h.state == 'plan' then
        status = L(h.leader and 'stage_plan_leader' or 'stage_plan')
        rows[1] = { L('panel_crew'), tostring(#h.crew) }
        rows[2] = { L('panel_approach'), L('approach_' .. h.approach) }
    elseif h.state == 'in' then
        status = L(h.gas and 'stage_gas' or h.stage == 'door' and 'stage_door_' .. h.approach or GOAL[h.stage])
        rows[1] = { L('panel_alarm'), L(h.alarm and 'alarm_on' or 'alarm_off') }
        if h.stage == 'door' then rows[#rows + 1] = { L('panel_locks'), ('%d / 2'):format((h.locks[1] and 1 or 0) + (h.locks[2] and 1 or 0)) } end
        if h.stage == 'vault' then
            local s = Heist.left('vaultLeft')
            if s then rows[#rows + 1] = { L('panel_gas'), clock(s) } end
            rows[#rows + 1] = { L('panel_bag'), money(h.bag) }
        end
    elseif h.state == 'out' then
        status = L('stage_out')
        rows[1] = { L('panel_bag'), money(h.bag) }
        rows[2] = { L('panel_time'), clock(Heist.left('left') or 0) }
    else
        status = L('stage_done')
    end
    for _, r in ipairs(extra or {}) do rows[#rows + 1] = r end
    SendNUIMessage({ action = 'panel', position = Config.PanelPosition, title = L('panel_title'), status = status, rows = rows })
end
CreateThread(function()
    while true do
        Wait(500)
        if panelOn or Heist.now then Heist.panel() end
    end
end)

---------------------------------------------------------------- spots: rsg-target, or a prompt and the E key
local function useTarget() return Config.UseTarget and GetResourceState('rsg-target') == 'started' end
Heist.useTarget = useTarget

local function addZone(name)
    local s = spots[name]
    if not useTarget() or not s then return end
    zones[name] = exports['rsg-target']:addSphereZone({ coords = s.pos, radius = s.radius, name = 'rsg-casinoheist:' .. name, options = {
        { name = 'casinoheist_' .. name, label = L(s.label), icon = s.icon, distance = s.dist, canInteract = function() return not Heist.busy and s.can() end,
            onSelect = function() CreateThread(s.act) end },
    } })
end
local function removeZone(name)
    if zones[name] and GetResourceState('rsg-target') == 'started' then exports['rsg-target']:removeZone(zones[name]) end
    zones[name] = nil
end
function Heist.addSpot(name, spot) removeZone(name) spots[name] = spot addZone(name) end
function Heist.removeSpot(name) removeZone(name) spots[name] = nil end

AddEventHandler('onClientResourceStart', function(res)
    if res ~= 'rsg-target' then return end
    zones = {}
    for name in pairs(spots) do addZone(name) end
end)

CreateThread(function()
    while true do
        local wait = 500
        if next(spots) and not Heist.busy and not Heist.pageOpen and not Heist.dead() then
            local pos, best, gap = GetEntityCoords(PlayerPedId()), nil, nil
            local target = useTarget()
            for _, s in pairs(spots) do
                if not target or s.always then
                    local d = #(pos - s.pos)
                    if d < s.dist + 0.7 and (not gap or d < gap) and s.can() then best, gap = s, d end
                end
            end
            if best then
                wait = 0
                Heist.help(best.prompt)
                if IsControlJustPressed(0, 38) then CreateThread(best.act) Wait(500) end
            end
        end
        Wait(wait)
    end
end)

---------------------------------------------------------------- from the server
RegisterNetEvent('rsg-casinoheist:client:heist', function(h)
    if h then h.at = GetGameTimer() end
    local before = Heist.now
    Heist.now = h
    TriggerEvent('rsg-casinoheist:client:changed', h, before)
    Heist.panel()
end)

AddEventHandler('rsg-core:client:dataChanged', function(data)
    Heist.loggedIn = data ~= nil and data ~= false
    if Heist.loggedIn or not Heist.now then return end
    local before = Heist.now
    Heist.now = nil
    TriggerEvent('rsg-casinoheist:client:changed', nil, before)
    Heist.panel()
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for name in pairs(zones) do removeZone(name) end
end)
