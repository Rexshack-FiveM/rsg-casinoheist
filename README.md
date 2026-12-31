# rsg-casinoheist

> **For FiveM for GTA V Enhanced only.** Not tested on a live server.

A heist on the vault of the Diamond Casino for one to four players. The casino's back rooms, the vault, its doors, the trolleys and the animations are the ones GTA Online uses.

1. **Plan it.** Talk to the planner in La Mesa (marked on the map) and choose a way in. The others join the crew at the planner too.
   - **Quiet** ($1,000): through the waste disposal. Stay out of sight of the guards. Nobody comes as long as the alarm stays off.
   - **Loud** ($1,500): through the staff lobby. The alarm goes off at once and the guards shoot.
2. **Meet at the entrance.** The leader goes in, and everybody of the crew who is within 15 metres goes with them. The leader pays now, from cash or bank.
3. **Get down to the basement** with the lift or the stairs.
4. **Two security doors.** Two people swipe a key card on both sides within 6 seconds. Somebody who is alone only swipes one.
5. **The vault door.** Quiet: drill both locks without overheating the drill. Loud: plant explosives on both sides and get back.
6. **The vault.** Cash, gold or diamonds on eight trolleys, some of them behind gates. A gate opens when you solve its lock: a fingerprint, a circuit board or a password. `X` stops emptying a trolley, and you keep what you have. After 4 minutes (loud: 3:20) gas comes in.
7. **Get out** through either entrance and bring the loot to the buyer within 15 minutes. When nobody is on the way any more, everything that was delivered is shared equally by those who reached the buyer.

Whoever is knocked out inside loses their bag, but the others can pick it up. Outside it is gone.

A full trolley is worth $650 in cash, $850 in gold or $1,000 in diamonds. The leader needs Street level 1 (rsg-reputation). A character can take part every 2 hours, and the casino is on alert for 45 minutes after a heist.

## Install
1. Requires rsg-core 2.13.5 or newer (Discord channel) and rsg-ipl with `diamond_casino_resort` on (it is by default). rsg-target, rsg-economy, rsg-reputation (1.2.11 adds the text) and rsg-anticheat are used when they run.
2. Add `ensure rsg-casinoheist` to server.cfg after rsg-core and rsg-ipl.
3. No tables and no new items.

Settings: `shared/config.lua`. Places: `shared/locations.lua`. Language: `setr rsg_locale "en"` (en, de, el, es, fr, ja, nl, pl, pt-br, ro).

To try it: `/casinoheist quiet` or `/casinoheist loud` (permission `rsg.admin`) gives you a plan without cost, level or waiting time and sets a waypoint to the entrance. `/casinoheist stop` ends the heist that is going on.

See DOCS.md for details and for what is not in it.

## Police and reputation
- **Police alert:** when the alarm goes off, everybody working as police is told, and the casino is marked on their map for 3 minutes.
- Whoever is working as police or medic cannot take part.
- At least 1 officer has to be on duty when the crew goes in (`Config.MinPolice`).
- **Reputation:** everybody who is paid gets 15 Street points and loses 15 Citizen points, when rsg-reputation is running. Change it with `Config.Reputation`, or set it to `false`.

## Discord log
Uses the shared webhook system of rsg-core, channel `casinoheist`. Set `set rsg_webhook_casinoheist "https://discord.com/api/webhooks/..."` (or the default `set rsg_webhook`) in server.cfg. Nothing is sent until a webhook is set.
Logged: heists started (`Config.LogStart`), paid (`Config.LogPaid`), failed (`Config.LogLost`) and the staff command (`Config.LogAdmin`).

## Credits
Most positions inside the casino were first worked out by PappaNiels in [FiveM-Diamond-Casino-Heist](https://github.com/PappaNiels/FiveM-Diamond-Casino-Heist).

## 1.1.0: security cameras
With rsg-cctv running, the cameras outside the casino save who goes in with the crew. When they are dark at the time of the alarm, the police only hear which part of the map it is. There are no cameras inside. Without rsg-cctv nothing changes.

## 1.1.1: fixes
A player who is cuffed or in jail (rsg-police) can no longer plan the heist or go in, which took them away from the officers. A bag dropped inside by a knocked-out member can only be picked up once. A changed game client could take the same bag again and again.

## 1.2.0: more puzzles at the gates
With rsg-puzzles running, each gate in the vault asks for a fingerprint, a circuit board or a password, picked at random in every heist (`Config.GatePuzzles`). `Config.GateLevel` sets how hard the new ones are. Without rsg-puzzles all gates have fingerprints as before.

## 1.2.1: clean-up
Unused code is gone. Nothing works differently.

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store

## License
Copyright (C) 2026 RexShack. Released under the [GNU General Public License v3.0](LICENSE) (GPLv3).
