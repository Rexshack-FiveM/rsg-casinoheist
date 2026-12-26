-- What the crew does with their hands: the drill, the explosives and the gates. The server gives the task and checks the result.
local DRILL = 'anim_heist@hs3f@ig9_vault_drill@drill@'
local HACK = 'anim_heist@hs3f@ig1_hack_keypad@arcade@male@'
local V = Casino.vaultDoor
local game -- the promise of the page that is open

---------------------------------------------------------------- the page: keys only, the mouse is not needed
local function closeGame(result)
    local p = game
    if not p then return end
    game = nil
    SetNuiFocusKeepInput(false)
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'gameClose' })
    p:resolve(result or false)
end
Heist.closeGame = closeGame

-- Shows a game and waits for its end: true (done) or false (stopped).
local function play(data, at)
    closeGame(false)
    local p = promise.new()
    game = p
    data.action, data.labels = 'game', LocaleTable()
    SendNUIMessage(data)
    SetNuiFocus(true, false)
    SetNuiFocusKeepInput(true)
    CreateThread(function()
        while game == p do
            DisableAllControlActions(0)
            EnableControlAction(0, 249, true) -- push-to-talk
            EnableControlAction(0, 1, true)
            EnableControlAction(0, 2, true)
            if Heist.dead() or not Heist.scene or IsPedRagdoll(PlayerPedId()) or #(GetEntityCoords(PlayerPedId()) - at) > Config.Reach + 2.0 then closeGame(false) end
            Wait(0)
        end
    end)
    return Citizen.Await(p)
end
RegisterNUICallback('gameEnd', function(d, cb) cb({}) closeGame(type(d) == 'table' and d.done == true) end)
RegisterNUICallback('gameTry', function(d, cb) cb(game and type(d) == 'table' and Callback.await('gateTry', d.value) or { ok = false, err = 'err_generic' }) end)

local function drop(...) for _, obj in pairs({ ... }) do if obj and obj ~= 0 and DoesEntityExist(obj) then DeleteEntity(obj) end end end
local function thing(name)
    local model = Heist.model(name)
    if not model then return end
    local p = GetEntityCoords(PlayerPedId())
    local obj = CreateObject(model, p.x, p.y, p.z - 5.0, false, false, false)
    SetModelAsNoLongerNeeded(model)
    SetEntityCollision(obj, false, false)
    return obj ~= 0 and obj or nil
end
local function seconds(dict, clip) return math.floor(math.max(0.5, GetAnimDuration(dict, clip)) * 1000) end

---------------------------------------------------------------- quiet: drilling a lock
function Heist.drill(n)
    Heist.doing(function()
        local ped, at, o = PlayerPedId(), V.locks[n], V.drill[n]
        if not Heist.call('lock', n) then return end
        SetCurrentPedWeapon(ped, `WEAPON_UNARMED`, true)
        local drill, sound = nil, GetSoundId()
        local ok = Heist.dict(DRILL)
        if ok then
            drill = thing('hei_prop_heist_drill')
            local scene = CreateSynchronizedScene(o.x, o.y, o.z, 0.0, 0.0, 270.0, 2)
            SetSynchronizedSceneLooped(scene, true)
            TaskSynchronizedScene(ped, scene, DRILL, 'drill_straight_idle', 4.0, -4.0, 0, 0, 1000.0, 0)
            if drill then PlaySynchronizedEntityAnim(drill, scene, 'drill_straight_idle_drill_bit', DRILL, 1000.0, -1000.0, 0, 1000.0) end
        end
        RequestAmbientAudioBank('DLC_HEIST_FLEECA_SOUNDSET', false)
        RequestAmbientAudioBank('DLC_MPHEIST\\HEIST_FLEECA_DRILL', false)
        PlaySoundFromEntity(sound, 'Drill', drill or ped, 'DLC_HEIST_FLEECA_SOUNDSET', false, 0)
        local done = play({ kind = 'drill', drill = Config.Drill }, at)
        StopSound(sound)
        ReleaseSoundId(sound)
        ReleaseAmbientAudioBank()
        if not Heist.dead() then ClearPedTasks(ped) end
        drop(drill)
        RemoveAnimDict(DRILL)
        if done then Heist.call('lockDone') else Callback.await('stop') end
    end)
end

---------------------------------------------------------------- loud: planting explosives
function Heist.clearBombs()
    local s = Heist.scene
    if not s or not s.bombs then return end
    drop(table.unpack(s.bombs))
    s.bombs = nil
end

