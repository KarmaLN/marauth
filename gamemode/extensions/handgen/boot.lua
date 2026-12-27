local ADDON = ADDON

ADDON.name = "C Hand Generation"
ADDON.description = "First-person hands that match the playermodel. A model's own registered c_arms win over faction and class hands, and a model with no c_arms has its own arms drawn on the viewmodel instead of the default citizen hands. Also draws the playermodel's own legs when looking down in first person."
ADDON.author = "KarmaLN"

---@class marauth.playermodelHands
--- Resolves and draws first-person hands that belong to the player's current playermodel.
---@field armsEntity Entity|nil The client's bonemerged copy of their playermodel, used when the model has no c_arms.
---@field legsEntity Entity|nil The client's copy of their playermodel with the upper body collapsed, drawn as first-person legs.
marauth.playermodelHands = marauth.playermodelHands or {}
