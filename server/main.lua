local storages = {} -- Cache for current owner and rental data
local doorStates = {} -- Local tracking of lock states
local oxDoorIds = {} -- unit_id -> ox_doorlock record IDs
local isReady = false -- Initialization flag

-- Register and Sync doors with ox_doorlock
local function SyncWithOxDoorlock(unitId)
    local unit = storages[unitId]
    local unitCfg = Config.Units[unitId]
    if not unit or not unitCfg then return end
    
    local allowedCharacters = {}
    if unit.owner then table.insert(allowedCharacters, unit.owner) end
    if unit.keys then
        for _, cid in ipairs(unit.keys) do table.insert(allowedCharacters, cid) end
    end
    
    local defaults = Config.DoorDefaults or {}

    local function processDoor(doorCfg, suffix)
        local name = "Storage " .. unitId .. (suffix or "")
        local doorData = {
            name = name,
            model = doorCfg.model,
            coords = doorCfg.coords,
            heading = doorCfg.heading,
            state = doorStates[unitId] and 1 or 0,
            characters = allowedCharacters,
            maxDistance = doorCfg.maxDistance or defaults.maxDistance or 2.0,
            lockSound = doorCfg.lockSound or defaults.lockSound or 'door_bolt',
            unlockSound = doorCfg.unlockSound or defaults.unlockSound or 'door_bolt',
            hideUi = doorCfg.hideUi ~= nil and doorCfg.hideUi or (defaults.hideUi ~= nil and defaults.hideUi or true),
            auto = doorCfg.auto ~= nil and doorCfg.auto or (defaults.auto ~= nil and defaults.auto or true),
        }

        local result = MySQL.query.await('SELECT id FROM ox_doorlock WHERE name = ?', {name})
        if result and #result > 0 then
            local doorId = result[1].id
            if not oxDoorIds[unitId] then oxDoorIds[unitId] = {} end
            oxDoorIds[unitId][suffix or "main"] = doorId
            
            -- Edit existing door in memory or DB
            if GetResourceState('ox_doorlock') == 'started' then
                exports.ox_doorlock:editDoor(doorId, { 
                    characters = allowedCharacters, 
                    state = doorData.state,
                    lockSound = doorData.lockSound,
                    unlockSound = doorData.unlockSound,
                    hideUi = doorData.hideUi,
                    auto = doorData.auto,
                    maxDistance = doorData.maxDistance
                })
            else
                MySQL.update.await('UPDATE ox_doorlock SET data = ? WHERE id = ?', {json.encode(doorData), doorId})
            end
        else
            -- Create new door record
            local insertId = MySQL.insert.await('INSERT INTO ox_doorlock (name, data) VALUES (?, ?)', {name, json.encode(doorData)})
            if not oxDoorIds[unitId] then oxDoorIds[unitId] = {} end
            oxDoorIds[unitId][suffix or "main"] = insertId
        end
    end

    if unitCfg.door then processDoor(unitCfg.door) end
    if unitCfg.hidden_door then processDoor(unitCfg.hidden_door, " (Hidden)") end
end

--------------------------------------------------------------------------------
-- Database Initialization & Auto-Install
--------------------------------------------------------------------------------

