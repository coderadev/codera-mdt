local fw = Bridge.Framework

function Bridge.GetPlayer(src)
    src = tonumber(src)
    if not src then return nil end

    if fw == 'qbx' then
        return exports.qbx_core:GetPlayer(src)
    elseif fw == 'qb' then
        return Bridge.Core().Functions.GetPlayer(src)
    elseif fw == 'esx' then
        return Bridge.Core().GetPlayerFromId(src)
    end
end

function Bridge.GetPlayerByIdentifier(identifier)
    if not identifier then return nil end

    if fw == 'qbx' then
        return exports.qbx_core:GetPlayerByCitizenId(identifier)
    elseif fw == 'qb' then
        return Bridge.Core().Functions.GetPlayerByCitizenId(identifier)
    elseif fw == 'esx' then
        return Bridge.Core().GetPlayerFromIdentifier(identifier)
    end
end

function Bridge.GetSource(player)
    if not player then return nil end
    if fw == 'esx' then return player.source end
    return player.PlayerData and player.PlayerData.source
end

function Bridge.GetPlayers()
    local list = {}

    if fw == 'esx' then
        for _, xPlayer in pairs(Bridge.Core().GetExtendedPlayers()) do
            table.insert(list, xPlayer.source)
        end
    elseif fw == 'qbx' then
        for src in pairs(exports.qbx_core:GetQBPlayers()) do
            table.insert(list, src)
        end
    elseif fw == 'qb' then
        for _, src in pairs(Bridge.Core().Functions.GetPlayers()) do
            table.insert(list, src)
        end
    else
        for _, id in ipairs(GetPlayers()) do
            table.insert(list, tonumber(id))
        end
    end

    return list
end

function Bridge.GetIdentifier(src)
    local player = Bridge.GetPlayer(src)
    if not player then return nil end
    if fw == 'esx' then return player.identifier end
    return player.PlayerData.citizenid
end

function Bridge.GetName(src)
    local player = Bridge.GetPlayer(src)
    if player then
        local first, last
        if fw == 'esx' then
            first, last = player.get('firstName') or '', player.get('lastName') or ''
        else
            local info = player.PlayerData.charinfo or {}
            first, last = info.firstname or '', info.lastname or ''
        end
        if first ~= '' or last ~= '' then return ('%s %s'):format(first, last) end
        if fw == 'esx' and player.getName then return player.getName() end
    end
    return GetPlayerName(src) or 'Unknown'
end

function Bridge.GetJob(src)
    local player = Bridge.GetPlayer(src)
    if not player then return nil end
    return Bridge.NormalizeJob(fw == 'esx' and player.job or player.PlayerData.job)
end

function Bridge.SetDuty(src, state)
    local player = Bridge.GetPlayer(src)
    if not player then return nil end

    if fw == 'esx' then
        if player.setJob and player.job.onDuty ~= nil then
            if state == nil then state = not player.job.onDuty end
            player.setJob(player.job.name, player.job.grade, state)
            return state
        end
        return nil
    end

    if state == nil then state = not player.PlayerData.job.onduty end
    player.Functions.SetJobDuty(state)
    TriggerEvent('QBCore:Server:SetDuty', src, state)
    TriggerClientEvent('QBCore:Client:SetDuty', src, state)
    return state
end

function Bridge.AddItem(src, item, count, metadata, slot)
    count = tonumber(count) or 1
    if Bridge.Inventory == 'ox' then
        return exports.ox_inventory:AddItem(src, item, count, metadata, slot) == true
    end

    local player = Bridge.GetPlayer(src)
    if not player then return false end

    if fw == 'esx' then
        if player.canCarryItem and not player.canCarryItem(item, count) then return false end
        player.addInventoryItem(item, count, metadata, slot)
        return true
    end

    local ok = player.Functions.AddItem(item, count, slot, metadata)
    if ok and Bridge.Core() then
        TriggerClientEvent('inventory:client:ItemBox', src, Bridge.Core().Shared.Items[item], 'add', count)
    end
    return ok and true or false
end

function Bridge.GetItemCount(src, item, metadata)
    if Bridge.Inventory == 'ox' then
        return exports.ox_inventory:GetItemCount(src, item, metadata) or 0
    end

    local player = Bridge.GetPlayer(src)
    if not player then return 0 end

    if fw == 'esx' then
        local entry = player.getInventoryItem(item)
        return entry and entry.count or 0
    end

    local total = 0
    for _, entry in pairs(player.PlayerData.items or {}) do
        if entry.name == item then total = total + (entry.amount or entry.count or 0) end
    end
    return total
end

local RANK = { user = 0, mod = 1, moderator = 1, admin = 2, god = 3, superadmin = 3, owner = 3 }
local LEVELS = { 'mod', 'admin', 'god' }

local function aceAllowed(src, level)
    local need = RANK[level] or RANK.admin
    for i = need, #LEVELS do
        local l = LEVELS[i]
        if IsPlayerAceAllowed(src, l)
            or IsPlayerAceAllowed(src, 'group.' .. l)
            or IsPlayerAceAllowed(src, 'qbcore.' .. l) then
            return true
        end
    end
    return need <= RANK.admin and IsPlayerAceAllowed(src, 'group.superadmin')
end

function Bridge.HasPermission(src, level)
    src = tonumber(src)
    if not src then return false end
    if src == 0 then return true end
    level = level or 'admin'

    if fw == 'esx' then
        local player = Bridge.GetPlayer(src)
        if player and (RANK[player.getGroup()] or 0) >= (RANK[level] or RANK.admin) then
            return true
        end
    elseif fw == 'qb' then
        local need = RANK[level] or RANK.admin
        for i = need, #LEVELS do
            if Bridge.Core().Functions.HasPermission(src, LEVELS[i]) then return true end
        end
    end

    return aceAllowed(src, level)
end

function Bridge.Notify(src, message, kind, duration)
    if Bridge.IsActive('notify') then
        TriggerClientEvent('notify:notify', src, message, kind, duration)
    elseif Bridge.IsActive('ox_lib') then
        TriggerClientEvent('ox_lib:notify', src, { description = message, type = kind, duration = duration })
    elseif fw == 'esx' then
        TriggerClientEvent('esx:showNotification', src, message, kind, duration)
    else
        TriggerClientEvent('QBCore:Notify', src, message, kind, duration)
    end
end

