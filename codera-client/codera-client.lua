local fw = Bridge.Framework
local listeners = { loaded = {}, unloaded = {}, job = {} }
local loggedIn = false
local raw = {}

local function emit(kind, ...)
    for _, cb in ipairs(listeners[kind]) do
        local ok, err = pcall(cb, ...)
        if not ok then print(('^1[codera-mdt] listener "%s" failed: %s^0'):format(kind, err)) end
    end
end

local function fetchRaw()
    if fw == 'qbx' then return exports.qbx_core:GetPlayerData() or {} end
    if fw == 'qb' then return Bridge.Core().Functions.GetPlayerData() or {} end
    if fw == 'esx' then return Bridge.Core().GetPlayerData() or {} end
    return {}
end

function Bridge.On(kind, cb)
    local list = listeners[kind]
    if not list then error(('unknown bridge event "%s"'):format(tostring(kind)), 2) end
    list[#list + 1] = cb
    if kind == 'loaded' and loggedIn then CreateThread(function() cb() end) end
end

function Bridge.IsLoggedIn()
    return loggedIn
end

function Bridge.GetJob()
    return Bridge.NormalizeJob(raw.job)
end

local function setLoaded(data)
    raw = data or fetchRaw()
    if loggedIn then return end
    loggedIn = true
    emit('loaded')
end

local function setUnloaded()
    if not loggedIn then return end
    loggedIn = false
    raw = {}
    emit('unloaded')
end

if Bridge.IsQB then
    RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function() setLoaded() end)
    RegisterNetEvent('QBCore:Client:OnPlayerUnload', setUnloaded)
    RegisterNetEvent('QBCore:Player:SetPlayerData', function(data)
        local old = raw.job or {}
        raw = data or {}
        local new = raw.job or {}
        if loggedIn and (old.name ~= new.name or (old.grade and old.grade.level) ~= (new.grade and new.grade.level) or old.onduty ~= new.onduty) then
            emit('job', Bridge.NormalizeJob(raw.job))
        end
    end)
    RegisterNetEvent('QBCore:Client:SetDuty', function(state)
        if raw.job then raw.job.onduty = state end
        emit('job', Bridge.NormalizeJob(raw.job))
    end)
elseif fw == 'esx' then
    RegisterNetEvent('esx:playerLoaded', function(xPlayer) setLoaded(xPlayer) end)
    RegisterNetEvent('esx:onPlayerLogout', setUnloaded)
    RegisterNetEvent('esx:setJob', function(job)
        raw.job = job
        emit('job', Bridge.NormalizeJob(job))
    end)
end

AddEventHandler('onClientResourceStart', function(resource)
    if resource ~= GetCurrentResourceName() then return end

    local loaded = false
    if Bridge.IsQB then
        loaded = LocalPlayer.state.isLoggedIn == true
    elseif fw == 'esx' then
        loaded = Bridge.Core().IsPlayerLoaded()
    end

    if loaded then setLoaded(fetchRaw()) end
end)

function Bridge.Notify(message, kind, duration)
    if Bridge.IsActive('notify') then
        exports['notify']:Notify(message, kind, duration)
    elseif Bridge.IsActive('ox_lib') then
        TriggerEvent('ox_lib:notify', { description = message, type = kind, duration = duration })
    elseif fw == 'esx' then
        Bridge.Core().ShowNotification(message, kind, duration)
    elseif Bridge.Core() then
        Bridge.Core().Functions.Notify(message, kind, duration)
    end
end

function Bridge.GetItemCount(item)
    if Bridge.Inventory == 'ox' then
        return exports.ox_inventory:Search('count', item) or 0
    end

    if fw == 'esx' then
        for _, entry in pairs(raw.inventory or {}) do
            if entry.name == item then return entry.count or 0 end
        end
        return 0
    end

    local total = 0
    for _, entry in pairs(raw.items or {}) do
        if entry.name == item then total = total + (entry.amount or entry.count or 0) end
    end
    return total
end

function Bridge.GetClosestVehicle(maxDistance, coords)
    coords = coords or GetEntityCoords(PlayerPedId())
    maxDistance = maxDistance or 5.0

    local closest, closestDist = nil, maxDistance
    for _, vehicle in ipairs(GetGamePool('CVehicle')) do
        local dist = #(coords - GetEntityCoords(vehicle))
        if dist < closestDist then
            closest, closestDist = vehicle, dist
        end
    end

    return closest, closest and closestDist
end

function Bridge.GetPlate(vehicle)
    if not vehicle or vehicle == 0 then return nil end
    return (GetVehicleNumberPlateText(vehicle):gsub('^%s*(.-)%s*$', '%1'))
end

local FRONT = 'HUD_FRONTEND_MP_SOUNDSET'
local SOUNDS = {
    nav = { 'NAV_UP_DOWN', FRONT }, sweep = { 'NAV_LEFT_RIGHT', FRONT }, tab = { 'NAV_LEFT_RIGHT', FRONT },
    select = { 'SELECT', FRONT }, back = { 'CANCEL', FRONT }, cancel = { 'CANCEL', FRONT },
    toggleOn = { 'SELECT', FRONT }, toggleOff = { 'CANCEL', FRONT }, error = { 'ERROR', FRONT },
    yes = { 'SELECT', FRONT }, no = { 'CANCEL', FRONT },
    purchase = { 'PURCHASE', 'HUD_LIQUOR_STORE_SOUNDSET' }, save = { 'PURCHASE', 'HUD_LIQUOR_STORE_SOUNDSET' },
}

function Bridge.PlaySound(name)
    local entry = SOUNDS[name]
    if entry then PlaySoundFrontend(-1, entry[1], entry[2], true) end
end

RegisterNUICallback('codera:ui:sound', function(data, cb)
    cb({})
    Bridge.PlaySound(type(data) == 'table' and data.name or nil)
end)

CreateThread(function()
    while true do
        if IsNuiFocused() then
            InvalidateIdleCam()
            InvalidateVehicleIdleCam()
            Wait(1000)
        else
            Wait(500)
        end
    end
end)

local Target = {}
Bridge.Target = Target

local picked = GetConvar('codera:target', 'auto')
if picked ~= 'auto' and picked ~= '' then
    Target.Name = picked
else
    for _, name in ipairs({ 'interact', 'ox_target', 'qb-target' }) do
        if Bridge.IsActive(name) then
            Target.Name = name
            break
        end
    end
end

local function allowed(opt, entity, distance, coords)
    if not opt.canInteract then return true end
    return opt.canInteract(entity, distance, coords, opt.args) ~= false
end

