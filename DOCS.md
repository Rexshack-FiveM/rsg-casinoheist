# rsg-casinoheist documentation

> **For FiveM for GTA V Enhanced only.**

## Overview
The server runs the heist: the plan, who is inside, every door, the fingerprint, what is on the trolleys, what everybody carries and the pay. The client shows it and asks. One crew at a time; it plays in routing bucket 7500, so nobody else sees it.

## Requirements
rsg-core 2.13.5 or newer (Discord channel `casinoheist`), rsg-ipl with `diamond_casino_resort`. Optional: rsg-target (without it prompts and the E key are used), rsg-economy, rsg-reputation, rsg-anticheat.

## Where it comes from
In GTA Online, `gb_casino_heist` holds the preparation missions, `gb_casino_heist_planning` the planning boards, `am_mp_arcade` the arcade and `fm_mission_controller` the heist itself. The scripts have the vault door, the blast, the drill, the trolleys, the gas and the names of props, animations and sounds. Guards, trolleys and routes are not in the scripts: they are in mission data that Rockstar's servers send. Those positions come from the open project of PappaNiels (see README). The code here is new.

## Stages
| Stage | What happens |
|---|---|
| `plan` | The crew gathers. Dropped after `PlanMinutes`, or when the leader leaves |
| `gate1`, `gate2` | The security doors. Two different people swipe both sides within `SwipeSeconds`; one swipe is enough when only one member inside is on their feet |
| `door` | Both locks of the vault door, by one or two people |
| `fuse` | Loud only: `FuseSeconds` until the blast. The blast is a picture and a sound, no explosion is made and nobody is hurt |
| `vault` | Trolleys and gates. After `Approach.*.vault` seconds the gas comes and the alarm goes off. `GasGrab` seconds later nothing can be taken any more |

After the way out a member has `EscapeMinutes` to reach the buyer. The heist ends when nobody is inside or on the way. A crew that comes out with empty hands is done at once.

## Guards
Eleven guards: seven upstairs, four in the basement. Quiet: they patrol, and see `sight` metres ahead, `angle` degrees to each side. The panel shows how much they noticed; at 100% the alarm goes off. Sneaking slows it down. A shot without a suppressor is heard within `hearing` metres. With the alarm on and the vault open for `delay` seconds, `reinforcements` more come in the basement, and the same number upstairs after twice that time. Without an alarm nobody comes.

## Pay
One kind of loot for each heist, chosen by `weight`. A trolley pays for the part that was taken, measured on the server by time (`TrolleySeconds` for a full one). Everything that was delivered is added up, multiplied by rsg-economy's fare multiplier and shared equally by those who reached the buyer and are still online. Ledger reasons: `crime:casinoheist` for the pay, `crime:casinoheist_plan` for the cost.

## Configuration
`shared/config.lua`:
| Option | Purpose |
|---|---|
| `MinCrew`, `MaxCrew`, `Level`, `MinPolice`, `BlockedJobs` | Who can take part |
| `PlayerCooldown`, `CasinoCooldown`, `PlanMinutes`, `HeistMinutes` | How often and how long |
| `Approach` | Cost, and seconds in the vault |
| `UseTarget`, `Reach`, `CrewDistance` | Using things |
| `SwipeSeconds`, `FuseSeconds`, `Drill`, `Hack`, `GatePuzzles`, `GateLevel` | Doors and puzzles |
| `Loot`, `TrolleySeconds`, `GasDamage`, `GasGrab` | The vault |
| `EscapeMinutes`, `BuyerDistance`, `PayTo` | The buyer |
| `Guards` | Health, aim, weapons, senses, reinforcements |
| `Police` | Job, alert, and the blip (`false` for none) |
| `Reputation` | Points per track, negative to take them, or `false` |
| `PlannerBlip`, `PanelPosition` | The map and the panel (`right`, `left`, `top-left`, `top`) |
| `Ace`, `TestCommand` | Staff command and its permission |
| `LogStart`, `LogPaid`, `LogLost`, `LogAdmin` | Discord log switches |

