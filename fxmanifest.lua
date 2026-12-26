fx_version 'cerulean'
game 'gta5'
name 'rsg-casinoheist'
author 'RexShack'
version '1.2.1'
repository 'https://github.com/Rexshack-FiveM/rsg-casinoheist'
description 'RSG casino heist for FiveM for GTA V Enhanced: plan it, get past the guards, open the vault of the Diamond Casino and bring the money to the buyer'
shared_scripts { '@rsg-core/shared/locale.lua', '@rsg-core/shared/callback.lua', 'shared/config.lua', 'shared/locations.lua' }
client_scripts { 'client/main.lua', 'client/plan.lua', 'client/casino.lua', 'client/games.lua', 'client/vault.lua', 'client/guards.lua' }
server_scripts { '@rsg-core/shared/economy.lua', 'server/main.lua' }
ui_page 'html/index.html'
files { 'html/*', 'locales/*.json' }
dependencies { 'rsg-core' }