local function choose(opt, entity, coords)
    if opt.onSelect then opt.onSelect(entity, coords, opt.args) end
end

local function convert(options, style)
    local out = {}
    for i, opt in ipairs(options) do
        if style == 'ox' then
            out[i] = {
                name = opt.name or opt.label, label = opt.label, icon = opt.icon,
                distance = opt.distance, offset = opt.offset,
                canInteract = function(entity, distance, coords) return allowed(opt, entity, distance, coords) end,
                onSelect = function(data) choose(opt, data.entity, data.coords) end,
            }
        elseif style == 'qb' then
            out[i] = {
                num = i, label = opt.label, icon = opt.icon,
                canInteract = function(entity, distance) return allowed(opt, entity, distance) end,
                action = function(entity) choose(opt, entity, entity and GetEntityCoords(entity)) end,
            }
        else
            out[i] = {
                name = opt.name or opt.label, label = opt.label,
                canInteract = function(entity, coords) return allowed(opt, entity, nil, coords) end,
                action = function(entity, coords) choose(opt, entity, coords) end,
            }
        end
    end
    return out
end

local zones = {}

function Target.AddBoxZone(id, data)
    local options = data.options or {}
    local dist = data.distance or 2.0
    for _, opt in ipairs(options) do
        if opt.distance and opt.distance > dist then dist = opt.distance end
    end
    local size = data.size or vec3(1.5, 1.5, 2.0)

    if Target.Name == 'ox_target' then
        zones[id] = exports.ox_target:addBoxZone({
            name = id, coords = data.coords, size = size,
            rotation = data.rotation or 0.0, debug = data.debug,
            options = convert(options, 'ox'),
        })
    elseif Target.Name == 'qb-target' then
        exports['qb-target']:AddBoxZone(id, data.coords, size.x, size.y, {
            name = id, heading = data.rotation or 0.0, debugPoly = data.debug,
            minZ = data.coords.z - size.z / 2, maxZ = data.coords.z + size.z / 2,
        }, { options = convert(options, 'qb'), distance = dist })
        zones[id] = id
    elseif Target.Name == 'interact' then
        zones[id] = exports.interact:AddInteraction({
            id = id, name = id, coords = data.coords,
            distance = dist + 3.0, interactDst = dist,
            options = convert(options, 'interact'),
        })
    end
    return id
end

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for _, handle in pairs(zones) do
        if Target.Name == 'ox_target' then
            exports.ox_target:removeZone(handle)
        elseif Target.Name == 'qb-target' then
            exports['qb-target']:RemoveZone(handle)
        elseif Target.Name == 'interact' then
            exports.interact:RemoveInteraction(handle)
        end
    end
end)

do
local isOpen = false
local tablet = nil

function MdtUi(kind, payload)
    SendNUIMessage({ type = kind, _argsJson = json.encode({ payload == nil and false or payload }) })
end

function HasMdtAccess()
    return LocalPlayer.state.mdtAccess == true
end

function IsLawEnforcement()
    local job = Bridge.GetJob()
    local info = job and Config.Departments[job.name]
    return info ~= nil and info.category == 'Law Enforcement'
end

function StreetLabel(coords)
    coords = coords or GetEntityCoords(PlayerPedId())
    local s1, s2 = GetStreetNameAtCoord(coords.x, coords.y, coords.z)
    local street = GetStreetNameFromHashKey(s1)
    local cross = s2 ~= 0 and GetStreetNameFromHashKey(s2) or nil
    local area = GetLabelText(GetNameOfZone(coords.x, coords.y, coords.z))
    if area == 'NULL' then area = nil end
    local label = street ~= '' and street or (area or 'Los Santos')
    if cross and cross ~= '' then label = ('%s / %s'):format(label, cross) end
    return label, area
end

local function updateAccess(job)
    job = type(job) == 'table' and job.name and job or Bridge.GetJob()
    local info = job and Config.Departments[job.name]
    LocalPlayer.state:set('mdtJob', info ~= nil, true)
    LocalPlayer.state:set('mdtAccess', info ~= nil and job.onDuty ~= false, true)
end

local function startTablet()
    local cfg = Config.Tablet
    local ped = PlayerPedId()
    lib.requestAnimDict(cfg.dict)
    lib.requestModel(cfg.prop)
    tablet = CreateObject(joaat(cfg.prop), 0.0, 0.0, 0.0, true, true, false)
    AttachEntityToEntity(tablet, ped, GetPedBoneIndex(ped, cfg.bone), cfg.offset.x, cfg.offset.y, cfg.offset.z, cfg.rotation.x, cfg.rotation.y, cfg.rotation.z, true, true, false, true, 1, true)
    SetModelAsNoLongerNeeded(joaat(cfg.prop))
    if not IsPedInAnyVehicle(ped, false) then
        TaskPlayAnim(ped, cfg.dict, cfg.anim, 3.0, 3.0, -1, 49, 0, false, false, false)
    end
end

local function stopTablet()
    StopAnimTask(PlayerPedId(), Config.Tablet.dict, Config.Tablet.anim, 2.0)
    if tablet and DoesEntityExist(tablet) then DeleteEntity(tablet) end
    tablet = nil
end

local function close()
    if not isOpen then return end
    isOpen = false
    SetNuiFocus(false, false)
    stopTablet()
    MdtUi('mdt:close')
end

local opening = false

local function open(page)
    if isOpen or opening or IsPauseMenuActive() or IsEntityDead(PlayerPedId()) then return end
    opening = true
    local allowed = lib.callback.await('mdt:canOpen', false)
    opening = false
    if not allowed then
        return Bridge.Notify('You do not have access to the MDT.', 'error')
    end
    if isOpen then return end
    isOpen = true
    SetNuiFocus(true, true)
    startTablet()
    MdtUi('mdt:open', type(page) == 'table' and page or nil)
end

function OpenMdt(page)
    open(page)
end

function IsMdtOpen()
    return isOpen
end

RegisterNetEvent('mdt:client:open', function(page) open(type(page) == 'table' and page.page and page or nil) end)
RegisterCommand('mdt', function() open() end, false)
exports('Open', open)
exports('Close', close)

RegisterNUICallback('close', function(_, cb)
    cb(true)
    close()
end)

