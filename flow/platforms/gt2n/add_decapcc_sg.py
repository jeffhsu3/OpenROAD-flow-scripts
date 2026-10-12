#!/usr/bin/env python3
"""Add the 126 nm staggered split-gate decap to the gt2n platform collateral.

The released 31 nm-sheet decap (gt2_6t_decapcc_w31_<vt>) cannot be made
VG.ACT.1-clean at 84 nm (GT2N issue #22). The CPCell-generated staggered
split-gate decap (gt2_6t_decapcc_sg_w31_<vt>) keeps the same cross-coupled
two-device schematic in a 126 x 144 nm, three-site cell. For every Vt flavor
this script copies that cell into the platform:

  - gds/gt2_6t_std_cells_w31_<vt>.gds   gains the GDS cell (replaced if present);
  - lef/gt2_6t_w31_<vt>.lef             gains the macro before END LIBRARY
                                         (replaced if present), then its Vt
                                         implant OBS via add_vt_implant.py;
  - lib/gt2_6t_w31_<vt>_tt_0p7v25c.lib  gains a cell entry cloned from the
                                         released decap, with the new name and
                                         area. The released decap entry has no
                                         timing arcs and reports zero leakage;
                                         the clone keeps both, since the cell
                                         holds the same two devices.

Usage:
  python3 add_decapcc_sg.py <dir holding <vt>/cell.gds and <vt>/cell.lef>

e.g. the GT2N checkout's experimental/cpcell/decapcc/split_gate/w31_126x144.
Idempotent; rerun after regenerating the cell. Every other cell in the three
files is left untouched (compare with gdstk before and after if in doubt).
"""

import pathlib
import re
import sys

import gdstk

import add_vt_implant

PLATFORM_DIR = pathlib.Path(__file__).resolve().parent
VTS = ["lvt", "elvt", "ulvt", "svt", "hvt"]
RELEASED = "gt2_6t_decapcc_w31_{vt}"
NEW = "gt2_6t_decapcc_sg_w31_{vt}"


def add_gds(path, src, name):
    lib = gdstk.read_gds(str(path))
    cell_lib = gdstk.read_gds(str(src))
    if (lib.unit, lib.precision) != (cell_lib.unit, cell_lib.precision):
        sys.exit(f"{src}: database unit differs from {path.name}")
    new = {c.name: c for c in cell_lib.cells}.get(name)
    if new is None:
        sys.exit(f"{src}: no cell named {name}")
    if new.references:
        sys.exit(f"{src}: {name} must be flat")
    for old in [c for c in lib.cells if c.name == name]:
        lib.remove(old)
    lib.add(new)
    lib.write_gds(str(path))


def macro_text(lef):
    text = lef.read_text()
    m = re.search(r"^MACRO (\S+)\n.*?^END \1\n", text, re.M | re.S)
    if m is None:
        sys.exit(f"{lef}: no MACRO block")
    return m.group(1), m.group(0)


def add_lef(path, src):
    name, macro = macro_text(src)
    text = path.read_text()
    pattern = re.compile(rf"^MACRO {re.escape(name)}\n.*?^END {re.escape(name)}\n\n?", re.M | re.S)
    if pattern.search(text):
        text = pattern.sub(lambda _: macro + "\n", text, count=1)
    else:
        if text.count("END LIBRARY") != 1:
            sys.exit(f"{path}: expected exactly one END LIBRARY")
        text = text.replace("END LIBRARY", macro + "\nEND LIBRARY", 1)
    path.write_text(text)
    add_vt_implant.add_macro_obs(path, path.stem.rsplit("_", 1)[1].upper())
    return name


def cell_block(text, name):
    """Return (start, end) of a liberty cell block, brace-matched."""
    m = re.search(rf"^  cell\({re.escape(name)}\) \{{", text, re.M)
    if m is None:
        return None
    depth, i = 0, m.start()
    while i < len(text):
        if text[i] == "{":
            depth += 1
        elif text[i] == "}":
            depth -= 1
            if depth == 0:
                end = text.index("\n", i) + 1
                return m.start(), end
        i += 1
    sys.exit(f"unbalanced liberty block for {name}")


def add_lib(path, vt, width_um, height_um):
    text = path.read_text()
    released, new = RELEASED.format(vt=vt), NEW.format(vt=vt)
    span = cell_block(text, released)
    if span is None:
        sys.exit(f"{path}: no cell({released}) entry to clone")
    block = text[span[0] : span[1]].replace(released, new)
    block, n = re.subn(
        r"area : [0-9.eE+-]+ ;", f"area : {width_um * height_um:g} ;", block, count=1
    )
    if n != 1:
        sys.exit(f"{path}: no area attribute in cell({released})")
    old = cell_block(text, new)
    if old:
        text = text[: old[0]] + block + text[old[1] :]
    else:
        text = text[: span[1]] + "\n" + block + text[span[1] :]
    path.write_text(text)


def main(argv):
    if len(argv) != 2:
        sys.exit(__doc__)
    src_root = pathlib.Path(argv[1]).resolve()
    for vt in VTS:
        src = src_root / vt
        name = NEW.format(vt=vt)
        lef_name, _ = macro_text(src / "cell.lef")
        if lef_name != name:
            sys.exit(f"{src}/cell.lef: macro {lef_name} is not {name}")
        size = re.search(r"SIZE (\S+) BY (\S+) ;", (src / "cell.lef").read_text())
        add_gds(PLATFORM_DIR / "gds" / f"gt2_6t_std_cells_w31_{vt}.gds", src / "cell.gds", name)
        add_lef(PLATFORM_DIR / "lef" / f"gt2_6t_w31_{vt}.lef", src / "cell.lef")
        add_lib(
            PLATFORM_DIR / "lib" / f"gt2_6t_w31_{vt}_tt_0p7v25c.lib",
            vt,
            float(size.group(1)),
            float(size.group(2)),
        )
        print(f"added {name}")


if __name__ == "__main__":
    main(sys.argv)