function Heist.plant(n)
    Heist.doing(function()
        local s, ped = Heist.scene, PlayerPedId()
        if not s or not Heist.call('lock', n) then return end
        local dict = ('anim_heist@hs3f@ig8_vault_explosives@%s@male@'):format(n == 1 and 'left' or 'right')
        local parts, start = n == 1 and { 'a', 'b' } or { 'a', 'b', 'c' }, GetGameTimer()
        SetCurrentPedWeapon(ped, `WEAPON_UNARMED`, true)
        local ok = Heist.dict(dict)
        local function clip(name, bomb)
            local scene = CreateSynchronizedScene(2504.97, -240.2, -70.20, 0.0, 0.0, 0.0, 2)
            SetSynchronizedSceneHoldLastFrame(scene, true)
            TaskSynchronizedScene(ped, scene, dict, 'player_ig8_vault_explosive_' .. name, 4.0, -4.0, 0, 0, 1000.0, 0)
            if bomb then PlaySynchronizedEntityAnim(bomb, scene, ('semtex_%s_ig8_vault_explosive_%s'):format(name:sub(-1), name), dict, 1000.0, -1000.0, 0, 1000.0) end
            local limit = GetGameTimer() + math.min(8000, seconds(dict, 'player_ig8_vault_explosive_' .. name))
            while GetGameTimer() < limit do
                Wait(0)
                if Heist.dead() or Heist.scene ~= s then return false end
            end
            return true
        end
        local fine = true
        if ok then
            fine = clip('enter')
            for _, part in ipairs(parts) do
                if not fine then break end
                local bomb = thing('ch_prop_ch_explosive_01a')
                if bomb then
                    s.bombs = s.bombs or {}
                    s.bombs[#s.bombs + 1] = bomb
                end
                fine = clip('plant_' .. part, bomb)
                if bomb and DoesEntityExist(bomb) then FreezeEntityPosition(bomb, true) end
            end
        end
        while fine and GetGameTimer() - start < 4300 do Wait(50) fine = not Heist.dead() and Heist.scene == s end
        if not Heist.dead() then ClearPedTasks(ped) end
        RemoveAnimDict(dict)
        if not fine then drop(table.unpack(s.bombs or {})) s.bombs = nil Callback.await('stop') return end
        if Heist.call('lockDone') and not (Heist.now and Heist.now.stage == 'fuse') then Heist.notify('planted', 'success') end
    end)
end

RegisterNetEvent('rsg-casinoheist:client:fuse', function(seconds_)
    Heist.notify('fuse', 'warn', seconds_)
    for i = 1, seconds_ do
        if not Heist.scene then return end
        PlaySoundFromCoord(-1, 'Beep_Red', V.pos.x, V.pos.y, V.pos.z, 'DLC_HEIST_HACKING_SNAKE_SOUNDS', false, 0, false)
        Wait(i > seconds_ - 3 and 500 or 1000)
        if i > seconds_ - 3 then PlaySoundFromCoord(-1, 'Beep_Red', V.pos.x, V.pos.y, V.pos.z, 'DLC_HEIST_HACKING_SNAKE_SOUNDS', false, 0, false) Wait(500) end
    end
end)

---------------------------------------------------------------- the lock of a gate: a fingerprint, or a puzzle of rsg-puzzles
-- A puzzle of rsg-puzzles. Waits for its end: 'solved', 'failed' or 'stopped', also when that resource is restarted meanwhile.
local function shared(id, at, reach)
    local how, done
    CreateThread(function()
        local ok, res = pcall(function() return exports['rsg-puzzles']:Play(id, { at = at, reach = reach }) end)
        how, done = ok and res, true
    end)
    while not done and GetResourceState('rsg-puzzles') == 'started' do Wait(50) end
    return how or 'stopped'
end

function Heist.hack(n)
    Heist.doing(function()
        local pad, ped = Casino.gates[n][3], PlayerPedId()
        local res = Heist.call('gate', n)
        if not res then return end
        SetCurrentPedWeapon(ped, `WEAPON_UNARMED`, true)
        local pos = GetEntityCoords(ped)
        TaskAchieveHeading(ped, GetHeadingFromVector_2d(pad.x - pos.x, pad.y - pos.y), 500)
        Wait(500)
        local phone
        if Heist.dict(HACK) then
            phone = thing('prop_phone_ing')
            if phone then AttachEntityToEntity(phone, ped, GetPedBoneIndex(ped, 28422), 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, false, false, false, false, 2, true) end
            TaskPlayAnim(ped, HACK, 'hack_loop_var_01', 4.0, -4.0, -1, 1, 0.0, false, false, false)
        end
        local done
        if res.id then
            local how = shared(res.id, pad, Config.Reach + 2.0)
            done = how ~= 'stopped' and Heist.call('gateDone') ~= nil
        else
            done = play({ kind = 'hack', puzzle = res.puzzle, tries = res.tries, seconds = res.seconds }, pad)
        end
        if done then
            PlaySoundFrontend(-1, 'Hack_Success', 'DLC_HEIST_BIOLAB_PREP_HACKING_SOUNDS', true)
        else
            Callback.await('stop')
        end
        StopAnimTask(ped, HACK, 'hack_loop_var_01', 4.0)
        drop(phone)
        RemoveAnimDict(HACK)
    end)
end

AddEventHandler('rsg-casinoheist:client:changed', function(h)
    if not h or h.state ~= 'in' then
        closeGame(false)
        if Heist.busy and GetResourceState('rsg-puzzles') == 'started' then exports['rsg-puzzles']:Stop() end
    end
end)
AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() and game then
        SetNuiFocusKeepInput(false)
        SetNuiFocus(false, false)
    end
end)