local SERVER = {
    'session', 'dashboard',
    'announcements:list', 'announcements:create', 'announcements:delete',
    'citizens:list', 'citizens:get', 'citizens:save',
    'staff:list', 'staff:get', 'staff:save',
    'ranks:list', 'ranks:save', 'ranks:delete',
    'training:list', 'training:save', 'training:delete',
    'history:list', 'history:add',
    'records:list', 'records:get', 'records:save', 'records:delete', 'records:share', 'records:shared',
    'charges:list', 'charges:save', 'charges:delete',
    'warrants:list', 'warrants:void', 'warrants:extend',
    'bolos:list', 'bolos:save', 'bolos:toggle', 'bolos:delete',
    'calendar:list', 'calendar:save', 'calendar:delete',
    'vehicles:list', 'vehicles:get', 'vehicles:save',
    'gallery:list', 'gallery:caption', 'gallery:delete',
    'evidence:list', 'evidence:move', 'evidence:delete', 'evidence:bags', 'evidence:inspect', 'evidence:get',
    'search:people', 'search:records',
    'justice:process', 'justice:jailed', 'justice:release', 'bracelet:set', 'dispatch:duty',
    'camera:finish',
}

for _, name in ipairs(SERVER) do
    RegisterNUICallback(name, function(data, cb)
        cb(lib.callback.await('mdt:' .. name, false, type(data) == 'table' and data or {}) or {})
    end)
end

RegisterNUICallback('vehicle:names', function(data, cb)
    local out = {}
    for _, model in ipairs(type(data) == 'table' and data.models or {}) do
        local hash = tonumber(model) or joaat(tostring(model))
        local name = GetDisplayNameFromVehicleModel(hash)
        local label = GetLabelText(name)
        out[tostring(model)] = (label ~= 'NULL' and label) or (name ~= 'CARNOTFOUND' and name) or tostring(model)
    end
    cb(out)
end)

RegisterNUICallback('waypoint', function(data, cb)
    local x, y = tonumber(data and data.x), tonumber(data and data.y)
    if x and y then
        SetNewWaypoint(x, y)
        Bridge.Notify('Waypoint set.', 'inform')
    end
    cb(true)
end)

CreateThread(function()
    while true do
        if isOpen then
            DisableControlAction(0, 1, true)
            DisableControlAction(0, 2, true)
            DisableControlAction(0, 24, true)
            DisableControlAction(0, 25, true)
            DisableControlAction(0, 200, true)
            if IsEntityDead(PlayerPedId()) then close() end
            Wait(0)
        else
            Wait(500)
        end
    end
end)

AddEventHandler('mdt:client:refreshAccess', function()
    SetTimeout(400, updateAccess)
    SetTimeout(1500, updateAccess)
end)

Bridge.On('loaded', function() updateAccess() end)
Bridge.On('job', updateAccess)
Bridge.On('unloaded', function()
    close()
    LocalPlayer.state:set('mdtJob', false, true)
    LocalPlayer.state:set('mdtAccess', false, true)
end)

CreateThread(function()
    while not Bridge.IsLoggedIn() do Wait(1000) end
    updateAccess()
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if isOpen then SetNuiFocus(false, false) end
    stopTablet()
end)
end

do
local cfg = Config.Camera
local BLOCKED = { 14, 15, 16, 17, 22, 23, 24, 25, 37, 44, 45, 47, 140, 141, 142, 143, 257, 263, 264, 199, 200, 177, 245 }
local BASE_FOV = 60.0

local Cam = { active = false, cam = nil, zoom = 1.0, flash = false, flashUntil = 0, prop = nil }

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function sync()
    MdtUi('camera:sync', { active = Cam.active, zoom = Cam.zoom, flash = Cam.flash, max = cfg.zoomMax })
end

local function direction(rot)
    local pitch, yaw = math.rad(rot.x), math.rad(rot.z)
    local flat = math.abs(math.cos(pitch))
    return vector3(-math.sin(yaw) * flat, math.cos(yaw) * flat, math.sin(pitch))
end

local function attachProp(ped)
    lib.requestModel('prop_pap_camera_01')
    Cam.prop = CreateObject(`prop_pap_camera_01`, 0.0, 0.0, 0.0, true, true, false)
    AttachEntityToEntity(Cam.prop, ped, GetPedBoneIndex(ped, 28422), 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, true, true, false, true, 1, true)
    SetModelAsNoLongerNeeded(`prop_pap_camera_01`)
    lib.requestAnimDict('amb@world_human_paparazzi@male@base')
    TaskPlayAnim(ped, 'amb@world_human_paparazzi@male@base', 'base', 3.0, 3.0, -1, 49, 0, false, false, false)
end

local function stop()
    if not Cam.active then return end
    Cam.active = false
    if Cam.cam and DoesCamExist(Cam.cam) then
        RenderScriptCams(false, true, 250, true, true)
        DestroyCam(Cam.cam, false)
    end
    Cam.cam = nil
    local ped = PlayerPedId()
    StopAnimTask(ped, 'amb@world_human_paparazzi@male@base', 'base', 2.0)
    if Cam.prop and DoesEntityExist(Cam.prop) then DeleteEntity(Cam.prop) end
    Cam.prop = nil
    ResetEntityAlpha(ped)
    DisplayRadar(true)
    TriggerEvent('hud:client:setVisible', true)
    MdtUi('camera:close')
    sync()
end

local function place(ped)
    local view = GetGameplayCamRot(2)
    local head = GetPedBoneCoords(ped, 31086, 0.0, 0.0, 0.0)
    local at = head + direction(view) * 0.35 + vector3(0.0, 0.0, 0.04)
    SetCamCoord(Cam.cam, at.x, at.y, at.z)
    SetCamRot(Cam.cam, view.x, 0.0, view.z, 2)
    SetCamFov(Cam.cam, clamp(BASE_FOV / Cam.zoom, 6.0, 90.0))
    if not IsPedInAnyVehicle(ped, false) then
        local diff = ((view.z - GetEntityHeading(ped) + 540.0) % 360.0) - 180.0
        if math.abs(diff) > 2.0 then SetEntityHeading(ped, GetEntityHeading(ped) + diff * 0.2) end
    end
    SetEntityAlpha(ped, 0, false)
end

