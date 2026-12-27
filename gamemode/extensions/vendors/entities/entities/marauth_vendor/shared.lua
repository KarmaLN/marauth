ENT.Type            = "anim"
ENT.Base            = "base_gmodentity"
ENT.PrintName       = "Vendor"
ENT.Category        = "Marauth"
ENT.Spawnable       = true
ENT.AdminOnly       = true
ENT.AutomaticFrameAdvance = true
ENT.DoNotDuplicate  = true

--- Idle sequences tried in order when a model is applied, covering citizens, the HL2 cast and most player models.
ENT.IdleSequences = { "idle_all_01", "lineidle01", "idle_subtle", "idle_unarmed", "idle01", "idle" }

--- Returns the vendor's display name, replicated to every client.
---@realm shared
---@return string name
function ENT:GetVendorName()
    return self:GetSyncVar("vendor.name", MARAUTH_VENDOR_DEFAULT_NAME)
end

--- Returns the vendor's display description, replicated to every client.
---@realm shared
---@return string description
function ENT:GetVendorDescription()
    return self:GetSyncVar("vendor.description", "")
end

if ( CLIENT ) then
    --- Look-at nameplate dataset consumed by `marauth.nameplate`.
    ---@realm client
    ---@param client Player Local player looking at the vendor.
    ---@return table fields Nameplate fields: name, subtitle, icon, color, subtitleColor, offset.
    function ENT:GetNameplate(client)
        local description = self:GetVendorDescription()

        return {
            name          = self:GetVendorName(),
            subtitle      = description != "" and description or "Vendor",
            icon          = MARAUTH_NAMEPLATE_DEFAULT_ICON,
            color         = MARAUTH_COLOR_WHITE,
            subtitleColor = MARAUTH_COLOR_WHITE_60,
            offset        = Vector(8, 0, 0),
        }
    end
end
