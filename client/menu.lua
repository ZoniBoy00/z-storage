function OpenManagementMenu()
    lib.callback('z-storage:server:getStorages', false, function(storages)
        local options = {}
        local available = {}
        local owned = {}
        
        for id, unit in pairs(Config.Units) do
            local dbData = storages[id]
            
            -- Calculate total slots and weight for the unit
            local totalSlots = 0
            local totalWeight = 0
            for _, stash in ipairs(unit.stashes) do
                totalSlots = totalSlots + stash.slots
                totalWeight = totalWeight + stash.weight
            end
            local weightKg = totalWeight / 1000

            if not dbData or not dbData.owner then
                table.insert(available, { 
                    id = id, 
                    label = unit.label, 
                    price = Config.Prices[unit.type], 
                    type = unit.type,
                    slots = totalSlots,
                    weight = weightKg,
                    stashCount = #unit.stashes
                })
            elseif dbData.isOwner or dbData.hasKey then
                table.insert(owned, { 
                    id = id, 
                    label = unit.label, 
                    expires = dbData.rent_expires, 
                    type = unit.type, 
                    price = Config.Prices[unit.type],
                    isOwner = dbData.isOwner,
                    keys = dbData.keys,
                    slots = totalSlots,
                    weight = weightKg,
                    stashCount = #unit.stashes
                })
            end
        end
        
        -- Sort lists by ID (unit_01, unit_02, etc)
        local sortFn = function(a, b) return a.id < b.id end
        table.sort(available, sortFn)
        table.sort(owned, sortFn)

        if #available > 0 then
            table.insert(options, {
                title = L('available_units'),
                icon = 'fa-solid fa-box-open',
                arrow = true,
                onSelect = function()
                    local subOp = {}
                    for _, v in ipairs(available) do
                        table.insert(subOp, {
                            title = v.label,
                            description = string.format('%s\n%s: %s | %s: %d\n%s: %d kg', 
                                L('rent_info', v.price, Config.RentDurationDays),
                                L('type_info'), L('type_' .. v.type),
                                L('slots'), v.slots,
                                L('weight'), v.weight
                            ),
                            metadata = {
                                { label = L('type_' .. v.type), value = '' },
                                { label = L('slots'), value = v.slots },
                                { label = L('weight'), value = v.weight .. ' kg' }
                            },
                            onSelect = function()
                                TriggerServerEvent('z-storage:server:rentUnit', v.id)
                            end
                        })
                    end
                    lib.registerContext({ id = 'storage_avail', title = L('available_units'), options = subOp, menu = 'storage_main' })
                    lib.showContext('storage_avail')
                end
            })
        end

        if #owned > 0 then
            table.insert(options, {
                title = L('my_units'),
                icon = 'fa-solid fa-key',
                arrow = true,
                onSelect = function()
                    local subOp = {}
                    for _, v in ipairs(owned) do
                        table.insert(subOp, {
                            title = v.label,
                            description = L('rent_expiration', v.expires),
                            onSelect = function()
                                OpenUnitDetails(v)
                            end
                        })
                    end
                    lib.registerContext({ id = 'storage_owned', title = L('my_units'), options = subOp, menu = 'storage_main' })
                    lib.showContext('storage_owned')
                end
            })
        end

        lib.registerContext({ id = 'storage_main', title = L('management_menu'), options = options })
        lib.showContext('storage_main')
    end)
end