local function loop()
    while Cam.active do
        local ped = PlayerPedId()
        if IsEntityDead(ped) or Bridge.GetItemCount(cfg.item) < 1 then
            stop()
            break
        end
        for i = 1, #BLOCKED do DisableControlAction(0, BLOCKED[i], true) end
        HideHudAndRadarThisFrame()
        place(ped)
        if IsDisabledControlJustPressed(0, 24) then MdtUi('camera:shutter') end
        if IsDisabledControlJustPressed(0, 15) then
            Cam.zoom = clamp(Cam.zoom * 1.15, cfg.zoomMin, cfg.zoomMax)
            sync()
        elseif IsDisabledControlJustPressed(0, 14) then
            Cam.zoom = clamp(Cam.zoom / 1.15, cfg.zoomMin, cfg.zoomMax)
            sync()
        end
        if IsDisabledControlJustPressed(0, 23) then
            Cam.flash = not Cam.flash
            Bridge.PlaySound('nav')
            sync()
        end
        if IsDisabledControlJustPressed(0, 200) or IsDisabledControlJustPressed(0, 177) or IsDisabledControlJustPressed(0, 25) then
            stop()
            break
        end
        if GetGameTimer() < Cam.flashUntil then
            local from = GetCamCoord(Cam.cam)
            local dir = direction(GetCamRot(Cam.cam, 2))
            DrawSpotLight(from.x, from.y, from.z, dir.x, dir.y, dir.z, 255, 255, 255, 40.0, 25.0, 0.0, 80.0, 1.0)
        end
        Wait(0)
    end
end

local function start()
    if Cam.active or IsEntityDead(PlayerPedId()) then return end
    if IsMdtOpen() then return end
    local ped = PlayerPedId()
    Cam.active, Cam.zoom = true, 1.0
    TriggerEvent('hud:client:setVisible', false)
    DisplayRadar(false)
    attachProp(ped)
    Cam.cam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    SetCamNearClip(Cam.cam, 0.05)
    place(ped)
    SetCamActive(Cam.cam, true)
    RenderScriptCams(true, true, 250, true, true)
    MdtUi('camera:open', { flash = Cam.flash, max = cfg.zoomMax })
    sync()
    CreateThread(loop)
end

exports('useCamera', function()
    if Cam.active then return stop() end
    start()
end)

RegisterNetEvent('mdt:client:camera', function()
    if Cam.active then return stop() end
    start()
end)

RegisterNUICallback('camera:close', function(_, cb)
    stop()
    cb(true)
end)

RegisterNUICallback('camera:flash', function(_, cb)
    if Cam.flash then Cam.flashUntil = GetGameTimer() + 280 end
    cb({ ok = true, flash = Cam.flash })
end)

RegisterNUICallback('camera:shot', function(_, cb)
    PlaySoundFrontend(-1, 'Camera_Shoot', 'Phone_Soundset_Franklin', true)
    cb(true)
end)

RegisterNUICallback('camera:ticket', function(_, cb)
    local endpoint = GetCurrentServerEndpoint()
    local ticket = lib.callback.await('mdt:camera:ticket', false, { endpoint = endpoint, location = (StreetLabel()) }) or {}
    if ticket.ok then
        ticket.uploadUrl = ('http://%s/%s/upload/%s'):format(endpoint, GetCurrentResourceName(), ticket.token)
    end
    cb(ticket)
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then stop() end
end)
end

do
local cfg = Config.Dispatch
local blips = {}
local eligible = {}
for _, job in ipairs(cfg.jobs) do eligible[job] = true end

local function onDispatch()
    local job = Bridge.GetJob()
    return job and eligible[job.name] and job.onDuty ~= false
end

local COMPASS = { 'Northbound', 'Northwestbound', 'Westbound', 'Southwestbound', 'Southbound', 'Southeastbound', 'Eastbound', 'Northeastbound' }

local function where(extra)
    local ped = PlayerPedId()
    local street, area = StreetLabel(GetEntityCoords(ped))
    local out = extra or {}
    out.street = street
    out.area = area
    out.direction = COMPASS[(math.floor((GetEntityHeading(ped) + 22.5) / 45.0) % 8) + 1]
    return out
end

local function removeBlip(id)
    local entry = blips[id]
    if not entry then return end
    if DoesBlipExist(entry.blip) then RemoveBlip(entry.blip) end
    if entry.radius and DoesBlipExist(entry.radius) then RemoveBlip(entry.radius) end
    blips[id] = nil
end

local function addBlip(alert)
    removeBlip(alert.id)
    local c = alert.coords
    local blip = AddBlipForCoord(c.x, c.y, c.z)
    SetBlipSprite(blip, alert.blip and alert.blip.sprite or 161)
    SetBlipColour(blip, alert.blip and alert.blip.color or 3)
    SetBlipScale(blip, 1.0)
    SetBlipAsShortRange(blip, false)
    if alert.priority then SetBlipFlashes(blip, true) end
    local name = alert.message and ('%s Message'):format(alert.code) or alert.title
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(name)
    EndTextCommandSetBlipName(blip)
    local tagged = LocalPlayer.state.mapLabels
    tagged = type(tagged) == 'table' and tagged or {}
    if tagged[name] ~= 'dispatch' then
        tagged[name] = 'dispatch'
        LocalPlayer.state:set('mapLabels', tagged, false)
    end
    local radius = AddBlipForRadius(c.x, c.y, c.z, 60.0)
    SetBlipColour(radius, alert.blip and alert.blip.color or 3)
    SetBlipAlpha(radius, 90)
    blips[alert.id] = { blip = blip, radius = radius, expires = GetGameTimer() + (alert.blip and alert.blip.seconds or cfg.blipSeconds) * 1000 }
end

CreateThread(function()
    while true do
        Wait(2000)
        local now = GetGameTimer()
        for id, entry in pairs(blips) do
            if now > entry.expires then removeBlip(id) end
        end
    end
end)

RegisterNetEvent('mdt:client:dispatch', function(kind, payload)
    if not onDispatch() then return end
    if kind == 'alert' and type(payload) == 'table' then
        addBlip(payload)
        if payload.priority then
            PlaySoundFrontend(-1, 'Beep_Red', 'DLC_HEIST_HACKING_SNAKE_SOUNDS', true)
        else
            PlaySoundFrontend(-1, 'Event_Start_Text', 'GTAO_FM_Events_Soundset', true)
        end
        MdtUi('dispatch:alert', payload)
    elseif kind == 'update' and type(payload) == 'table' and payload.status == 'resolved' then
        removeBlip(payload.id)
        MdtUi('dispatch:resolved', payload.id)
    elseif kind == 'assigned' and type(payload) == 'table' then
        local c = payload.coords
        SetNewWaypoint(c.x, c.y)
        Bridge.Notify(('You were assigned to #%d %s.'):format(payload.id, payload.title), 'inform')
    end
end)

RegisterNUICallback('dispatch:respond', function(data, cb)
    local x, y = tonumber(data and data.x), tonumber(data and data.y)
    if x and y then SetNewWaypoint(x, y) end
    if data and data.id then lib.callback.await('mdt:dispatch:attach', false, { id = data.id }) end
    cb(true)
end)

local lastAlert = nil

