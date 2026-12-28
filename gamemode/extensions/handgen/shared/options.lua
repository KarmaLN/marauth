marauth.option:Add("playermodelHands.mode", "string", "auto", {
    category = "Appearance",
    name = "Playermodel Hands",
    description = "Auto draws your playermodel's own arms only when it has no hands of its own. Always draws them for every model. Off keeps the normal hands.",
    networked = false,
    choices = {
        { value = "auto", label = "Auto" },
        { value = "always", label = "Always" },
        { value = "off", label = "Off" },
    },
})

marauth.option:Add("playermodelHands.legs", "boolean", true, {
    category = "Appearance",
    name = "First-Person Legs",
    description = "Shows your playermodel's legs when you look down in first person.",
    networked = false,
})
