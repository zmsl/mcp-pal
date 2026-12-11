"""Render the MCP Pal icon set (4 treatments x 10 shapes), the border sheet and the charge art to TGA.

Usage: render_icons.py [output_dir]   (default src/MCPPal/Media)
Treatments are ported from GiIcon.tpl.html; needs rsvg-convert and Pillow.
"""
import io, math, pathlib, re, subprocess, sys
from PIL import Image

HERE = pathlib.Path(__file__).resolve().parent
GI = HERE / "game-icons"
STYLES = ["plain", "gilded", "engraved", "badge"]
FILES = {
    "swap": "delapouite_switch-weapon", "mcp": "delapouite_flanged-mace", "battery": "lorc_batteries",
    "staff": "lorc_wizard-staff", "mace": "lorc_spiked-mace", "sword": "lorc_broadsword",
    "axe": "lorc_battle-axe", "dagger": "lorc_plain-dagger", "fist": "lorc_punch", "polearm": "lorc_halberd",
}
SHAPES = list(FILES)

DEFS = """<defs>
<linearGradient id="gi-gold" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff4c2"/><stop offset="0.5" stop-color="#e8b84a"/><stop offset="1" stop-color="#8a5414"/></linearGradient>
<linearGradient id="gi-dark" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2b2519"/><stop offset="1" stop-color="#0d0b07"/></linearGradient>
<radialGradient id="gi-slate" cx="0.5" cy="0.35" r="0.75"><stop offset="0" stop-color="#454c5a"/><stop offset="1" stop-color="#12151b"/></radialGradient>
<linearGradient id="gi-t-swap" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#4f8fe6"/><stop offset="1" stop-color="#1b3a73"/></linearGradient>
<linearGradient id="gi-t-mcp" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#e59a45"/><stop offset="1" stop-color="#7a3410"/></linearGradient>
<linearGradient id="gi-t-battery" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#5cc06a"/><stop offset="1" stop-color="#1c5527"/></linearGradient>
<linearGradient id="gi-t-weapon" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#7d8696"/><stop offset="1" stop-color="#2b313c"/></linearGradient>
</defs>"""


def path_d(shape):
    ds = re.findall(r'<path[^>]*\sd="([^"]+)"', (GI / f"{FILES[shape]}.svg").read_text())
    return [d for d in ds if d != "M0 0h512v512H0z"][0]


def body(style, shape, d):
    tone = shape if shape in ("swap", "mcp", "battery") else "weapon"
    if style == "plain":
        return (f'<rect width="64" height="64" rx="6" fill="#000"/>'
                f'<g transform="translate(6 6) scale(0.1015625)"><path d="{d}" fill="#fff"/></g>')
    if style == "gilded":
        return (f'<rect x="1" y="1" width="62" height="62" rx="6" fill="url(#gi-dark)" stroke="#7a5d26" stroke-width="2"/>'
                f'<g transform="translate(7 7) scale(0.09765625)"><path d="{d}" fill="url(#gi-gold)" stroke="#1c1203" '
                f'stroke-width="14" stroke-linejoin="round" paint-order="stroke"/></g>')
    if style == "engraved":
        return (f'<rect width="64" height="64" rx="6" fill="url(#gi-slate)"/>'
                f'<rect x="2" y="2" width="60" height="60" rx="5" fill="none" stroke="#000" stroke-opacity="0.55" stroke-width="2"/>'
                f'<g transform="translate(7 8) scale(0.09765625)"><path d="{d}" fill="#000" fill-opacity="0.75"/></g>'
                f'<g transform="translate(7 7) scale(0.09765625)"><path d="{d}" fill="#ece4cf"/></g>')
    return (f'<rect width="64" height="64" rx="12" fill="url(#gi-t-{tone})"/>'
            f'<rect x="1" y="1" width="62" height="31" rx="11" fill="#fff" fill-opacity="0.12"/>'
            f'<g transform="translate(8 9.5) scale(0.09375)"><path d="{d}" fill="#000" fill-opacity="0.45"/></g>'
            f'<g transform="translate(8 8) scale(0.09375)"><path d="{d}" fill="#fff"/></g>')


def rasterise(svg, px):
    png = subprocess.run(["rsvg-convert", "-w", str(px), "-h", str(px), "-f", "png"],
                         input=svg.encode(), capture_output=True, check=True).stdout
    return Image.open(io.BytesIO(png)).convert("RGBA")


def save_tga(im, path):
    path.parent.mkdir(parents=True, exist_ok=True)
    im.save(path, format="TGA", compression=None)


def bolt(seed):
    """Port of bolt(seed) from GiIcon.tpl.html: jagged square outline."""
    lo, hi, step, pts = -5, 69, 6, []

    def edge(x0, y0, x1, y1, nx, ny):
        n = int(math.floor(math.hypot(x1 - x0, y1 - y0) / step + 0.5))
        for i in range(n):
            t = i / n
            j = (((i * 7 + seed * 13) % 5) - 2) * 1.8 * (1 if i % 2 else -1)
            pts.append((x0 + (x1 - x0) * t + nx * j, y0 + (y1 - y0) * t + ny * j))

    edge(lo, lo, hi, lo, 0, -1); edge(hi, lo, hi, hi, 1, 0); edge(hi, hi, lo, hi, 0, 1); edge(lo, hi, lo, lo, -1, 0)
    return "M" + " L".join(f"{x:.1f} {y:.1f}" for x, y in pts) + " Z"