RegisterNetEvent('mdt:client:respondLast', function()
    if not lastAlert then return end
    local c = lastAlert.coords
    SetNewWaypoint(c.x, c.y)
    lib.callback.await('mdt:dispatch:attach', false, { id = lastAlert.id })
end)

AddEventHandler('mdt:client:dispatch', function(kind, payload)
    if kind == 'alert' and type(payload) == 'table' then lastAlert = payload end
end)

lib.addKeybind({
    name = 'mdt_respond',
    description = 'Respond to the latest dispatch alert',
    defaultKey = 'J',
    onPressed = function()
        if onDispatch() and lastAlert and not IsMdtOpen() and not IsNuiFocused() then
            TriggerEvent('mdt:client:respondLast')
            Bridge.Notify(('Responding to #%d.'):format(lastAlert.id), 'success')
        end
    end,
})

local function describe(ped)
    local gender = IsPedMale(ped) and 'Male' or 'Female'
    local veh = GetVehiclePedIsIn(ped, false)
    local vehicle, plate, color
    if veh ~= 0 then
        local model = GetEntityModel(veh)
        local label = GetLabelText(GetDisplayNameFromVehicleModel(model))
        vehicle = label ~= 'NULL' and label or GetDisplayNameFromVehicleModel(model)
        plate = GetVehicleNumberPlateText(veh)
        local primary = GetVehicleColours(veh)
        color = tostring(primary)
    end
    return gender, vehicle, plate, color
end

local WEAPON_CLASS = {
    [416676503] = 'Pistol', [-957766203] = 'SMG', [860033945] = 'Shotgun', [970310034] = 'Assault Rifle',
    [1159398588] = 'Light Machine Gun', [-1212426201] = 'Sniper Rifle', [-1569042529] = 'Heavy Weapon',
}

CreateThread(function()
    local lastShot = 0
    while true do
        local ped = PlayerPedId()
        if IsPedShooting(ped) then
            local _, weapon = GetCurrentPedWeapon(ped, true)
            local silenced = IsPedCurrentWeaponSilenced(ped)
            local group = GetWeapontypeGroup(weapon)
            local now = GetGameTimer()
            if WEAPON_CLASS[group] then TriggerEvent('mdt:client:shot', weapon, WEAPON_CLASS[group]) end
            if WEAPON_CLASS[group] and not silenced and not IsLawEnforcement() and now - lastShot > cfg.shotCooldown * 1000 then
                lastShot = now
                local gender, vehicle, plate, color = describe(ped)
                TriggerServerEvent('mdt:server:alert', vehicle and 'shotsvehicle' or 'shots', where({
                    weapon = WEAPON_CLASS[group],
                    gender = gender,
                    vehicle = vehicle,
                    plate = plate,
                    color = color,
                    description = vehicle and ('Shots fired from a vehicle (%s)'):format(vehicle) or nil,
                }))
            end
            Wait(0)
        else
            Wait(IsPedArmed(ped, 4) and 0 or 400)
        end
    end
end)

local wasDead = false

CreateThread(function()
    while true do
        Wait(1000)
        local dead = IsEntityDead(PlayerPedId()) or LocalPlayer.state.isDead == true or LocalPlayer.state.dead == true
        if dead and not wasDead and cfg.autoDownAlert then
            local job = Bridge.GetJob()
            local info = job and Config.Departments[job.name]
            if info and job.onDuty ~= false then
                TriggerServerEvent('mdt:server:alert', info.category == 'Medical' and 'emsdown' or 'officerdown', where())
            end
        end
        wasDead = dead
    end
end)

RegisterCommand('panic', function()
    local job = Bridge.GetJob()
    if not job or not eligible[job.name] then return end
    TriggerServerEvent('mdt:server:alert', 'panic', where())
    Bridge.Notify('Panic button pressed.', 'error')
end, false)

RegisterCommand('911', function(_, args)
    local message = table.concat(args, ' ')
    if message == '' then return Bridge.Notify('Usage: /911 [message]', 'error') end
    local here = where()
    TriggerServerEvent('mdt:server:call', '911', message, here.street, here.area)
end, false)

RegisterCommand('311', function(_, args)
    local message = table.concat(args, ' ')
    if message == '' then return Bridge.Notify('Usage: /311 [message]', 'error') end
    local here = where()
    TriggerServerEvent('mdt:server:call', '311', message, here.street, here.area)
end, false)

RegisterNetEvent('mdt:client:alertResolved', function(id) removeBlip(id) end)

AddEventHandler('mdt:client:clearDispatchBlips', function()
    for id in pairs(blips) do removeBlip(id) end
end)

RegisterNetEvent('mdt:client:dispatchSetting', function(key, value)
    if type(key) ~= 'string' then return end
    cfg[key] = value
    if key == 'jobs' then
        eligible = {}
        for _, job in ipairs(value) do eligible[job] = true end
    end
end)

Bridge.On('job', function()
    if not onDispatch() then
        for id in pairs(blips) do removeBlip(id) end
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for id in pairs(blips) do removeBlip(id) end
end)
end

do
local cfg = Config.Evidence
local drops = {}
local AMMO = {
    Pistol = '9mm Rounds', SMG = '.45 ACP Rounds', Shotgun = '12 Gauge Shells', ['Assault Rifle'] = '5.56 Rounds',
    ['Light Machine Gun'] = '7.62 Rounds', ['Sniper Rifle'] = '.50 BMG Rounds', ['Heavy Weapon'] = 'Explosive Ordnance',
}

local function weaponLabel(hash)
    if Bridge.Inventory == 'ox' then
        local ok, current = pcall(function() return exports.ox_inventory:getCurrentWeapon() end)
        if ok and type(current) == 'table' then
            return current.label or current.name, current.metadata and current.metadata.serial
        end
    end
    return nil, nil
end

local lastCasing = 0

AddEventHandler('mdt:client:shot', function(weapon, class)
    local now = GetGameTimer()
    if now - lastCasing < 1000 then return end
    lastCasing = now
    local ped = PlayerPedId()
    local label, serial = weaponLabel(weapon)
    local coords = GetOffsetFromEntityInWorldCoords(ped, 0.35, 0.4, 0.0)
    local found, ground = GetGroundZFor_3dCoord(coords.x, coords.y, coords.z + 1.0, false)
    TriggerServerEvent('mdt:server:casing', {
        coords = { x = coords.x, y = coords.y, z = found and ground or (coords.z - 0.95) },
        weapon = label or class,
        ammo = AMMO[class] or 'Unknown Rounds',
        serial = serial,
        street = (StreetLabel(coords)),
    })
end)

