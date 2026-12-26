"""Generate presentation-only DLTX from the winning MO2 ammunition definitions."""
from pathlib import Path
from configparser import ConfigParser
import re, sys
if __package__:
    from .labels import labels
else:
    from labels import labels

cfg = Path(__file__).resolve().parents[1] / 'gamedata/configs'
settings = ConfigParser()
settings.read(cfg/'ammunition_management/settings.ltx')
families = sorted(settings['calibres'], key=len, reverse=True)

def discover(root, profile):
    sources = {}
    mods = (root/'profiles'/profile/'modlist.txt').read_text(encoding='utf-8-sig')
    for folder in [root.parent/'Anomaly'] + [root/'mods'/s[1:] for s in reversed(mods.splitlines()) if s.startswith('+')] + [root/'overwrite']:
        base = folder/'gamedata/configs'
        for file in base.rglob('*.ltx'):
            sources[str(file.relative_to(base)).lower()] = file
    defs = {}
    for key, file in sorted(sources.items()):
        if not (key.startswith('items/weapons/') or key.startswith('mod_system_')):
            continue
        data = file.read_bytes().decode('latin1')
        if 'ammo_' not in data:
            continue
        rec = None
        for line in data.splitlines():
            line = line.partition(';')[0].strip()
            if not line:
                continue
            if '[' in line[:3]:
                rec = None
                h = re.match(r'^\[(ammo_[\w.-]+)\]\s*(?::(.*))?',line)
                if h:
                    rec = defs.setdefault(h[1], {'parent':(h[2] or '').split(',')[-1].strip(), 'file':key})
            elif rec is not None and '=' in line:
                k, v = line.split('=',1)
                rec[k.strip()] = v.strip()
    def field(name, key, depth=0):
        row = defs.get(name, {})
        return row.get(key) or (field(row['parent'], key, depth+1) if row and depth < 8 else None)
    for sec in sorted(defs):
        if field(sec,'class') not in ('AMMO','AMMO_S') or sec.endswith('_heli'):
            continue
        family = next((f for f in families if sec == 'ammo_'+f or sec.startswith('ammo_'+f+'_')), None)
        if not family:
            if int(field(sec,'box_size') or 0)>1:
                print('Review unassigned section', sec)
            continue
        yield sec, family, field(sec, 'box_size'), defs[sec]['file']

if __name__ == '__main__':
    records = list(discover(Path(sys.argv[1]), sys.argv[2] if len(sys.argv)>2 else 'CUSTOM'))
    assert len(records)>100
    lines=['; Original icon metadata stays on the ammunition section for use by the matching carton.']
    icons=['; RAX inventory overrides for loose rounds only.']
    variants=['[variants]']
    index=['section,family,native,source']
    for i,(sec,family,native,src) in enumerate(records):
        index.append(','.join((sec,family,native,src)))
        shell='amgt_b_'+sec[5:]
        variants.append(f'{shell} = {sec}')
        lines.extend(['',f'![{sec}]',f'amgt_family = {family}',f'[{shell}]:amgt_carton',f'amgt_source = {sec}'])
        calibre,load=labels(sec,family)
        icons.extend(['',f'[{sec}]',r'icons_texture = ui\amgt_cartridges',
                      'inv_grid_scale = 1','inv_grid_width = 1','inv_grid_height = 1',
                      f'inv_grid_x = {i%10}',f'inv_grid_y = {i//10}',
                       "amgt_calibre = "+calibre.replace(" ","_"),"amgt_load = "+load.replace(" ","_")])
    (cfg/'mod_system_zzzzzzzzzzzz_amgt_loose.ltx').write_text('\n'.join(lines)+'\n')
    (cfg/'icon_override/ico_amgt_loose.ltx').write_text('\n'.join(icons)+'\n')
    (cfg/'ammunition_management/variants.ltx').write_text('\n'.join(variants)+'\n')
    (cfg.parents[1] / 'ammunition.csv').write_text('\n'.join(index)+'\n')
    print(len(records),'variants in',len(set(x[1] for x in records)),'families')