def border_frame(seed):
    # 128px frame, 1 unit = 1px, icon square at 32..96; outer bolt (blue, drawn with glow) then white core.
    d1 = bolt(seed)
    d2 = bolt(seed + 2 if seed + 2 <= 4 else seed - 2)  # template pairs b[0] blue with b[2] white
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="-32 -32 128 128">'
            f'<defs><filter id="g1" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="3"/></filter>'
            f'<filter id="g2" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="1.5"/></filter></defs>'
            f'<g fill="none" stroke-linecap="round" stroke-linejoin="round">'
            f'<path d="{d1}" stroke="#2f8fff" stroke-width="5" filter="url(#g1)"/>'
            f'<path d="{d1}" stroke="#59c8ff" stroke-width="4" filter="url(#g2)"/>'
            f'<path d="{d1}" stroke="#59c8ff" stroke-width="3.5"/>'
            f'<path d="{d2}" stroke="#ffffff" stroke-width="1.4"/></g></svg>')


# Charge display art. The tab hangs under the 64-unit icon: x 6..58, flat top hidden under the icon, round bottom.
TAB_FILL = {
    "plain": 'fill="#000"',
    "gilded": 'fill="url(#gi-dark)" stroke="#7a5d26" stroke-width="2"',
    "engraved": 'fill="url(#gi-tab-slate)"',
    "badge": 'fill="url(#gi-tab-mcp)"',
}
TAB_DEFS = ('<defs><linearGradient id="gi-tab-slate" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#1f232b"/>'
            '<stop offset="1" stop-color="#0e1015"/></linearGradient>'
            '<linearGradient id="gi-tab-mcp" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#7a3410"/>'
            '<stop offset="1" stop-color="#4a1d07"/></linearGradient></defs>')


def tab(style):
    inner = ('<rect x="8" y="-8" width="48" height="22" rx="4" fill="none" stroke="#000" stroke-opacity="0.55" '
             'stroke-width="2"/>') if style == "engraved" else ""
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="64" height="16" viewBox="0 0 64 16">{DEFS}{TAB_DEFS}'
            f'<rect x="7" y="-8" width="50" height="23" rx="5" {TAB_FILL[style]}/>{inner}</svg>')


def slot(full):
    # a 2:1 pill: recessed and dark when empty, gold when charged
    if full:
        body_ = ('<rect x="1.5" y="1.5" width="61" height="29" rx="14.5" fill="url(#gi-gold)" stroke="#1c1203" '
                 'stroke-width="3"/>')
    else:
        body_ = ('<rect x="1.5" y="1.5" width="61" height="29" rx="14.5" fill="#06070a" stroke="#000" stroke-width="3"/>'
                 '<path d="M10 28.5 H54" stroke="#ffffff" stroke-opacity="0.16" stroke-width="2" stroke-linecap="round"/>')
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="64" height="32" viewBox="0 0 64 32">{DEFS}{body_}</svg>'


def pip(full):
    # bordered circle in the icons' own edge colours: bronze ring (the gilded frame) inside a near-black line
    fill = 'url(#gi-gold)' if full else '#0f1115'
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 32 32">{DEFS}'
            f'<circle cx="16" cy="16" r="14.5" fill="#1c1203"/>'
            f'<circle cx="16" cy="16" r="11.5" fill="{fill}" stroke="#7a5d26" stroke-width="3.5"/></svg>')


def render_raw(svg, w, h):
    png = subprocess.run(["rsvg-convert", "-w", str(w * 4), "-h", str(h * 4), "-f", "png"],
                         input=svg.encode(), capture_output=True, check=True).stdout
    return Image.open(io.BytesIO(png)).convert("RGBA").resize((w, h), Image.LANCZOS)


def render_all(out):
    out = pathlib.Path(out)
    for shape in SHAPES:
        d = path_d(shape)
        for style in STYLES:
            svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">'
                   f'{DEFS}{body(style, shape, d)}</svg>')
            save_tga(rasterise(svg, 256).resize((64, 64), Image.LANCZOS), out / style / f"{shape}.tga")
    sheet = Image.new("RGBA", (512, 128), (0, 0, 0, 0))
    for i in range(4):
        sheet.paste(rasterise(border_frame(i + 1), 128), (i * 128, 0))
    save_tga(sheet, out / "border.tga")
    for style in STYLES:
        save_tga(render_raw(tab(style), 64, 16), out / style / "tab.tga")
    for state, full in (("empty", False), ("full", True)):
        save_tga(render_raw(slot(full), 64, 32), out / f"slot_{state}.tga")
        save_tga(render_raw(pip(full), 32, 32), out / f"pip_{state}.tga")
    save_tga(preview(out, "bar"), out / "preview_bar.tga")
    save_tga(preview(out, "pips"), out / "preview_pips.tga")


def preview(out, kind):
    """64x64 picture for the settings' Charges choice: the engraved icon with two of three charges."""
    def tex(name, w, h):
        return Image.open(out / f"{name}.tga").convert("RGBA").resize((round(w), round(h)), Image.LANCZOS)
    im, s = Image.new("RGBA", (64, 64), (0, 0, 0, 0)), 44
    x0, k = (64 - s) // 2, s / 64
    if kind == "bar":
        im.alpha_composite(tex("engraved/tab", s, s / 4), (x0, 2 + s - 1))
    im.alpha_composite(tex("engraved/mcp", s, s), (x0, 2))
    for i in range(3):
        state = "full" if i < 2 else "empty"
        if kind == "bar":
            im.alpha_composite(tex(f"slot_{state}", 12.67 * k, 6.33 * k),
                               (round(x0 + (11 + i * 14.67) * k), round(2 + s - 1 + 4.6 * k)))
        else:
            im.alpha_composite(tex(f"pip_{state}", 11, 11), (round(32 - 5.5 + (i - 1) * 13), 2 + s + 4))
    return im


if __name__ == "__main__":
    render_all(sys.argv[1] if len(sys.argv) > 1 else HERE.parent / "src/MCPPal/Media")
