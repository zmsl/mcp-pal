import json, re, pathlib
GI = pathlib.Path('gi'); P = pathlib.Path('canvas/project')
icons = {  # key -> (file, credit)
 'swap':'delapouite_switch-weapon','mcp':'delapouite_flanged-mace','battery':'lorc_batteries',
 'staff':'lorc_wizard-staff','mace':'lorc_spiked-mace','sword':'lorc_broadsword','axe':'lorc_battle-axe',
 'dagger':'lorc_plain-dagger','fist':'lorc_punch','polearm':'lorc_halberd'}
paths = {}
for k, f in icons.items():
    ds = re.findall(r'<path[^>]*\sd="([^"]+)"', (GI/f'{f}.svg').read_text())
    paths[k] = [d for d in ds if d != 'M0 0h512v512H0z'][0]
    assert re.fullmatch(r'[0-9MmLlHhVvCcSsQqTtAaZz.,\s\-e]+', paths[k]), k
tpl = (P/'GiIcon.tpl.html').read_text()
out = tpl.replace('__PATHS__', json.dumps(paths))
(P/'GiIcon.dc.html').write_text(out)
print({k: len(v) for k, v in paths.items()})
