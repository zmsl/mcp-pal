local _, ns = ...

local Icons = {
    SWAP_GAME = 638663,
    BORDER = "Interface\\AddOns\\MCPPal\\Media\\border",
    BORDER_FRAMES = 4,
}
ns.Icons = Icons

function Icons.Texture(style, shape)
    if style == "game" or not style or not shape then return nil end
    return "Interface\\AddOns\\MCPPal\\Media\\" .. style .. "\\" .. shape
end
