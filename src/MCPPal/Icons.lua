local _, ns = ...

local Icons = {
    SWAP_GAME = 638663,
}
ns.Icons = Icons

function Icons.Texture(style, shape)
    if style == "game" or not style or not shape then return nil end
    return "Interface\\AddOns\\MCPPal\\Media\\" .. style .. "\\" .. shape
end