CreateThread(function()
    Wait(1000) -- Wait for MySQL connection
    
    -- Auto-Run install.sql
    local sqlFile = LoadResourceFile(GetCurrentResourceName(), 'install.sql')
    if sqlFile then
        local queries = {}
        for query in sqlFile:gmatch("CREATE TABLE[^;]+;") do
            local trimmed = query:match("^%s*(.-)%s*$")
            if trimmed and #trimmed > 0 then table.insert(queries, trimmed) end
        end
        for _, query in ipairs(queries) do MySQL.query.await(query) end
        print('^2[z-storage]^7 Database tables verified!')
    end
    
    -- Pre-populate DB with units from config
    local insertQueries = {}
    for id, _ in pairs(Config.Units) do
        table.insert(insertQueries, {query = 'INSERT IGNORE INTO z_storages (unit_id) VALUES (?)', values = {id}})
    end
    if #insertQueries > 0 then MySQL.transaction.await(insertQueries) end
    
    -- Load active rentals and apply states
    local results = MySQL.query.await('SELECT * FROM z_storages')
    local now = os.time() * 1000
    
    for _, row in ipairs(results) do
        local unitId = row.unit_id
        doorStates[unitId] = (row.is_locked ~= 0)
        
        -- Cleanup expired rentals
        if row.owner and row.rent_expires and now > tonumber(row.rent_expires) then
            ClearStorageData(unitId)
            row.owner = nil; row.rent_expires = nil; row.keys = "[]"
        end
        
        row.keys = json.decode(row.keys or "[]")
        storages[unitId] = row

        -- Register ox_inventory stashes if owned
        if row.owner and Config.Units[unitId] then
            for i, stash in ipairs(Config.Units[unitId].stashes) do
                exports.ox_inventory:RegisterStash(unitId .. '_stash_' .. i, stash.label, stash.slots, stash.weight, false)
            end
        end

        SyncWithOxDoorlock(unitId)
    end
    
    isReady = true
    print('^2[z-storage]^7 Initialization complete! Loaded ' .. #results .. ' units.')
end)

-- Clears all data associated with a unit (used for expiration or cancellation)
function ClearStorageData(unitId)
    MySQL.update.await('UPDATE z_storages SET owner = NULL, owner_name = NULL, rent_expires = NULL, `keys` = "[]", is_locked = 1 WHERE unit_id = ?', {unitId})
    doorStates[unitId] = true
    TriggerClientEvent('z-storage:client:syncDoor', -1, unitId, true)
    
    local unitCfg = Config.Units[unitId]
    if unitCfg then
        for i, _ in ipairs(unitCfg.stashes) do
            local stashId = unitId .. '_stash_' .. i
            exports.ox_inventory:ClearInventory(stashId)
            MySQL.query.await('DELETE FROM ox_inventory WHERE name = ?', {stashId})
        end
    end
end

--------------------------------------------------------------------------------
-- Callbacks
--------------------------------------------------------------------------------

-- Returns data for management menu (Available vs Owned)
lib.callback.register('z-storage:server:getStorages', function(source)
    local player = exports.qbx_core:GetPlayer(source)
    if not player then return {} end
    local myCitizenId = player.PlayerData.citizenid
    
    local data = {}
    for id, row in pairs(storages) do
        local isOwner = (row.owner == myCitizenId)
        local hasKey = false
        if not isOwner and row.keys then
            for _, cid in ipairs(row.keys) do
                if cid == myCitizenId then hasKey = true; break end
            end
        end

        if isOwner or hasKey then
            local keyData = {}
            if isOwner and row.keys and #row.keys > 0 then
                -- Build names list for key holders UI
                local placeholders = {}
                for i=1, #row.keys do table.insert(placeholders, "?") end
                local results = MySQL.query.await('SELECT citizenid, charinfo FROM players WHERE citizenid IN (' .. table.concat(placeholders, ",") .. ')', row.keys)
                
                for _, res in ipairs(results) do
                    local charinfo = json.decode(res.charinfo)
                    table.insert(keyData, {
                        citizenid = res.citizenid,
                        name = charinfo.firstname .. " " .. charinfo.lastname
                    })
                end
            end

            data[id] = {
                owner = row.owner,
                isOwner = isOwner,
                hasKey = hasKey,
                keys = isOwner and keyData or nil,
                rent_expires = row.rent_expires and os.date('%Y-%m-%d %H:%M', tonumber(row.rent_expires) / 1000) or nil
            }
        end
    end
    return data
end)

-- Used by client to set authorized interaction zones
lib.callback.register('z-storage:server:getOwnedUnitIds', function(source)
    while not isReady do Wait(100) end
    local player = exports.qbx_core:GetPlayer(source)
    if not player then return {} end
    local myCitizenId = player.PlayerData.citizenid

    local data = {}
    for id, row in pairs(storages) do
        local isOwner = (tostring(row.owner) == tostring(myCitizenId))
        local hasKey = false
        if not isOwner and row.keys then
            for _, cid in ipairs(row.keys) do
                if tostring(cid) == tostring(myCitizenId) then hasKey = true; break end
            end
        end

        if isOwner or hasKey then data[id] = true end
    end
    return data
end)

-- Police Raid diagnostic report
lib.callback.register('z-storage:server:getPoliceReport', function(source)
    local player = exports.qbx_core:GetPlayer(source)
    if not player or not Config.PoliceJobs[player.PlayerData.job.name] or not player.PlayerData.job.onduty then return {} end
    
    local data = {}
    local L = function(key) return Config.Locales[Config.Locale][key] or key end
    for id, row in pairs(storages) do
        data[id] = {
            ownerName = row.owner_name or L('unit_no_owner'),
            locked = doorStates[id]
        }
    end
    return data
end)

-- Main Access Verification for Stashes/Doors
lib.callback.register('z-storage:server:checkAccess', function(source, unitId)
    local player = exports.qbx_core:GetPlayer(source)
    if not player then return false, true end
    
    local citizenid = player.PlayerData.citizenid
    local unit = storages[unitId]
    if not unit then return false, true end

    -- Police bypass
    local job = player.PlayerData.job
    local isCop = Config.PoliceJobs[job.name] and job.onduty
    if isCop then return true, doorStates[unitId] end
    
    -- Owner/Key check
    if not unit.owner then return false, doorStates[unitId] end
    
    local hasAccess = (unit.owner == citizenid)
    if not hasAccess and unit.keys then
        for _, cid in ipairs(unit.keys) do
            if cid == citizenid then hasAccess = true; break end
        end
    end

    if not hasAccess then return false, doorStates[unitId] end
    
    -- Expiration check for civilians
    if unit.rent_expires and os.time() * 1000 > tonumber(unit.rent_expires) then
        return false, doorStates[unitId]
    end

    return true, doorStates[unitId]
end)

lib.callback.register('z-storage:server:getNearbyPlayers', function(source)
    local coords = GetEntityCoords(GetPlayerPed(source))
    local players = exports.qbx_core:GetQBPlayers()
    local nearby = {}
    if not players then return nearby end
    for _, item in pairs(players) do
        local targetPed = GetPlayerPed(item.PlayerData.source)
        local targetCoords = GetEntityCoords(targetPed)
        if #(coords - targetCoords) < 5.0 and item.PlayerData.source ~= source then
            table.insert(nearby, {
                id = item.PlayerData.source,
                name = item.PlayerData.charinfo.firstname .. " " .. item.PlayerData.charinfo.lastname,
                citizenid = item.PlayerData.citizenid
            })
        end
    end
    return nearby
end)

--------------------------------------------------------------------------------
-- Interaction Events
--------------------------------------------------------------------------------

-- Give keys to another player
RegisterNetEvent('z-storage:server:giveKeys', function(unitId, targetSource)
    local src = source
    local player = exports.qbx_core:GetPlayer(src)
    local target = exports.qbx_core:GetPlayer(targetSource)
    
    if not player or not target or not storages[unitId] then return end
    if storages[unitId].owner ~= player.PlayerData.citizenid then return end
    
    local targetCid = target.PlayerData.citizenid
    local keys = storages[unitId].keys or {}
    for _, cid in ipairs(keys) do
        if cid == targetCid then
            TriggerClientEvent('ox_lib:notify', src, { description = L('already_has_keys'), type = 'error' })
            return
        end
    end
    
    table.insert(keys, targetCid)
    storages[unitId].keys = keys
    MySQL.update.await('UPDATE z_storages SET `keys` = ? WHERE unit_id = ?', { json.encode(keys), unitId })
    
    SyncWithOxDoorlock(unitId)
    TriggerClientEvent('z-storage:client:updateAccess', targetSource, unitId, true)
    TriggerClientEvent('ox_lib:notify', src, { description = L('keys_given', target.PlayerData.charinfo.firstname), type = 'success' })
    TriggerClientEvent('ox_lib:notify', targetSource, { description = L('keys_received', Config.Units[unitId].label), type = 'inform' })
end)

-- Revoke keys
RegisterNetEvent('z-storage:server:removeKey', function(unitId, targetCid)
    local src = source
    local player = exports.qbx_core:GetPlayer(src)
    if not player or not storages[unitId] then return end
    if storages[unitId].owner ~= player.PlayerData.citizenid then return end
    
    local keys = storages[unitId].keys or {}
    local newKeys = {}
    for _, cid in ipairs(keys) do
        if cid ~= targetCid then table.insert(newKeys, cid) end
    end
    
    storages[unitId].keys = newKeys
    MySQL.update.await('UPDATE z_storages SET `keys` = ? WHERE unit_id = ?', { json.encode(newKeys), unitId })
    
    SyncWithOxDoorlock(unitId)
    local target = exports.qbx_core:GetPlayerByCitizenId(targetCid)
    if target then
        TriggerClientEvent('z-storage:client:updateAccess', target.PlayerData.source, unitId, false)
    end
end)

-- Main rent mechanism
RegisterNetEvent('z-storage:server:rentUnit', function(unitId)
    local src = source
    local player = exports.qbx_core:GetPlayer(src)
    if not player or not Config.Units[unitId] then return end
    
    if storages[unitId].owner then
        TriggerClientEvent('ox_lib:notify', src, { description = L('already_rented'), type = 'error' })
        return
    end
    
    local type = Config.Units[unitId].type
    local price = Config.Prices[type]
    
    if player.Functions.RemoveMoney('bank', price, "Storage Rental") then
        local expires = os.time() + (Config.RentDurationDays * 24 * 60 * 60)
        local ownerName = player.PlayerData.charinfo.firstname .. " " .. player.PlayerData.charinfo.lastname
        
        MySQL.update.await('UPDATE z_storages SET owner = ?, owner_name = ?, rent_expires = ?, is_locked = 1 WHERE unit_id = ?', 
            {player.PlayerData.citizenid, ownerName, expires * 1000, unitId})
        
        storages[unitId].owner = player.PlayerData.citizenid
        storages[unitId].owner_name = ownerName
        storages[unitId].rent_expires = expires * 1000
        storages[unitId].keys = {}
        doorStates[unitId] = true
        
        -- Register stashes for the new owner
        for i, stash in ipairs(Config.Units[unitId].stashes) do
            exports.ox_inventory:RegisterStash(unitId .. '_stash_' .. i, stash.label, stash.slots, stash.weight, false)
        end
        
        SyncWithOxDoorlock(unitId)
        TriggerClientEvent('z-storage:client:updateAccess', src, unitId, true)
        TriggerClientEvent('ox_lib:notify', src, { description = L('rent_success', Config.Units[unitId].label), type = 'success' })
    else
        TriggerClientEvent('ox_lib:notify', src, { description = L('no_money'), type = 'error' })
    end
end)

-- Toggle Lock (Doors)
RegisterNetEvent('z-storage:server:toggleDoor', function(unitId, state)
    local src = source
    doorStates[unitId] = state
    MySQL.update.await('UPDATE z_storages SET is_locked = ? WHERE unit_id = ?', {state and 1 or 0, unitId})
    
    -- Sync with ox_doorlock record
    if oxDoorIds[unitId] then
        for suffix, doorId in pairs(oxDoorIds[unitId]) do
            exports.ox_doorlock:setState(doorId, state and 1 or 0)
        end
    end
end)

--------------------------------------------------------------------------------
-- Admin Commands
--------------------------------------------------------------------------------

lib.addCommand('debugunits', {
    help = 'Check all storage states (Admin Only)',
    restricted = 'group.admin'
}, function(source)
    TriggerClientEvent('z-storage:client:debugMenu', source)
    print('^3--- STORAGE SERVER DEBUG ---^7')
    for id, state in pairs(doorStates) do
        print(string.format('Unit: %s | Locked: %s | Owner: %s', id, tostring(state), storages[id] and storages[id].owner or 'None'))
    end
end)

lib.addCommand('getpos', {
    help = 'Get current coordinates for stash placing (Admin Only)',
    restricted = 'group.admin'
}, function(source)
    TriggerClientEvent('z-storage:client:getPos', source)
end)

RegisterCommand('debugstorages', function(source)
    if source ~= 0 then return end -- Console only
    print('^3--- STORAGE DEBUG ---^7')
    for id, state in pairs(doorStates) do
        print(string.format('Unit: %s | Locked: %s | Owner: %s', id, tostring(state), storages[id] and storages[id].owner or 'None'))
    end
end, true)

lib.callback.register('z-storage:server:getDoorStates', function() return doorStates end)
