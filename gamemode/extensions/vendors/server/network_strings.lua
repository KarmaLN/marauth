--- Registers every network string the vendors addon sends or receives.
---@realm server

util.AddNetworkString("marauth.vendor.buy")
util.AddNetworkString("marauth.vendor.close")
util.AddNetworkString("marauth.vendor.delete")
util.AddNetworkString("marauth.vendor.edit")
util.AddNetworkString("marauth.vendor.open")
util.AddNetworkString("marauth.vendor.requestEdit")
util.AddNetworkString("marauth.vendor.sell")
util.AddNetworkString("marauth.vendor.update")

-- Several fields can commit at once when focus leaves them, so edits skip the per-message cooldown.
marauth.flood:Exempt("marauth.vendor.edit")