do
local SCHEMA = {
    [[
        CREATE TABLE IF NOT EXISTS `codera_mdt_profiles` (
            `identifier` varchar(64) NOT NULL,
            `dna` varchar(64) DEFAULT NULL,
            `body_type` varchar(8) DEFAULT NULL,
            `license_points` int(11) NOT NULL DEFAULT 0,
            `photo` varchar(255) DEFAULT NULL,
            `phones` text DEFAULT NULL,
            `criminal_notes` mediumtext DEFAULT NULL,
            `shared_notes` mediumtext DEFAULT NULL,
            `intel` mediumtext DEFAULT NULL,
            `updated_at` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
            PRIMARY KEY (`identifier`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]],
    [[
        CREATE TABLE IF NOT EXISTS `codera_mdt_staff` (
            `identifier` varchar(64) NOT NULL,
            `callsign` varchar(24) DEFAULT NULL,
            `rank_id` int(11) DEFAULT NULL,
            `hired_at` date DEFAULT NULL,
            PRIMARY KEY (`identifier`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]],
    [[
        CREATE TABLE IF NOT EXISTS `codera_mdt_ranks` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `rkey` varchar(32) DEFAULT NULL,
            `name` varchar(48) NOT NULL,
            `description` varchar(120) NOT NULL DEFAULT '',
            `department` varchar(32) NOT NULL,
            `sort` int(11) NOT NULL DEFAULT 1,
            `perms` text NOT NULL,
            `job` varchar(32) DEFAULT NULL,
            `grade` int(11) DEFAULT NULL,
            `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
            `updated_at` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
            PRIMARY KEY (`id`),
            UNIQUE KEY `rkey` (`rkey`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]],
    [[
        CREATE TABLE IF NOT EXISTS `codera_mdt_announcements` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `title` varchar(120) NOT NULL,
            `body` mediumtext NOT NULL,
            `category` varchar(32) NOT NULL DEFAULT 'Law Enforcement',
            `image` varchar(255) DEFAULT NULL,
            `author` varchar(64) NOT NULL,
            `author_identifier` varchar(64) NOT NULL,
            `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
            PRIMARY KEY (`id`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]],
    [[
        CREATE TABLE IF NOT EXISTS `codera_mdt_bolos` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `title` varchar(120) NOT NULL,
            `body` mediumtext NOT NULL,
            `plate` varchar(12) DEFAULT NULL,
            `data` mediumtext DEFAULT NULL,
            `active` tinyint(1) NOT NULL DEFAULT 1,
            `author` varchar(64) NOT NULL,
            `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
            PRIMARY KEY (`id`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]],
    [[
        CREATE TABLE IF NOT EXISTS `codera_mdt_records` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `kind` varchar(16) NOT NULL,
            `title` varchar(160) NOT NULL,
            `body` mediumtext DEFAULT NULL,
            `data` mediumtext DEFAULT NULL,
            `department` varchar(32) NOT NULL,
            `author` varchar(64) NOT NULL,
            `author_identifier` varchar(64) NOT NULL,
            `shared` tinyint(1) NOT NULL DEFAULT 0,
            `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
            `updated_at` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
            PRIMARY KEY (`id`),
            KEY `kind` (`kind`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]],
    [[
        CREATE TABLE IF NOT EXISTS `codera_mdt_links` (
            `record_id` int(11) NOT NULL,
            `identifier` varchar(64) NOT NULL,
            `role` varchar(16) NOT NULL DEFAULT 'citizen',
            PRIMARY KEY (`record_id`, `identifier`, `role`),
            KEY `identifier` (`identifier`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]],
    [[
        CREATE TABLE IF NOT EXISTS `codera_mdt_charges` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `category` varchar(80) NOT NULL,
            `title` varchar(120) NOT NULL,
            `class` varchar(16) NOT NULL DEFAULT 'Misdemeanor',
            `description` text DEFAULT NULL,
            `months` int(11) NOT NULL DEFAULT 0,
            `fine` int(11) NOT NULL DEFAULT 0,
            `points` int(11) NOT NULL DEFAULT 0,
            `life` tinyint(1) NOT NULL DEFAULT 0,
            `sort` int(11) NOT NULL DEFAULT 0,
            PRIMARY KEY (`id`),
            UNIQUE KEY `title` (`title`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]],
    [[
        CREATE TABLE IF NOT EXISTS `codera_mdt_calendar` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `title` varchar(120) NOT NULL,
            `description` text DEFAULT NULL,
            `category` varchar(32) NOT NULL DEFAULT 'Law Enforcement',
            `starts_at` datetime NOT NULL,
            `ends_at` datetime DEFAULT NULL,
            `author` varchar(64) NOT NULL,
            `author_identifier` varchar(64) NOT NULL,
            `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
            PRIMARY KEY (`id`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]],
    [[
        CREATE TABLE IF NOT EXISTS `codera_mdt_gallery` (
            `id` varchar(36) NOT NULL,
            `url` varchar(255) NOT NULL,
            `caption` varchar(160) DEFAULT NULL,
            `location` varchar(100) DEFAULT NULL,
            `author` varchar(64) NOT NULL,
            `author_identifier` varchar(64) NOT NULL,
            `department` varchar(32) NOT NULL,
            `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
            PRIMARY KEY (`id`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]],
    [[
        CREATE TABLE IF NOT EXISTS `codera_mdt_evidence` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `kind` varchar(16) NOT NULL,
            `label` varchar(120) NOT NULL,
            `data` text DEFAULT NULL,
            `location` varchar(100) DEFAULT NULL,
            `case_id` int(11) DEFAULT NULL,
            `collected_by` varchar(64) DEFAULT NULL,
            `inspected` tinyint(1) NOT NULL DEFAULT 0,
            `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
            PRIMARY KEY (`id`),
            KEY `case_id` (`case_id`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]],
    [[
        CREATE TABLE IF NOT EXISTS `codera_mdt_vehicles` (
            `plate` varchar(12) NOT NULL,
            `notes` mediumtext DEFAULT NULL,
            `image` varchar(255) DEFAULT NULL,
            `flags` text DEFAULT NULL,
            `updated_at` timestamp NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
            PRIMARY KEY (`plate`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]],
    [[
        CREATE TABLE IF NOT EXISTS `codera_mdt_jail` (
            `identifier` varchar(64) NOT NULL,
            `months` int(11) NOT NULL,
            `remaining` int(11) NOT NULL,
            `reason` varchar(255) DEFAULT NULL,
            `officer` varchar(64) DEFAULT NULL,
            `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
            PRIMARY KEY (`identifier`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]],
    [[
        CREATE TABLE IF NOT EXISTS `codera_mdt_warrants` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `identifier` varchar(64) NOT NULL,
            `title` varchar(120) NOT NULL,
            `incident_id` int(11) DEFAULT NULL,
            `status` varchar(16) NOT NULL DEFAULT 'active',
            `expires_at` timestamp NULL DEFAULT NULL,
            `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
            PRIMARY KEY (`id`),
            KEY `identifier` (`identifier`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]],
    [[
        CREATE TABLE IF NOT EXISTS `codera_mdt_training` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `name` varchar(64) NOT NULL,
            `department` varchar(32) NOT NULL,
            `weight` int(11) NOT NULL DEFAULT 1,
            `active` tinyint(1) NOT NULL DEFAULT 1,
            `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
            PRIMARY KEY (`id`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]],
    [[
        CREATE TABLE IF NOT EXISTS `codera_mdt_history` (
            `id` int(11) NOT NULL AUTO_INCREMENT,
            `identifier` varchar(64) NOT NULL,
            `label` varchar(120) NOT NULL,
            `page` varchar(64) NOT NULL,
            `created_at` timestamp NOT NULL DEFAULT current_timestamp(),
            PRIMARY KEY (`id`),
            KEY `identifier` (`identifier`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]],
}

DatabaseReady = false

CreateThread(function()
    for _, statement in ipairs(SCHEMA) do MySQL.query.await(statement) end
    for _, rank in ipairs(Config.DefaultRanks) do
        MySQL.insert.await(
            'INSERT IGNORE INTO codera_mdt_ranks (rkey, name, description, department, sort, perms, job, grade) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
            { rank.key, rank.name, rank.description, rank.department, rank.order, json.encode(rank.perms), rank.job, rank.grade }
        )
    end
    local sort = 0
    for _, group in ipairs(Config.PenalCode) do
        for _, charge in ipairs(group.items) do
            sort = sort + 1
            MySQL.insert.await(
                'INSERT IGNORE INTO codera_mdt_charges (category, title, class, description, months, fine, points, life, sort) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
                { group.category, charge.title, charge.class, charge.desc, charge.months or 0, charge.fine or 0, charge.points or 0, charge.life and 1 or 0, sort }
            )
        end
    end
    DatabaseReady = true
end)

function WaitForDatabase()
    while not DatabaseReady do Wait(100) end
end
end

do
Fw = {}

local isEsx = Bridge.Framework == 'esx'
local tables = {}

local function hasTable(name)
    if tables[name] == nil then
        tables[name] = MySQL.scalar.await('SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = DATABASE() AND table_name = ?', { name }) > 0
    end
    return tables[name]
end

local function decode(value)
    if type(value) ~= 'string' or value == '' then return {} end
    local ok, data = pcall(json.decode, value)
    return ok and type(data) == 'table' and data or {}
end

local function like(text)
    return '%' .. tostring(text or ''):gsub('[%%_\\]', '\\%0') .. '%'
end

local function esxRow(row)
    return {
        cid = row.id,
        identifier = row.identifier,
        firstname = row.firstname or '',
        lastname = row.lastname or '',
        dob = row.dateofbirth,
        sex = row.sex,
        phone = row.phone_number,
        job = row.job,
        grade = row.job_grade,
        created = row.created,
    }
end

local function qbRow(row)
    local info = decode(row.charinfo)
    local job = decode(row.job)
    local grade = type(job.grade) == 'table' and job.grade or {}
    return {
        cid = row.id,
        identifier = row.citizenid,
        firstname = info.firstname or '',
        lastname = info.lastname or '',
        dob = info.birthdate,
        sex = info.gender == 1 and 'f' or 'm',
        phone = info.phone,
        job = job.name,
        grade = tonumber(grade.level) or 0,
        gradeLabel = grade.name,
        created = row.created,
    }
end

function Fw.Citizens(query, sort, order, limit)
    local dir = order == 'asc' and 'ASC' or 'DESC'
    local rows
    if isEsx then
        local col = sort == 'name' and 'firstname' or 'id'
        if query and query ~= '' then
            local numeric = tonumber(query)
            rows = MySQL.query.await(('SELECT id, identifier, firstname, lastname, dateofbirth, sex, phone_number, job, job_grade, UNIX_TIMESTAMP(created_at) AS created FROM users WHERE CONCAT(firstname, " ", lastname) LIKE ? OR id = ? ORDER BY %s %s LIMIT ?'):format(col, dir), { like(query), numeric or -1, limit })
        else
            rows = MySQL.query.await(('SELECT id, identifier, firstname, lastname, dateofbirth, sex, phone_number, job, job_grade, UNIX_TIMESTAMP(created_at) AS created FROM users WHERE firstname IS NOT NULL ORDER BY %s %s LIMIT ?'):format(col, dir), { limit })
        end
        local out = {}
        for i, row in ipairs(rows or {}) do out[i] = esxRow(row) end
        return out
    end
    local col = sort == 'name' and 'JSON_UNQUOTE(JSON_EXTRACT(charinfo, "$.firstname"))' or 'id'
    if query and query ~= '' then
        rows = MySQL.query.await(('SELECT id, citizenid, charinfo, job, UNIX_TIMESTAMP(last_updated) AS created FROM players WHERE CONCAT(JSON_UNQUOTE(JSON_EXTRACT(charinfo, "$.firstname")), " ", JSON_UNQUOTE(JSON_EXTRACT(charinfo, "$.lastname"))) LIKE ? OR id = ? OR citizenid = ? ORDER BY %s %s LIMIT ?'):format(col, dir), { like(query), tonumber(query) or -1, query, limit })
    else
        rows = MySQL.query.await(('SELECT id, citizenid, charinfo, job, UNIX_TIMESTAMP(last_updated) AS created FROM players ORDER BY %s %s LIMIT ?'):format(col, dir), { limit })
    end
    local out = {}
    for i, row in ipairs(rows or {}) do out[i] = qbRow(row) end
    return out
end

function Fw.Citizen(cid)
    if isEsx then
        local row = MySQL.single.await('SELECT id, identifier, firstname, lastname, dateofbirth, sex, phone_number, job, job_grade, UNIX_TIMESTAMP(created_at) AS created FROM users WHERE id = ?', { cid })
        return row and esxRow(row)
    end
    local row = MySQL.single.await('SELECT id, citizenid, charinfo, job, UNIX_TIMESTAMP(last_updated) AS created FROM players WHERE id = ?', { cid })
    return row and qbRow(row)
end

function Fw.CitizenByIdentifier(identifier)
    if isEsx then
        local row = MySQL.single.await('SELECT id, identifier, firstname, lastname, dateofbirth, sex, phone_number, job, job_grade, UNIX_TIMESTAMP(created_at) AS created FROM users WHERE identifier = ?', { identifier })
        return row and esxRow(row)
    end
    local row = MySQL.single.await('SELECT id, citizenid, charinfo, job, UNIX_TIMESTAMP(last_updated) AS created FROM players WHERE citizenid = ?', { identifier })
    return row and qbRow(row)
end

function Fw.Staff(jobs)
    if #jobs == 0 then return {} end
    if isEsx then
        local rows = MySQL.query.await([[
            SELECT u.id, u.identifier, u.firstname, u.lastname, u.dateofbirth, u.sex, u.phone_number, u.job, u.job_grade, g.label AS grade_label
            FROM users u LEFT JOIN job_grades g ON g.job_name = u.job AND g.grade = u.job_grade
            WHERE u.job IN (?)
        ]], { jobs }) or {}
        local out = {}
        for i, row in ipairs(rows) do
            out[i] = esxRow(row)
            out[i].gradeLabel = row.grade_label
        end
        return out
    end
    local rows = MySQL.query.await('SELECT id, citizenid, charinfo, job FROM players WHERE JSON_UNQUOTE(JSON_EXTRACT(job, "$.name")) IN (?)', { jobs }) or {}
    local out = {}
    for i, row in ipairs(rows) do out[i] = qbRow(row) end
    return out
end

function Fw.Vehicles(identifier)
    local out = {}
    if isEsx and hasTable('owned_vehicles') then
        for _, row in ipairs(MySQL.query.await('SELECT plate, vehicle FROM owned_vehicles WHERE owner = ?', { identifier }) or {}) do
            local props = decode(row.vehicle)
            out[#out + 1] = { plate = row.plate, model = props.model }
        end
    elseif hasTable('player_vehicles') then
        for _, row in ipairs(MySQL.query.await('SELECT plate, vehicle, hash FROM player_vehicles WHERE citizenid = ?', { identifier }) or {}) do
            out[#out + 1] = { plate = row.plate, model = tonumber(row.hash) or row.vehicle }
        end
    end
    return out
end

function Fw.Licenses(identifier)
    local out = {}
    if isEsx and hasTable('user_licenses') then
        local rows = hasTable('licenses')
            and MySQL.query.await('SELECT ul.type, l.label FROM user_licenses ul LEFT JOIN licenses l ON l.type = ul.type WHERE ul.owner = ?', { identifier })
            or MySQL.query.await('SELECT type, NULL AS label FROM user_licenses WHERE owner = ?', { identifier })
        for _, row in ipairs(rows or {}) do out[#out + 1] = { type = row.type, label = row.label or row.type } end
    elseif not isEsx then
        local row = MySQL.single.await('SELECT metadata FROM players WHERE citizenid = ?', { identifier })
        for name, active in pairs(decode(row and row.metadata).licences or {}) do
            if active then out[#out + 1] = { type = name, label = name:gsub('^%l', string.upper) .. ' License' } end
        end
    end
    return out
end

function Fw.Properties(identifier)
    local out = {}
    if hasTable('player_houses') then
        for _, row in ipairs(MySQL.query.await('SELECT house FROM player_houses WHERE citizenid = ?', { identifier }) or {}) do
            out[#out + 1] = { name = row.house, kind = 'House' }
        end
    end
    if hasTable('owned_properties') then
        for _, row in ipairs(MySQL.query.await('SELECT name FROM owned_properties WHERE owner = ?', { identifier }) or {}) do
            out[#out + 1] = { name = row.name, kind = 'Property' }
        end
    end
    return out
end

function Fw.PhoneNumber(identifier)
    if hasTable('codera_phone_profiles') then
        return MySQL.scalar.await('SELECT number FROM codera_phone_profiles WHERE identifier = ?', { identifier })
    end
end
end

do
Mdt = {}

local MAX_NOTE = 60000

local function trim(value, limit)
    if type(value) ~= 'string' then return nil end
    value = value:gsub('^%s+', ''):gsub('%s+$', '')
    if value == '' then return nil end
    return value:sub(1, limit or 255)
end

local function decode(value)
    if type(value) ~= 'string' or value == '' then return {} end
    local ok, data = pcall(json.decode, value)
    return ok and type(data) == 'table' and data or {}
end

local function fullName(row)
    return ('%s %s'):format(row.firstname or '', row.lastname or ''):gsub('^%s+', ''):gsub('%s+$', '')
end

local function departmentJobs()
    local out = {}
    for job in pairs(Config.Departments) do out[#out + 1] = job end
    return out
end

local function isAdmin(src)
    return Bridge.HasPermission(src, 'admin')
end

local function permSet(list)
    local out = {}
    for _, perm in ipairs(type(list) == 'table' and list or {}) do out[perm] = true end
    return out
end

local function rankFor(staffRow, job, grade, admin)
    if admin then
        local row = MySQL.single.await('SELECT * FROM codera_mdt_ranks WHERE rkey = ?', { 'admin' })
        if row then return row end
    end
    if staffRow and staffRow.rank_id then
        local row = MySQL.single.await('SELECT * FROM codera_mdt_ranks WHERE id = ?', { staffRow.rank_id })
        if row then return row end
    end
    local row = MySQL.single.await('SELECT * FROM codera_mdt_ranks WHERE job = ? AND grade = ?', { job, grade })
    if row then return row end
    return MySQL.single.await('SELECT * FROM codera_mdt_ranks WHERE department = ? ORDER BY sort DESC LIMIT 1', { job })
end

local function ensureStaff(identifier)
    MySQL.insert.await('INSERT IGNORE INTO codera_mdt_staff (identifier, hired_at) VALUES (?, CURDATE())', { identifier })
    return MySQL.single.await('SELECT callsign, rank_id, DATE_FORMAT(hired_at, "%Y-%m-%d") AS hired FROM codera_mdt_staff WHERE identifier = ?', { identifier })
end

local sessions = {}

function Mdt.Session(src)
    local identifier = Bridge.GetIdentifier(src)
    if not identifier then return nil end
    local job = Bridge.GetJob(src) or {}
    local admin = isAdmin(src)
    local department = Config.Departments[job.name]
    if not department and not admin then return nil end

    local staff = ensureStaff(identifier)
    local rank = rankFor(staff, job.name, job.grade, admin)
    local citizen = Fw.CitizenByIdentifier(identifier)
    local session = {
        source = src,
        identifier = identifier,
        name = Bridge.GetName(src),
        cid = citizen and citizen.cid,
        job = job.name,
        department = department and job.name or 'police',
        callsign = staff and staff.callsign,
        rank = rank and { id = rank.id, name = rank.name } or { name = job.gradeLabel or 'Officer' },
        perms = permSet(rank and decode(rank.perms)),
        admin = admin,
    }
    sessions[src] = session
    return session
end

function Mdt.Register(name, perm, handler)
    lib.callback.register('mdt:' .. name, function(src, data)
        WaitForDatabase()
        local session = Mdt.Session(src)
        if not session then return { ok = false, error = 'You do not have access to the MDT.' } end
        if perm and not session.perms[perm] and not session.admin then return { ok = false, error = 'Your rank cannot do that.' } end
        local ok, result = pcall(handler, session, type(data) == 'table' and data or {})
        if not ok then
            print(('^1[mdt] %s failed: %s^7'):format(name, tostring(result)))
            return { ok = false, error = 'Something went wrong.' }
        end
        return result
    end)
end

lib.callback.register('mdt:canOpen', function(src)
    WaitForDatabase()
    return Mdt.Session(src) ~= nil
end)

local function departments()
    local out = {}
    for job, info in pairs(Config.Departments) do out[#out + 1] = { id = job, label = info.label, category = info.category } end
    table.sort(out, function(a, b) return a.label < b.label end)
    return out
end

local function deptLabel(job)
    local info = Config.Departments[job]
    return info and info.label or tostring(job or ''):upper()
end

Mdt.Register('session', nil, function(session)
    local perms = {}
    for perm in pairs(session.perms) do perms[#perms + 1] = perm end
    return {
        ok = true,
        title = Config.Title,
        subtitle = Config.Subtitle,
        me = {
            name = session.name,
            cid = session.cid,
            callsign = session.callsign,
            department = deptLabel(session.department),
            rank = session.rank.name,
            perms = perms,
            admin = session.admin,
        },
        departments = departments(),
        categories = Config.Categories,
        permissions = Config.Permissions,
    }
end)

local function announcementRows(limit, category)
    return MySQL.query.await(([[
        SELECT id, title, body, category, image, author, UNIX_TIMESTAMP(created_at) AS time
        FROM codera_mdt_announcements %s ORDER BY id DESC LIMIT ?
    ]]):format(category and 'WHERE category = ?' or ''), category and { category, limit } or { limit }) or {}
end

Mdt.Register('dashboard', nil, function()
    local warrants = MySQL.query.await([[
        SELECT w.id, w.identifier, w.title, UNIX_TIMESTAMP(w.created_at) AS time, UNIX_TIMESTAMP(w.expires_at) AS expires
        FROM codera_mdt_warrants w WHERE w.status = 'active' AND (w.expires_at IS NULL OR w.expires_at > NOW()) ORDER BY w.id DESC LIMIT 20
    ]]) or {}
    for _, w in ipairs(warrants) do
        local c = Fw.CitizenByIdentifier(w.identifier)
        w.name = c and fullName(c) or 'Unknown'
        w.cid = c and c.cid
        w.identifier = nil
    end
    local bolos = MySQL.query.await('SELECT id, title, body, plate, author, UNIX_TIMESTAMP(created_at) AS time FROM codera_mdt_bolos WHERE active = 1 ORDER BY id DESC LIMIT 20') or {}
    local onDuty = 0
    for _, o in ipairs(Mdt.Officers()) do if o.duty then onDuty = onDuty + 1 end end
    return {
        ok = true,
        warrants = warrants,
        announcements = announcementRows(10),
        announcementCount = MySQL.scalar.await('SELECT COUNT(*) FROM codera_mdt_announcements') or 0,
        bolos = bolos,
        stats = {
            incidents = MySQL.scalar.await("SELECT COUNT(*) FROM codera_mdt_records WHERE kind = 'incident' AND created_at > NOW() - INTERVAL 1 DAY") or 0,
            warrants = #warrants,
            bolos = #bolos,
            officers = onDuty,
        },
        updated = os.time(),
    }
end)

Mdt.Register('announcements:list', nil, function(_, data)
    local category = trim(data.category, 32)
    return { ok = true, list = announcementRows(100, category) }
end)

Mdt.Register('announcements:create', 'announcements.create', function(session, data)
    local title = trim(data.title, 120)
    local body = trim(data.body, 8000)
    if not title or not body then return { ok = false, error = 'Give the announcement a title and a message.' } end
    local category = trim(data.category, 32) or 'Law Enforcement'
    local image = trim(data.image, 255)
    if image and not image:match('^https?://') then image = nil end
    local id = MySQL.insert.await('INSERT INTO codera_mdt_announcements (title, body, category, image, author, author_identifier) VALUES (?, ?, ?, ?, ?, ?)', {
        title, body, category, image, session.name, session.identifier,
    })
    return { ok = true, id = id }
end)

Mdt.Register('announcements:delete', 'announcements.delete', function(_, data)
    MySQL.update.await('DELETE FROM codera_mdt_announcements WHERE id = ?', { tonumber(data.id) or 0 })
    return { ok = true }
end)

local function profileOf(identifier)
    return MySQL.single.await('SELECT dna, body_type, license_points, photo, phones, criminal_notes, shared_notes, intel FROM codera_mdt_profiles WHERE identifier = ?', { identifier }) or {}
end

Mdt.Register('citizens:list', 'citizens.view', function(_, data)
    local query = trim(data.query, 48)
    local list = Fw.Citizens(query, data.sort, data.order, 60)
    local ids = {}
    for _, c in ipairs(list) do ids[#ids + 1] = c.identifier end
    local photos, dna = {}, {}
    if #ids > 0 then
        for _, row in ipairs(MySQL.query.await('SELECT identifier, photo, dna FROM codera_mdt_profiles WHERE identifier IN (?)', { ids }) or {}) do
            photos[row.identifier] = row.photo
            dna[row.identifier] = row.dna
        end
    end
    local dnaFilter = trim(data.dna, 64)
    local out = {}
    for _, c in ipairs(list) do
        if not dnaFilter or (dna[c.identifier] and dna[c.identifier]:lower():find(dnaFilter:lower(), 1, true)) then
            out[#out + 1] = { cid = c.cid, name = fullName(c), photo = photos[c.identifier] }
        end
    end
    local total = MySQL.scalar.await(Bridge.Framework == 'esx' and 'SELECT COUNT(*) FROM users WHERE firstname IS NOT NULL' or 'SELECT COUNT(*) FROM players') or #out
    return { ok = true, list = out, total = total }
end)

Mdt.Register('citizens:get', 'citizens.view', function(_, data)
    local c = Fw.Citizen(tonumber(data.cid) or -1)
    if not c then return { ok = false, error = 'That citizen does not exist.' } end
    local p = profileOf(c.identifier)
    local phones = decode(p.phones)
    local main = Fw.PhoneNumber(c.identifier) or c.phone
    if main and main ~= '' then
        local seen = false
        for _, n in ipairs(phones) do if n == main then seen = true end end
        if not seen then table.insert(phones, 1, main) end
    end
    local history = Records and Records.HistoryOf(c.identifier) or {}
    return {
        ok = true,
        citizen = {
            cid = c.cid,
            name = fullName(c),
            dob = c.dob,
            sex = c.sex,
            dna = p.dna,
            bodyType = p.body_type or 'A',
            licensePoints = p.license_points or 0,
            photo = p.photo,
            criminalNotes = p.criminal_notes or '',
            sharedNotes = p.shared_notes or '',
            intel = p.intel or '',
            phones = phones,
            vehicles = Fw.Vehicles(c.identifier),
            properties = Fw.Properties(c.identifier),
            licenses = Fw.Licenses(c.identifier),
            history = history,
            warrants = Records and Records.WarrantsOf(c.identifier) or {},
            jailed = MySQL.scalar.await('SELECT remaining FROM codera_mdt_jail WHERE identifier = ?', { c.identifier }),
        },
    }
end)

Mdt.Register('citizens:save', nil, function(session, data)
    local c = Fw.Citizen(tonumber(data.cid) or -1)
    if not c then return { ok = false, error = 'That citizen does not exist.' } end
    local can = function(perm) return session.admin or session.perms[perm] end
    MySQL.insert.await('INSERT IGNORE INTO codera_mdt_profiles (identifier) VALUES (?)', { c.identifier })
    local sets, args = {}, {}
    local function set(col, value) sets[#sets + 1] = col .. ' = ?'; args[#args + 1] = value end
    if can('citizens.edit') then
        if data.dna ~= nil then set('dna', trim(data.dna, 64)) end
        if data.bodyType ~= nil then set('body_type', trim(data.bodyType, 8)) end
        if data.licensePoints ~= nil then set('license_points', math.max(0, math.min(99, math.floor(tonumber(data.licensePoints) or 0)))) end
        if data.photo ~= nil then
            local photo = trim(data.photo, 255)
            set('photo', photo and photo:match('^https?://') and photo or nil)
        end
        if type(data.phones) == 'table' then
            local phones = {}
            for _, n in ipairs(data.phones) do
                local digits = tostring(n):gsub('%D', '')
                if #digits >= 3 and #phones < 10 then phones[#phones + 1] = digits:sub(1, 15) end
            end
            set('phones', json.encode(phones))
        end
    end
    if data.criminalNotes ~= nil and can('citizens.notes') then set('criminal_notes', tostring(data.criminalNotes):sub(1, MAX_NOTE)) end
    if data.sharedNotes ~= nil and can('citizens.shared') then set('shared_notes', tostring(data.sharedNotes):sub(1, MAX_NOTE)) end
    if data.intel ~= nil and can('citizens.notes') then set('intel', tostring(data.intel):sub(1, MAX_NOTE)) end
    if #sets == 0 then return { ok = false, error = 'Your rank cannot change that.' } end
    args[#args + 1] = c.identifier
    MySQL.update.await(('UPDATE codera_mdt_profiles SET %s WHERE identifier = ?'):format(table.concat(sets, ', ')), args)
    return { ok = true }
end)

local function staffList()
    local rows = Fw.Staff(departmentJobs())
    local ids = {}
    for _, r in ipairs(rows) do ids[#ids + 1] = r.identifier end
    local extra, photos = {}, {}
    if #ids > 0 then
        for _, row in ipairs(MySQL.query.await('SELECT identifier, callsign, rank_id, DATE_FORMAT(hired_at, "%Y-%m-%d") AS hired FROM codera_mdt_staff WHERE identifier IN (?)', { ids }) or {}) do extra[row.identifier] = row end
        for _, row in ipairs(MySQL.query.await('SELECT identifier, photo FROM codera_mdt_profiles WHERE identifier IN (?)', { ids }) or {}) do photos[row.identifier] = row.photo end
    end
    local ranks = {}
    for _, r in ipairs(MySQL.query.await('SELECT id, name, job, grade FROM codera_mdt_ranks') or {}) do
        ranks[r.id] = r
        if r.job then ranks[r.job .. ':' .. r.grade] = r end
    end
    local out = {}
    for _, r in ipairs(rows) do
        local s = extra[r.identifier] or {}
        local rank = (s.rank_id and ranks[s.rank_id]) or ranks[tostring(r.job) .. ':' .. tostring(r.grade)]
        out[#out + 1] = {
            cid = r.cid,
            name = fullName(r),
            dob = r.dob,
            department = deptLabel(r.job),
            category = Config.Departments[r.job] and Config.Departments[r.job].category or 'Law Enforcement',
            rank = rank and rank.name or r.gradeLabel or 'Officer',
            rankId = rank and rank.id,
            callsign = s.callsign,
            hired = s.hired,
            photo = photos[r.identifier],
            identifier = r.identifier,
        }
    end
    return out
end

Mdt.Register('staff:list', 'staff.view', function()
    local list = staffList()
    for _, s in ipairs(list) do s.identifier = nil end
    return { ok = true, list = list }
end)

Mdt.Register('staff:get', 'staff.view', function(_, data)
    for _, s in ipairs(staffList()) do
        if s.cid == tonumber(data.cid) then
            local p = profileOf(s.identifier)
            s.bodyType = p.body_type or 'A'
            s.history = Records and Records.HistoryOf(s.identifier) or {}
            s.identifier = nil
            return { ok = true, staff = s }
        end
    end
    return { ok = false, error = 'That staff member does not exist.' }
end)

Mdt.Register('staff:save', nil, function(session, data)
    local c = Fw.Citizen(tonumber(data.cid) or -1)
    if not c then return { ok = false, error = 'That staff member does not exist.' } end
    local own = c.identifier == session.identifier
    if not own and not session.admin and not session.perms['staff.edit'] then return { ok = false, error = 'Your rank cannot do that.' } end
    ensureStaff(c.identifier)
    if data.callsign ~= nil then
        MySQL.update.await('UPDATE codera_mdt_staff SET callsign = ? WHERE identifier = ?', { trim(data.callsign, 24), c.identifier })
    end
    if data.rankId ~= nil and (session.admin or session.perms['staff.edit']) then
        local rank = tonumber(data.rankId)
        if rank and not MySQL.scalar.await('SELECT 1 FROM codera_mdt_ranks WHERE id = ?', { rank }) then rank = nil end
        MySQL.update.await('UPDATE codera_mdt_staff SET rank_id = ? WHERE identifier = ?', { rank, c.identifier })
    end
    if data.hired ~= nil and (session.admin or session.perms['staff.edit']) and tostring(data.hired):match('^%d%d%d%d%-%d%d%-%d%d$') then
        MySQL.update.await('UPDATE codera_mdt_staff SET hired_at = ? WHERE identifier = ?', { data.hired, c.identifier })
    end
    return { ok = true }
end)

Mdt.Register('ranks:list', nil, function()
    local rows = MySQL.query.await('SELECT id, rkey, name, description, department, sort, perms, UNIX_TIMESTAMP(created_at) AS created, UNIX_TIMESTAMP(updated_at) AS updated FROM codera_mdt_ranks ORDER BY sort, name') or {}
    for _, r in ipairs(rows) do
        r.perms = decode(r.perms)
        r.departmentLabel = deptLabel(r.department)
        r.locked = r.rkey == 'admin'
        r.rkey = nil
    end
    return { ok = true, list = rows }
end)

Mdt.Register('ranks:save', 'ranks.manage', function(_, data)
    local name = trim(data.name, 48)
    if not name then return { ok = false, error = 'Give the rank a name.' } end
    local department = Config.Departments[data.department] and data.department or 'police'
    local valid = {}
    for _, p in ipairs(Config.Permissions) do valid[p.id] = true end
    local perms = {}
    for _, p in ipairs(type(data.perms) == 'table' and data.perms or {}) do if valid[p] then perms[#perms + 1] = p end end
    local sort = math.max(0, math.min(99, math.floor(tonumber(data.sort) or 1)))
    local description = trim(data.description, 120) or ''
    local id = tonumber(data.id)
    if id then
        if MySQL.scalar.await('SELECT rkey FROM codera_mdt_ranks WHERE id = ?', { id }) == 'admin' then return { ok = false, error = 'The Admin rank cannot be changed.' } end
        MySQL.update.await('UPDATE codera_mdt_ranks SET name = ?, description = ?, department = ?, sort = ?, perms = ? WHERE id = ?', { name, description, department, sort, json.encode(perms), id })
    else
        id = MySQL.insert.await('INSERT INTO codera_mdt_ranks (name, description, department, sort, perms) VALUES (?, ?, ?, ?, ?)', { name, description, department, sort, json.encode(perms) })
    end
    return { ok = true, id = id }
end)

Mdt.Register('ranks:delete', 'ranks.manage', function(_, data)
    local id = tonumber(data.id) or 0
    if MySQL.scalar.await('SELECT rkey FROM codera_mdt_ranks WHERE id = ?', { id }) == 'admin' then return { ok = false, error = 'The Admin rank cannot be deleted.' } end
    MySQL.update.await('UPDATE codera_mdt_staff SET rank_id = NULL WHERE rank_id = ?', { id })
    MySQL.update.await('DELETE FROM codera_mdt_ranks WHERE id = ?', { id })
    return { ok = true }
end)

Mdt.Register('training:list', nil, function()
    local rows = MySQL.query.await('SELECT id, name, department, weight, active FROM codera_mdt_training ORDER BY weight DESC, name') or {}
    for _, r in ipairs(rows) do r.departmentLabel = deptLabel(r.department); r.active = r.active == 1 or r.active == true end
    return { ok = true, list = rows }
end)

Mdt.Register('training:save', 'training.manage', function(_, data)
    local name = trim(data.name, 64)
    if not name then return { ok = false, error = 'Give the category a name.' } end
    local department = Config.Departments[data.department] and data.department or 'police'
    local weight = math.max(1, math.min(100, math.floor(tonumber(data.weight) or 1)))
    local active = data.active ~= false and 1 or 0
    local id = tonumber(data.id)
    if id then
        MySQL.update.await('UPDATE codera_mdt_training SET name = ?, department = ?, weight = ?, active = ? WHERE id = ?', { name, department, weight, active, id })
    else
        id = MySQL.insert.await('INSERT INTO codera_mdt_training (name, department, weight, active) VALUES (?, ?, ?, ?)', { name, department, weight, active })
    end
    return { ok = true, id = id }
end)

Mdt.Register('training:delete', 'training.manage', function(_, data)
    MySQL.update.await('DELETE FROM codera_mdt_training WHERE id = ?', { tonumber(data.id) or 0 })
    return { ok = true }
end)

Mdt.Register('history:list', nil, function(session)
    return { ok = true, list = MySQL.query.await('SELECT label, page, UNIX_TIMESTAMP(created_at) AS time FROM codera_mdt_history WHERE identifier = ? ORDER BY id DESC LIMIT 25', { session.identifier }) or {} }
end)

Mdt.Register('history:add', nil, function(session, data)
    local label = trim(data.label, 120)
    local page = trim(data.page, 64)
    if not label or not page then return { ok = false } end
    MySQL.insert('INSERT INTO codera_mdt_history (identifier, label, page) VALUES (?, ?, ?)', { session.identifier, label, page })
    return { ok = true }
end)

AddEventHandler('playerDropped', function()
    sessions[source] = nil
end)

Mdt.Register('dispatch:duty', nil, function(session, data)
    local job = Bridge.GetJob(session.source)
    if not job or not Config.Departments[job.name] then return { ok = false, error = 'Your job has no duty to clock into.' } end
    local want = data.on
    if type(want) ~= 'boolean' then want = nil end
    local state = Bridge.SetDuty(session.source, want)
    if state == nil then return { ok = false, error = 'Duty could not be changed.' } end
    return { ok = true, duty = state, message = state and 'You are now on duty.' or 'You are now off duty.' }
end)

Mdt.Trim = trim
Mdt.Decode = decode
Mdt.FullName = fullName
Mdt.DeptLabel = deptLabel
Mdt.ProfileOf = profileOf
Mdt.EnsureStaff = ensureStaff

function Mdt.Category(job)
    local info = Config.Departments[job]
    return info and info.category or 'Law Enforcement'
end

function Mdt.Can(session, perm)
    return session.admin or session.perms[perm] == true
end

function Mdt.Officers()
    local out = {}
    for _, src in ipairs(Bridge.GetPlayers()) do
        local job = Bridge.GetJob(src)
        if job and Config.Departments[job.name] then
            local identifier = Bridge.GetIdentifier(src)
            local staff = identifier and MySQL.single.await('SELECT callsign FROM codera_mdt_staff WHERE identifier = ?', { identifier })
            out[#out + 1] = {
                source = src,
                identifier = identifier,
                name = Bridge.GetName(src),
                job = job.name,
                department = deptLabel(job.name),
                category = Mdt.Category(job.name),
                grade = job.gradeLabel or job.grade,
                duty = job.onDuty ~= false,
                callsign = staff and staff.callsign,
            }
        end
    end
    return out
end
end

do
Records = {}

local trim, decode, fullName = Mdt.Trim, Mdt.Decode, Mdt.FullName

local KINDS = {
    incident = { create = 'incidents.create', delete = 'incidents.delete', category = 'Law Enforcement' },
    report = { create = 'reports.create', delete = 'reports.delete', category = 'Law Enforcement' },
    medical = { create = 'medical.create', delete = 'reports.delete', category = 'Medical' },
    document = { create = 'documents.create', delete = 'reports.delete' },
    legislation = { create = 'legislation.manage', delete = 'legislation.manage', public = true },
    docket = { create = 'docket.manage', delete = 'docket.manage', public = true },
    training = { create = 'training.reports', delete = 'training.reports', category = 'Law Enforcement' },
    board = { create = 'boards.create', delete = 'boards.create' },
}

local MAX_BODY = 60000
local MAX_LIST = 40

local function clean(value, limit)
    if type(value) ~= 'string' then return nil end
    return value:sub(1, limit or 255)
end

local function sanitizeHtml(html)
    if type(html) ~= 'string' then return '' end
    html = html:sub(1, MAX_BODY)
    html = html:gsub('<%s*/?%s*[sS][cC][rR][iI][pP][tT][^>]*>', '')
    html = html:gsub('<%s*/?%s*[iI][fF][rR][aA][mM][eE][^>]*>', '')
    html = html:gsub('<%s*/?%s*[sS][tT][yY][lL][eE][^>]*>', '')
    html = html:gsub('[oO][nN]%a+%s*=%s*"[^"]*"', '')
    html = html:gsub("[oO][nN]%a+%s*=%s*'[^']*'", '')
    html = html:gsub('[jJ][aA][vV][aA][sS][cC][rR][iI][pP][tT]%s*:', '')
    return html
end

local function list(value, limit)
    local out = {}
    if type(value) ~= 'table' then return out end
    for _, v in ipairs(value) do
        if #out >= (limit or 50) then break end
        out[#out + 1] = v
    end
    return out
end

local function strings(value, limit, size)
    local out = {}
    for _, v in ipairs(list(value, limit)) do
        local s = trim(tostring(v), size or 48)
        if s then out[#out + 1] = s end
    end
    return out
end

local function urls(value)
    local out = {}
    for _, v in ipairs(list(value, 30)) do
        local s = trim(tostring(v), 255)
        if s and s:match('^https?://') then out[#out + 1] = s end
    end
    return out
end

local function ints(value, limit)
    local out = {}
    for _, v in ipairs(list(value, limit)) do
        local n = tonumber(v)
        if n then out[#out + 1] = math.floor(n) end
    end
    return out
end

local function canView(session, row, data)
    if session.admin then return true end
    if row.author_identifier == session.identifier then return true end
    local kind = KINDS[row.kind]
    if kind and kind.public then return true end
    local share = type(data.sharedWith) == 'table' and data.sharedWith or {}
    for _, d in ipairs(share.departments or {}) do if d == session.job then return true end end
    for _, cid in ipairs(share.staff or {}) do if tonumber(cid) == session.cid then return true end end
    local mine = Mdt.Category(session.job)
    if mine == 'Judicial' then return row.kind ~= 'medical' end
    return Mdt.Category(row.department) == mine
end

local function peopleOf(data)
    local out = {}
    for _, c in ipairs(type(data.citizens) == 'table' and data.citizens or {}) do
        if tonumber(c.cid) then out[#out + 1] = { cid = tonumber(c.cid), role = 'citizen' } end
    end
    for _, o in ipairs(type(data.officers) == 'table' and data.officers or {}) do
        if tonumber(o.cid) then out[#out + 1] = { cid = tonumber(o.cid), role = 'officer' } end
    end
    if tonumber(data.patient) then out[#out + 1] = { cid = tonumber(data.patient), role = 'citizen' } end
    if tonumber(data.trainee) then out[#out + 1] = { cid = tonumber(data.trainee), role = 'officer' } end
    if tonumber(data.defendant) then out[#out + 1] = { cid = tonumber(data.defendant), role = 'citizen' } end
    return out
end

local chargeCache

local function charges()
    if chargeCache then return chargeCache end
    local rows = MySQL.query.await('SELECT id, category, title, class, description, months, fine, points, life FROM codera_mdt_charges ORDER BY sort, id') or {}
    local byId = {}
    for _, r in ipairs(rows) do
        r.life = r.life == 1 or r.life == true
        byId[r.id] = r
    end
    chargeCache = { list = rows, byId = byId }
    return chargeCache
end

local function sentence(chargeList)
    local months, fine, points, life = 0, 0, 0, false
    local byId = charges().byId
    for _, c in ipairs(chargeList or {}) do
        local charge = byId[tonumber(c.id)]
        local count = math.max(1, math.min(20, math.floor(tonumber(c.count) or 1)))
        if charge then
            months = months + charge.months * count
            fine = fine + charge.fine * count
            points = points + charge.points * count
            if charge.life then life = true end
        end
    end
    return { months = math.min(months, Config.MaxJailMonths), fine = fine, points = points, life = life }
end

Records.Sentence = sentence

local function cleanCitizens(value, withCharges)
    local out, seen = {}, {}
    for _, c in ipairs(list(value, 30)) do
        local cid = tonumber(type(c) == 'table' and c.cid)
        if cid and not seen[cid] then
            seen[cid] = true
            local row = { cid = cid, role = trim(c.role, 24) }
            if withCharges then
                local cl = {}
                for _, ch in ipairs(list(c.charges, 40)) do
                    local id = tonumber(type(ch) == 'table' and ch.id)
                    if id and charges().byId[id] then
                        cl[#cl + 1] = { id = id, count = math.max(1, math.min(20, math.floor(tonumber(ch.count) or 1))) }
                    end
                end
                row.charges = cl
                row.warrant = c.warrant == true
                row.guilty = c.guilty == true
                row.plea = trim(c.plea, 16)
                row.reduction = math.max(0, math.min(100, math.floor(tonumber(c.reduction) or 0)))
                row.processed = c.processed
            end
            out[#out + 1] = row
        end
    end
    return out
end

local function cleanOfficers(value)
    local out, seen = {}, {}
    for _, o in ipairs(list(value, 30)) do
        local cid = tonumber(type(o) == 'table' and o.cid)
        if cid and not seen[cid] then
            seen[cid] = true
            out[#out + 1] = { cid = cid }
        end
    end
    return out
end

local function cleanData(kind, data, old)
    data = type(data) == 'table' and data or {}
    old = old or {}
    local out = {
        tags = strings(data.tags, 12, 32),
        images = urls(data.images),
        linked = ints(data.linked, 30),
        vehicles = strings(data.vehicles, 20, 12),
        evidence = ints(data.evidence, 60),
        location = trim(data.location, 120),
        sharedWith = old.sharedWith,
    }
    out.officers = cleanOfficers(data.officers)
    if kind == 'incident' then
        out.citizens = cleanCitizens(data.citizens, true)
        local previous = {}
        for _, c in ipairs(type(old.citizens) == 'table' and old.citizens or {}) do previous[tonumber(c.cid) or -1] = c end
        for _, c in ipairs(out.citizens) do
            local before = previous[c.cid]
            c.processed = before and before.processed or nil
        end
    else
        out.citizens = cleanCitizens(data.citizens, false)
    end
    if kind == 'report' or kind == 'document' then out.type = trim(data.type, 40) end
    if kind == 'medical' then
        out.patient = tonumber(data.patient)
        out.injuries = strings(data.injuries, 20, 64)
    end
    if kind == 'legislation' then out.status = trim(data.status, 16) or 'Draft' end
    if kind == 'docket' then
        out.date = trim(data.date, 20)
        out.judge = tonumber(data.judge)
        out.defendant = tonumber(data.defendant)
        out.case = tonumber(data.case)
        out.status = trim(data.status, 16) or 'Scheduled'
        out.outcome = trim(data.outcome, 120)
    end
    if kind == 'training' then
        out.trainee = tonumber(data.trainee)
        local ratings = {}
        if type(data.ratings) == 'table' then
            for key, value in pairs(data.ratings) do
                local id, score = tonumber(key), tonumber(value)
                if id and score then ratings[tostring(id)] = math.max(0, math.min(5, math.floor(score))) end
            end
        end
        out.ratings = ratings
        out.result = trim(data.result, 16)
    end
    if kind == 'board' then
        local nodes = {}
        for _, n in ipairs(list(data.nodes, 80)) do
            if type(n) == 'table' and trim(n.id, 24) then
                nodes[#nodes + 1] = {
                    id = trim(n.id, 24),
                    type = trim(n.type, 16) or 'note',
                    label = trim(n.label, 80) or '',
                    sub = trim(n.sub, 80),
                    ref = tonumber(n.ref),
                    image = trim(n.image, 255),
                    x = math.floor(tonumber(n.x) or 0),
                    y = math.floor(tonumber(n.y) or 0),
                }
            end
        end
        local links = {}
        for _, l in ipairs(list(data.links, 160)) do
            if type(l) == 'table' and trim(l.from, 24) and trim(l.to, 24) then
                links[#links + 1] = { from = trim(l.from, 24), to = trim(l.to, 24), label = trim(l.label, 40) }
            end
        end
        out.nodes, out.links = nodes, links
    end
    return out
end

local nameCache = {}

local function citizenCard(cid)
    if not cid then return nil end
    local c = Fw.Citizen(cid)
    if not c then return { cid = cid, name = 'Unknown' } end
    local p = MySQL.single.await('SELECT photo FROM codera_mdt_profiles WHERE identifier = ?', { c.identifier }) or {}
    local staff = MySQL.single.await('SELECT callsign FROM codera_mdt_staff WHERE identifier = ?', { c.identifier }) or {}
    return { cid = c.cid, name = fullName(c), photo = p.photo, callsign = staff.callsign, department = Config.Departments[c.job] and Mdt.DeptLabel(c.job) or nil, identifier = c.identifier }
end

local function shape(row, full)
    local data = decode(row.data)
    local out = {
        id = row.id,
        kind = row.kind,
        title = row.title,
        author = row.author,
        department = Mdt.DeptLabel(row.department),
        shared = row.shared == 1 or row.shared == true,
        time = tonumber(row.created) or 0,
        updated = tonumber(row.updated) or 0,
        tags = data.tags or {},
        status = data.status,
    }
    if not full then return out end
    out.body = row.body or ''
    out.data = data
    out.mine = nil
    local people = {}
    for _, c in ipairs(data.citizens or {}) do
        local card = citizenCard(c.cid) or {}
        card.identifier = nil
        for k, v in pairs(c) do card[k] = v end
        if c.charges then
            card.sentence = sentence(c.charges)
            for _, ch in ipairs(c.charges) do
                local info = charges().byId[ch.id]
                if info then ch.title, ch.class, ch.months, ch.fine, ch.life = info.title, info.class, info.months, info.fine, info.life end
            end
        end
        people[#people + 1] = card
    end
    out.citizens = people
    local officers = {}
    for _, o in ipairs(data.officers or {}) do
        local card = citizenCard(o.cid)
        if card then card.identifier = nil; officers[#officers + 1] = card end
    end
    out.officers = officers
    for _, key in ipairs({ 'patient', 'trainee', 'defendant', 'judge' }) do
        if data[key] then
            local card = citizenCard(data[key])
            if card then card.identifier = nil end
            out[key] = card
        end
    end
    if data.case then
        local r = MySQL.single.await('SELECT id, title FROM codera_mdt_records WHERE id = ?', { data.case })
        out.caseRecord = r
    end
    if #(data.linked or {}) > 0 then
        out.linked = MySQL.query.await('SELECT id, kind, title FROM codera_mdt_records WHERE id IN (?)', { data.linked }) or {}
    else
        out.linked = {}
    end
    if #(data.evidence or {}) > 0 then
        out.evidenceItems = MySQL.query.await('SELECT id, kind, label, location, UNIX_TIMESTAMP(created_at) AS time FROM codera_mdt_evidence WHERE id IN (?)', { data.evidence }) or {}
    else
        out.evidenceItems = {}
    end
    out.vehicles = data.vehicles or {}
    out.images = data.images or {}
    out.sharedWith = data.sharedWith or { departments = {}, staff = {} }
    return out
end

local function relink(id, data)
    MySQL.update.await('DELETE FROM codera_mdt_links WHERE record_id = ?', { id })
    for _, p in ipairs(peopleOf(data)) do
        local c = Fw.Citizen(p.cid)
        if c then MySQL.insert.await('INSERT IGNORE INTO codera_mdt_links (record_id, identifier, role) VALUES (?, ?, ?)', { id, c.identifier, p.role }) end
    end
end

local function syncWarrants(id, title, data)
    for _, c in ipairs(data.citizens or {}) do
        local citizen = Fw.Citizen(c.cid)
        if citizen then
            local existing = MySQL.single.await("SELECT id, status FROM codera_mdt_warrants WHERE incident_id = ? AND identifier = ? ORDER BY id DESC LIMIT 1", { id, citizen.identifier })
            if c.warrant then
                if not existing or existing.status ~= 'active' then
                    MySQL.insert.await('INSERT INTO codera_mdt_warrants (identifier, title, incident_id, status, expires_at) VALUES (?, ?, ?, "active", NOW() + INTERVAL ? DAY)', {
                        citizen.identifier, title, id, Config.WarrantDays,
                    })
                end
            elseif existing and existing.status == 'active' then
                MySQL.update.await("UPDATE codera_mdt_warrants SET status = 'void' WHERE id = ?", { existing.id })
            end
        end
    end
end

local function fetch(id)
    return MySQL.single.await('SELECT *, UNIX_TIMESTAMP(created_at) AS created, UNIX_TIMESTAMP(updated_at) AS updated FROM codera_mdt_records WHERE id = ?', { tonumber(id) or 0 })
end

Records.Fetch = fetch

function Records.HistoryOf(identifier)
    local rows = MySQL.query.await([[
        SELECT r.id, r.kind, r.title, r.data, l.role, UNIX_TIMESTAMP(r.created_at) AS time
        FROM codera_mdt_links l JOIN codera_mdt_records r ON r.id = l.record_id
        WHERE l.identifier = ? ORDER BY r.id DESC LIMIT 40
    ]], { identifier }) or {}
    local c = Fw.CitizenByIdentifier(identifier)
    local out = {}
    for _, r in ipairs(rows) do
        local entry = { id = r.id, kind = r.kind, title = r.title, role = r.role, time = r.time }
        if r.kind == 'incident' and c then
            for _, person in ipairs(decode(r.data).citizens or {}) do
                if tonumber(person.cid) == c.cid then
                    local s = sentence(person.charges)
                    entry.months, entry.fine = s.months, s.fine
                    entry.charges = {}
                    for _, ch in ipairs(person.charges or {}) do
                        local info = charges().byId[tonumber(ch.id)]
                        if info then entry.charges[#entry.charges + 1] = { title = info.title, class = info.class, count = ch.count } end
                    end
                    entry.processed = person.processed
                end
            end
        end
        out[#out + 1] = entry
    end
    return out
end

function Records.WarrantsOf(identifier)
    return MySQL.query.await([[
        SELECT id, title, incident_id AS incident, status, UNIX_TIMESTAMP(created_at) AS time, UNIX_TIMESTAMP(expires_at) AS expires
        FROM codera_mdt_warrants WHERE identifier = ? AND status = 'active' AND (expires_at IS NULL OR expires_at > NOW()) ORDER BY id DESC
    ]], { identifier }) or {}
end

Mdt.Register('records:list', nil, function(session, data)
    local kind = KINDS[data.kind] and data.kind
    if not kind then return { ok = false, error = 'Unknown record type.' } end
    local query = trim(data.query, 64)
    local page = math.max(0, math.floor(tonumber(data.page) or 0))
    local args, where = { kind }, { 'kind = ?' }
    if query then
        local id = tonumber((query:gsub('^#', '')))
        if id then
            where[#where + 1] = '(id = ? OR title LIKE ?)'
            args[#args + 1] = id
        else
            where[#where + 1] = '(title LIKE ? OR author LIKE ? OR data LIKE ?)'
            args[#args + 1] = '%' .. query .. '%'
            args[#args + 1] = '%' .. query .. '%'
        end
        args[#args + 1] = '%' .. query .. '%'
    end
    local tag = trim(data.tag, 32)
    if tag then
        where[#where + 1] = 'data LIKE ?'
        args[#args + 1] = '%"' .. tag:gsub('[%%_"\\]', '') .. '"%'
    end
    args[#args + 1] = MAX_LIST * 3
    args[#args + 1] = page * MAX_LIST
    local rows = MySQL.query.await(('SELECT *, UNIX_TIMESTAMP(created_at) AS created, UNIX_TIMESTAMP(updated_at) AS updated FROM codera_mdt_records WHERE %s ORDER BY id DESC LIMIT ? OFFSET ?'):format(table.concat(where, ' AND ')), args) or {}
    local out = {}
    for _, row in ipairs(rows) do
        if #out >= MAX_LIST then break end
        if canView(session, row, decode(row.data)) then out[#out + 1] = shape(row, false) end
    end
    return { ok = true, list = out, more = #rows >= MAX_LIST }
end)

Mdt.Register('records:get', nil, function(session, data)
    local row = fetch(data.id)
    if not row then return { ok = false, error = 'That record does not exist.' } end
    if not canView(session, row, decode(row.data)) then return { ok = false, error = 'You cannot view this record.' } end
    local record = shape(row, true)
    record.canEdit = session.admin or row.author_identifier == session.identifier or Mdt.Can(session, KINDS[row.kind].create)
    record.canDelete = session.admin or Mdt.Can(session, KINDS[row.kind].delete)
    return { ok = true, record = record }
end)

Mdt.Register('records:save', nil, function(session, data)
    local kind = KINDS[data.kind] and data.kind
    local id = tonumber(data.id)
    local row = id and fetch(id)
    if id and not row then return { ok = false, error = 'That record does not exist.' } end
    if row then kind = row.kind end
    if not kind then return { ok = false, error = 'Unknown record type.' } end
    local own = row and row.author_identifier == session.identifier
    if not Mdt.Can(session, KINDS[kind].create) and not own then return { ok = false, error = 'Your rank cannot do that.' } end
    local title = trim(data.title, 160)
    if not title then return { ok = false, error = 'Give it a title.' } end
    local old = row and decode(row.data) or {}
    local clean = cleanData(kind, data.data, old)
    local body = sanitizeHtml(data.body)
    if row then
        MySQL.update.await('UPDATE codera_mdt_records SET title = ?, body = ?, data = ? WHERE id = ?', { title, body, json.encode(clean), id })
    else
        id = MySQL.insert.await('INSERT INTO codera_mdt_records (kind, title, body, data, department, author, author_identifier) VALUES (?, ?, ?, ?, ?, ?, ?)', {
            kind, title, body, json.encode(clean), session.department, session.name, session.identifier,
        })
    end
    relink(id, clean)
    if kind == 'incident' and Mdt.Can(session, 'warrants.manage') then syncWarrants(id, title, clean) end
    if kind == 'docket' and clean.status == 'Concluded' and clean.case then
        MySQL.update.await("UPDATE codera_mdt_warrants SET status = 'served' WHERE incident_id = ? AND status = 'active'", { clean.case })
    end
    return { ok = true, id = id }
end)

Mdt.Register('records:delete', nil, function(session, data)
    local row = fetch(data.id)
    if not row then return { ok = false, error = 'That record does not exist.' } end
    if not Mdt.Can(session, KINDS[row.kind].delete) then return { ok = false, error = 'Your rank cannot do that.' } end
    MySQL.update.await('DELETE FROM codera_mdt_records WHERE id = ?', { row.id })
    MySQL.update.await('DELETE FROM codera_mdt_links WHERE record_id = ?', { row.id })
    MySQL.update.await("UPDATE codera_mdt_warrants SET status = 'void' WHERE incident_id = ? AND status = 'active'", { row.id })
    MySQL.update.await('UPDATE codera_mdt_evidence SET case_id = NULL WHERE case_id = ?', { row.id })
    return { ok = true }
end)

Mdt.Register('records:share', nil, function(session, data)
    local row = fetch(data.id)
    if not row then return { ok = false, error = 'That record does not exist.' } end
    if row.author_identifier ~= session.identifier and not session.admin and not Mdt.Can(session, KINDS[row.kind].create) then
        return { ok = false, error = 'Your rank cannot do that.' }
    end
    local record = decode(row.data)
    local departments = {}
    for _, d in ipairs(list(data.departments, 12)) do if Config.Departments[d] then departments[#departments + 1] = d end end
    local staff = ints(data.staff, 40)
    record.sharedWith = { departments = departments, staff = staff }
    local shared = (#departments > 0 or #staff > 0) and 1 or 0
    MySQL.update.await('UPDATE codera_mdt_records SET data = ?, shared = ? WHERE id = ?', { json.encode(record), shared, row.id })
    for _, cid in ipairs(staff) do
        local c = Fw.Citizen(cid)
        local player = c and Bridge.GetPlayerByIdentifier(c.identifier)
        local src = player and Bridge.GetSource(player)
        if src then Bridge.Notify(src, ('%s shared "%s" with you in the MDT.'):format(session.name, row.title), 'inform') end
    end
    return { ok = true }
end)

Mdt.Register('records:shared', nil, function(session)
    local rows = MySQL.query.await('SELECT *, UNIX_TIMESTAMP(created_at) AS created, UNIX_TIMESTAMP(updated_at) AS updated FROM codera_mdt_records WHERE shared = 1 ORDER BY updated_at DESC LIMIT 200') or {}
    local out = {}
    for _, row in ipairs(rows) do
        local data = decode(row.data)
        local share = data.sharedWith or {}
        local mine = row.author_identifier == session.identifier
        local hit = mine
        for _, d in ipairs(share.departments or {}) do if d == session.job then hit = true end end
        for _, cid in ipairs(share.staff or {}) do if tonumber(cid) == session.cid then hit = true end end
        if hit then
            local item = shape(row, false)
            item.byMe = mine
            out[#out + 1] = item
        end
    end
    return { ok = true, list = out }
end)

Mdt.Register('charges:list', nil, function()
    local groups, index = {}, {}
    for _, c in ipairs(charges().list) do
        if not index[c.category] then
            index[c.category] = #groups + 1
            groups[#groups + 1] = { category = c.category, items = {} }
        end
        local g = groups[index[c.category]]
        g.items[#g.items + 1] = c
    end
    return { ok = true, groups = groups }
end)

Mdt.Register('charges:save', 'penalcode.manage', function(_, data)
    local title = trim(data.title, 120)
    local category = trim(data.category, 80)
    if not title or not category then return { ok = false, error = 'Give the charge a title and category.' } end
    local class = ({ Felony = true, Misdemeanor = true, Infraction = true })[data.class] and data.class or 'Misdemeanor'
    local row = {
        category, title, class, trim(data.description, 500) or '',
        math.max(0, math.min(999, math.floor(tonumber(data.months) or 0))),
        math.max(0, math.min(1000000, math.floor(tonumber(data.fine) or 0))),
        math.max(0, math.min(20, math.floor(tonumber(data.points) or 0))),
        data.life == true and 1 or 0,
    }
    local id = tonumber(data.id)
    if id then
        row[#row + 1] = id
        MySQL.update.await('UPDATE codera_mdt_charges SET category = ?, title = ?, class = ?, description = ?, months = ?, fine = ?, points = ?, life = ? WHERE id = ?', row)
    else
        row[#row + 1] = (MySQL.scalar.await('SELECT COALESCE(MAX(sort), 0) + 1 FROM codera_mdt_charges') or 1)
        local ok = pcall(function()
            id = MySQL.insert.await('INSERT INTO codera_mdt_charges (category, title, class, description, months, fine, points, life, sort) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)', row)
        end)
        if not ok then return { ok = false, error = 'A charge with that title already exists.' } end
    end
    chargeCache = nil
    return { ok = true, id = id }
end)

Mdt.Register('charges:delete', 'penalcode.manage', function(_, data)
    MySQL.update.await('DELETE FROM codera_mdt_charges WHERE id = ?', { tonumber(data.id) or 0 })
    chargeCache = nil
    return { ok = true }
end)

Mdt.Register('warrants:list', nil, function(_, data)
    local status = ({ active = true, expired = true, served = true, void = true })[data.status] and data.status or 'active'
    local where = status == 'active' and "w.status = 'active' AND (w.expires_at IS NULL OR w.expires_at > NOW())"
        or status == 'expired' and "w.status = 'active' AND w.expires_at <= NOW()"
        or ('w.status = "%s"'):format(status)
    local rows = MySQL.query.await(([[
        SELECT w.id, w.identifier, w.title, w.incident_id AS incident, w.status, UNIX_TIMESTAMP(w.created_at) AS time, UNIX_TIMESTAMP(w.expires_at) AS expires
        FROM codera_mdt_warrants w WHERE %s ORDER BY w.id DESC LIMIT 100
    ]]):format(where)) or {}
    for _, w in ipairs(rows) do
        local c = Fw.CitizenByIdentifier(w.identifier)
        w.name = c and fullName(c) or 'Unknown'
        w.cid = c and c.cid
        local p = c and MySQL.single.await('SELECT photo FROM codera_mdt_profiles WHERE identifier = ?', { w.identifier })
        w.photo = p and p.photo
        w.identifier = nil
    end
    return { ok = true, list = rows }
end)

Mdt.Register('warrants:void', 'warrants.manage', function(_, data)
    MySQL.update.await("UPDATE codera_mdt_warrants SET status = 'void' WHERE id = ?", { tonumber(data.id) or 0 })
    return { ok = true }
end)

Mdt.Register('warrants:extend', 'warrants.manage', function(_, data)
    MySQL.update.await("UPDATE codera_mdt_warrants SET status = 'active', expires_at = NOW() + INTERVAL ? DAY WHERE id = ?", { Config.WarrantDays, tonumber(data.id) or 0 })
    return { ok = true }
end)

Mdt.Register('bolos:list', nil, function(_, data)
    local active = data.active ~= false and 1 or 0
    local rows = MySQL.query.await('SELECT id, title, body, plate, data, active, author, UNIX_TIMESTAMP(created_at) AS time FROM codera_mdt_bolos WHERE active = ? ORDER BY id DESC LIMIT 100', { active }) or {}
    for _, r in ipairs(rows) do
        r.data = decode(r.data)
        r.active = r.active == 1 or r.active == true
    end
    return { ok = true, list = rows }
end)

Mdt.Register('bolos:save', 'bolos.manage', function(session, data)
    local title = trim(data.title, 120)
    if not title then return { ok = false, error = 'Give the BOLO a title.' } end
    local body = sanitizeHtml(data.body)
    local plate = trim(data.plate, 12)
    plate = plate and plate:upper()
    local extra = {
        kind = ({ person = true, vehicle = true, other = true })[data.data and data.data.kind] and data.data.kind or 'vehicle',
        model = trim(data.data and data.data.model, 48),
        color = trim(data.data and data.data.color, 32),
        images = urls(data.data and data.data.images),
        cid = tonumber(data.data and data.data.cid),
    }
    local id = tonumber(data.id)
    if id then
        MySQL.update.await('UPDATE codera_mdt_bolos SET title = ?, body = ?, plate = ?, data = ? WHERE id = ?', { title, body, plate, json.encode(extra), id })
    else
        id = MySQL.insert.await('INSERT INTO codera_mdt_bolos (title, body, plate, data, author) VALUES (?, ?, ?, ?, ?)', { title, body, plate, json.encode(extra), session.name })
    end
    return { ok = true, id = id }
end)

Mdt.Register('bolos:toggle', 'bolos.manage', function(_, data)
    MySQL.update.await('UPDATE codera_mdt_bolos SET active = ? WHERE id = ?', { data.active == true and 1 or 0, tonumber(data.id) or 0 })
    return { ok = true }
end)

Mdt.Register('bolos:delete', 'bolos.manage', function(_, data)
    MySQL.update.await('DELETE FROM codera_mdt_bolos WHERE id = ?', { tonumber(data.id) or 0 })
    return { ok = true }
end)

Mdt.Register('calendar:list', nil, function(_, data)
    local year = math.floor(tonumber(data.year) or tonumber(os.date('%Y')))
    local month = math.max(1, math.min(12, math.floor(tonumber(data.month) or tonumber(os.date('%m')))))
    local first = ('%04d-%02d-01'):format(year, month)
    local rows = MySQL.query.await([[
        SELECT id, title, description, category, author, UNIX_TIMESTAMP(starts_at) AS starts, UNIX_TIMESTAMP(ends_at) AS ends
        FROM codera_mdt_calendar WHERE starts_at >= ? - INTERVAL 7 DAY AND starts_at < ? + INTERVAL 38 DAY ORDER BY starts_at
    ]], { first, first }) or {}
    return { ok = true, list = rows }
end)

Mdt.Register('calendar:save', 'calendar.manage', function(session, data)
    local title = trim(data.title, 120)
    local starts = tonumber(data.starts)
    if not title or not starts then return { ok = false, error = 'Give the event a title and a start time.' } end
    local ends = tonumber(data.ends)
    if ends and ends < starts then ends = starts end
    local category = trim(data.category, 32) or 'Law Enforcement'
    local id = tonumber(data.id)
    if id then
        MySQL.update.await('UPDATE codera_mdt_calendar SET title = ?, description = ?, category = ?, starts_at = FROM_UNIXTIME(?), ends_at = FROM_UNIXTIME(?) WHERE id = ?', {
            title, trim(data.description, 1000) or '', category, starts, ends, id,
        })
    else
        id = MySQL.insert.await('INSERT INTO codera_mdt_calendar (title, description, category, starts_at, ends_at, author, author_identifier) VALUES (?, ?, ?, FROM_UNIXTIME(?), FROM_UNIXTIME(?), ?, ?)', {
            title, trim(data.description, 1000) or '', category, starts, ends, session.name, session.identifier,
        })
    end
    return { ok = true, id = id }
end)

Mdt.Register('calendar:delete', 'calendar.manage', function(_, data)
    MySQL.update.await('DELETE FROM codera_mdt_calendar WHERE id = ?', { tonumber(data.id) or 0 })
    return { ok = true }
end)

local function vehicleRows(query, limit)
    local out = {}
    if Bridge.Framework == 'esx' then
        local rows = query and MySQL.query.await('SELECT plate, owner, vehicle, job FROM owned_vehicles WHERE plate LIKE ? LIMIT ?', { '%' .. query .. '%', limit })
            or MySQL.query.await('SELECT plate, owner, vehicle, job FROM owned_vehicles ORDER BY plate LIMIT ?', { limit })
        for _, r in ipairs(rows or {}) do
            out[#out + 1] = { plate = r.plate, owner = r.owner, model = decode(r.vehicle).model, job = r.job }
        end
    else
        local rows = query and MySQL.query.await('SELECT plate, citizenid, vehicle, hash FROM player_vehicles WHERE plate LIKE ? LIMIT ?', { '%' .. query .. '%', limit })
            or MySQL.query.await('SELECT plate, citizenid, vehicle, hash FROM player_vehicles ORDER BY plate LIMIT ?', { limit })
        for _, r in ipairs(rows or {}) do
            out[#out + 1] = { plate = r.plate, owner = r.citizenid, model = tonumber(r.hash) or r.vehicle }
        end
    end
    return out
end

Records.VehicleRows = vehicleRows

local function flagsOf(plate)
    local row = MySQL.single.await('SELECT notes, image, flags FROM codera_mdt_vehicles WHERE plate = ?', { plate }) or {}
    return row, decode(row.flags)
end

Mdt.Register('vehicles:list', nil, function(_, data)
    local query = trim(data.query, 12)
    local rows = vehicleRows(query, 60)
    local owners = {}
    for _, r in ipairs(rows) do
        if r.owner and not owners[r.owner] then
            local c = Fw.CitizenByIdentifier(r.owner)
            owners[r.owner] = c and { cid = c.cid, name = fullName(c) } or { name = 'Unknown' }
        end
        r.ownerName = r.owner and owners[r.owner].name or 'Unknown'
        r.ownerCid = r.owner and owners[r.owner].cid
        local info, flags = flagsOf(r.plate)
        r.image = info.image
        r.flags = flags
        local bolo = MySQL.scalar.await('SELECT 1 FROM codera_mdt_bolos WHERE plate = ? AND active = 1 LIMIT 1', { r.plate })
        r.bolo = bolo ~= nil
        r.owner = nil
    end
    return { ok = true, list = rows }
end)

Mdt.Register('vehicles:get', nil, function(_, data)
    local plate = trim(data.plate, 12)
    if not plate then return { ok = false, error = 'That vehicle does not exist.' } end
    local rows = vehicleRows(plate, 10)
    local row
    for _, r in ipairs(rows) do if r.plate:upper() == plate:upper() then row = r end end
    if not row then return { ok = false, error = 'That vehicle is not registered.' } end
    local owner = row.owner and Fw.CitizenByIdentifier(row.owner)
    local info, flags = flagsOf(row.plate)
    local incidents = MySQL.query.await("SELECT id, kind, title, UNIX_TIMESTAMP(created_at) AS time FROM codera_mdt_records WHERE data LIKE ? ORDER BY id DESC LIMIT 20", { '%"' .. row.plate:gsub('[%%_"\\]', '') .. '"%' }) or {}
    local bolos = MySQL.query.await('SELECT id, title, active FROM codera_mdt_bolos WHERE plate = ? ORDER BY id DESC LIMIT 10', { row.plate }) or {}
    return {
        ok = true,
        vehicle = {
            plate = row.plate,
            model = row.model,
            job = row.job,
            owner = owner and { cid = owner.cid, name = fullName(owner) } or nil,
            notes = info.notes or '',
            image = info.image,
            flags = flags,
            incidents = incidents,
            bolos = bolos,
        },
    }
end)

Mdt.Register('vehicles:save', 'vehicles.edit', function(_, data)
    local plate = trim(data.plate, 12)
    if not plate then return { ok = false } end
    local image = trim(data.image, 255)
    if image and not image:match('^https?://') then image = nil end
    local flags = {
        stolen = data.flags and data.flags.stolen == true,
        impounded = data.flags and data.flags.impounded == true,
        flagged = data.flags and data.flags.flagged == true,
        code5 = data.flags and data.flags.code5 == true,
    }
    MySQL.insert.await('INSERT INTO codera_mdt_vehicles (plate, notes, image, flags) VALUES (?, ?, ?, ?) ON DUPLICATE KEY UPDATE notes = VALUES(notes), image = VALUES(image), flags = VALUES(flags)', {
        plate, sanitizeHtml(data.notes), image, json.encode(flags),
    })
    return { ok = true }
end)

Mdt.Register('gallery:list', nil, function(session, data)
    local mine = data.mine == true
    local rows = mine
        and MySQL.query.await('SELECT id, url, caption, location, author, UNIX_TIMESTAMP(created_at) AS time FROM codera_mdt_gallery WHERE author_identifier = ? ORDER BY created_at DESC LIMIT 200', { session.identifier })
        or MySQL.query.await('SELECT id, url, caption, location, author, UNIX_TIMESTAMP(created_at) AS time FROM codera_mdt_gallery ORDER BY created_at DESC LIMIT 200')
    return { ok = true, list = rows or {} }
end)

Mdt.Register('gallery:caption', nil, function(session, data)
    local id = type(data.id) == 'string' and data.id or ''
    MySQL.update.await('UPDATE codera_mdt_gallery SET caption = ? WHERE id = ? AND (author_identifier = ? OR ?)', { trim(data.caption, 160), id, session.identifier, session.admin })
    return { ok = true }
end)

Mdt.Register('gallery:delete', nil, function(session, data)
    local id = type(data.id) == 'string' and data.id or ''
    local row = MySQL.single.await('SELECT url, author_identifier FROM codera_mdt_gallery WHERE id = ?', { id })
    if not row then return { ok = false } end
    if row.author_identifier ~= session.identifier and not Mdt.Can(session, 'gallery.delete') then return { ok = false, error = 'Your rank cannot do that.' } end
    MySQL.update.await('DELETE FROM codera_mdt_gallery WHERE id = ?', { id })
    local file = row.url:match('/media/([a-f0-9%-]+%.jpg)$')
    if file then TriggerEvent('mdt:media:remove', file) end
    return { ok = true }
end)

Mdt.Register('evidence:list', nil, function(_, data)
    local query = trim(data.query, 48)
    local rows
    if query then
        local id = tonumber((query:gsub('^#', '')))
        rows = MySQL.query.await('SELECT id, kind, label, data, location, case_id, collected_by, inspected, UNIX_TIMESTAMP(created_at) AS time FROM codera_mdt_evidence WHERE id = ? OR label LIKE ? OR data LIKE ? OR case_id = ? ORDER BY id DESC LIMIT 100', {
            id or -1, '%' .. query .. '%', '%' .. query .. '%', id or -1,
        })
    else
        rows = MySQL.query.await('SELECT id, kind, label, data, location, case_id, collected_by, inspected, UNIX_TIMESTAMP(created_at) AS time FROM codera_mdt_evidence ORDER BY id DESC LIMIT 100')
    end
    for _, r in ipairs(rows or {}) do
        r.data = decode(r.data)
        r.inspected = r.inspected == 1 or r.inspected == true
        r.case = r.case_id
        r.case_id = nil
    end
    return { ok = true, list = rows or {} }
end)

local function moveEvidence(id, caseId)
    local row = MySQL.single.await('SELECT id FROM codera_mdt_evidence WHERE id = ?', { id })
    if not row then return { ok = false, error = 'That evidence does not exist.' } end
    local record = caseId and fetch(caseId)
    if caseId and (not record or record.kind ~= 'incident') then return { ok = false, error = 'That incident does not exist.' } end
    MySQL.update.await('UPDATE codera_mdt_evidence SET case_id = ? WHERE id = ?', { caseId, id })
    if record then
        local data = decode(record.data)
        data.evidence = data.evidence or {}
        local seen = false
        for _, e in ipairs(data.evidence) do if tonumber(e) == id then seen = true end end
        if not seen then data.evidence[#data.evidence + 1] = id end
        MySQL.update.await('UPDATE codera_mdt_records SET data = ? WHERE id = ?', { json.encode(data), record.id })
    end
    return { ok = true }
end

Records.MoveEvidence = moveEvidence

Mdt.Register('evidence:move', 'evidence.manage', function(_, data)
    return moveEvidence(tonumber(data.id) or 0, tonumber(data.case))
end)

Mdt.Register('evidence:delete', 'evidence.manage', function(_, data)
    local id = tonumber(data.id) or 0
    MySQL.update.await('DELETE FROM codera_mdt_evidence WHERE id = ?', { id })
    return { ok = true }
end)

Mdt.Register('search:people', nil, function(session, data)
    local query = trim(data.query, 48)
    local staffOnly = data.staff == true
    local out = {}
    if staffOnly then
        local jobs = {}
        for job in pairs(Config.Departments) do jobs[#jobs + 1] = job end
        for _, r in ipairs(Fw.Staff(jobs)) do
            local name = fullName(r)
            if not query or name:lower():find(query:lower(), 1, true) or tostring(r.cid) == query then
                local s = MySQL.single.await('SELECT callsign FROM codera_mdt_staff WHERE identifier = ?', { r.identifier }) or {}
                out[#out + 1] = { cid = r.cid, name = name, callsign = s.callsign, department = Mdt.DeptLabel(r.job) }
                if #out >= 25 then break end
            end
        end
        return { ok = true, list = out }
    end
    if not Mdt.Can(session, 'citizens.view') then return { ok = true, list = {} } end
    for _, c in ipairs(Fw.Citizens(query, 'id', 'desc', 25)) do
        out[#out + 1] = { cid = c.cid, name = fullName(c) }
    end
    return { ok = true, list = out }
end)

Mdt.Register('search:records', nil, function(session, data)
    local query = trim(data.query, 64)
    local kind = KINDS[data.kind] and data.kind or nil
    local args, where = {}, {}
    if kind then where[#where + 1] = 'kind = ?'; args[#args + 1] = kind end
    if query then
        local id = tonumber((query:gsub('^#', '')))
        where[#where + 1] = '(id = ? OR title LIKE ?)'
        args[#args + 1] = id or -1
        args[#args + 1] = '%' .. query .. '%'
    end
    local sql = 'SELECT *, UNIX_TIMESTAMP(created_at) AS created, UNIX_TIMESTAMP(updated_at) AS updated FROM codera_mdt_records'
    if #where > 0 then sql = sql .. ' WHERE ' .. table.concat(where, ' AND ') end
    local rows = MySQL.query.await(sql .. ' ORDER BY id DESC LIMIT 30', args) or {}
    local out = {}
    for _, row in ipairs(rows) do
        if canView(session, row, decode(row.data)) then out[#out + 1] = shape(row, false) end
    end
    return { ok = true, list = out }
end)
end

do
Jail = {}

local decode = Mdt.Decode

local function sourceOf(identifier)
    local player = Bridge.GetPlayerByIdentifier(identifier)
    return player and Bridge.GetSource(player)
end

function Jail.Send(identifier, months, reason, officer)
    months = math.max(1, math.min(Config.MaxJailMonths, math.floor(months)))
    local seconds = months * Config.MonthSeconds
    MySQL.insert.await('INSERT INTO codera_mdt_jail (identifier, months, remaining, reason, officer) VALUES (?, ?, ?, ?, ?) ON DUPLICATE KEY UPDATE months = VALUES(months), remaining = VALUES(remaining), reason = VALUES(reason), officer = VALUES(officer), created_at = NOW()', {
        identifier, months, seconds, reason, officer,
    })
    local src = sourceOf(identifier)
    if src then
        Player(src).state:set('jailed', true, true)
        TriggerClientEvent('mdt:client:jail', src, { remaining = seconds, months = months, reason = reason })
    end
    return seconds
end

function Jail.Release(identifier, silent)
    MySQL.update.await('DELETE FROM codera_mdt_jail WHERE identifier = ?', { identifier })
    local src = sourceOf(identifier)
    if src then
        Player(src).state:set('jailed', false, true)
        TriggerClientEvent('mdt:client:release', src, silent == true)
    end
end

exports('Jail', function(target, months, reason)
    local identifier = type(target) == 'number' and Bridge.GetIdentifier(target) or target
    if type(identifier) ~= 'string' then return false end
    Jail.Send(identifier, tonumber(months) or 1, reason, 'State')
    return true
end)

exports('Release', function(target)
    local identifier = type(target) == 'number' and Bridge.GetIdentifier(target) or target
    if type(identifier) ~= 'string' then return false end
    Jail.Release(identifier)
    return true
end)

lib.callback.register('mdt:jail:status', function(src)
    WaitForDatabase()
    local identifier = Bridge.GetIdentifier(src)
    if not identifier then return nil end
    local row = MySQL.single.await('SELECT months, remaining, reason FROM codera_mdt_jail WHERE identifier = ?', { identifier })
    if row then Player(src).state:set('jailed', true, true) end
    return row
end)

local last = os.time()

CreateThread(function()
    WaitForDatabase()
    while true do
        Wait(10000)
        local now = os.time()
        local elapsed = now - last
        last = now
        for _, src in ipairs(Bridge.GetPlayers()) do
            if Player(src).state.jailed then
                local identifier = Bridge.GetIdentifier(src)
                if identifier then
                    MySQL.update.await('UPDATE codera_mdt_jail SET remaining = GREATEST(remaining - ?, 0) WHERE identifier = ?', { elapsed, identifier })
                    local remaining = MySQL.scalar.await('SELECT remaining FROM codera_mdt_jail WHERE identifier = ?', { identifier })
                    if not remaining or remaining <= 0 then
                        Jail.Release(identifier)
                    else
                        TriggerClientEvent('mdt:client:jailTime', src, remaining)
                    end
                end
            end
        end
    end
end)

lib.addCommand('unjail', {
    help = 'Release a player from jail',
    params = { { name = 'id', type = 'playerId', help = 'Player server id' } },
    restricted = 'group.admin',
}, function(_, args)
    local identifier = Bridge.GetIdentifier(args.id)
    if identifier then Jail.Release(identifier) end
end)

local function personIn(data, cid)
    for _, c in ipairs(data.citizens or {}) do
        if tonumber(c.cid) == cid then return c end
    end
end

Mdt.Register('justice:process', 'justice.process', function(session, data)
    local record = Records.Fetch(data.id)
    if not record or record.kind ~= 'incident' then return { ok = false, error = 'That incident does not exist.' } end
    local cid = tonumber(data.cid)
    local recordData = decode(record.data)
    local person = cid and personIn(recordData, cid)
    if not person then return { ok = false, error = 'That citizen is not on this incident.' } end
    local citizen = Fw.Citizen(cid)
    if not citizen then return { ok = false, error = 'That citizen does not exist.' } end
    if #(person.charges or {}) == 0 then return { ok = false, error = 'Add charges before processing.' } end

    local sentence = Records.Sentence(person.charges)
    local keep = 1 - (math.max(0, math.min(100, tonumber(person.reduction) or 0)) / 100)
    person.processed = type(person.processed) == 'table' and person.processed or {}
    local action = data.action
    local message

    if action == 'jail' then
        if person.processed.jail then return { ok = false, error = 'This citizen was already jailed for this incident.' } end
        local months = sentence.life and Config.MaxJailMonths or math.floor(sentence.months * keep + 0.5)
        if months < 1 then return { ok = false, error = 'These charges carry no jail time.' } end
        local src = sourceOf(citizen.identifier)
        if not src then return { ok = false, error = 'The citizen must be in the city to be jailed.' } end
        local officer = GetPlayerPed(session.source)
        if #(GetEntityCoords(officer) - GetEntityCoords(GetPlayerPed(src))) > 15.0 then
            return { ok = false, error = 'The citizen must be with you to be jailed.' }
        end
        Jail.Send(citizen.identifier, months, ('Incident #%d'):format(record.id), session.name)
        MySQL.insert.await('INSERT INTO codera_mdt_profiles (identifier, dna) VALUES (?, ?) ON DUPLICATE KEY UPDATE dna = COALESCE(dna, VALUES(dna))', {
            citizen.identifier, Evidence.DnaOf(citizen.identifier),
        })
        person.processed.jail = months
        message = ('%s was sentenced to %d months.'):format(Mdt.FullName(citizen), months)
    elseif action == 'fine' then
        if person.processed.fine then return { ok = false, error = 'This citizen was already fined for this incident.' } end
        local amount = math.floor(sentence.fine * keep + 0.5)
        if amount < 1 then return { ok = false, error = 'These charges carry no fine.' } end
        local ok, billId = pcall(function()
            return exports['Codera-banking']:CreateBill(citizen.identifier, amount, ('Fine: Incident #%d'):format(record.id), Mdt.DeptLabel(session.department), session.source)
        end)
        if not ok or not billId then return { ok = false, error = 'The fine could not be sent.' } end
        person.processed.fine = amount
        message = ('Sent a $%s fine to %s.'):format(amount, Mdt.FullName(citizen))
    else
        return { ok = false, error = 'Unknown action.' }
    end

    if sentence.points > 0 and not person.processed.points then
        MySQL.insert.await('INSERT INTO codera_mdt_profiles (identifier, license_points) VALUES (?, ?) ON DUPLICATE KEY UPDATE license_points = LEAST(license_points + VALUES(license_points), 99)', {
            citizen.identifier, sentence.points,
        })
        person.processed.points = sentence.points
    end
    person.processed.by = session.name
    person.processed.at = os.time()
    MySQL.update.await('UPDATE codera_mdt_records SET data = ? WHERE id = ?', { json.encode(recordData), record.id })
    return { ok = true, message = message }
end)

Mdt.Register('justice:jailed', nil, function()
    local rows = MySQL.query.await('SELECT identifier, months, remaining, reason, officer, UNIX_TIMESTAMP(created_at) AS time FROM codera_mdt_jail ORDER BY created_at DESC LIMIT 100') or {}
    for _, r in ipairs(rows) do
        local c = Fw.CitizenByIdentifier(r.identifier)
        r.name = c and Mdt.FullName(c) or 'Unknown'
        r.cid = c and c.cid
        r.identifier = nil
    end
    return { ok = true, list = rows }
end)

Mdt.Register('justice:release', 'justice.process', function(_, data)
    local c = Fw.Citizen(tonumber(data.cid) or -1)
    if not c then return { ok = false, error = 'That citizen does not exist.' } end
    Jail.Release(c.identifier)
    return { ok = true }
end)
end

do
Dispatch = {}

local trim = Mdt.Trim
local cfg = Config.Dispatch

local alerts = {}
local messages = {}
local status = {}
local units = {}
local nextAlert = 1000
local nextMessage = 1
local throttle = {}

local eligible = {}
for _, job in ipairs(cfg.jobs) do eligible[job] = true end

local function category(job)
    return Mdt.Category(job) == 'Medical' and 'ems' or 'police'
end

local function receivers(audience)
    local out = {}
    for _, src in ipairs(Bridge.GetPlayers()) do
        local job = Bridge.GetJob(src)
        if job and eligible[job.name] and job.onDuty ~= false then
            local cat = category(job.name)
            if audience == 'all' or audience == cat then out[#out + 1] = src end
        end
    end
    return out
end

local function push(kind, payload, audience)
    for _, src in ipairs(receivers(audience or 'all')) do
        TriggerClientEvent('mdt:client:dispatch', src, kind, payload)
    end
end

local function callsignOf(src)
    local identifier = Bridge.GetIdentifier(src)
    local row = identifier and MySQL.single.await('SELECT callsign FROM codera_mdt_staff WHERE identifier = ?', { identifier })
    return row and row.callsign
end

local function officerCard(src)
    local job = Bridge.GetJob(src) or {}
    return {
        source = src,
        name = Bridge.GetName(src),
        callsign = callsignOf(src),
        department = Mdt.DeptLabel(job.name),
        category = category(job.name),
        status = status[src] or 'Available',
        unit = units[src],
        channel = Player(src).state.radioChannel,
    }
end

local function shapeAlert(alert)
    local out = {}
    for k, v in pairs(alert) do out[k] = v end
    out.assigned = {}
    for _, src in ipairs(alert.assigned) do
        if GetPlayerName(src) then out.assigned[#out.assigned + 1] = officerCard(src) end
    end
    return out
end

local function prune()
    local cutoff = os.time() - cfg.alertSeconds
    for i = #alerts, 1, -1 do
        local a = alerts[i]
        if (a.status == 'resolved' and a.updated < os.time() - 120) or a.time < cutoff and a.status ~= 'active' then
            table.remove(alerts, i)
        end
    end
    while #alerts > cfg.maxAlerts do table.remove(alerts, 1) end
end

local function find(id)
    id = tonumber(id)
    for _, a in ipairs(alerts) do if a.id == id then return a end end
end

local function zoneLabel(coords)
    return trim(coords and coords.street, 80)
end

function Dispatch.Alert(data)
    data = type(data) == 'table' and data or {}
    local kind = cfg.codes[data.type] and data.type or 'custom'
    local code = cfg.codes[kind]
    local coords = data.coords
    if type(coords) == 'vector3' or type(coords) == 'vector4' then coords = { x = coords.x, y = coords.y, z = coords.z } end
    if type(coords) ~= 'table' or not tonumber(coords.x) then return nil end
    nextAlert = nextAlert + 1
    local audience = data.audience
    if audience ~= 'police' and audience ~= 'ems' and audience ~= 'all' then
        audience = (kind == 'emsdown') and 'all' or ((kind == 'call911' or kind == 'officerdown' or kind == 'panic') and 'all' or 'police')
    end
    local alert = {
        id = nextAlert,
        kind = kind,
        code = trim(data.code, 12) or code.code,
        title = trim(data.title, 60) or code.title,
        description = trim(data.description, 400),
        coords = { x = coords.x + 0.0, y = coords.y + 0.0, z = (tonumber(coords.z) or 0.0) + 0.0 },
        street = trim(data.street, 80) or zoneLabel(coords),
        area = code.exactArea and trim(data.area, 60) or (data.exactArea and trim(data.area, 60)) or 'Unknown',
        message = code.message == true,
        style = { head = code.head, chip = code.chip, chipText = code.chipText },
        direction = trim(data.direction, 16),
        caller = trim(data.caller, 64),
        number = trim(tostring(data.number or ''), 16),
        vehicle = trim(data.vehicle, 64),
        plate = trim(data.plate, 12),
        color = trim(data.color, 32),
        weapon = trim(data.weapon, 48),
        gender = trim(data.gender, 12),
        priority = data.priority == true or code.priority == true,
        blip = { sprite = code.blip, color = code.color, seconds = cfg.blipSeconds },
        status = 'pending',
        intel = nil,
        channel = nil,
        assigned = {},
        audience = audience,
        author = trim(data.author, 64),
        time = os.time(),
        updated = os.time(),
    }
    alerts[#alerts + 1] = alert
    prune()
    local list = receivers(audience)
    for _, src in ipairs(list) do TriggerClientEvent('mdt:client:dispatch', src, 'alert', shapeAlert(alert)) end
    return #list, alert.id
end

exports('Alert', function(data)
    local reached = Dispatch.Alert(data)
    return reached or 0
end)

exports('GetAlerts', function()
    return alerts
end)

local CLIENT_TYPES = { shots = 20, shotsvehicle = 20, officerdown = 30, emsdown = 30, panic = 15, vehicletheft = 30, fight = 30 }

RegisterNetEvent('mdt:server:alert', function(kind, data)
    local src = source
    local cooldown = CLIENT_TYPES[kind]
    if not cooldown or type(data) ~= 'table' then return end
    throttle[src] = throttle[src] or {}
    local now = os.time()
    if throttle[src][kind] and now - throttle[src][kind] < cooldown then return end
    throttle[src][kind] = now
    local job = Bridge.GetJob(src)
    if (kind == 'panic' or kind == 'officerdown' or kind == 'emsdown') and not (job and eligible[job.name]) then return end
    local coords = GetEntityCoords(GetPlayerPed(src))
    local payload = {
        type = kind,
        coords = coords,
        street = data.street,
        area = data.area,
        direction = data.direction,
        vehicle = data.vehicle,
        plate = data.plate,
        color = data.color,
        weapon = data.weapon,
        gender = data.gender,
        description = data.description,
    }
    if kind == 'panic' or kind == 'officerdown' or kind == 'emsdown' then
        local cs = callsignOf(src)
        payload.description = ('%s%s'):format(cs and ('[' .. cs .. '] ') or '', Bridge.GetName(src))
    end
    Dispatch.Alert(payload)
end)

local SETTINGS = {
    { key = 'codes', label = 'Dispatch call types: code, title, colours, blip, priority (JSON)', type = 'json' },
    { key = 'autoDownAlert', label = 'Send officer down automatically on death', type = 'bool' },
    { key = 'alertSeconds', label = 'Keep calls in the MDT for (seconds)', type = 'number', min = 60, max = 7200 },
    { key = 'blipSeconds', label = 'Map blips last (seconds)', type = 'number', min = 10, max = 1800 },
    { key = 'maxAlerts', label = 'Max calls kept', type = 'number', min = 5, max = 300 },
    { key = 'shotCooldown', label = 'Gunshot alert cooldown (seconds)', type = 'number', min = 1, max = 300 },
    { key = 'jobs', label = 'Jobs that receive dispatch (JSON)', type = 'json' },
}

local function applySetting(key, value)
    if value == nil then return end
    cfg[key] = value
    if key == 'jobs' then
        eligible = {}
        for _, job in ipairs(value) do eligible[job] = true end
    end
    TriggerClientEvent('mdt:client:dispatchSetting', -1, key, value)
end

local function registerSettings()
    if GetResourceState('adminmenu') ~= 'started' then return end
    local fields = {}
    for _, field in ipairs(SETTINGS) do
        local copy = {}
        for k, v in pairs(field) do copy[k] = v end
        copy.default = cfg[field.key]
        fields[#fields + 1] = copy
    end
    local ok, current = pcall(function() return exports.adminmenu:RegisterSettings({ title = 'Dispatch', fields = fields }) end)
    if ok and type(current) == 'table' then
        for key, value in pairs(current) do applySetting(key, value) end
    end
end

AddEventHandler('adminmenu:settingChanged', function(resource, key, value)
    if resource == GetCurrentResourceName() then applySetting(key, value) end
end)

AddEventHandler('onResourceStart', function(resource)
    if resource == 'adminmenu' then SetTimeout(500, registerSettings) end
end)

CreateThread(function()
    Wait(1000)
    registerSettings()
end)

RegisterNetEvent('mdt:server:call', function(kind, message, street, area)
    local src = source
    message = trim(message, 250)
    if not message then return end
    throttle[src] = throttle[src] or {}
    local now = os.time()
    if throttle[src].call and now - throttle[src].call < 30 then
        return Bridge.Notify(src, 'Wait before calling again.', 'error')
    end
    throttle[src].call = now
    local identifier = Bridge.GetIdentifier(src)
    local reached = Dispatch.Alert({
        type = kind == '311' and 'call311' or 'call911',
        coords = GetEntityCoords(GetPlayerPed(src)),
        description = message,
        caller = Bridge.GetName(src),
        number = identifier and Fw.PhoneNumber(identifier),
        street = street,
        area = area,
        audience = kind == '311' and 'police' or nil,
    })
    Bridge.Notify(src, (reached or 0) > 0 and 'Your call was sent to dispatch.' or 'No one is available to take your call.', (reached or 0) > 0 and 'success' or 'error')
end)

local function state(src)
    prune()
    local job = Bridge.GetJob(src) or {}
    local mine = category(job.name)
    local list = {}
    for i = #alerts, 1, -1 do
        local a = alerts[i]
        if a.audience == 'all' or a.audience == mine then list[#list + 1] = shapeAlert(a) end
    end
    local officers = {}
    for _, o in ipairs(receivers('all')) do officers[#officers + 1] = officerCard(o) end
    table.sort(officers, function(a, b) return tostring(a.callsign or a.name) < tostring(b.callsign or b.name) end)
    local groups, index = {}, {}
    for _, o in ipairs(officers) do
        local name = o.unit or 'Unassigned'
        if not index[name] then
            index[name] = #groups + 1
            groups[#groups + 1] = { name = name, members = {} }
        end
        local g = groups[index[name]]
        g.members[#g.members + 1] = o
    end
    local named = 0
    for _, g in ipairs(groups) do if g.name ~= 'Unassigned' then named = named + 1 end end
    local counts = { pending = 0, active = 0, open = 0, units = named, onDuty = #officers }
    for _, a in ipairs(list) do
        if a.status == 'pending' then counts.pending = counts.pending + 1 end
        if a.status == 'active' then counts.active = counts.active + 1 end
        if a.status ~= 'resolved' then counts.open = counts.open + 1 end
    end
    return {
        ok = true,
        duty = job.onDuty ~= false,
        me = officerCard(src),
        alerts = list,
        officers = officers,
        units = groups,
        messages = messages,
        counts = counts,
        codes = cfg.codes,
    }
end

local function refresh(id)
    local a = find(id)
    if not a then return end
    a.updated = os.time()
    push('update', shapeAlert(a), a.audience)
end

Mdt.Register('dispatch:state', nil, function(session)
    return state(session.source)
end)

Mdt.Register('dispatch:attach', nil, function(session, data)
    local a = find(data.id)
    if not a then return { ok = false, error = 'That alert is gone.' } end
    local target = tonumber(data.source) or session.source
    if target ~= session.source and not GetPlayerName(target) then return { ok = false, error = 'That unit is not in the city.' } end
    for _, s in ipairs(a.assigned) do if s == target then return { ok = true } end end
    a.assigned[#a.assigned + 1] = target
    if a.status == 'pending' then a.status = 'active' end
    refresh(a.id)
    if target ~= session.source then
        TriggerClientEvent('mdt:client:dispatch', target, 'assigned', shapeAlert(a))
    end
    return { ok = true }
end)

Mdt.Register('dispatch:detach', nil, function(session, data)
    local a = find(data.id)
    if not a then return { ok = false, error = 'That alert is gone.' } end
    local target = tonumber(data.source) or session.source
    for i = #a.assigned, 1, -1 do if a.assigned[i] == target then table.remove(a.assigned, i) end end
    if #a.assigned == 0 and a.status == 'active' then a.status = 'pending' end
    refresh(a.id)
    return { ok = true }
end)

Mdt.Register('dispatch:resolve', nil, function(_, data)
    local a = find(data.id)
    if not a then return { ok = false, error = 'That alert is gone.' } end
    a.status = 'resolved'
    refresh(a.id)
    return { ok = true }
end)

Mdt.Register('dispatch:intel', nil, function(session, data)
    local a = find(data.id)
    if not a then return { ok = false, error = 'That alert is gone.' } end
    a.intel = trim(data.text, 500)
    a.intelBy = session.name
    refresh(a.id)
    return { ok = true }
end)

Mdt.Register('dispatch:channel', nil, function(_, data)
    local a = find(data.id)
    if not a then return { ok = false, error = 'That alert is gone.' } end
    local channel = tonumber(data.channel)
    if channel and (channel < cfg.radioChannels.min or channel > cfg.radioChannels.max) then
        return { ok = false, error = ('Pick a channel between %d and %d.'):format(cfg.radioChannels.min, cfg.radioChannels.max) }
    end
    a.channel = channel and (math.floor(channel * 10 + 0.5) / 10) or nil
    refresh(a.id)
    return { ok = true }
end)

Mdt.Register('dispatch:custom', nil, function(session, data)
    local title = trim(data.title, 60)
    if not title then return { ok = false, error = 'Give the alert a title.' } end
    local coords = GetEntityCoords(GetPlayerPed(session.source))
    if type(data.coords) == 'table' and tonumber(data.coords.x) and tonumber(data.coords.y) then
        coords = vector3(tonumber(data.coords.x), tonumber(data.coords.y), tonumber(data.coords.z) or coords.z)
    end
    local cs = callsignOf(session.source)
    local _, id = Dispatch.Alert({
        type = 'custom',
        code = trim(data.code, 12),
        title = title,
        description = trim(data.description, 400),
        coords = coords,
        street = data.street,
        area = data.area,
        priority = data.priority == true,
        audience = data.audience,
        author = ('%s%s'):format(cs and ('[' .. cs .. '] ') or '', session.name),
    })
    return { ok = true, id = id }
end)

Mdt.Register('dispatch:message', nil, function(session, data)
    local text = trim(data.text, 300)
    if not text then return { ok = false } end
    nextMessage = nextMessage + 1
    local msg = { id = nextMessage, name = session.name, callsign = callsignOf(session.source), department = Mdt.DeptLabel(session.department), text = text, time = os.time(), source = session.source }
    messages[#messages + 1] = msg
    while #messages > 100 do table.remove(messages, 1) end
    push('message', msg, 'all')
    return { ok = true }
end)

Mdt.Register('dispatch:status', nil, function(session, data)
    local value = ({ Available = true, Busy = true, Enroute = true, ['On Scene'] = true, Break = true })[data.status] and data.status or 'Available'
    status[session.source] = value
    push('officers', nil, 'all')
    return { ok = true }
end)

Mdt.Register('dispatch:unit', nil, function(session, data)
    units[session.source] = trim(data.name, 24)
    push('officers', nil, 'all')
    return { ok = true }
end)

AddEventHandler('playerDropped', function()
    local src = source
    status[src], units[src], throttle[src] = nil, nil, nil
    for _, a in ipairs(alerts) do
        for i = #a.assigned, 1, -1 do if a.assigned[i] == src then table.remove(a.assigned, i) end end
    end
end)
end

do
local TICKET_SECONDS = 180
local tickets, finished = {}, {}

local function publicBase(endpoint)
    local configured = GetConvar('mdt:mediaUrl', ''):gsub('/+$', '')
    if configured ~= '' then return configured end
    local web = GetConvar('web_baseUrl', ''):gsub('^https?://', ''):gsub('/+$', '')
    if web ~= '' and not web:find('users.cfx.re', 1, true) then return ('https://%s/%s'):format(web, GetCurrentResourceName()) end
    if type(endpoint) == 'string' and endpoint:match('^[%w%.%-]+:%d+$') then
        return ('http://%s/%s'):format(endpoint, GetCurrentResourceName())
    end
end

local function token()
    local hex, out = '0123456789abcdef', {}
    for i = 1, 32 do
        local n = math.random(1, 16)
        out[i] = hex:sub(n, n)
    end
    return table.concat(out)
end

local last = {}

Mdt.Register('camera:ticket', nil, function(session, data)
    local now = os.time()
    if last[session.source] and now - last[session.source] < 1 then return { ok = false, error = 'busy' } end
    last[session.source] = now
    if Bridge.GetItemCount(session.source, Config.Camera.item) < 1 and not session.admin then return { ok = false, error = 'camera' } end
    local base = publicBase(data.endpoint)
    if not base then return { ok = false, error = 'host' } end
    local key = token()
    tickets[key] = {
        identifier = session.identifier,
        name = session.name,
        department = session.department,
        base = base,
        location = Mdt.Trim(data.location, 100) or 'Los Santos',
        expires = now + TICKET_SECONDS,
    }
    TriggerEvent('mdt:media:allow', key)
    return { ok = true, token = key }
end)

AddEventHandler('mdt:media:stored', function(key, id, file)
    local ticket = tickets[key]
    if not ticket then return end
    tickets[key] = nil
    local url = ('%s/media/%s'):format(ticket.base, file)
    MySQL.insert.await('INSERT INTO codera_mdt_gallery (id, url, location, author, author_identifier, department) VALUES (?, ?, ?, ?, ?, ?)', {
        id, url, ticket.location, ticket.name, ticket.identifier, ticket.department,
    })
    finished[key] = { id = id, url = url, location = ticket.location, identifier = ticket.identifier, expires = os.time() + TICKET_SECONDS }
end)

Mdt.Register('camera:finish', nil, function(session, data)
    local row = type(data.token) == 'string' and finished[data.token]
    if not row or row.identifier ~= session.identifier then return { ok = false } end
    finished[data.token] = nil
    return { ok = true, item = { id = row.id, url = row.url, location = row.location, time = os.time() } }
end)

CreateThread(function()
    while true do
        Wait(60000)
        local now = os.time()
        for key, ticket in pairs(tickets) do if ticket.expires < now then tickets[key] = nil end end
        for key, row in pairs(finished) do if row.expires < now then finished[key] = nil end end
    end
end)

AddEventHandler('playerDropped', function()
    last[source] = nil
end)
end

do
local trim, decode = Mdt.Trim, Mdt.Decode
local cfg = Config.Evidence

local drops = {}
local nextDrop = 0
local limiter = {}

local function dnaOf(identifier)
    local h = 0
    for i = 1, #identifier do h = (h * 31 + identifier:byte(i)) % 4294967296 end
    local chars, out = 'ACGT', {}
    for i = 1, 12 do
        h = (h * 1103515245 + 12345) % 2147483648
        local n = (h % 4) + 1
        out[i] = chars:sub(n, n)
    end
    return ('%s-%s-%s'):format(table.concat(out, '', 1, 4), table.concat(out, '', 5, 8), table.concat(out, '', 9, 12))
end

Evidence = { DnaOf = dnaOf }

local function isOfficer(src)
    local job = Bridge.GetJob(src)
    return job and Config.Departments[job.name] and Mdt.Category(job.name) == 'Law Enforcement'
end

local function audience()
    local out = {}
    for _, src in ipairs(Bridge.GetPlayers()) do
        if isOfficer(src) then out[#out + 1] = src end
    end
    return out
end

local function addDrop(drop)
    nextDrop = nextDrop + 1
    drop.id = nextDrop
    drop.time = os.time()
    drops[drop.id] = drop
    for _, src in ipairs(audience()) do TriggerClientEvent('mdt:client:evidenceDrop', src, drop) end
end

local function allowed(src, key, per)
    local now = GetGameTimer()
    limiter[src] = limiter[src] or {}
    local last = limiter[src][key] or 0
    if now - last < per then return false end
    limiter[src][key] = now
    return true
end

RegisterNetEvent('mdt:server:casing', function(data)
    local src = source
    if type(data) ~= 'table' or not allowed(src, 'casing', 900) then return end
    local ped = GetPlayerPed(src)
    local coords = GetEntityCoords(ped)
    local at = type(data.coords) == 'table' and vector3(tonumber(data.coords.x) or 0, tonumber(data.coords.y) or 0, tonumber(data.coords.z) or 0) or coords
    if #(at - coords) > 6.0 then at = coords end
    addDrop({
        kind = 'casing',
        coords = { x = at.x, y = at.y, z = at.z },
        weapon = trim(data.weapon, 48) or 'Unknown',
        ammo = trim(data.ammo, 48) or 'Unknown',
        serial = trim(data.serial, 32),
        street = trim(data.street, 80),
    })
end)

RegisterNetEvent('mdt:server:blood', function(data)
    local src = source
    if type(data) ~= 'table' or not allowed(src, 'blood', 8000) then return end
    local identifier = Bridge.GetIdentifier(src)
    if not identifier then return end
    local coords = GetEntityCoords(GetPlayerPed(src))
    addDrop({
        kind = 'blood',
        coords = { x = coords.x, y = coords.y, z = coords.z },
        dna = dnaOf(identifier),
        street = trim(data.street, 80),
    })
end)

lib.callback.register('mdt:evidence:drops', function(src)
    if not isOfficer(src) then return {} end
    local out, now = {}, os.time()
    for id, d in pairs(drops) do
        local life = d.kind == 'blood' and cfg.bloodSeconds or cfg.casingSeconds
        if now - d.time > life then drops[id] = nil else out[#out + 1] = d end
    end
    return out
end)

local LABELS = { casing = 'Bullet Casing', blood = 'Blood Sample', projectile = 'Projectile', item = 'Evidence' }

lib.callback.register('mdt:evidence:collect', function(src, id)
    if not isOfficer(src) then return { ok = false } end
    local drop = drops[tonumber(id) or -1]
    if not drop then return { ok = false, error = 'Someone already collected that.' } end
    local ped = GetPlayerPed(src)
    if #(GetEntityCoords(ped) - vector3(drop.coords.x, drop.coords.y, drop.coords.z)) > cfg.pickupDistance + 1.5 then return { ok = false, error = 'Get closer.' } end
    local info = {
        weapon = drop.weapon,
        ammo = drop.ammo,
        serial = drop.serial,
        dna = drop.dna,
        street = drop.street,
        dropped = drop.time,
    }
    local label = LABELS[drop.kind] or 'Evidence'
    if drop.kind == 'casing' and drop.ammo and drop.ammo ~= 'Unknown' then label = ('%s (%s)'):format(label, drop.ammo) end
    drops[drop.id] = nil
    local evidenceId = MySQL.insert.await('INSERT INTO codera_mdt_evidence (kind, label, data, location, collected_by) VALUES (?, ?, ?, ?, ?)', {
        drop.kind, label, json.encode(info), drop.street, Bridge.GetName(src),
    })
    local metadata = {
        evidence = evidenceId,
        label = ('Evidence #%d'):format(evidenceId),
        description = ('%s collected at %s'):format(label, drop.street or 'an unknown location'),
    }
    if not Bridge.AddItem(src, 'evidence_bag', 1, metadata) then
        Bridge.Notify(src, ('Your pockets are full. The %s was logged as evidence #%d.'):format(label:lower(), evidenceId), 'inform')
    end
    for _, officer in ipairs(audience()) do TriggerClientEvent('mdt:client:evidenceGone', officer, drop.id) end
    return { ok = true, id = evidenceId, label = label }
end)

local function bagsOf(src)
    local ids = {}
    if Bridge.Inventory == 'ox' then
        for _, slot in pairs(exports.ox_inventory:Search(src, 'slots', 'evidence_bag') or {}) do
            local id = slot.metadata and tonumber(slot.metadata.evidence)
            if id then ids[#ids + 1] = id end
        end
    end
    if #ids == 0 then
        for _, row in ipairs(MySQL.query.await('SELECT id FROM codera_mdt_evidence WHERE collected_by = ? AND inspected = 0 ORDER BY id DESC LIMIT 20', { Bridge.GetName(src) }) or {}) do
            ids[#ids + 1] = row.id
        end
    end
    return ids
end

local function report(row)
    local data = decode(row.data)
    local out = {
        id = row.id,
        kind = row.kind,
        label = row.label,
        location = row.location,
        collectedBy = row.collected_by,
        time = tonumber(row.time) or os.time(),
        case = row.case_id,
        inspected = row.inspected == 1 or row.inspected == true,
        weapon = data.weapon,
        ammo = data.ammo,
        serial = data.serial,
        dna = data.dna,
    }
    if row.case_id then
        local r = MySQL.single.await('SELECT id, title FROM codera_mdt_records WHERE id = ?', { row.case_id })
        out.caseTitle = r and r.title
    end
    if data.dna then
        local match = MySQL.single.await('SELECT identifier FROM codera_mdt_profiles WHERE dna = ? LIMIT 1', { data.dna })
        local c = match and Fw.CitizenByIdentifier(match.identifier)
        out.match = c and { cid = c.cid, name = Mdt.FullName(c) } or nil
    end
    return out
end

Mdt.Register('evidence:bags', nil, function(session)
    local ids = bagsOf(session.source)
    if #ids == 0 then return { ok = true, list = {} } end
    local rows = MySQL.query.await('SELECT *, UNIX_TIMESTAMP(created_at) AS time FROM codera_mdt_evidence WHERE id IN (?) ORDER BY id DESC', { ids }) or {}
    local out = {}
    for _, row in ipairs(rows) do out[#out + 1] = report(row) end
    return { ok = true, list = out }
end)

Mdt.Register('evidence:inspect', 'evidence.manage', function(session, data)
    local id = tonumber(data.id) or 0
    local row = MySQL.single.await('SELECT *, UNIX_TIMESTAMP(created_at) AS time FROM codera_mdt_evidence WHERE id = ?', { id })
    if not row then return { ok = false, error = 'That evidence does not exist.' } end
    if not Player(session.source).state.mdtInspecting then return { ok = false, error = 'Use the forensics bench at MRPD.' } end
    MySQL.update.await('UPDATE codera_mdt_evidence SET inspected = 1 WHERE id = ?', { id })
    row.inspected = 1
    return { ok = true, report = report(row) }
end)

Mdt.Register('evidence:get', nil, function(_, data)
    local row = MySQL.single.await('SELECT *, UNIX_TIMESTAMP(created_at) AS time FROM codera_mdt_evidence WHERE id = ?', { tonumber(data.id) or 0 })
    if not row then return { ok = false, error = 'That evidence does not exist.' } end
    local out = report(row)
    if not out.inspected then out.weapon, out.ammo, out.serial, out.dna, out.match = nil, nil, nil, nil, nil end
    return { ok = true, report = out }
end)

RegisterNetEvent('mdt:server:inspecting', function(state)
    local src = source
    if state then
        local ped = GetPlayerPed(src)
        local near = false
        for _, spot in ipairs(Config.Locations.inspect) do
            if #(GetEntityCoords(ped) - spot.coords) < 4.0 then near = true end
        end
        if not near then return end
    end
    Player(src).state:set('mdtInspecting', state == true, false)
end)

CreateThread(function()
    while true do
        Wait(60000)
        local now = os.time()
        for id, d in pairs(drops) do
            local life = d.kind == 'blood' and cfg.bloodSeconds or cfg.casingSeconds
            if now - d.time > life then drops[id] = nil end
        end
    end
end)

AddEventHandler('playerDropped', function()
    limiter[source] = nil
end)
end

do
local decode = Mdt.Decode

local function vehicleOf(net)
    local entity = NetworkGetEntityFromNetworkId(tonumber(net) or 0)
    if not entity or entity == 0 or not DoesEntityExist(entity) or GetEntityType(entity) ~= 2 then return nil end
    return entity
end

local function near(src, entity, range)
    return #(GetEntityCoords(GetPlayerPed(src)) - GetEntityCoords(entity)) <= range
end

Mdt.Register('vehicle:syncFob', nil, function(session, data)
    local entity = vehicleOf(data.net)
    if not entity or not near(session.source, entity, 6.0) then return { ok = false, error = 'Get closer to the vehicle.' } end
    local fobs = Entity(entity).state.fobs or {}
    fobs[tostring(session.source)] = true
    Entity(entity).state:set('fobs', fobs, true)
    return { ok = true, plate = (GetVehicleNumberPlateText(entity) or ''):gsub('^%s+', ''):gsub('%s+$', '') }
end)

Mdt.Register('vehicle:clearFobs', nil, function(session, data)
    local entity = vehicleOf(data.net)
    if not entity or not near(session.source, entity, 6.0) then return { ok = false, error = 'Get closer to the vehicle.' } end
    Entity(entity).state:set('fobs', { [tostring(session.source)] = true }, true)
    return { ok = true }
end)

Mdt.Register('vehicle:plate', nil, function(_, data)
    local plate = Mdt.Trim(data.plate, 12)
    if not plate then return { ok = false, error = 'No plate found.' } end
    local rows = Records.VehicleRows(plate, 5)
    local row
    for _, r in ipairs(rows) do if r.plate:gsub('%s', ''):upper() == plate:gsub('%s', ''):upper() then row = r end end
    local result = { ok = true, plate = plate, registered = row ~= nil }
    if row then
        local owner = row.owner and Fw.CitizenByIdentifier(row.owner)
        result.owner = owner and Mdt.FullName(owner) or 'Unknown'
        result.cid = owner and owner.cid
        result.warrants = owner and #Records.WarrantsOf(owner.identifier) or 0
        local flags = MySQL.single.await('SELECT flags FROM codera_mdt_vehicles WHERE plate = ?', { row.plate })
        result.flags = decode(flags and flags.flags)
    end
    result.bolo = MySQL.scalar.await('SELECT title FROM codera_mdt_bolos WHERE plate = ? AND active = 1 LIMIT 1', { plate })
    return result
end)

Mdt.Register('vehicle:bracelets', nil, function(session)
    local coords = GetEntityCoords(GetPlayerPed(session.source))
    local out = {}
    for _, src in ipairs(Bridge.GetPlayers()) do
        if src ~= session.source and Player(src).state.bracelet then
            local dist = #(coords - GetEntityCoords(GetPlayerPed(src)))
            out[#out + 1] = { name = Bridge.GetName(src), distance = math.floor(dist) }
        end
    end
    table.sort(out, function(a, b) return a.distance < b.distance end)
    return { ok = true, list = out }
end)

Mdt.Register('bracelet:set', 'justice.process', function(_, data)
    local c = Fw.Citizen(tonumber(data.cid) or -1)
    if not c then return { ok = false, error = 'That citizen does not exist.' } end
    local player = Bridge.GetPlayerByIdentifier(c.identifier)
    local src = player and Bridge.GetSource(player)
    if not src then return { ok = false, error = 'The citizen must be in the city.' } end
    Player(src).state:set('bracelet', data.on == true, true)
    return { ok = true }
end)
end
