"""English GAMMA short names. Old section IDs often disagree with the displayed load."""
calibres={'11.43x23':'.45 ACP','357':'.357','23_eco':'23','338_federal':'.338',
          'magnum_300':'.338','338_lapua':'.338','50_bmg':'.50','pkm':'7.62x54',
          '7.92x33':'7.92x57','gauss':'GAUSS'}
loads={'11.43x23_hydro':'HP','12x70_buck_self':'DIY','12x76_dart':'AP SLUG',
       '12x76_zhekan':'SLUG','23_eco':'ECOLOG','23x75_barrikada':'BARR',
       '23x75_shrapnel':'SHR-25','338_federal':'FED','357_hp_mag':'HP',
       '5.45x39_ep':'HP','5.56x45_ss190':'HP','5.7x28_ss190':'AP',
       '5.7x28_ss195':'FMJ','50_bmg':'BMG','7.62x25_p':'LRNPC',
       '7.62x25_ps':'PST','7.62x54_7h1':'7N1','7.62x54_7h14':'7N14',
       '9x18_pmm':'HP','9x19_pbp':'HP','9x39_ap':'SP-6','9x39_pab9':'SP-5',
       'gauss':'CELL','gauss_cardan':'DIY','magnum_300':'LAPUA',
       '338_lapua':'LAPUA','pkm_100':'PP'}

def labels(sec,family):
    base=sec.removeprefix('ammo_').removesuffix('_verybad').removesuffix('_bad')
    load=loads.get(base,base.removeprefix(family).strip('_').upper())
    assert load and '_' not in load and len(load)<=7, 'Review '+sec
    return calibres.get(family,family),load
