local currentDoorStates = {} -- Local cache for door lock states
local accessibleUnits = {} -- Units current player has keys/ownership for
local activeStashZones = {} -- List of active ox_target zone IDs

-- Performance Caching
local cachedIsPolice = false
local stashLosCache = {}

-- Update police status on job/duty change to avoid per-frame export calls
local function UpdatePoliceStatus()
    local PlayerData = exports.qbx_core:GetPlayerData()
    local job = PlayerData and PlayerData.job
    if not job then 
        cachedIsPolice = false
        return 
    end
    
    local isCop = Config.PoliceJobs[job.name] ~= nil
    local onDuty = job.onduty or job.onDuty
    if onDuty == nil then onDuty = true end -- Fallback
    
    cachedIsPolice = isCop and onDuty
end

local function IsPolice()
    return cachedIsPolice
end

--------------------------------------------------------------------------------
-- Management NPC & Target Setup
--------------------------------------------------------------------------------

CreateThread(function()
    local cfg = Config.Management
    lib.requestModel(cfg.model)
    
    local ped = CreatePed(4, cfg.model, cfg.coords.x, cfg.coords.y, cfg.coords.z - 1.0, cfg.coords.w, false, false)
    SetEntityAsMissionEntity(ped, true, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetEntityInvincible(ped, true)
    FreezeEntityPosition(ped, true)
    
    exports.ox_target:addLocalEntity(ped, {
        {
            name = 'storage_management',
            label = cfg.label,
            icon = 'fa-solid fa-file-contract',
            onSelect = function()
                OpenManagementMenu()
            end,
            distance = 2.0
        },
        {
            -- Police Emergency Access at Management NPC
            name = 'storage_police',
            label = L('police_access'),
            icon = 'fa-solid fa-shield-halved',
            onSelect = function()
                if IsPolice() then
                    OpenPoliceMenu()
                end
            end,
            canInteract = function()
                return IsPolice()
            end,
            distance = 2.0
        }
    })
end)

--------------------------------------------------------------------------------
-- Stash Target Management
--------------------------------------------------------------------------------

-- Refresh interaction zones (calls when access changes or job updates)
function RefreshStashTargetZones()
    -- Cleanup old zones
    for _, zoneId in ipairs(activeStashZones) do
        exports.ox_target:removeZone(zoneId)
    end
    activeStashZones = {}

    local isCop = IsPolice()
    
    for unitId, unit in pairs(Config.Units) do
        local hasAccess = accessibleUnits[unitId] == true
        
        -- Show stashes if Authorized OR Police on duty
        if hasAccess or Config.Debug or isCop then
            for i, stash in ipairs(unit.stashes) do
                local zoneId = exports.ox_target:addBoxZone({
                    coords = stash.coords,
                    size = vec3(1.0, 1.0, 1.5),
                    rotation = 0,
                    debug = Config.Debug,
                    options = {
                        {
                            name = 'stash_' .. unitId .. '_' .. i,
                            label = (isCop and not hasAccess) and L('search_storage') or stash.label .. (Config.Debug and (" (" .. unitId .. ")") or ""),
                            icon = isCop and 'fa-solid fa-file-shield' or 'fa-solid fa-vault',
                            onSelect = function()
                                OpenUnitStash(unitId, i)
                            end,
                            canInteract = function()
                                -- Optimized Line-of-Sight Check (Throttled to 1000ms)
                                local now = GetGameTimer()
                                local zoneName = 'stash_' .. unitId .. '_' .. i
                                
                                if stashLosCache[zoneName] and (now - stashLosCache[zoneName].time) < 1000 then
                                    return stashLosCache[zoneName].result
                                end

                                local playerPed = cache.ped
                                local playerCoords = GetEntityCoords(playerPed)
                                local targetCoords = stash.coords
                                
                                -- Raycast to check if player can actually see the stash
                                local handle = StartExpensiveSynchronousShapeTestLosProbe(playerCoords.x, playerCoords.y, playerCoords.z + 0.5, targetCoords.x, targetCoords.y, targetCoords.z, 17, playerPed, 0)
                                local _, hit, endCoords, _, entity = GetShapeTestResult(handle)
                                
                                local result = true
                                if hit == 1 then
                                    local distToHit = #(playerCoords - endCoords)
                                    local distToStash = #(playerCoords - targetCoords)
                                    if distToHit < (distToStash - 0.2) then
                                        result = false
                                    end
                                end
                                
                                stashLosCache[zoneName] = { time = now, result = result }
                                return result
                            end,
                            distance = 2.5
                        }
                    }
                })
                table.insert(activeStashZones, zoneId)
            end
        end
    end
end

-- Open stash with server-side access verification
function OpenUnitStash(unitId, stashIndex)
    lib.callback('z-storage:server:checkAccess', false, function(hasAccess)
        if not hasAccess then
            lib.notify({ description = L('not_owner'), type = 'error' })
            return
        end

        exports.ox_inventory:openInventory('stash', { id = unitId .. '_stash_' .. stashIndex })
    end, unitId)
end

--------------------------------------------------------------------------------
-- Events & Sync
--------------------------------------------------------------------------------

-- Initial Door State Sync
RegisterNetEvent('z-storage:client:initialSync', function(states)
    currentDoorStates = states
end)

-- Animation for door operations (integration with ox_doorlock)
RegisterNetEvent('ox_doorlock:setState', function(id, state, src)
    if src == cache.serverId then
        local playerCoords = GetEntityCoords(cache.ped)
        local isNearStorage = false
        
        for _, unit in pairs(Config.Units) do
            if #(playerCoords - unit.door.coords) < 3.0 then
                isNearStorage = true; break
            end
        end

        if isNearStorage then
            local anim = { dict = 'anim@heists@keycard@', clip = 'exit' }
            lib.requestAnimDict(anim.dict)
            TaskPlayAnim(cache.ped, anim.dict, anim.clip, 8.0, -8.0, 1000, 48, 0, false, false, false)
        end
    end
end)

-- Job/Duty updates for access refresh
RegisterNetEvent('QBCore:Client:OnJobUpdate', function()
    UpdatePoliceStatus()
    SyncPlayerAccess()
end)

RegisterNetEvent('QBCore:Client:SetDuty', function()
    UpdatePoliceStatus()
    SyncPlayerAccess()
end)

-- Main initialization logic
local function InitializeResource()
    UpdatePoliceStatus()
    SyncPlayerAccess()
    lib.callback('z-storage:server:getDoorStates', false, function(states)
        if not states then return end
        for unitId, locked in pairs(states) do
            TriggerEvent('z-storage:client:syncDoor', unitId, locked, true)
        end
    end)
end

RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function()
    Wait(1000); InitializeResource()
end)