function OpenUnitDetails(data)
    local options = {
        {
            title = L('type_' .. data.type),
            icon = 'fa-solid fa-circle-info',
            readOnly = true,
            metadata = {
                { label = L('slots'), value = data.slots },
                { label = L('weight'), value = data.weight .. ' kg' }
            }
        },
        {
            title = L('rent_expiration', data.expires),
            icon = 'fa-solid fa-clock',
            readOnly = true
        },
        {
            title = L('extend_rent'),
            description = L('rent_info', data.price, Config.RentDurationDays),
            icon = 'fa-solid fa-calendar-plus',
            onSelect = function()
                TriggerServerEvent('z-storage:server:extendRent', data.id)
            end
        }
    }

    if data.isOwner then
        table.insert(options, {
            title = L('manage_keys'),
            icon = 'fa-solid fa-user-group',
            onSelect = function()
                OpenAccessMenu(data)
            end
        })

        table.insert(options, {
            title = L('cancel_rent'),
            icon = 'fa-solid fa-trash-can',
            onSelect = function()
                local alert = lib.alertDialog({
                    header = L('cancel_confirm_title'),
                    content = L('cancel_confirm_desc'),
                    centered = true,
                    cancel = true,
                    labels = { confirm = L('confirm'), cancel = L('cancel') }
                })
                
                if alert == 'confirm' then
                    TriggerServerEvent('z-storage:server:cancelRent', data.id)
                end
            end
        })
    end

    lib.registerContext({
        id = 'unit_details',
        title = L('unit_details', data.label),
        menu = 'storage_owned',
        options = options
    })
    lib.showContext('unit_details')
end

function OpenAccessMenu(data)
    lib.registerContext({
        id = 'storage_keys',
        title = L('manage_keys'),
        menu = 'unit_details',
        options = {
            {
                title = L('give_keys'),
                icon = 'fa-solid fa-user-plus',
                onSelect = function()
                    GiveKeysMenu(data.id)
                end
            },
            {
                title = L('remove_keys'),
                icon = 'fa-solid fa-user-minus',
                onSelect = function()
                    RemoveKeysMenu(data)
                end
            }
        }
    })
    lib.showContext('storage_keys')
end

function GiveKeysMenu(unitId)
    lib.callback('z-storage:server:getNearbyPlayers', false, function(players)
        if not players or #players == 0 then
            lib.notify({ description = L('no_players_nearby'), type = 'error' })
            return
        end

        local options = {}
        for _, p in ipairs(players) do
            table.insert(options, {
                title = p.name,
                description = 'ID: ' .. p.id,
                icon = 'fa-solid fa-user',
                onSelect = function()
                    TriggerServerEvent('z-storage:server:giveKeys', unitId, p.id)
                end
            })
        end

        lib.registerContext({
            id = 'storage_give_keys_list',
            title = L('give_keys'),
            menu = 'storage_keys',
            options = options
        })
        lib.showContext('storage_give_keys_list')
    end)
end

function RemoveKeysMenu(data)
    if not data.keys or #data.keys == 0 then
        lib.notify({ description = L('no_players_nearby'), type = 'error' })
        return
    end

    local options = {}
    for _, k in ipairs(data.keys) do
        table.insert(options, {
            title = k.name,
            description = 'CID: ' .. k.citizenid,
            icon = 'fa-solid fa-user-slash',
            onSelect = function()
                TriggerServerEvent('z-storage:server:removeKey', data.id, k.citizenid)
            end
        })
    end

    lib.registerContext({ id = 'storage_remove_keys', title = L('remove_keys'), menu = 'storage_keys', options = options })
    lib.showContext('storage_remove_keys')
end

function OpenPoliceMenu()
    lib.callback('z-storage:server:getPoliceReport', false, function(report)
        local options = {}
        local sortedIds = {}
        for id, _ in pairs(report) do table.insert(sortedIds, id) end
        table.sort(sortedIds)

        for _, id in ipairs(sortedIds) do
            local data = report[id]
            table.insert(options, {
                title = Config.Units[id].label,
                description = data.ownerName,
                icon = data.locked and 'fa-solid fa-lock' or 'fa-solid fa-lock-open',
                metadata = {
                    { label = L('toggle_lock'), value = data.locked and L('locked') or L('unlocked') }
                },
                onSelect = function()
                    TriggerServerEvent('z-storage:server:toggleDoor', id, not data.locked)
                    lib.notify({ description = L('toggle_lock') .. ": " .. id, type = 'inform' })
                end
            })
        end

        lib.registerContext({
            id = 'storage_police_menu',
            title = L('police_access'),
            options = options
        })
        lib.showContext('storage_police_menu')
    end)
end