`shared/locations.lua` holds every place: planner, entrances, lift, doors, gates, trolleys, guards and buyers.

## Commands
`/casinoheist <quiet|loud|stop>` (`Config.TestCommand`, permission `Config.Ace`). `quiet` and `loud` replace an open plan. A heist that is going on is only ended by `stop`.

## Exports
Server: `IsInside(src)`, `IsInCrew(src)`, `GetHeist()` (`{ stage, approach, crew, alarm }` or nil).

## Database
None. Nothing to import. Cooldowns are not kept after a restart.

## Security
- Position, routing bucket, being alive, job, cooldown and level are checked on the server.
- Drilling, planting, the fingerprint and emptying a trolley have a minimum time on the server. A trolley only has one person at a time.
- The drill game runs on the client, and the pieces of the fingerprint have to be sent to it. A cheat could solve them without playing, but not faster than the minimum time.
- Whether a guard sees a player is decided by that player's game. A cheat could stay unseen. The gas also hurts through the player's own game.
- The heist is closed before it is paid. A delivery faster than 70 m/s in a straight line is refused and reported to rsg-anticheat as `casinoheist_delivery`.
- Guards made by a client are only taken when they are the right model, in the right place, and owned by the player who was asked.

## Not in it
Compared with GTA Online: the Big Con approach and disguises, scouting and preparation missions, the arcade and its planning boards, hired crew, paintings and deposit boxes, cutscenes, the roof, sewer and tunnel ways in, the lift shaft, security cameras, and the elite challenges. Police and medics cannot enter during a heist.

## Notes
- Check in game: the planner's spot and heading, both entrances and arrival points, the lift, the stairs, the security doors and gates, the vault door closed and open, the blast, the drill and explosives animations, the trolleys while they are emptied, the gas, the guards' routes and difficulty, and the buyer's places.
- Doors, trolleys and animations at them are local: other members see what is left on a trolley, but may not see somebody else's drill or bag.
- A member who disconnects or respawns is out of this heist.
- Languages: en, de, el, es, fr, ja, nl, pl, pt-br, ro.

## Discord log
Uses the shared webhook system of rsg-core, channel `casinoheist`. Set `set rsg_webhook_casinoheist "https://discord.com/api/webhooks/..."` (or the default `set rsg_webhook`) in server.cfg. Nothing is sent until a webhook is set.
Events: `start`, `paid`, `lost`, `admin` (`Config.LogStart`, `LogPaid`, `LogLost`, `LogAdmin`). Use `/webhooktest casinoheist` to check it.

## 1.0.1: police needed
`Config.MinPolice` is now 1, and it counts officers on duty in rsg-police (without rsg-police: everybody working the job). `/casinoheist` skips it, so staff can test alone.

## 1.0.2: automatic balance
The cost of the plan does not follow the automatic balance of rsg-economy 1.4.0, which can change what the heist pays.

## 1.1.0: security cameras
With rsg-cctv running, the cameras outside the casino save who goes in with the crew. When they are dark at the time of the alarm, the police only hear which part of the map it is. There are no cameras inside. Without rsg-cctv nothing changes.

## 1.1.1: fixes
A player who is cuffed or in jail (rsg-police) can no longer plan the heist or go in, which took them away from the officers. A bag dropped inside by a knocked-out member can only be picked up once. A changed game client could take the same bag again and again.

## 1.2.0: more puzzles at the gates
With rsg-puzzles running, each gate in the vault asks for a fingerprint, a circuit board or a password, picked at random in every heist (`Config.GatePuzzles`). `Config.GateLevel` sets how hard the new ones are. Without rsg-puzzles all gates have fingerprints as before.

## 1.2.1: clean-up
Unused code is gone. Nothing works differently.

## Support
https://buymeacoffee.com/rexshack · https://rexshack.tebex.store
