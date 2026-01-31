Config = {}
Config.Debug = false -- Set to true to see stash red boxes and unit IDs
Config.Locale = 'en' -- 'en' or 'fi'

-- Rental Settings
Config.RentDurationDays = 7
Config.Prices = {
    ['small'] = 500,
    ['medium'] = 1000,
    ['large'] = 2500
}

-- Management NPC Settings
Config.Management = {
    coords = vec4(-1723.9226, -741.8068, 10.1900, 301.3417),
    model = `a_m_m_business_01`,
    label = 'Storage Management'
}

-- Jobs authorized for raids and emergency access
Config.PoliceJobs = {
    ['police'] = 0,
    -- ['sheriff'] = 0
}

-- ox_doorlock record defaults
Config.DoorDefaults = {
    maxDistance = 2.0,
    lockSound = 'door_bolt',
    auto = true,
    hideUi = true
}

--------------------------------------------------------------------------------
-- Locales
--------------------------------------------------------------------------------

Config.Locales = {
    ['en'] = {
        ['rent_storage'] = 'Rent Storage',
        ['rent_info'] = 'Price: $%s / %s Days',
        ['already_rented'] = 'This unit is already rented!',
        ['no_money'] = 'You do not have enough money!',
        ['rent_success'] = 'You have rented %s!',
        ['open_stash'] = 'Open Stash',
        ['not_owner'] = 'You do not own this storage!',
        ['rent_expired'] = 'Your rent has expired!',
        ['management_menu'] = 'Storage Management',
        ['available_units'] = 'Available Units',
        ['my_units'] = 'My Units',
        ['extend_rent'] = 'Extend Rent',
        ['rent_expiration'] = 'Expires: %s',
        ['cancel_rent'] = 'Cancel Rent',
        ['cancel_confirm_title'] = 'Are you sure?',
        ['cancel_confirm_desc'] = 'Canceling will refund unused days. ALL ITEMS IN STASH WILL BE LOST!',
        ['confirm'] = 'Confirm',
        ['cancel'] = 'Cancel',
        ['rent_cancelled'] = 'Rent cancelled. Refund: $%s',
        ['stash_cleared'] = 'Stash was cleared because rent ended.',
        ['manage_keys'] = 'Manage Access',
        ['give_keys'] = 'Give Keys (Nearby)',
        ['remove_keys'] = 'Revoke Access',
        ['no_players_nearby'] = 'No players nearby!',
        ['keys_given'] = 'You gave keys to %s',
        ['keys_revoked'] = 'Access revoked from %s',
        ['already_has_keys'] = 'This person already has keys!',
        ['keys_received'] = 'You received keys to storage %s',
        ['type_small'] = 'Small',
        ['type_medium'] = 'Medium',
        ['type_large'] = 'Large',
        ['type_info'] = 'Size',
        ['slots'] = 'Slots',
        ['weight'] = 'Weight',
        ['unit_details'] = 'Unit Details: %s',
        ['search_storage'] = 'Search Storage',
        ['police_access'] = 'Emergency Access',
        ['unit_owner'] = 'Owner: %s',
        ['unit_no_owner'] = 'Owner: None',
        ['toggle_lock'] = 'Toggle Door Lock'
    },
    ['fi'] = {
        ['rent_storage'] = 'Vuokraa varasto',
        ['rent_info'] = 'Hinta: %s$ / %s Päivää',
        ['already_rented'] = 'Tämä varasto on jo vuokrattu!',
        ['no_money'] = 'Sinulla ei ole tarpeeksi rahaa!',
        ['rent_success'] = 'Vuokrasit varaston: %s!',
        ['open_stash'] = 'Avaa varasto',
        ['not_owner'] = 'Et omista tätä varastoa!',
        ['rent_expired'] = 'Vuokrasi on päättynyt!',
        ['management_menu'] = 'Varastojen hallinta',
        ['available_units'] = 'Vapaat varastot',
        ['my_units'] = 'Omat varastot',
        ['extend_rent'] = 'Jatka vuokraa',
        ['rent_expiration'] = 'Päättyy: %s',
        ['unit_info'] = 'Tiedot: %s (%s)',
        ['daily_cost'] = 'Vuokra: %s$ / vrk',
        ['unit_details'] = 'Varaston tiedot: %s',
        ['rent_extended'] = 'Vuokraa jatkettu %s päivällä!',
        ['type_small'] = 'Pieni',
        ['type_medium'] = 'Keskikoko',
        ['type_large'] = 'Suuri',
        ['cancel_rent'] = 'Lopeta vuokraus',
        ['cancel_confirm_title'] = 'Oletko varma?',
        ['cancel_confirm_desc'] = 'Vuokrauksen lopettaminen palauttaa käyttämättömät päivät. KAIKKI TAVARAT VARASTOSSA TUHOUTUVAT!',
        ['confirm'] = 'Vahvista',
        ['cancel'] = 'Peruuta',
        ['rent_cancelled'] = 'Vuokraus lopetettu. Palautus: %s$',
        ['stash_cleared'] = 'Varasto tyhjennetty vuokrauksen päätyttyä.',
        ['manage_keys'] = 'Hallitse avaimia',
        ['give_keys'] = 'Anna avaimet (Lähistöllä)',
        ['remove_keys'] = 'Poista pääsy',
        ['no_players_nearby'] = 'Ei pelaajia lähistöllä!',
        ['keys_given'] = 'Annoit avaimet henkilölle %s',
        ['keys_revoked'] = 'Pääsy poistettu henkilöltä %s',
        ['already_has_keys'] = 'Tällä henkilöllä on jo avaimet!',
        ['keys_received'] = 'Sait avaimet varastoon %s',
        ['type_info'] = 'Koko',
        ['slots'] = 'Paikat',
        ['weight'] = 'Paino',
        ['search_storage'] = 'Tutki varasto',
        ['police_access'] = 'Hätäpääsy',
        ['unit_owner'] = 'Omistaja: %s',
        ['unit_no_owner'] = 'Pukuhuone / Ei omistajaa',
        ['toggle_lock'] = 'Vaihda lukitusta'
    }
}

-- Localization Helper Function
function L(key, ...)
    local lang = Config.Locale or 'en'
    if not Config.Locales[lang] or not Config.Locales[lang][key] then return key end
    local str = Config.Locales[lang][key]
    if select('#', ...) > 0 then return string.format(str, ...) end
    return str
end
