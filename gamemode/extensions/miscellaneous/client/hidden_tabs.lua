--- Keeps the tabs listed in `MARAUTH_CONFIG_HIDDEN_TAB_BUTTONS` (schema config, keyed by panel class) off the Q menu's rail. They stay in the menu's `tabButtons`, so crafting stations and tutorial prompts can still open them directly.
---@realm client

local hidden = {}

local function install()
    -- The gamemode's own handler runs after every hook, so the list is complete by now.
    function GAMEMODE:CreateTabButtons(buttons)
        local config = MARAUTH_CONFIG_HIDDEN_TAB_BUTTONS or {}
        hidden = {}

        for i = #buttons, 1, -1 do
            if ( config[buttons[i].panel] ) then
                hidden[#hidden + 1] = table.remove(buttons, i)
            end
        end
    end

    local PANEL = vgui.GetControlTable("marauth.tab")
    PANEL.BaseCreateTabButtons = PANEL.BaseCreateTabButtons or PANEL.CreateTabButtons

    function PANEL:CreateTabButtons()
        self:BaseCreateTabButtons()
        table.Add(self.tabButtons, hidden)
    end
end

install()

-- A Lua refresh of the menu's file registers the panel again without this.
hook.Add("OnSchemaLoaded", "marauth.hiddenTabs", install)
