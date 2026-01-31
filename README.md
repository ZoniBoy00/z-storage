# z-storage 📦

Premium Storage Box Rental System designed for the **Storage Box** map by Patoche. Fully integrated with **Qbox**, **ox_inventory**, **ox_target**, **ox_doorlock**, and **ox_lib**.

## ✨ Features

- **Rent System**: Players can rent storage units for customizable durations with bank payments.
- **Police Raid System**: 
    - **Search Stashes**: On-duty officers can search any stash (Shield icon + "Search Storage").
    - **Emergency Access**: Officers can access an "Emergency Access" menu at the NPC to remotely toggle locks for any unit.
    - **Ownership Visibility**: Officers can see unit owners in the emergency menu for investigations.
- **Dynamic Access Control**: `ox_target` interaction zones are created **only** for authorized players (Owner, Key holders, and Police).
- **Multi-Lock Synchronization**: Support for units with multiple doors (e.g., Main door + Hidden door). Both lock/unlock simultaneously.
- **Advanced Key Management**: Owners can give keys to nearby players or revoke them remotely via the management menu.
- **Anti-Exploit LOS Check**: Throttled (1000ms) Line-of-Sight (LOS) validation prevents reaching stashes through walls/doors with zero performance impact.
- **High Performance**: Optimized for **0.00ms idle** and minimal impact during interaction via intelligent caching and throttling.
- **Auto-Install System**: Automatically sets up and updates database tables on resource start.

## 📋 Installation

1. **Resource**: Place `z-storage` in your resources folder.
2. **Config**: Adjust settings in `shared/config.lua`.
3. **Database**: No manual SQL execution required! The resource handles it automatically using `install.sql`.
4. **Server.cfg**: Add `ensure z-storage` after all dependencies.

## 🎮 Commands

### Admin Only (`group.admin`)
- `/getpos` - Prints current floor-level coordinates to F8 (ideal for placing stashes).
- `/debugunits` - Detailed server and client-side status report of all storage units.

### Console Only
- `debugstorages` - Detailed database and cache state dump.

## ⚙️ Configuration Example

Supports multiple stashes and multiple doors per unit.

```lua
['unit_15'] = {
    label = 'Storage #15',
    type = 'small',
    door = { -- Main door
        model = -691755537,
        coords = vec3(-1655.07, -781.88, 10.72),
        heading = 230.0
    },
    hidden_door = { -- Secret door
        model = -1283731799,
        coords = vec3(-1654.57, -784.86, 10.60),
        heading = 229.86
    },
    stashes = {
        { label = 'Stash 1', coords = vec3(-1652.09, -780.56, 10.22), slots = 50, weight = 100000 },
        { label = 'Stash 2', coords = vec3(-1653.41, -783.61, 10.12), slots = 30, weight = 50000 }
    }
}
```

## 🛠️ Requirements

- [Storage Box Map (Patoche)](https://patoche-mapping.tebex.io/package/5559503)
- [qbx_core](https://github.com/Qbox-Project/qbx_core)
- [ox_lib](https://github.com/overextended/ox_lib)
- [ox_target](https://github.com/overextended/ox_target)
- [ox_inventory](https://github.com/overextended/ox_inventory)
- [ox_doorlock](https://github.com/overextended/ox_doorlock)
- [oxmysql](https://github.com/overextended/oxmysql)

## 📄 License
Created by **ZoniBoy00**.
