local ADDON = ADDON

local function giveClassWeapons(client, classTable)
    if ( !IsValid(client) or !istable(classTable) or !istable(classTable.weapons) ) then return end

    for _, weaponClass in ipairs(classTable.weapons) do
        client:Give(weaponClass)
    end
end

local function stripClassWeapons(client, classTable)
    if ( !IsValid(client) or !istable(classTable) or !istable(classTable.weapons) ) then return end

    for _, weaponClass in ipairs(classTable.weapons) do
        client:StripWeapon(weaponClass)
    end
end

function ADDON:OnCharacterClassChanged(character, newIndex, prevIndex)
    local client = character:GetPlayer()
    if ( !IsValid(client) ) then return end

    stripClassWeapons(client, marauth.class:GetByIndex(prevIndex))

    if ( client:Alive() ) then
        giveClassWeapons(client, marauth.class:GetByIndex(newIndex))
    end
end

function ADDON:OnCharacterLoaded(client, character)
    if ( !character ) then return end

    local factionTable = character:GetFactionTable()
    if ( !istable(factionTable) or !isfunction(factionTable.OnSpawn) ) then return end

    factionTable:OnSpawn(client, character)

    local classTable = character:GetClassTable()
    if ( !istable(classTable) or !isfunction(classTable.OnSpawn) ) then return end

    classTable:OnSpawn(client, character)
end

function ADDON:OnCharacterSpawn(client, character)
    if ( !character ) then return end

    giveClassWeapons(client, character:GetClassTable())

    local factionTable = character:GetFactionTable()
    if ( !istable(factionTable) or !isfunction(factionTable.OnSpawn) ) then return end

    factionTable:OnSpawn(client, character)

    local classTable = character:GetClassTable()
    if ( !istable(classTable) or !isfunction(classTable.OnSpawn) ) then return end

    classTable:OnSpawn(client, character)
end
