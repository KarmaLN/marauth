include("shared.lua")

--- Renders the vendor's model each frame.
---@realm client
function ENT:Draw()
    self:DrawModel()
end
