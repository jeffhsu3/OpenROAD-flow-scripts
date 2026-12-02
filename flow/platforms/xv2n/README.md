# XV2N ("cross-vendor 2 nm") ORFS Platform

XV2N is an experimental mix-and-match-aware 2 nm nanosheet + backside-power PDK built on
top of [GT2N](../gt2n/README.md), modelling a fab flow where relaxed-pitch fat metals
(`M12`–`RDL`, `BM3`–`BRDL`, and in profile `P2` implants) are exposed on Canon's
FPA-6400ES6a KrF scanner alongside ASML EUV, ArFi, and KrF tools.

## Differences from `gt2n`

- **Shared cell libraries:** standard-cell `.lib`, `.lef`, and `.gds` are read directly
  from `../gt2n/` (zero duplicated cell collateral).
- **Updated tech LEFs (`lef/xv2n_tech.lef`, `lef/xv2n_tech_pes.lef`):**
  - `M12`, `M13`, `BM3`, `BM4` add `AREA 0.2592` (`*.A.1`).
  - `V12`, `V13`, `BV3`, `BV4` bump cut `SPACING` from `0.056` to `0.36` µm (Canon KrF
    90 nm resolution).
  - Fixes GT2N's `BV2_0` via template so `BM2` covers the 360 nm `BV2` cut.
  - Updates `Via11Array`/`BVia2Array` (`14.5 nm` `nom`, `19 nm` `pes`) and Canon-island
    via enclosures (`20.5`/`40.5`/`200.5 nm` at `pes`).
- **Backside PDN (`pdn.tcl`):** extends the backside mesh up to `BM3` (`BPR -> BM1 ->
  BM2 -> BM3`) so every routed block exercises the cross-vendor ASML ArFi (`BV2`) ↔
  Canon KrF (`BM3`) backside alignment interface.
- **KLayout tech (`xv2n.lyt`):** moves `.LABEL`, `.OBS`, and `.BLK` datatypes out of
  `1..4` (to `20`, `250`, `249`) so they never collide with XV2N's Section E
  multi-patterning mask datatypes (`1..2` valid LELE masks, `3..4` flagged by `COL.2`).
- **Profile & corner knobs (`config.mk`):**
  - `XV2N_PROFILE=P0|P1|P2` (default `P1`). Under `P2` (implants on Canon KrF),
    `XV2N_USE_W` defaults to `w13` only so synthesis and fill avoid `w31` cells that fail
    `NSEL.3`/`PSEL.3`.
  - `XV2N_CORNER=opt|nom|pes` (default `nom`).
  - `XV2N_DRC_LEVEL=cell|block|chip` (default `block`).

## Running designs & signoff DRC

Full signoff DRC uses [`gdscheck`](https://github.com/jeffhsu3/gdscheck) (`xv2n` branch)
directly via `make drc` (20–50× faster than KLayout while writing KLayout-compatible
`.lyrdb` reports). `XV2N_PROFILE`, `XV2N_CORNER`, and `XV2N_DRC_LEVEL` map automatically
to `GDSCHECK_SUITE` (overridable via `GDSCHECK_SUITE=...`):

```bash
cd flow

# Build default P1 nominal gcd, spi, or aes:
make DESIGN_CONFIG=./designs/xv2n/gcd/config.mk
make DESIGN_CONFIG=./designs/xv2n/spi/config.mk
make DESIGN_CONFIG=./designs/xv2n/aes/config.mk

# Build Profile P2 nominal (w13-only for Canon KrF implant overlay):
make DESIGN_CONFIG=./designs/xv2n/gcd/config.mk XV2N_PROFILE=P2 FLOW_VARIANT=p2_nom

# Full signoff DRC via gdscheck (automatically selects p1_nom / p2_nom / chip / etc.):
make DESIGN_CONFIG=./designs/xv2n/gcd/config.mk drc
make DESIGN_CONFIG=./designs/xv2n/gcd/config.mk XV2N_PROFILE=P2 FLOW_VARIANT=p2_nom drc
make DESIGN_CONFIG=./designs/xv2n/aes/config.mk drc

# Override suite directly (e.g. strict pre-colouring MPT or pessimistic corner check):
make DESIGN_CONFIG=./designs/xv2n/gcd/config.mk GDSCHECK_SUITE=p2_nom drc
```

## Verified designs

All runs include Canon KrF backside `BM3` stripes connected through cross-vendor `BV2`
vias (`BPR -> BM1 -> BM2 -> BM3`) and full Section E `*.MP.ODD.1` 2-colourability checks
across `M0`, `V0`, `V1`, `M2`, `V2`, and `BV0`:

| Design | Profile / corner | Stdcells | Core area | `BM3` / `BV2` shapes | OpenROAD DRT | `gdscheck` signoff DRC |
|---|---|---:|---:|---:|---:|---:|
| `spi` | P1 `nom` (`w31+w13`) | 1,267 | 24.9 µm² | 14 / 40 | 0 | 0 (3.8s) |
| `gcd` | P1 `nom` (`w31+w13`) | 3,233 | 61.1 µm² | 30 / 96 | 0 | 0 (5.2s) |
| `gcd` | P2 `nom` (`w13`-only) | 4,184 | 61.4 µm² | 30 / 96 | 0 | 0 (8.1s) |
| `aes` | P1 `nom` (`w31+w13`) | 74,267 | 1,423.0 µm² | 572 / 2,184 | 0 | 0 (230s) |

Cross-corner sanity checks on `gcd`:
- Checking the `P1` (`w31+w13`) layout under `--suite p2_nom` flags 908 violations
  (`454 NSEL.3` + `454 PSEL.3`) from `w31` cells; rebuilding with `XV2N_PROFILE=P2`
  automatically restricts synthesis and fill to `w13` cells and clears all 908 violations.
- Checking the `P2` (`w13`-only) layout under `--suite p2_pes` (`28.5 nm` implant
  enclosure) flags 108 violations (`54 NSEL.3` + `54 PSEL.3`), confirming `w13` survives
  `P2 opt`/`nom` but not `P2 pes`.
