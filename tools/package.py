"""Validate Ammunition Management and build a reproducible MO2 archive."""
import argparse
import csv
import hashlib
from io import BytesIO
import os
from pathlib import Path
import re
import subprocess
import tempfile
import xml.etree.ElementTree as ET
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

from PIL import Image

if __package__:
    from .labels import labels
else:
    from labels import labels

ROOT = Path(__file__).resolve().parents[1]
MAIN = "gamedata/scripts/zzzzz_ammunition_management.script"
CONFIG = "gamedata/configs/"
PATCH = CONFIG + "mod_system_zzzzzzzzzzzz_amgt_loose.ltx"
ICONS = CONFIG + "icon_override/ico_amgt_loose.ltx"
VARIANTS = CONFIG + "ammunition_management/variants.ltx"
STRINGS = CONFIG + "text/eng/st_amgt.xml"
TEXTURE = "gamedata/textures/ui/amgt_cartridges.dds"
RUNTIME = {
    MAIN, PATCH, ICONS, VARIANTS, STRINGS, TEXTURE,
    CONFIG + "mod_system_amgt_carton.ltx",
    CONFIG + "ammunition_management/settings.ltx",
    "gamedata/scripts/zzzz_amgt_details_mcm.script",
    *("gamedata/scripts/amgt_" + name + ".script" for name in
      ("boxes", "config", "grid", "loose", "icons", "store", "ui", "world")),
}
FILES = sorted(RUNTIME | {"README.md", "LICENSE"})


def release_version(tag):
    if not re.fullmatch(r"[vV]?[0-9]+(?:\.[0-9]+){2}(?:-[a-zA-Z0-9]+(?:[.-][a-zA-Z0-9]+)*)?", tag):
        raise ValueError("Use a version like v1.0.0 or v1.0.0-beta.1")
    return tag.lstrip("vV")


def prepare_version(files, tag):
    match = re.search(rb'^local VERSION\s*=\s*"([^"\r\n]+)"', files[MAIN], re.M)
    if not match:
        raise ValueError(f"Missing VERSION in {MAIN}")
    if tag is None:
        return release_version(match[1].decode())
    version = release_version(tag)
    start, end = match.span(1)
    files[MAIN] = files[MAIN][:start] + version.encode() + files[MAIN][end:]
    return version


def archive(files):
    stream = BytesIO()
    with ZipFile(stream, "w") as package:
        for name, data in sorted(files.items()):
            entry = ZipInfo(name)
            entry.create_system = 3
            entry.external_attr = 0o100644 << 16
            package.writestr(entry, data, compress_type=ZIP_DEFLATED, compresslevel=9)
    with ZipFile(stream) as package:
        if (package.testzip() or package.namelist() != sorted(files)
                or any(package.read(k) != v for k, v in files.items())):
            raise RuntimeError("Archive verification failed")
    return stream.getvalue()


def validate(files, gamma):
    if not __debug__:
        raise RuntimeError("Run the packager without Python optimization to enable all checks.")
    assert files["README.md"].splitlines()[0] == b"# Ammunition Management"
    assert files["LICENSE"].startswith(b"Ammunition Management License 1.0")
    for path, data in files.items():
        if path.endswith(".script"):
            subprocess.run(["luajit", "-e", f"assert(loadstring(io.read('*a'), '@{path}'))"],
                           input=data, check=True)
    strings = ET.fromstring(files[STRINGS]).findall("string")
    ids = {s.get("id") for s in strings}
    assert len(strings) == len(ids) and all(s.findtext("text") for s in strings)
    for key in "carton desc full partial_box limits failed space partial pack unpack packet split merge combine fill".split():
        assert "st_amgt_" + key in ids, key
    with (ROOT / "ammunition.csv").open() as fp:
        records = [tuple(row) for row in list(csv.reader(fp))[1:]]
    assert len(records) == len({row[0] for row in records}) == 133
    if gamma:
        if __package__:
            from .discover import discover
        else:
            from discover import discover
        for profile in (os.getenv("AMGT_CUSTOM_PROFILE", "CUSTOM"), "G.A.M.M.A"):
            assert records == list(discover(gamma, profile)), f"Review definitions for {profile}"
    variants = ["[variants]"]
    patches = []
    for sec, family, _, _ in records:
        shell = "amgt_b_" + sec.removeprefix("ammo_")
        variants.append(f"{shell} = {sec}")
        patches.extend([f"![{sec}]", f"amgt_family = {family}",
                        f"[{shell}]:amgt_carton", f"amgt_source = {sec}"])
    assert files[VARIANTS].decode().splitlines() == variants
    assert [s for s in files[PATCH].decode().splitlines() if s and not s.startswith(";")] == patches
    validate_art(files, records)
    print(f"PASS {len(records)} ammo sections and {len(strings)} English strings", flush=True)