AddEventHandler('gameEventTriggered', function(name, args)
    if name ~= 'CEventNetworkEntityDamage' then return end
    local victim = args[1]
    if victim ~= PlayerPedId() then return end
    if GetEntityHealth(victim) < GetEntityMaxHealth(victim) - 10 then
        TriggerServerEvent('mdt:server:blood', { street = (StreetLabel()) })
    end
end)

RegisterNetEvent('mdt:client:evidenceDrop', function(drop)
    if type(drop) == 'table' and drop.id then drops[drop.id] = drop end
end)

RegisterNetEvent('mdt:client:evidenceGone', function(id)
    drops[id] = nil
end)

local function canSee(ped)
    local _, weapon = GetCurrentPedWeapon(ped, true)
    return weapon == cfg.flashlight and (IsPlayerFreeAiming(PlayerId()) or IsFlashLightOn(ped))
end

local collecting = false
local prompt = false

local function setPrompt(text)
    if text and not prompt then
        lib.showTextUI(text)
        prompt = true
    elseif not text and prompt then
        lib.hideTextUI()
        prompt = false
    end
end

CreateThread(function()
    while true do
        local wait = 1000
        if IsLawEnforcement() and next(drops) then
            local ped = PlayerPedId()
            if canSee(ped) then
                wait = 0
                local me = GetEntityCoords(ped)
                local nearest, nearestDist
                for id, d in pairs(drops) do
                    local at = vector3(d.coords.x, d.coords.y, d.coords.z)
                    local dist = #(me - at)
                    if dist <= cfg.viewDistance then
                        if d.kind == 'blood' then
                            DrawMarker(23, at.x, at.y, at.z + 0.03, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.18, 0.18, 0.05, 165, 18, 30, 210, false, false, 2, false, nil, nil, false)
                        else
                            DrawMarker(25, at.x, at.y, at.z + 0.03, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.14, 0.14, 0.05, 226, 182, 64, 220, false, false, 2, false, nil, nil, false)
                        end
                        if dist <= cfg.pickupDistance and (not nearestDist or dist < nearestDist) then nearest, nearestDist = id, dist end
                    end
                end
                if nearest and not collecting then
                    local d = drops[nearest]
                    setPrompt(('[E] Collect %s'):format(d.kind == 'blood' and 'blood sample' or 'bullet casing'))
                    if IsControlJustPressed(0, 38) then
                        collecting = true
                        setPrompt(nil)
                        CreateThread(function()
                            if lib.progressBar({ duration = 2500, label = 'Bagging evidence', canCancel = true, disable = { move = true, combat = true, car = true }, anim = { dict = 'pickup_object', clip = 'pickup_low' } }) then
                                local result = lib.callback.await('mdt:evidence:collect', false, nearest) or {}
                                if result.ok then
                                    drops[nearest] = nil
                                    Bridge.Notify(('Collected %s (#%d).'):format(result.label, result.id), 'success')
                                elseif result.error then
                                    Bridge.Notify(result.error, 'error')
                                end
                            end
                            collecting = false
                        end)
                    end
                else
                    setPrompt(nil)
                end
            else
                setPrompt(nil)
            end
        else
            setPrompt(nil)
        end
        Wait(wait)
    end
end)

local function refresh()
    if not IsLawEnforcement() then
        drops = {}
        return
    end
    drops = {}
    for _, d in ipairs(lib.callback.await('mdt:evidence:drops', false) or {}) do drops[d.id] = d end
end

Bridge.On('loaded', function() CreateThread(refresh) end)
Bridge.On('job', function() CreateThread(refresh) end)

CreateThread(function()
    while not Bridge.IsLoggedIn() do Wait(1000) end
    refresh()
end)

local inspecting = false

function OpenInspection()
    if inspecting or not IsLawEnforcement() then return end
    inspecting = true
    TriggerServerEvent('mdt:server:inspecting', true)
    Wait(200)
    SetNuiFocus(true, true)
    MdtUi('inspect:open')
end

local function closeInspection()
    if not inspecting then return end
    inspecting = false
    SetNuiFocus(false, false)
    TriggerServerEvent('mdt:server:inspecting', false)
    MdtUi('inspect:close')
end

RegisterNUICallback('inspect:close', function(_, cb)
    closeInspection()
    cb(true)
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if prompt then lib.hideTextUI() end
    if inspecting then SetNuiFocus(false, false) end
end)
end

do
local cfg = Config.Jail
local jailed = false
local remaining = 0
local months = 0

local function teleport(coords, heading)
    local ped = PlayerPedId()
    DoScreenFadeOut(500)
    while not IsScreenFadedOut() do Wait(10) end
    RequestCollisionAtCoord(coords.x, coords.y, coords.z)
    SetEntityCoords(ped, coords.x, coords.y, coords.z, false, false, false, false)
    if heading then SetEntityHeading(ped, heading) end
    local waited = 0
    while not HasCollisionLoadedAroundEntity(ped) and waited < 3000 do
        Wait(50)
        waited = waited + 50
    end
    Wait(300)
    DoScreenFadeIn(700)
end

local function sync()
    MdtUi('jail:state', { jailed = jailed, remaining = remaining, months = months })
end

