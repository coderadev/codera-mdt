fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'codera-mdt'
author 'Codera'
description 'Codera MDT, dispatch, evidence, jail and police garage'
version '1.0.0'

provide 'mdt'

dependencies { 'oxmysql', 'ox_lib' }

shared_scripts { '@ox_lib/init.lua', 'codera-bridge.lua', 'codera-config.lua' }
client_script 'codera-client/codera-client.lua'
server_scripts { '@oxmysql/lib/MySQL.lua', 'codera-server/codera-server.lua', 'codera-server/codera-media.js' }

ui_page 'codera-web/codera-index.html'
files { 'codera-web/*' }
