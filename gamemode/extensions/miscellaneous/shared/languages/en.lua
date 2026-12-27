if ( !marauth.language:Wants("en") ) then return end

marauth.language:Register("en", {
    ["factionselect.tab"] = "Faction",
    ["factionselect.title"] = "Choose your faction",
    ["factionselect.required"] = "Choose a faction first.",
    ["factionselect.none"] = "There are no factions you can create a character in.",
    ["miscscoreboard.players"] = "Players",
    ["miscscoreboard.content"] = "Content",
    ["miscscoreboard.armour"] = "Armour",
    ["miscscoreboard.nocharacter"] = "No character loaded",
})
