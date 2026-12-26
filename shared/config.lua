Config = {}

-- Who can do it, and how often. Only one crew is in the casino at a time.
Config.MinCrew = 1            -- 1: it can be done alone
Config.MaxCrew = 4            -- 1 to 4
Config.Level = 1              -- level in the reputation track `street` the leader needs (0 for none). Only checked when rsg-reputation runs
Config.PlayerCooldown = 120   -- minutes before a character who went in can go in again
Config.CasinoCooldown = 45    -- minutes after a heist before the next crew can plan one
Config.PlanMinutes = 30       -- a plan that is not carried out in this time is dropped
Config.HeistMinutes = 45      -- the longest a crew can be inside
Config.MinPolice = 1          -- officers on duty (rsg-police) needed before it can start (0: none). The staff test command skips this
Config.BlockedJobs = { 'police', 'ambulance' } -- whoever is working one of these cannot take part

-- The two ways to do it. cost is paid by the leader when the crew goes in (rsg-economy's fare multiplier is applied on top).
-- vault: seconds in the open vault before the gas comes.
Config.Approach = {
    quiet = { cost = 1000, vault = 240 }, -- through the waste disposal, past the guards, drills for the vault door
    loud = { cost = 1500, vault = 200 },  -- through the staff lobby, the alarm goes off at once, explosives for the vault door
}

Config.UseTarget = true       -- rsg-target for everything that is used; without it a prompt and the E key
Config.Reach = 2.0            -- metres from a door, a keypad or a trolley
Config.CrewDistance = 15.0    -- metres from the entrance: whoever of the crew is this close goes in with the leader

Config.SwipeSeconds = 6       -- both keypads of a security door have to be swiped by two people within this time (alone: one is enough)
Config.FuseSeconds = 8        -- from the last explosive to the blast
Config.Drill = {
    seconds = 26,             -- for one lock at full speed
    heat = 0.24,              -- how fast the drill gets hot at full pressure (1 is the maximum, per second)
    cool = 0.30,              -- how fast it cools without pressure
    jam = 4,                  -- seconds lost when it overheats
}
Config.Hack = { tries = 3, lock = 10, seconds = 45 } -- the fingerprint: wrong answers, seconds locked after that, and time for each picture
-- The locks of the gates in the vault. Each gate gets one of these at random in every heist: 'fingerprint', and from rsg-puzzles 'circuit'
-- (line up the blocks of a circuit board) and 'password' (put letters in order). Without rsg-puzzles all of them are fingerprints.
Config.GatePuzzles = { 'fingerprint', 'circuit', 'password' }
Config.GateLevel = 'normal'   -- how hard the ones of rsg-puzzles are: 'easy', 'normal' or 'hard'. Tries and time are in its config

-- What is in the vault. One kind for each heist. value: dollars for a full trolley. weight: how often it comes up.
Config.Loot = {
    { name = 'cash', value = 650, weight = 50 },
    { name = 'gold', value = 850, weight = 35 },
    { name = 'diamonds', value = 1000, weight = 15 },
}
Config.TrolleySeconds = 37    -- to empty a full trolley (the length of the game's animation)
Config.GasDamage = 4          -- health per second in the vault once the gas is on
Config.GasGrab = 30           -- seconds of gas after which nothing can be taken any more

Config.EscapeMinutes = 15     -- to bring the loot to the buyer
Config.BuyerDistance = 8.0    -- metres from the meeting point
Config.PayTo = 'cash'         -- 'cash' or 'bank'

-- Security. The numbers are mild, because players mostly have pistols.
Config.Guards = {
    health = 160,             -- 100 is dead, 200 is a normal player at full health
    accuracy = 12,            -- percent
    weapons = { 'WEAPON_PISTOL', 'WEAPON_PISTOL', 'WEAPON_MICROSMG' },
    sight = 14.0,             -- metres a guard can see (quiet)
    angle = 60,               -- degrees to each side
    notice = 1.4,             -- seconds in sight, far away, before the alarm goes off. Close by it is much faster
    hearing = 45.0,           -- metres a shot without a suppressor is heard
    seconds = 3,              -- after coming in before they attack (loud)
    reinforcements = 4,       -- in the basement, once the alarm is on and the vault has been open for a while, and again upstairs (0 to 6)
    delay = 45,               -- seconds with an open vault and the alarm on before they come
}

-- Tells everybody working as police when the alarm goes off, and marks the casino on their map.
Config.Police = { job = 'police', alert = true, blip = { sprite = 161, colour = 47, scale = 1.2, seconds = 180 } }

-- Reputation for everybody who is paid (needs rsg-reputation): points per track. Negative numbers take reputation away. false for none.
Config.Reputation = { street = 15, citizen = -15 }

Config.PlannerBlip = { sprite = 108, colour = 47, scale = 0.8 } -- false: players have to find the planner
Config.PanelPosition = 'right' -- the on-screen panel: 'right', 'left', 'top-left' or 'top'

Config.Ace = 'rsg.admin'      -- permission for the staff command
Config.TestCommand = 'casinoheist' -- /casinoheist <quiet|loud>: a plan of your own without cooldown, level or cost; /casinoheist stop ends the heist (false for none)

-- Discord log (rsg-core webhook channel "casinoheist").
Config.LogStart = true
Config.LogPaid = true
Config.LogLost = true         -- a heist that nobody was paid for
Config.LogAdmin = true        -- the staff command
