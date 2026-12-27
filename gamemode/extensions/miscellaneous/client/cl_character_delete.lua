--- Lets the delete-character confirmation accept any name the character actually has.
--- The framework's dialog (`marauth.character.OpenDeleteDialog`) runs its confirmation field through
--- `marauth.character:RestrictNameEntry`, the same filter the character creator uses, which refuses digits.
--- Names given in play (clone designations such as "CT-7567 Rex", set by staff or class commands) can hold
--- digits, so the name could never be typed and DELETE stayed locked. This wraps the dialog so that, while it
--- is being built, the creator filter is skipped. The match itself is still the framework's own
--- (case-insensitive, trimmed), so the player must still type the exact name.
---@realm client

local swrp = marauth.swrp

local function patchDeleteDialog()
    local current = marauth.character.OpenDeleteDialog
    if ( !isfunction(current) or current == swrp.deleteDialogWrapper ) then return end

    swrp.deleteDialogOriginal = current

    swrp.deleteDialogWrapper = function(character)
        local restrict = marauth.character.RestrictNameEntry
        marauth.character.RestrictNameEntry = function() end

        local bOk, result = pcall(swrp.deleteDialogOriginal, character)

        marauth.character.RestrictNameEntry = restrict

        if ( !bOk ) then error(result, 0) end

        return result
    end

    marauth.character.OpenDeleteDialog = swrp.deleteDialogWrapper
end

patchDeleteDialog()

-- If the framework's selection screen file is refreshed it puts back the original dialog; wrap it again.
hook.Add("OnSchemaLoaded", "swrp.character.deleteDialog", patchDeleteDialog)
