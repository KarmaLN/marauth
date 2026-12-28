local ADDON = ADDON

ADDON.name = "Doors"
ADDON.description = "Doors that characters buy, sell, lock and share keys to. Staff mark doors as faction, class, unownable, disabled or hidden, saved per map. Holding Alt and pressing Use on a door locks or unlocks it."
ADDON.author = "KarmaLN"

---@class marauth.doors
--- Doors. Ownership and keys are held per character on the server and last until the owner's character unloads. Staff settings (title, ownable, price, factions, classes, disabled, hidden, parent), and the locked state when `MARAUTH_DOORS_SAVE_LOCKS` is on, are saved per map, keyed by `MapCreationID`. Every door shares its master's state: a child door, or the second half of a double door, resolves to it through `GetMaster`. Every constant here can be overridden from a schema's config.
---@field data table<Entity, table> Server: ownership of each owned master door: `ownerID`, `title`, `paid`, and `access` (character id to `{ level, name }`).
---@field config table<number, table> Server: saved staff settings, keyed by the door's `MapCreationID`.
---@field list Entity[] Server: every door on the map, collected in `Setup`.
---@field partners table<Entity, Entity> Server: the other half of each double door, both ways round.
---@field pendingParent table<Player, Entity> Server: the door each staff member picked with `/doorsetparent`.
---@field keys table<number, number> Client: the local character's key level on each master door, keyed by entity index.
marauth.doors = marauth.doors or {}
marauth.doors.data = marauth.doors.data or {}
marauth.doors.config = marauth.doors.config or {}
marauth.doors.list = marauth.doors.list or {}
marauth.doors.partners = marauth.doors.partners or {}
marauth.doors.pendingParent = marauth.doors.pendingParent or {}
marauth.doors.keys = marauth.doors.keys or {}

--- Key levels. A guest may lock and unlock. A tenant may also hand out and take back guest keys. The owner may do all of that, appoint tenants and sell the door.
MARAUTH_DOOR_ACCESS_NONE = 0
MARAUTH_DOOR_ACCESS_GUEST = 1
MARAUTH_DOOR_ACCESS_TENANT = 2
MARAUTH_DOOR_ACCESS_OWNER = 3

--- Display name of each key level.
MARAUTH_DOOR_ACCESS_NAMES = {
    [MARAUTH_DOOR_ACCESS_NONE] = "No keys",
    [MARAUTH_DOOR_ACCESS_GUEST] = "Guest",
    [MARAUTH_DOOR_ACCESS_TENANT] = "Tenant",
    [MARAUTH_DOOR_ACCESS_OWNER] = "Owner",
}

--- Entity classes this addon treats as doors.
MARAUTH_DOORS_CLASSES = {
    ["prop_door_rotating"] = true,
    ["func_door"] = true,
    ["func_door_rotating"] = true,
}

--- Furthest a door may be from the player's eyes to lock it or open its menu.
MARAUTH_DOORS_REACH = 96

--- Seconds of holding still while locking or unlocking.
MARAUTH_DOORS_LOCK_TIME = 1

--- Price of a door with no price of its own.
MARAUTH_DOORS_PRICE = 10

--- Share of what the owner paid that is paid back when a door is sold.
MARAUTH_DOORS_SELL_RATIO = 0.5

--- Currency doors are bought with, a key of `marauth.currency.stored`.
MARAUTH_DOORS_CURRENCY = "default"

--- Most doors one character may own at once. 0 removes the limit.
MARAUTH_DOORS_MAX_OWNED = 0

--- Whether a door's locked state is saved per map, so a door locked with Alt + Use stays locked across map changes and restarts. Only locks turned by players (and doors put back on the market) are saved; map inputs such as a button wired to a door are followed live but not saved.
MARAUTH_DOORS_SAVE_LOCKS = true

--- Whether a door staff never touched can be bought. Off, so no door is for sale until staff run /doorsetownable on it.
MARAUTH_DOORS_DEFAULT_OWNABLE = false

--- How close to the door a character must stand to be offered keys in the door menu.
MARAUTH_DOORS_SHARE_RANGE = 384

--- Longest title an owner or staff member may give a door.
MARAUTH_DOORS_TITLE_LENGTH = 48

--- Played on the door when it locks and unlocks.
MARAUTH_DOORS_SOUND_LOCK = "doors/door_latch3.wav"
MARAUTH_DOORS_SOUND_UNLOCK = "doors/door_latch1.wav"

--- Privilege for the staff commands that change how doors are set up.
MARAUTH_DOORS_PRIV_MANAGE = "doors.manage"

--- Privilege that lets a player lock and unlock any door without keys.
MARAUTH_DOORS_PRIV_BYPASS = "doors.bypass"

--- SyncVars on doors. Settings and ownership live on the master; the lock state and parent link live on every door.
MARAUTH_DOORS_VAR_TITLE = "doors.title"
MARAUTH_DOORS_VAR_OWNABLE = "doors.ownable"
MARAUTH_DOORS_VAR_OWNED = "doors.owned"
MARAUTH_DOORS_VAR_PRICE = "doors.price"
MARAUTH_DOORS_VAR_FACTIONS = "doors.factions"
MARAUTH_DOORS_VAR_CLASSES = "doors.classes"
MARAUTH_DOORS_VAR_DISABLED = "doors.disabled"
MARAUTH_DOORS_VAR_HIDDEN = "doors.hidden"
MARAUTH_DOORS_VAR_LOCKED = "doors.locked"
MARAUTH_DOORS_VAR_PARENT = "doors.parent"
MARAUTH_DOORS_VAR_MAP_ID = "doors.mapID"
