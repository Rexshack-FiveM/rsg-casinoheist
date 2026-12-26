-- The casino heist. The server owns all of it: the plan, who is inside, the doors, the puzzles, what is on the trolleys, how much
-- everybody has in their bag, and the pay. The clients show it and ask.
local core = exports['rsg-core']
local BUCKET = 7500
local heist                 -- the plan or the heist that is going on; nil when the casino is free
local crewOf = {}           -- [src] = true: takes part in it
local cooldown = {}         -- [citizenid] = time they went in
local casinoFree = 0        -- time from which the next crew can plan
local nextId = 0

local blocked, models = {}, {}
for _, job in ipairs(Config.BlockedJobs) do blocked[job] = true end
for _, g in ipairs(Casino.guards) do models[joaat(g[1]) & 0xFFFFFFFF] = true end

local function fail(err, arg) return { ok = false, err = err, arg = arg } end
local function notify(src, key, kind, icon, ...) core:Notify(src, { description = L(key, ...), type = kind, icon = icon or 'lock' }) end
local function flat(a, b) return #(vector2(a.x, a.y) - vector2(b.x, b.y)) end
local function posOf(src)
    local ped = GetPlayerPed(src)
    if ped and ped ~= 0 then return GetEntityCoords(ped), ped end
end
local function int(v, min, max)
    v = math.tointeger(v)
    return v and v >= min and v <= max and v or nil
end
-- Close enough to a point on the floor or on a wall. The position of a player is about a metre above their feet.
local function near(src, p, dist)
    local pos = posOf(src)
    return pos ~= nil and flat(pos, p) <= dist + 1.5 and math.abs(pos.z - p.z) < 3.0
end
local function anticheat() return GetResourceState('rsg-anticheat') == 'started' and exports['rsg-anticheat'] or nil end
local function grace(src) local a = anticheat() if a then a:Grace(src, 12) end end
-- Cuffed or in jail (rsg-police).
local function held(src)
    if GetResourceState('rsg-police') ~= 'started' then return false end
    local ok, yes = pcall(function() return exports['rsg-police']:IsCuffed(src) or exports['rsg-police']:IsJailed(src) end)
    return ok and yes == true
end
local function jobOf(src)
    local j = core:GetJob(src)
    return j and j.name or ''
end
local function nameOf(src)
    local d = core:GetPlayerData(src)
    local c = d and d.charinfo
    return c and ('%s %s'):format(c.firstname or '', c.lastname or '') or '?'
