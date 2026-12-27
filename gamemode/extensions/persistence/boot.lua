local ADDON = ADDON

ADDON.name = "Persistence"
ADDON.description = "Keeps things on the map through map restarts, server restarts and map cleanups: storage props placed in the World Editor, with their contents, and dropped items with their stack, data and exact position."
ADDON.author = "KarmaLN"

---@class marauth.persistence
--- Map persistence. Two modules share one lifecycle: they start once the map and the database are both ready, save on one autosave timer and right before a cleanup or shutdown, and ignore the removals a cleanup or shutdown causes.
---@field storage marauth.persistence.storage Storage props. Also reachable as `marauth.storageProps`.
---@field items marauth.persistence.items Dropped items. Also reachable as `marauth.itemPersistence`.
marauth.persistence = marauth.persistence or {}

---@class marauth.persistence.storage
--- Storage props: containers anyone can open, each with its own saved contents. There are two kinds. A `marauth_storage_prop` is placed in the World Editor, whose layout saves its model, position, name and grid size. A registered model (`marauth.persistence.storage:Add`) spawned from the spawn menu outside Build Mode also becomes one, saved in this extension's own per-map file.
---@field models table<string, string> Lowercase model path to storage type id.
---@field entities table<number, Entity> Server: live spawn menu storage props keyed by prop id.
---@field placed table<string, table> Server: live World Editor storage props keyed by binding key, each `{ id, entity, name, width, height }`.
marauth.persistence.storage = marauth.persistence.storage or {}
marauth.persistence.storage.models = marauth.persistence.storage.models or {}
marauth.persistence.storage.entities = marauth.persistence.storage.entities or {}
marauth.persistence.storage.placed = marauth.persistence.storage.placed or {}

---@class marauth.persistence.items
--- Dropped items (`marauth_base_item`), saved per map from the live drops and put back on start-up.
marauth.persistence.items = marauth.persistence.items or {}

marauth.storageProps = marauth.persistence.storage
marauth.itemPersistence = marauth.persistence.items

--- Entity class and storage type of a storage prop placed in the World Editor.
MARAUTH_STORAGE_PROP_CLASS = "marauth_storage_prop"
MARAUTH_STORAGE_PROP_TYPE = "storageprop_placed"

--- What a new storage prop starts with in the World Editor.
MARAUTH_CONFIG_PERSIST_STORAGE_NAME = "Storage"
MARAUTH_CONFIG_PERSIST_STORAGE_MODEL = "models/props_junk/wood_crate001a.mdl"
MARAUTH_CONFIG_PERSIST_STORAGE_WIDTH = 6
MARAUTH_CONFIG_PERSIST_STORAGE_HEIGHT = 4

--- Most slots a storage prop may be given across and down.
MARAUTH_CONFIG_PERSIST_STORAGE_MAX_WIDTH = 20
MARAUTH_CONFIG_PERSIST_STORAGE_MAX_HEIGHT = 20

--- Whether spawning a registered storage model from the spawn menu, outside Build Mode, also makes a saved storage prop.
MARAUTH_CONFIG_PERSIST_SPAWNMENU_STORAGE = true

--- Seconds between autosaves, which catch props and items being pushed or carried around.
MARAUTH_CONFIG_PERSIST_AUTOSAVE = 60

--- Seconds to wait after an item is dropped or picked up before saving, so a burst writes once.
MARAUTH_CONFIG_PERSIST_DEBOUNCE = 2

--- Whether respawned spawn menu storage props are frozen in place, whatever they were when saved. World Editor storage props have their own Frozen setting.
MARAUTH_CONFIG_PERSIST_FREEZE_STORAGE = true

--- Whether restored items are frozen in place, so they do not roll off shelves or fall through props that spawn later.
MARAUTH_CONFIG_PERSIST_FREEZE_ITEMS = true

--- Whether dropped items stay until picked up. When false they keep the framework's one-hour expiry, which restarts each time they are restored.
MARAUTH_CONFIG_PERSIST_ITEM_NO_EXPIRY = true

--- Whether a map cleanup puts the saved items back. When false a cleanup clears dropped items for good. Storage props always come back.
MARAUTH_CONFIG_PERSIST_RESTORE_ITEMS_ON_CLEANUP = true

--- Privilege needed to place, edit and delete storage props.
MARAUTH_PRIV_STORAGE_PROPS_PLACE = "storageprops.place"

--- Privilege for `/clearitems`, which deletes dropped items for good.
MARAUTH_PRIV_ITEM_PERSIST_CLEAR = "itempersistence.clear"

marauth.usergroup:RegisterPrivilege(MARAUTH_PRIV_STORAGE_PROPS_PLACE, {
    name = "Place storage props",
    description = "Place, edit and delete saved storage containers.",
    minAccess = MARAUTH_USERGROUP_ID_ADMIN,
})

marauth.usergroup:RegisterPrivilege(MARAUTH_PRIV_ITEM_PERSIST_CLEAR, {
    name = "Clear dropped items",
    description = "Use /clearitems to delete dropped items on the map for good.",
    minAccess = MARAUTH_USERGROUP_ID_ADMIN,
})