AddEventHandler('onClientResourceStart', function(resourceName)
    if GetCurrentResourceName() ~= resourceName then return end
    Wait(500); InitializeResource()
end)

-- Sync owned unit IDs from server
function SyncPlayerAccess()
    lib.callback('z-storage:server:getOwnedUnitIds', false, function(units)
        accessibleUnits = units or {}
        RefreshStashTargetZones()
    end)
end

RegisterNetEvent('z-storage:client:updateAccess', function(unitId, state)
    accessibleUnits[unitId] = state
    RefreshStashTargetZones()
end)

--------------------------------------------------------------------------------
-- Admin/Debug Handlers
--------------------------------------------------------------------------------

RegisterNetEvent('z-storage:client:debugMenu', function()
    local playerCoords = GetEntityCoords(PlayerPedId())
    print('^3--- LOCAL DOOR DEBUG ---^7')
    for id, locked in pairs(currentDoorStates) do
        local unit = Config.Units[id]
        if unit.door then
            local dist = #(playerCoords - unit.door.coords)
            print(string.format('Unit: %s | State: %s | Dist: %.1fm', id, locked and "LOCKED" or "OPEN", dist))
        end
    end
end)

RegisterNetEvent('z-storage:client:getPos', function()
    local coords = GetEntityCoords(PlayerPedId())
    print('^2--- POSITION ---^7')
    print('^5coords = vec3(' .. string.format("%.2f", coords.x) .. ', ' .. string.format("%.2f", coords.y) .. ', ' .. string.format("%.2f", coords.z - 0.95) .. '),')
    lib.notify({ title = 'Position printed to F8', type = 'inform' })
end)