local function begin(data)
    remaining = tonumber(data.remaining) or 0
    months = tonumber(data.months) or 0
    if remaining <= 0 then return end
    local wasJailed = jailed
    jailed = true
    sync()
    if not wasJailed then
        local cell = cfg.cells[math.random(1, #cfg.cells)]
        local ped = PlayerPedId()
        if IsPedInAnyVehicle(ped, false) then TaskLeaveVehicle(ped, GetVehiclePedIsIn(ped, false), 16) Wait(500) end
        teleport(cell.xyz, cell.w)
        Bridge.Notify(('You were sentenced to %d months.'):format(months), 'error', 8000)
        CreateThread(function()
            while jailed do
                local ped = PlayerPedId()
                if #(GetEntityCoords(ped) - cfg.yard) > cfg.radius then
                    local cell = cfg.cells[math.random(1, #cfg.cells)]
                    teleport(cell.xyz, cell.w)
                    Bridge.Notify('You cannot leave the prison.', 'error')
                end
                Wait(2000)
            end
        end)
        CreateThread(function()
            while jailed do
                Wait(1000)
                if remaining > 0 then
                    remaining = remaining - 1
                    sync()
                end
            end
        end)
    end
end

RegisterNetEvent('mdt:client:jail', function(data)
    if type(data) == 'table' then begin(data) end
end)

RegisterNetEvent('mdt:client:jailTime', function(seconds)
    remaining = tonumber(seconds) or remaining
    sync()
end)

RegisterNetEvent('mdt:client:release', function(silent)
    if not jailed then return end
    jailed = false
    remaining = 0
    sync()
    teleport(cfg.release.xyz, cfg.release.w)
    if not silent then Bridge.Notify('You have served your sentence.', 'success', 6000) end
end)

local function resume()
    local row = lib.callback.await('mdt:jail:status', false)
    if row and tonumber(row.remaining) and tonumber(row.remaining) > 0 then begin(row) end
end

Bridge.On('loaded', function() CreateThread(resume) end)

CreateThread(function()
    while not Bridge.IsLoggedIn() do Wait(1000) end
    resume()
end)

exports('IsJailed', function() return jailed end)
end

do
local cfg = Config.Radar
local KVP = 'mdt:radar'

local radar = {
    on = false,
    settings = { fastLimit = 80, units = 'mph', plates = true, beep = true, front = true, rear = true },
    lock = { front = nil, rear = nil },
    fast = { front = 0, rear = 0 },
}

do
    local raw = GetResourceKvpString(KVP)
    if raw then
        local ok, saved = pcall(json.decode, raw)
        if ok and type(saved) == 'table' then
            for k, v in pairs(saved) do if radar.settings[k] ~= nil and type(v) == type(radar.settings[k]) then radar.settings[k] = v end end
        end
    end
end

local function isPoliceVehicle(vehicle)
    if vehicle == 0 then return false end
    if GetVehicleClass(vehicle) == 18 then return true end
    return Entity(vehicle).state.pdFleet == true
end

local function currentVehicle()
    local ped = PlayerPedId()
    local vehicle = GetVehiclePedIsIn(ped, false)
    if vehicle ~= 0 then return vehicle end
    local closest = Bridge.GetClosestVehicle(4.0)
    return closest or 0
end

CreateThread(function()
    while true do
        local ped = PlayerPedId()
        local vehicle = GetVehiclePedIsIn(ped, false)
        local inPolice = vehicle ~= 0 and IsLawEnforcement() and isPoliceVehicle(vehicle)
        if (LocalPlayer.state.mdtVehicle == true) ~= inPolice then LocalPlayer.state:set('mdtVehicle', inPolice, false) end
        if radar.on and not inPolice then
            radar.on = false
            MdtUi('radar:state', { on = false })
        end
        Wait(750)
    end
end)

local function keys(plate)
    TriggerEvent('vehiclekeys:client:SetOwner', plate)
    TriggerServerEvent('qb-vehiclekeys:server:AcquireVehicleKeys', plate)
end

RegisterNetEvent('mdt:client:syncFob', function()
    local vehicle = currentVehicle()
    if vehicle == 0 then return Bridge.Notify('No vehicle nearby.', 'error') end
    local result = lib.callback.await('mdt:vehicle:syncFob', false, { net = NetworkGetNetworkIdFromEntity(vehicle) }) or {}
    if not result.ok then return Bridge.Notify(result.error or 'The fob could not be synced.', 'error') end
    keys(result.plate)
    SetVehicleDoorsLocked(vehicle, 1)
    PlaySoundFrontend(-1, 'Remote_Control_Fob', 'PI_Menu_Sounds', true)
    Bridge.Notify(('Fob synced to %s.'):format(result.plate), 'success')
end)

RegisterNetEvent('mdt:client:clearFobs', function()
    local vehicle = currentVehicle()
    if vehicle == 0 then return Bridge.Notify('No vehicle nearby.', 'error') end
    local result = lib.callback.await('mdt:vehicle:clearFobs', false, { net = NetworkGetNetworkIdFromEntity(vehicle) }) or {}
    Bridge.Notify(result.ok and 'Every other fob was cleared from this vehicle.' or (result.error or 'Fobs could not be cleared.'), result.ok and 'success' or 'error')
end)

exports('HasFob', function(vehicle)
    local fobs = Entity(vehicle).state.fobs
    return type(fobs) == 'table' and fobs[tostring(GetPlayerServerId(PlayerId()))] == true
end)

RegisterNetEvent('mdt:client:inspectHealth', function()
    local vehicle = currentVehicle()
    if vehicle == 0 then return Bridge.Notify('No vehicle nearby.', 'error') end
    local tyres = {}
    for _, wheel in ipairs({ 0, 1, 4, 5 }) do
        tyres[#tyres + 1] = IsVehicleTyreBurst(vehicle, wheel, false) and 'Burst' or 'OK'
    end
    MdtUi('vehicle:health', {
        plate = Bridge.GetPlate(vehicle),
        engine = math.floor(math.max(0, GetVehicleEngineHealth(vehicle)) / 10),
        body = math.floor(math.max(0, GetVehicleBodyHealth(vehicle)) / 10),
        tank = math.floor(math.max(0, GetVehiclePetrolTankHealth(vehicle)) / 10),
        fuel = math.floor(GetVehicleFuelLevel(vehicle)),
        tyres = tyres,
    })
end)

RegisterNetEvent('mdt:client:checkBracelets', function()
    local result = lib.callback.await('mdt:vehicle:bracelets', false, {}) or {}
    MdtUi('vehicle:bracelets', { list = result.list or {} })
end)

local function findVehicle(origin, direction, range, ignore)
    local to = origin + direction * range
    local ray = StartShapeTestCapsule(origin.x, origin.y, origin.z, to.x, to.y, to.z, 2.2, 2, ignore, 7)
    local _, hit, _, _, entity = GetShapeTestResult(ray)
    if hit == 1 and entity ~= 0 and IsEntityAVehicle(entity) then return entity end
    return nil
end

local function document(side)
    local ped = PlayerPedId()
    local vehicle = GetVehiclePedIsIn(ped, false)
    if vehicle == 0 then return end
    local forward = GetEntityForwardVector(vehicle)
    local dir = side == 'front' and forward or -forward
    local origin = GetOffsetFromEntityInWorldCoords(vehicle, 0.0, side == 'front' and 2.6 or -2.6, 0.4)
    local target = findVehicle(origin, dir, 25.0, vehicle)
    if not target then return Bridge.Notify(('No vehicle %s you.'):format(side == 'front' and 'in front of' or 'behind'), 'error') end
    local plate = Bridge.GetPlate(target)
    local model = GetDisplayNameFromVehicleModel(GetEntityModel(target))
    local label = GetLabelText(model)
    PlaySoundFrontend(-1, 'Camera_Shoot', 'Phone_Soundset_Franklin', true)
    local result = lib.callback.await('mdt:vehicle:plate', false, { plate = plate }) or {}
    result.model = label ~= 'NULL' and label or model
    result.side = side
    result.plate = plate
    MdtUi('plate:result', result)
end

RegisterNetEvent('mdt:client:documentRear', function() document('rear') end)
RegisterNetEvent('mdt:client:documentFront', function() document('front') end)

local function speedOf(entity)
    local v = GetEntitySpeed(entity)
    return math.floor((radar.settings.units == 'kmh' and v * 3.6 or v * 2.236936) + 0.5)
end

local function scan(vehicle, side)
    local forward = GetEntityForwardVector(vehicle)
    local dir = side == 'front' and forward or -forward
    local origin = GetOffsetFromEntityInWorldCoords(vehicle, 0.0, side == 'front' and 3.0 or -3.0, 0.3)
    local target = findVehicle(origin, dir, cfg.range, vehicle)
    if not target then return nil end
    local tv, pv = GetEntityVelocity(target), GetEntityVelocity(vehicle)
    local toTarget = GetEntityCoords(target) - GetEntityCoords(vehicle)
    local len = #toTarget
    local closing = false
    if len > 0.01 then
        local n = toTarget / len
        closing = ((tv.x - pv.x) * n.x + (tv.y - pv.y) * n.y + (tv.z - pv.z) * n.z) < -0.3
    end
    local moving = #tv > 0.5
    local same = moving and (tv.x * forward.x + tv.y * forward.y) >= 0
    return {
        speed = speedOf(target),
        plate = radar.settings.plates and Bridge.GetPlate(target) or nil,
        same = moving and same or nil,
        opp = moving and not same or nil,
        closing = moving and closing or nil,
        away = moving and not closing or nil,
        entity = target,
    }
end

local function radarLoop()
    local beepAt = 0
    while radar.on do
        local vehicle = GetVehiclePedIsIn(PlayerPedId(), false)
        if vehicle == 0 then break end
        local state = { on = true, units = radar.settings.units, patrol = speedOf(vehicle), lock = {} }
        for _, side in ipairs({ 'front', 'rear' }) do
            if radar.settings[side] then
                local hit = scan(vehicle, side)
                if hit then
                    if hit.speed > (radar.fast[side] or 0) then radar.fast[side] = hit.speed end
                    if hit.speed >= radar.settings.fastLimit and radar.settings.beep and GetGameTimer() > beepAt then
                        PlaySoundFrontend(-1, 'Beep_Red', 'DLC_HEIST_HACKING_SNAKE_SOUNDS', true)
                        beepAt = GetGameTimer() + 2500
                    end
                    hit.entity = nil
                    hit.fast = radar.fast[side]
                    hit.over = hit.speed >= radar.settings.fastLimit
                end
                state[side] = hit or { speed = nil, fast = radar.fast[side] }
                state[side].xmit = true
                state.lock[side] = radar.lock[side]
            end
        end
        MdtUi('radar:state', state)
        Wait(200)
    end
    radar.on = false
    MdtUi('radar:state', { on = false })
end

RegisterNetEvent('mdt:client:toggleRadar', function()
    if not radar.on and LocalPlayer.state.mdtVehicle ~= true then return end
    radar.on = not radar.on
    radar.lock = { front = nil, rear = nil }
    radar.fast = { front = 0, rear = 0 }
    Bridge.PlaySound(radar.on and 'toggleOn' or 'toggleOff')
    if radar.on then CreateThread(radarLoop) else MdtUi('radar:state', { on = false }) end
end)

local function lockSide(side)
    if not radar.on then return end
    if radar.lock[side] then
        radar.lock[side] = nil
    else
        local vehicle = GetVehiclePedIsIn(PlayerPedId(), false)
        local hit = vehicle ~= 0 and scan(vehicle, side)
        if hit then radar.lock[side] = { speed = hit.speed, plate = hit.plate } end
    end
    Bridge.PlaySound('nav')
end

lib.addKeybind({ name = 'mdt_radar_front', description = 'Radar: lock front', defaultKey = 'NUMPAD8', onPressed = function() lockSide('front') end })
lib.addKeybind({ name = 'mdt_radar_rear', description = 'Radar: lock rear', defaultKey = 'NUMPAD2', onPressed = function() lockSide('rear') end })
lib.addKeybind({
    name = 'mdt_radar_reset',
    description = 'Radar: reset fast speeds',
    defaultKey = 'NUMPAD5',
    onPressed = function()
        radar.fast = { front = 0, rear = 0 }
        radar.lock = { front = nil, rear = nil }
    end,
})

local settingsOpen = false

RegisterNetEvent('mdt:client:radarSettings', function()
    if settingsOpen then return end
    settingsOpen = true
    SetNuiFocus(true, true)
    MdtUi('radar:settings', radar.settings)
end)

RegisterNUICallback('radar:settings', function(data, cb)
    if type(data) == 'table' and type(data.settings) == 'table' then
        local s = data.settings
        radar.settings.fastLimit = math.max(5, math.min(250, math.floor(tonumber(s.fastLimit) or radar.settings.fastLimit)))
        radar.settings.units = s.units == 'kmh' and 'kmh' or 'mph'
        radar.settings.plates = s.plates == true
        radar.settings.beep = s.beep == true
        radar.settings.front = s.front ~= false
        radar.settings.rear = s.rear ~= false
        SetResourceKvp(KVP, json.encode(radar.settings))
    end
    if not data or data.close ~= false then
        settingsOpen = false
        SetNuiFocus(false, false)
    end
    cb(radar.settings)
end)
end

do
local loc = Config.Locations

CreateThread(function()
    local blip = AddBlipForCoord(435.08, -978.85, 30.74)
    SetBlipSprite(blip, 60)
    SetBlipColour(blip, 29)
    SetBlipScale(blip, 0.85)
    SetBlipAsShortRange(blip, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName('Mission Row Police Station')
    EndTextCommandSetBlipName(blip)
end)

CreateThread(function()
    while not Bridge.Target or not Bridge.Target.Name do Wait(500) end

    for i, spot in ipairs(loc.inspect) do
        Bridge.Target.AddBoxZone('mdt_inspect_' .. i, {
            coords = spot.coords,
            size = spot.size,
            rotation = spot.rotation,
            options = {
                {
                    name = 'mdt_inspect_' .. i,
                    label = 'Inspect Evidence',
                    icon = 'fas fa-microscope',
                    distance = 2.0,
                    canInteract = function() return IsLawEnforcement() end,
                    onSelect = function() CreateThread(OpenInspection) end,
                },
            },
        })
    end
end)
end
