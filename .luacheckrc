std = "lua51"
max_line_length = 120
codes = true
exclude_files = { ".lua/", ".release/", ".superpowers/" }

globals = { "MCPPalDB", "SLASH_MCPPAL1", "SlashCmdList" }

read_globals = {
    "CreateFrame", "InCombatLockdown", "DEFAULT_CHAT_FRAME", "issecretvalue", "GetInventoryItemID", "GetInventoryItemTexture", "GetInventoryItemCooldown", "C_TooltipInfo", "C_Container", "C_Item",
    "C_InstanceEncounter", "GetTime", "SecureHandlerWrapScript", "geterrorhandler",
    "UIParent", "GameTooltip", "C_Timer", "Settings", "GetCursorInfo", "ClearCursor", "wipe",
    "Minimap", "GetCursorPosition", "SettingsPanel", "HideUIPanel", "IsInRaid", "IsInGroup", "IsInInstance",
    "PlaySound", "PlaySoundFile", "SOUNDKIT", "GetCVarBool", "C_CVar",
}

files["tests/"] = {
    std = "+busted",
    -- the stub defines and mutates the game globals
    globals = {
        "SECRET", "InCombatLockdown", "CreateFrame", "DEFAULT_CHAT_FRAME", "issecretvalue", "StubGame",
        "GetInventoryItemID", "GetInventoryItemTexture", "GetInventoryItemCooldown", "C_TooltipInfo", "C_Container", "C_Item", "C_InstanceEncounter", "GetTime", "SecureHandlerWrapScript",
        "geterrorhandler", "UIParent", "GameTooltip", "C_Timer", "Settings", "GetCursorInfo", "ClearCursor", "SlashCmdList",
        "wipe", "Minimap", "GetCursorPosition", "SettingsPanel", "HideUIPanel", "IsInRaid", "IsInGroup", "IsInInstance",
        "PlaySound", "PlaySoundFile", "SOUNDKIT", "GetCVarBool", "C_CVar",
    },
}
