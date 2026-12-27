local ADDON = ADDON

ADDON.name = "Vendors"
ADDON.description = "Staff-editable vendor NPCs in the style of the Helix vendor: placed from the spawnmenu, configured in game, saved per map. Vendors can also be placed in the World Editor. Players buy and sell items for currency, with optional stock, limited vendor funds and faction or class restrictions."
ADDON.author = "KarmaLN"

---@class marauth.vendor
--- Vendor NPCs. Each vendor is one `marauth_vendor` entity whose configuration (name, model, items, prices, stock, funds, access) is authored in game by staff and saved to a per-map JSON file. The server owns every configuration; clients only ever see the projection sent to them while a menu is open.
---@field stored table<string, table> Server: saved vendor records keyed by vendor id, each `{ id, pos, ang, config }`. A vendor placed in the World Editor is `{ id, bWorldEditor, config }`: the layout owns its position, name and look, and `id` is its placement id.
---@field entities table<string, Entity> Server: live vendor entity per vendor id.
---@field viewers table<Player, table> Server: the vendor each player currently has a menu open on, `{ entity, bEditor }`.
marauth.vendor = marauth.vendor or {}
marauth.vendor.stored = marauth.vendor.stored or {}
marauth.vendor.entities = marauth.vendor.entities or {}
marauth.vendor.viewers = marauth.vendor.viewers or {}

-- Trade modes for one listed item, read from the player's side of the counter.
MARAUTH_VENDOR_MODE_BUY  = 1
MARAUTH_VENDOR_MODE_SELL = 2
MARAUTH_VENDOR_MODE_BOTH = 3

-- How close a player must stand to trade, matching the NPC addon's use range.
MARAUTH_VENDOR_RANGE = 160

-- How close a member of staff must be to open the editor. Generous, so the context menu works from across a room.
MARAUTH_VENDOR_EDIT_RANGE = 1024

-- Authoring limits checked by the server on every edit.
MARAUTH_VENDOR_NAME_MAX        = 64
MARAUTH_VENDOR_DESCRIPTION_MAX = 256
MARAUTH_VENDOR_MODEL_MAX       = 260
MARAUTH_VENDOR_PRICE_MAX       = 2147483647
MARAUTH_VENDOR_STOCK_MAX       = 9999

-- Defaults for a freshly placed vendor.
MARAUTH_VENDOR_DEFAULT_NAME       = "Vendor"
MARAUTH_VENDOR_DEFAULT_MODEL      = "models/mossman.mdl"
MARAUTH_VENDOR_DEFAULT_SELL_SCALE = 0.5

-- File key under the map's data folder: `marauth/<project>/maps/<map>/vendors.json`.
MARAUTH_VENDOR_DATA_KEY = "vendors"
MARAUTH_VENDOR_DATA_VERSION = 1

-- Privilege that places, edits and deletes vendors.
MARAUTH_PRIV_VENDOR_EDIT = MARAUTH_PRIV_VENDOR_EDIT or "vendor.edit"