end
local function police()
    local list = {}
    for _, id in ipairs(GetPlayers()) do
        id = tonumber(id)
        if jobOf(id) == Config.Police.job then list[#list + 1] = id end
    end
    return list
end

-- Officers on duty, for Config.MinPolice. Without rsg-police everybody working the job counts.
local function onDuty()
    if GetResourceState('rsg-police') == 'started' then
        local ok, list = pcall(function() return exports['rsg-police']:GetOfficers() end)
        if ok and type(list) == 'table' then return #list end
    end
    return #police()
end
local function log(on, event, src, title, level, fields)
    if on then core:Log('casinoheist', event, { src = src, title = title, level = level, fields = fields }) end
end

---------------------------------------------------------------- what everybody sees
-- state of a member: 'plan', 'cross' (on the way through the door), 'in', 'out' (on the way to the buyer), 'done' (there).
local function each(h, state, fn)
    local list = {}
    for src, m in pairs(h.members) do if not state or m.state == state then list[#list + 1] = src end end
    table.sort(list)
    for _, src in ipairs(list) do if h.members[src] then fn(src, h.members[src]) end end
end
local function count(h, state)
    local n = 0
    for _, m in pairs(h.members) do if not state or m.state == state then n = n + 1 end end
    return n
end

-- How long a member has been emptying a trolley, as thousandths of a full one.
local function taking(h, w, now)
    return math.min(h.trolleys[w.n].left, math.floor((now - w.at) / Config.TrolleySeconds))
end

local function info(h, src)
    local m, crew, trolleys, bags = h.members[src], {}, {}, {}
    each(h, nil, function(id, o) crew[#crew + 1] = { id = id, name = o.name, state = o.state, bag = o.bag, leader = id == h.leader } end)
    for i, t in ipairs(h.trolleys or {}) do trolleys[i] = { left = t.left, by = t.by } end
    for id, b in pairs(h.bags) do bags[#bags + 1] = { id = id, pos = b.pos } end
    local now = os.time()
    return { id = h.id, approach = h.approach, stage = h.stage, state = m.state, bag = m.bag, leader = h.leader == src, crew = crew, alarm = h.alarm ~= nil,
        gates = h.gates, locks = h.locks, layout = h.layout, loot = h.loot and h.loot.name, trolleys = trolleys, bags = bags, guards = h.guards,
        gas = h.gas ~= nil, vaultLeft = h.stage == 'vault' and not h.gas and math.max(0, h.vaultTill - now) or nil,
        buyer = (m.state == 'out') and Casino.buyers[h.buyer] or nil, left = m.till and math.max(0, m.till - now) or nil }
end
local function send(h, src) TriggerClientEvent('rsg-casinoheist:client:heist', src, info(h, src)) end
local function sync(h) if heist == h then each(h, nil, function(src) send(h, src) end) end end
local function tell(h, state, key, kind, icon, ...)
    local args = table.pack(...)
    each(h, state, function(src) notify(src, key, kind, icon, table.unpack(args, 1, args.n)) end)
end

---------------------------------------------------------------- the end
local function removeGuards(h)
    for _, ent in ipairs(h.ents) do if DoesEntityExist(ent) then DeleteEntity(ent) end end
    h.ents, h.guards = {}, {}
end

local function reputation(src)
    if type(Config.Reputation) ~= 'table' or GetResourceState('rsg-reputation') ~= 'started' then return end
    CreateThread(function()
        for track, points in pairs(Config.Reputation) do
            local ok, err = pcall(function()
                if points > 0 then exports['rsg-reputation']:Add(src, track, points, 'crime_casinoheist')
                elseif points < 0 then exports['rsg-reputation']:Remove(src, track, -points, 'crime_casinoheist') end
            end)
            if not ok then print(('^1[rsg-casinoheist] reputation failed: %s^0'):format(err)) end
        end
    end)
end

-- Closes the plan or the heist. Whoever reached the buyer shares what was brought there.
local function finish(h)
    if heist ~= h then return end
    heist = nil -- first of all, so that nothing is paid twice
    removeGuards(h)
    local paid, names = {}, {}
    each(h, nil, function(src, m)
        crewOf[src] = nil
        TriggerClientEvent('rsg-casinoheist:client:heist', src, nil)
        if m.state == 'done' then paid[#paid + 1] = src names[#names + 1] = m.name end
    end)
    if h.stage == 'plan' then return end
    casinoFree = os.time() + Config.CasinoCooldown * 60
    local pot = #paid > 0 and h.pot > 0 and math.floor(Economy.Price('fare', h.pot)) or 0
    local share = #paid > 0 and pot // #paid or 0
    if share < 1 then
        for _, src in ipairs(paid) do notify(src, 'paid_nothing', 'warn', 'money') end
        return log(Config.LogLost, 'lost', h.leader, 'Casino heist failed', 'info', { { name = 'Approach', value = h.approach }, { name = 'Crew', value = h.names } })
    end
    for _, src in ipairs(paid) do
        if core:AddMoney(src, Config.PayTo, share, 'crime:casinoheist') then
            notify(src, 'paid', 'success', 'money', share, #paid)
            reputation(src)
        else
            notify(src, 'err_generic', 'error')
        end
    end
    log(Config.LogPaid, 'paid', h.leader, 'Casino heist paid', 'success', { { name = 'Approach', value = h.approach }, { name = 'Loot', value = h.loot and h.loot.name or '-' },
        { name = 'Paid', value = ('$%d to each of %d'):format(share, #paid) }, { name = 'Paid to', value = table.concat(names, ', ') }, { name = 'Crew', value = h.names } })
end

-- Nobody left who can still bring something: the heist is over.
local function check(h)
    if heist ~= h then return end
    if count(h) == 0 or (h.stage ~= 'plan' and count(h, 'in') + count(h, 'cross') + count(h, 'out') == 0) then return finish(h) end
    if h.stage ~= 'plan' and h.pot == 0 and count(h, 'in') + count(h, 'cross') == 0 then
        local loot = false
        each(h, 'out', function(_, m) loot = loot or m.bag > 0 end)
        if not loot then -- everybody came out with empty hands
            tell(h, 'out', 'nothing', 'warn')
            return finish(h)
        end
    end
    sync(h)
end

---------------------------------------------------------------- working on something: a lock, a gate or a trolley
-- Ends what a member was doing. What was taken from a trolley until now goes into their bag.
local function stopWork(h, src)
    local m = h.members[src]
    local w = m and m.work
    if not w then return end
    m.work = nil
    if w.kind ~= 'trolley' then return end
    local t, got = h.trolleys[w.n], taking(h, w, GetGameTimer())
    t.left, t.by = t.left - got, nil
    m.bag = m.bag + math.floor(h.loot.value * got / 1000 + 0.5)
end
local function working(h, kind, n)
    for _, m in pairs(h.members) do if m.work and m.work.kind == kind and m.work.n == n then return true end end
    return false
end

---------------------------------------------------------------- alarm and guards
-- What the security cameras of rsg-cctv make of the alarm: nil (no cameras, or no rsg-cctv), true (they saw it) or false (they are dark, and
-- the police already got a vague warning instead of this one).
local function cameras(site, people)
    if GetResourceState('rsg-cctv') ~= 'started' then return nil end
    local ok, res = pcall(function() return exports['rsg-cctv']:Alarm(site, people, 'robbery') end)
    if ok then return res end
end
local function alarm(h)
    if h.alarm or heist ~= h then return end
    h.alarm = os.time()
    tell(h, 'in', 'alarm', 'warn', 'bell')
    if not Config.Police.alert then return end
    local people = {}
    for src in pairs(h.members) do people[#people + 1] = src end
    if cameras('casino', people) ~= false then
        for _, id in ipairs(police()) do TriggerClientEvent('rsg-casinoheist:client:police', id) end
    end
end

-- One player inside makes the guards with their game. wave 0 is the shift on duty, 1 and 2 are reinforcements.
local function guardsFor(wave) return wave == 0 and #Casino.guards or math.min(Config.Guards.reinforcements, #Casino.reinforcements[wave]) end
local function askHost(h)
    local wave = h.waves[1]
    if not wave then return end
    local pick
    each(h, 'in', function(src, m) if not pick and m.ready and core:IsDead(src) == false and src ~= h.lastHost then pick = src end end)
    pick = pick or (h.lastHost and h.members[h.lastHost] and h.members[h.lastHost].state == 'in' and core:IsDead(h.lastHost) == false and h.lastHost) or nil
    if not pick then return end
    h.host, h.hostAt, h.lastHost = pick, os.time(), pick
    TriggerClientEvent('rsg-casinoheist:client:host', pick, { id = h.id, wave = wave, count = guardsFor(wave) })
end
local function addWave(h, wave)
    if guardsFor(wave) < 1 then return end
    h.waves[#h.waves + 1] = wave
end

Callback.register('guards', function(src, id, wave, nets)
    local h = heist
    if not h or h.id ~= id or h.host ~= src or h.waves[1] ~= wave or type(nets) ~= 'table' or #nets ~= guardsFor(wave) then return false end
    local ents, list, seen = {}, {}, {}
    for i = 1, #nets do
        local net, ent, tries = int(nets[i], 1, 65535), 0, 0
        if not net or seen[net] then return false end
        seen[net] = true
        repeat
            ent = NetworkGetEntityFromNetworkId(net)
            if ent and ent ~= 0 and DoesEntityExist(ent) then break end
            tries = tries + 1
            Wait(100)
        until tries > 30
        if not ent or ent == 0 or not DoesEntityExist(ent) or NetworkGetEntityOwner(ent) ~= src then return false end
        if GetEntityType(ent) ~= 1 or IsPedAPlayer(ent) or not models[GetEntityModel(ent) & 0xFFFFFFFF] then return false end
        if GetEntityRoutingBucket(ent) ~= BUCKET or #(GetEntityCoords(ent) - Casino.centre) > Casino.range then return false end
        ents[i], list[i] = ent, { net = net, spec = wave == 0 and i or nil }
    end
    if heist ~= h or h.host ~= src or h.waves[1] ~= wave then return false end
    table.remove(h.waves, 1)
    h.host = nil
    for i, ent in ipairs(ents) do h.ents[#h.ents + 1] = ent h.guards[#h.guards + 1] = list[i] end
    sync(h)
    return true
end)

---------------------------------------------------------------- leaving
-- Takes a member out of the casino. how: 'exit' (walked out), 'late' (put outside by the server) or nil (they are elsewhere already).
local function leave(src, how, entrance)
    local h = heist
    local m = h and h.members[src]
    if not m or (m.state ~= 'in' and m.state ~= 'cross') then return end
    stopWork(h, src)
    local pos = posOf(src)
    if GetPlayerRoutingBucket(src) == BUCKET then SetPlayerRoutingBucket(src, 0) end
    if h.host == src then h.host = nil end
    if how == 'exit' then
        grace(src)
        m.state, m.leftAt, m.from, m.till = 'out', os.time(), entrance, os.time() + Config.EscapeMinutes * 60
        h.buyer = h.buyer or math.random(#Casino.buyers)
        return check(h)
    end
    if how == 'late' then grace(src) end
    if m.bag > 0 and pos and #(pos - Casino.centre) < Casino.range then h.bags[m.no] = { pos = pos, value = m.bag } end
    h.members[src], crewOf[src] = nil, nil
    TriggerClientEvent('rsg-casinoheist:client:left', src, how == 'late' and h.approach or nil)
    TriggerClientEvent('rsg-casinoheist:client:heist', src, nil)
    check(h)
end

-- Out of the crew, whatever they were doing.
local function drop(src, key)
    local h = heist
    local m = h and h.members[src]
    if not m then return end
    if m.state == 'in' or m.state == 'cross' then return leave(src) end
    if h.stage == 'plan' and h.leader == src then
        each(h, nil, function(id) if id ~= src then notify(id, 'plan_off', 'warn') end end)
        return finish(h)
    end
    h.members[src], crewOf[src] = nil, nil
    TriggerClientEvent('rsg-casinoheist:client:heist', src, nil)
    if key then notify(src, key, 'error') end
    check(h)
end

---------------------------------------------------------------- the planner
local function levelOk(src)
    if Config.Level <= 0 or GetResourceState('rsg-reputation') ~= 'started' then return true end
    local ok, has = pcall(function() return exports['rsg-reputation']:HasLevel(src, 'street', Config.Level) end)
    return ok and has == true
end
local function waitOf(src)
    local cid = core:GetCitizenId(src)
    return math.max(0, math.ceil(((cooldown[cid] or 0) + Config.PlayerCooldown * 60 - os.time()) / 60))
end
local function price(approach) return math.floor(Economy.Price('fare', Config.Approach[approach].cost, 'cost')) end

-- What stops somebody from taking part, or nil.
local function refuse(src)
    local _, ped = posOf(src)
    if not core:GetCitizenId(src) or core:IsDead(src) or not ped then return 'err_generic' end
    if GetPlayerRoutingBucket(src) ~= 0 or not near(src, Casino.planner.at, 3.0) then return 'err_far' end
    if held(src) then return 'err_cuffed' end
    if blocked[jobOf(src)] then return 'err_job' end
end

local function page(src)
    local h = heist
    local mine = h and h.members[src] ~= nil
    local d = { ok = true, prices = { quiet = price('quiet'), loud = price('loud') }, wait = waitOf(src), max = Config.MaxCrew, min = Config.MinCrew,
        need = not levelOk(src) and Config.Level or nil, casino = math.max(0, math.ceil((casinoFree - os.time()) / 60)) }
    if not h then return d end
    if h.stage ~= 'plan' then d.busy = true return d end
    d.plan = { mine = mine, leader = h.leader == src, approach = h.approach, name = h.members[h.leader].name, crew = {}, left = math.max(1, math.ceil((h.till - os.time()) / 60)) }
    each(h, nil, function(id, m) d.plan.crew[#d.plan.crew + 1] = { id = mine and id or 0, name = m.name, leader = id == h.leader, you = id == src } end)
    return d
end

Callback.register('open', function(src)
    local why = refuse(src)
    if why then return fail(why) end
    return page(src)
end)

local function newMember(h, src)
    h.nextNo = h.nextNo + 1
    h.members[src] = { no = h.nextNo, name = nameOf(src), cid = core:GetCitizenId(src), state = 'plan', bag = 0 }
    crewOf[src] = true
end
local function newPlan(src, approach, staff)
    nextId = nextId + 1
    local h = { id = nextId, approach = approach, leader = src, stage = 'plan', members = {}, nextNo = 0, till = os.time() + Config.PlanMinutes * 60, staff = staff or nil,
        bags = {}, ents = {}, guards = {}, waves = {}, gates = {}, kinds = {}, locks = {}, swipes = {}, pot = 0 }
    heist = h
    newMember(h, src)
    return h
end

Callback.register('plan', function(src, approach)
    local why = refuse(src)
    if why then return fail(why) end
    if type(approach) ~= 'string' or not Config.Approach[approach] then return fail('err_generic') end
    local h = heist
    if h and h.leader == src and h.stage == 'plan' then -- the leader changes their mind
        h.approach = approach
        sync(h)
        return page(src)
    end
    if h then return fail('err_busy') end
    if casinoFree > os.time() then return fail('err_casino', math.ceil((casinoFree - os.time()) / 60)) end
    if waitOf(src) > 0 then return fail('err_cooldown', waitOf(src)) end
    if not levelOk(src) then return fail('err_level', Config.Level) end
    sync(newPlan(src, approach))
    notify(src, 'plan_made', 'success', 'star')
    return page(src)
end)

Callback.register('join', function(src)
    local why = refuse(src)
    if why then return fail(why) end
    local h = heist
    if not h or h.stage ~= 'plan' then return fail('err_noplan') end
    if h.members[src] then return page(src) end
    if count(h) >= Config.MaxCrew then return fail('err_full') end
    if waitOf(src) > 0 then return fail('err_cooldown', waitOf(src)) end
    newMember(h, src)
    sync(h)
    each(h, nil, function(id) if id ~= src then notify(id, 'joined', 'info', 'star', h.members[src].name) end end)
    return page(src)
end)

Callback.register('quit', function(src)
    local h = heist
    if not h or h.stage ~= 'plan' or not h.members[src] then return fail('err_generic') end
    drop(src)
    return page(src)
end)
Callback.register('kick', function(src, id)
    local h = heist
    id = int(id, 1, 65535)
    if not h or h.stage ~= 'plan' or h.leader ~= src or not id or id == src or not h.members[id] then return fail('err_generic') end
    drop(id, 'kicked')
    return page(src)
end)

---------------------------------------------------------------- going in
Callback.register('start', function(src)
    local h = heist
    if not h or h.stage ~= 'plan' or h.leader ~= src then return fail('err_generic') end
    local e, now = Casino.entrances[h.approach], os.time()
    local function there(id, dist)
        local pos, ped = posOf(id)
        return pos and core:IsDead(id) == false and GetPlayerRoutingBucket(id) == 0 and GetVehiclePedIsIn(ped, false) == 0 and near(id, e.door, dist) and not blocked[jobOf(id)] and not held(id)
    end
    if held(src) then return fail('err_cuffed') end
    if not there(src, 3.0) then return fail('err_door') end
    if not h.staff and Config.MinPolice > 0 and onDuty() < Config.MinPolice then return fail('err_police') end
    local going = {}
    each(h, nil, function(id) if id == src or there(id, Config.CrewDistance) then going[#going + 1] = id end end)
    if #going < Config.MinCrew then return fail('err_crew', Config.MinCrew) end
    local cost = h.staff and 0 or price(h.approach)
    if cost > 0 and not core:RemoveMoney(src, 'cash', cost, 'crime:casinoheist_plan') and not core:RemoveMoney(src, 'bank', cost, 'crime:casinoheist_plan') then return fail('err_money', cost) end
    local isGoing, names = {}, {}
    for _, id in ipairs(going) do isGoing[id] = true end
    h.stage, h.startedAt = 'gate1', now
    for _, id in ipairs(going) do h.members[id].state, h.members[id].crossAt = 'cross', now end -- first, so that dropping the others does not end it
    each(h, nil, function(id) if not isGoing[id] then drop(id, 'left_behind') end end)
    local pick, sum = 0, 0
    for _, l in ipairs(Config.Loot) do sum = sum + l.weight end
    pick = math.random() * sum
    for _, l in ipairs(Config.Loot) do
        h.loot, pick = l, pick - l.weight
        if pick <= 0 then break end
    end
    h.layout, h.trolleys = math.random(#Casino.trolleys), {}
    for i in ipairs(Casino.trolleys[h.layout]) do h.trolleys[i] = { left = 1000 } end
    SetRoutingBucketPopulationEnabled(BUCKET, false)
    addWave(h, 0)
    each(h, nil, function(id, m)
        if not h.staff then cooldown[m.cid] = now end
        names[#names + 1] = m.name
    end)
    h.names = table.concat(names, ', ')
    sync(h)
    each(h, nil, function(id) TriggerClientEvent('rsg-casinoheist:client:go', id, h.approach) end)
    log(Config.LogStart, 'start', src, 'Casino heist started', 'warn', { { name = 'Approach', value = h.approach }, { name = 'Crew', value = h.names }, { name = 'Cost', value = '$' .. cost } })
    return { ok = true }
end)

-- The screen is black, the player moves into the casino.
Callback.register('cross', function(src)
    local h = heist
    local m = h and h.members[src]
    if not m or m.state ~= 'cross' or core:IsDead(src) ~= false or GetPlayerRoutingBucket(src) ~= 0 then return fail('err_generic') end
    if not near(src, Casino.entrances[h.approach].door, Config.CrewDistance + 10.0) then return fail('err_door') end
    -- The cameras outside see who goes in. Inside there are only the guards.
    if GetResourceState('rsg-cctv') == 'started' then pcall(function() exports['rsg-cctv']:Crime(src, 'robbery', 'casino') end) end
    grace(src)
    SetPlayerRoutingBucket(src, BUCKET)
    m.state, m.inAt = 'in', os.time()
    sync(h)
    return { ok = true, no = m.no, heist = info(h, src) }
end)

-- The casino stands on the player's screen. Now somebody can make the guards.
Callback.register('ready', function(src)
    local h = heist
    local m = h and h.members[src]
    if not m or m.state ~= 'in' then return false end
    m.ready = true
    if not h.host then askHost(h) end
    if h.approach == 'loud' then alarm(h) end
    sync(h)
    return true
end)

-- The heist and the member, when they are on their feet inside.
local function inside(src)
    local h = heist
    local m = h and h.members[src]
    if m and m.state == 'in' and core:IsDead(src) == false and GetPlayerRoutingBucket(src) == BUCKET then return h, m end
end

Callback.register('exit', function(src, entrance)
    local h = inside(src)
    local e = type(entrance) == 'string' and Casino.entrances[entrance]
    if not h or not e or not near(src, e.inside[1], Config.Reach + 1.5) then return fail('err_generic') end
    leave(src, 'exit', entrance)
    return { ok = true }
end)

-- Seen or heard. Only ever makes it harder for the crew, so the client's word is enough.
Callback.register('alarm', function(src)
    local h = inside(src)
    if not h or h.alarm then return false end
    alarm(h)
    sync(h)
    return true
end)

---------------------------------------------------------------- the two security doors
Callback.register('swipe', function(src, pad)
    local h, m = inside(src)
    pad = int(pad, 1, 2)
    local n = h and (h.stage == 'gate1' and 1 or h.stage == 'gate2' and 2)
    if not n or not pad or m.work or not near(src, Casino.mantrap[n].pads[pad], Config.Reach) then return fail('err_generic') end
    local now, able = GetGameTimer(), 0
    each(h, 'in', function(id) if core:IsDead(id) == false then able = able + 1 end end)
    local other = h.swipes[3 - pad]
    h.swipes[pad] = { src = src, at = now }
    if able > 1 and not (other and other.src ~= src and now - other.at <= Config.SwipeSeconds * 1000) then
        each(h, 'in', function(id) if id ~= src then notify(id, 'swipe_other', 'info') end end)
        return { ok = true, wait = true }
    end
    h.swipes, h.stage = {}, n == 1 and 'gate2' or 'door'
    sync(h)
    return { ok = true }
end)

---------------------------------------------------------------- the vault door
local function openVault(h)
    if heist ~= h or h.stage ~= 'fuse' and h.stage ~= 'door' then return end
    h.stage, h.vaultAt = 'vault', os.time()
    h.vaultTill = h.vaultAt + Config.Approach[h.approach].vault
    sync(h)
    tell(h, 'in', 'vault_open', 'success', 'star')
end

-- Starts work on lock n: drilling (quiet) or planting explosives (loud).
Callback.register('lock', function(src, n)
    local h, m = inside(src)
    n = int(n, 1, 2)
    if not h or not n or h.stage ~= 'door' or m.work or h.locks[n] or not near(src, Casino.vaultDoor.locks[n], Config.Reach) then return fail('err_generic') end
    if working(h, 'lock', n) then return fail('err_taken') end
    m.work = { kind = 'lock', n = n, at = GetGameTimer() }
    return { ok = true }
end)
Callback.register('lockDone', function(src)
    local h, m = inside(src)
    local w = m and m.work
    if not w or w.kind ~= 'lock' or h.stage ~= 'door' then return fail('err_generic') end
    m.work = nil
    local least = h.approach == 'quiet' and Config.Drill.seconds * 950 or 4000
    if GetGameTimer() - w.at < least or not near(src, Casino.vaultDoor.locks[w.n], Config.Reach) then return fail('err_generic') end
    h.locks[w.n] = true
    if not (h.locks[1] and h.locks[2]) then sync(h) return { ok = true } end
    if h.approach == 'quiet' then openVault(h) return { ok = true } end
    h.stage = 'fuse'
    sync(h)
    each(h, 'in', function(id) TriggerClientEvent('rsg-casinoheist:client:fuse', id, Config.FuseSeconds) end)
    SetTimeout(Config.FuseSeconds * 1000, function() openVault(h) end)
    return { ok = true }
end)

-- Stops whatever the player was doing. What they took from a trolley stays in their bag.
Callback.register('stop', function(src)
    local h = heist
    if not h or not h.members[src] or not h.members[src].work then return false end
    stopWork(h, src)
    sync(h)
    return true
end)

---------------------------------------------------------------- the gates in the vault
-- A puzzle of rsg-puzzles for a player: its number, or nil when it cannot be used. Its result can be asked once.
local function newPuzzle(src, kind, level)
    if GetResourceState('rsg-puzzles') ~= 'started' then return nil end
    local ok, id = pcall(function() return exports['rsg-puzzles']:Create(src, kind, level) end)
    return ok and id or nil
end
local function puzzleResult(src, id)
    local ok, how = pcall(function() return exports['rsg-puzzles']:Result(src, id) end)
    return ok and how or nil
end

local function puzzle() -- which four pieces belong to the fingerprint
    local target = math.random(1, 99999)
    local pieces, answer = {}, {}
    for part = 1, 4 do
        pieces[#pieces + 1] = { seed = target, part = part }
        pieces[#pieces + 1] = { seed = target + math.random(1, 9) * 100003, part = part }
    end
    for i = #pieces, 2, -1 do
        local j = math.random(i)
        pieces[i], pieces[j] = pieces[j], pieces[i]
    end
    for i, p in ipairs(pieces) do if p.seed == target then answer[i] = true end end
    return { target = target, pieces = pieces }, answer
end

Callback.register('gate', function(src, n)
    local h, m = inside(src)
    n = int(n, 1, #Casino.gates)
    if not h or not n or h.stage ~= 'vault' or m.work or h.gates[n] or not near(src, Casino.gates[n][3], Config.Reach) then return fail('err_generic') end
    if working(h, 'gate', n) then return fail('err_taken') end
    local now = GetGameTimer()
    if m.lockedTill and m.lockedTill > now then return fail('err_locked', math.ceil((m.lockedTill - now) / 1000)) end
    h.kinds[n] = h.kinds[n] or #Config.GatePuzzles > 0 and Config.GatePuzzles[math.random(#Config.GatePuzzles)] or 'fingerprint'
    local id = h.kinds[n] ~= 'fingerprint' and newPuzzle(src, h.kinds[n], Config.GateLevel)
    if id then
        m.work = { kind = 'gate', n = n, at = now, id = id }
        return { ok = true, id = id }
    end
    local p, answer = puzzle()
    m.work = { kind = 'gate', n = n, at = now, answer = answer, tries = Config.Hack.tries }
    return { ok = true, puzzle = p, tries = Config.Hack.tries, seconds = Config.Hack.seconds }
end)
Callback.register('gateTry', function(src, picked)
    local h, m = inside(src)
    local w = m and m.work
    if not w or w.kind ~= 'gate' or w.id or h.stage ~= 'vault' or type(picked) ~= 'table' or #picked ~= 4 then return fail('err_generic') end
    local now, right, seen = GetGameTimer(), 0, {}
    for i = 1, 4 do
        local p = int(picked[i], 1, 8)
        if not p or seen[p] then return fail('err_generic') end
        seen[p] = true
        if w.answer[p] then right = right + 1 end
    end
    if not near(src, Casino.gates[w.n][3], Config.Reach) or now - w.at > (Config.Hack.seconds + 5) * 1000 then m.work = nil return fail('err_generic') end
    if right == 4 and now - w.at >= 1500 then
        m.work, h.gates[w.n] = nil, true
        sync(h)
        return { ok = true }
    end
    w.tries = w.tries - 1
    if w.tries > 0 then return { ok = false, err = 'hack_wrong', right = right, tries = w.tries } end
    m.work, m.lockedTill = nil, now + Config.Hack.lock * 1000
    return { ok = false, err = 'err_locked', arg = Config.Hack.lock, over = true }
end)

-- The end of a puzzle of rsg-puzzles.
Callback.register('gateDone', function(src)
    local h, m = inside(src)
    local w = m and m.work
    if not w or w.kind ~= 'gate' or not w.id then return fail('err_generic') end
    m.work = nil
    local how = puzzleResult(src, w.id)
    if how == 'failed' then
        m.lockedTill = GetGameTimer() + Config.Hack.lock * 1000
        return fail('err_locked', Config.Hack.lock)
    end
    if how ~= 'solved' or h.stage ~= 'vault' or not near(src, Casino.gates[w.n][3], Config.Reach) then return fail('err_generic') end
    h.gates[w.n] = true
    sync(h)
    return { ok = true }
end)

---------------------------------------------------------------- the trolleys
Callback.register('grab', function(src, n)
    local h, m = inside(src)
    local t = h and h.stage == 'vault' and h.trolleys[int(n, 1, #h.trolleys) or 0]
    if not t or m.work or t.left < 1 then return fail('err_generic') end
    if not near(src, Casino.trolleys[h.layout][n], Config.Reach) then return fail('err_generic') end
    if t.by then return fail('err_taken') end
    if h.gas and os.time() - h.gas > Config.GasGrab then return fail('err_gas') end
    t.by = src
    m.work = { kind = 'trolley', n = n, at = GetGameTimer() }
    sync(h)
    return { ok = true, left = t.left }
end)

-- The bag of somebody who was knocked out.
Callback.register('bag', function(src, id)
    local h, m = inside(src)
    id = int(id, 1, 65535) -- also the key that is cleared below: '3' and 3 must not be two bags
    local b = h and id and h.bags[id]
    if not b or m.work or not near(src, b.pos, Config.Reach + 1.0) then return fail('err_generic') end
    h.bags[id] = nil
    m.bag = m.bag + b.value
    notify(src, 'bag_taken', 'success', 'money', b.value)
    sync(h)
    return { ok = true }
end)

---------------------------------------------------------------- the buyer
Callback.register('deliver', function(src)
    local h = heist
    local m = h and h.members[src]
    if not m or m.state ~= 'out' or core:IsDead(src) or GetPlayerRoutingBucket(src) ~= 0 then return fail('err_generic') end
    local to, from = Casino.buyers[h.buyer], Casino.entrances[m.from].door
    if not near(src, to, Config.BuyerDistance) then return fail('err_generic') end
    local took, way = os.time() - m.leftAt, flat(to, from)
    if took < way / 70 then
        local a = anticheat()
        if a then a:Flag(src, 'casinoheist_delivery', ('%d m in %d s'):format(math.floor(way), took), 4) end
        return fail('err_generic')
    end
    m.state, m.till = 'done', nil
    h.pot = h.pot + m.bag
    notify(src, 'delivered', 'success', 'money', m.bag)
    check(h)
    return { ok = true }
end)

---------------------------------------------------------------- once a second
local function tick(h, now)
    if h.stage == 'plan' then
        if now < h.till then return end
        tell(h, nil, 'plan_late', 'warn')
        return finish(h)
    end
    local changed = false
    each(h, nil, function(src, m)
        if heist ~= h then return end
        if m.state == 'cross' then
            if now - m.crossAt > 30 then leave(src) end
        elseif m.state == 'in' then
            local pos = posOf(src)
            -- Moved away by staff or another script. The way in takes a few seconds, so not at once.
            if pos and now - m.inAt > 20 and #(pos - Casino.centre) > Casino.range then return leave(src) end
            if core:IsDead(src) ~= false then
                if m.work then stopWork(h, src) changed = true end
                if m.bag > 0 and pos then
                    h.bags[m.no], m.bag, changed = { pos = pos, value = m.bag }, 0, true
                    tell(h, 'in', 'bag_dropped', 'warn')
                end
            elseif m.work and m.work.kind == 'trolley' then
                local w = m.work
                if not pos or not near(src, Casino.trolleys[h.layout][w.n], Config.Reach + 1.0) or taking(h, w, GetGameTimer()) >= h.trolleys[w.n].left
                    or h.gas and now - h.gas > Config.GasGrab then
                    stopWork(h, src)
                    changed = true
                end
            elseif m.work and GetGameTimer() - m.work.at > 180000 then
                m.work = nil -- their game stopped without telling
            end
        elseif m.state == 'out' then
            if core:IsDead(src) ~= false then drop(src, 'lost_dead')
            elseif now > m.till then drop(src, 'lost_time') end
        end
    end)
    if heist ~= h then return end
    if now - h.startedAt > Config.HeistMinutes * 60 and count(h, 'in') > 0 then
        each(h, 'in', function(src) notify(src, 'time_up', 'warn') leave(src, 'late') end)
        return
    end
    if h.stage == 'vault' then
        if not h.gas and now >= h.vaultTill then
            h.gas, changed = now, true
            tell(h, 'in', 'gas', 'error', 'warn')
            alarm(h)
        end
        local since = h.alarm and now - math.max(h.vaultAt, h.alarm)
        for wave = 1, 2 do
            if since and (h.called or 0) < wave and since >= Config.Guards.delay * wave then
                h.called = wave
                addWave(h, wave)
            end
        end
    end
    if h.waves[1] and count(h, 'in') > 0 and (not h.host or now - h.hostAt > 25) then askHost(h) end
    if changed then sync(h) end
end

CreateThread(function()
    while true do
        Wait(1000)
        if heist then
            local ok, err = pcall(tick, heist, os.time())
            if not ok then print(('^1[rsg-casinoheist] %s^0'):format(tostring(err))) end
        end
    end
end)

-- Staff: /casinoheist <quiet|loud|stop>
if Config.TestCommand then
    RegisterCommand(Config.TestCommand, function(src, args)
        if src == 0 then return print('Use this command in game.') end
        if not IsPlayerAceAllowed(src, Config.Ace) then return notify(src, 'err_access', 'error') end
        local what = args[1]
        if what ~= 'stop' and not Config.Approach[what or ''] then return notify(src, 'usage', 'info', 'info', Config.TestCommand) end
        local h = heist
        if h and (what == 'stop' or h.stage == 'plan') then
            if h.stage ~= 'plan' then
                each(h, 'in', function(id) leave(id, 'late') end)
                each(h, 'cross', function(id) leave(id) end)
                each(h, 'out', function(id) drop(id) end)
            end
            finish(h)
        elseif h then return notify(src, 'err_busy', 'error') end
        casinoFree = 0
        if what ~= 'stop' then
            if not core:GetCitizenId(src) then return end
            cooldown[core:GetCitizenId(src)] = nil
            sync(newPlan(src, what, true))
            TriggerClientEvent('rsg-casinoheist:client:waypoint', src, what)
        end
        notify(src, what == 'stop' and 'staff_stop' or 'staff_plan', 'success', 'info')
        log(Config.LogAdmin, 'admin', src, 'Casino heist: staff command', 'admin', { { name = 'What', value = what } })
    end, false)
end

---------------------------------------------------------------- coming and going
AddEventHandler('rsg-core:server:respawned', function(src) if crewOf[src] then leave(src) end end) -- rsg-core moves them to the hospital
AddEventHandler('rsg-core:server:playerUnloaded', function(src) drop(src) end)
AddEventHandler('playerDropped', function() drop(source) end)
AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() or not heist then return end
    for src, m in pairs(heist.members) do
        if m.state == 'in' then
            grace(src)
            SetPlayerRoutingBucket(src, 0) -- the client puts itself outside when its half stops
        end
    end
    removeGuards(heist)
end)

exports('IsInside', function(src) local m = heist and heist.members[tonumber(src)] return m ~= nil and m.state == 'in' end)
exports('IsInCrew', function(src) return crewOf[tonumber(src)] == true end)
exports('GetHeist', function() return heist and { stage = heist.stage, approach = heist.approach, crew = count(heist), alarm = heist.alarm ~= nil } or nil end)