def validate_art(files, records):
    sections = re.split(r"^\[(.+?)\]\n", files[ICONS].decode(), flags=re.M)
    assert len(sections) == 2 * len(records) + 1
    atlas = Image.open(BytesIO(files[TEXTURE]))
    assert atlas.size == (512, 1024) and atlas.mode == "RGBA"
    assert atlas.tobytes() == Image.open(ROOT / "tools/atlas.png").tobytes()
    seen={}
    for i,(sec,family,n,src) in enumerate(records):
        calibre,load=labels(sec,family)
        base=sec.removesuffix('_verybad').removesuffix('_bad')
        assert seen.setdefault((calibre,load),base)==base, sec
        k,body=sections[i*2+1:i*2+3]
        assert sec==k
        assert dict(line.split(' = ') for line in body.splitlines() if line)=={
            'icons_texture':r'ui\amgt_cartridges','inv_grid_scale':'1',
            'inv_grid_width':'1','inv_grid_height':'1','inv_grid_x':str(i%10),'inv_grid_y':str(i//10),
            'amgt_calibre':calibre.replace(' ','_'),'amgt_load':load.replace(' ','_')}
        x,y=i%10*50,i//10*50
        assert x+50<=atlas.width and y+50<=atlas.height
        tile=atlas.crop((x,y,x+50,y+50))
        assert tile.getchannel('A').getextrema()==(0,255)
        assert tile.getpixel((0,0))[3]<8
        for bounds in [(18,25,49,36),(1,37,49,49)]:
            strip=tile.crop(bounds)
            pixels=strip.get_flattened_data() if hasattr(strip,'get_flattened_data') else strip.getdata()
            assert sum(max(r,g,b)>185 and a>220 for r,g,b,a in pixels)>=16, sec
    assert len(seen)==49
    for load,suffix in [('FMJ','fmj'),('HP','pbp'),('AP','ap')]:
        assert seen['9x19',load]=='ammo_9x19_'+suffix
    assert seen['5.56x45','HP']=='ammo_5.56x45_ss190'
    assert seen['7.92x57','FMJ']=='ammo_7.92x33_fmj'
    assert seen['.338','LAPUA']=='ammo_magnum_300'


def exercise(payload, gamma, tetris):
    with tempfile.TemporaryDirectory() as folder:
        tmp = Path(folder)
        with ZipFile(BytesIO(payload)) as package:
            package.extractall(tmp)
        (tmp / "ammunition.csv").write_bytes((ROOT / "ammunition.csv").read_bytes())
        simulation = ROOT / "tests/simulation.lua"
        subprocess.run(["luajit", simulation], cwd=tmp, check=True)
        if not gamma:
            return
        subprocess.run(["luajit", ROOT / "tests/icons.lua", gamma, tetris], cwd=tmp, check=True)
        profiles = [[], ["native", "sections"], ["inventory_tetris"], ["inventory_tetris", "sections"]]
        if (gamma / "mods/Pack-Grid-v0.18.0-alpha.5").is_dir():
            profiles.append(["pack_grid"])
        else:
            print("SKIP legacy Pack Grid fixture (not installed)")
        for args in profiles:
            subprocess.run(["luajit", simulation, gamma, tetris, *args], cwd=tmp, check=True)
        for order in ("standalone", "before", "after"):
            for hover in ("normal", "optimized"):
                test = subprocess.run(["luajit", ROOT / "tests/tetris.lua", gamma, order, hover],
                                      cwd=tetris, env=dict(os.environ, AMGT_TEST_ROOT=str(tmp)),
                                      stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
                if test.returncode:
                    print(test.stdout.decode(errors="replace")[-6000:])
                    test.check_returncode()
                assert b"PASS Inventory Tetris live menu rows and partial carton top-up" in test.stdout
                assert b"PASS Inventory Tetris native and projected ammo areas" in test.stdout
                print(order, hover, test.stdout.count(b"PASS "), "passes", flush=True)


def build(gamma=None, *, tetris=None, check=False, release=None):
    actual = {f.relative_to(ROOT).as_posix() for f in (ROOT / "gamedata").rglob("*") if f.is_file()}
    if actual != RUNTIME:
        raise ValueError(f"Review the runtime manifest: {sorted(actual ^ RUNTIME)}")
    files = {path: (ROOT / path).read_bytes() for path in FILES}
    version = prepare_version(files, release)
    validate(files, gamma)
    payload = archive(files)
    exercise(payload, gamma, tetris or ROOT.parent / "Inventory-Tetris")
    if check:
        print("PASS archive contents and integrity")
        return
    out = ROOT / "dist" if release is not None else ROOT.parent / "10_Artifacts"
    out.mkdir(exist_ok=True)
    target = out / f"Ammunition-Management-v{version}.zip"
    if not target.exists():
        with target.open("xb") as fp:
            fp.write(payload)
    if target.read_bytes() != payload:
        raise FileExistsError(f"Different content at {target}. Choose a new version.")
    print(target)
    print("SHA256", hashlib.sha256(payload).hexdigest())
    return target


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--gamma", type=Path, help="run installed integration tests against GAMMA containing mods/")
    parser.add_argument("--tetris", type=Path, help="override sibling Inventory-Tetris checkout for --gamma")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--check", action="store_true", help="test without writing an archive")
    mode.add_argument("--release", metavar="TAG", help="stamp the release tag inside the ZIP in dist/")
    args = parser.parse_args()
    build(args.gamma and args.gamma.resolve(), tetris=args.tetris and args.tetris.resolve(),
          check=args.check, release=args.release)
