# NukeIDE Full Toolchain

## Purpose

Opt-in combined toolchain image for a NukeLab workspace that needs OpenMC
Studio, NukeCAD, FESTIM Studio, and OpenFOAM Studio in one server.

## Ownership

All files under `nukeide-full/`.

## Local Contracts

- Extend `openfoam/` so OpenFOAM/foamForNuclear, OpenMC, and the shared
  CAD/visualization stack come from the validated image chain.
- Add the FESTIM Studio stack to `/opt/nuke` without replacing OpenFOAM's
  OpenMPI/PyVista stack; keep FESTIM, DOLFINx, `foam2dolfinx`, and
  `h-transport-materials` versions aligned with `festim/Dockerfile`. Use the
  pinned micromamba transaction because conda's solver stalls on the inherited
  prefix.
- Reuse the inherited activation script and generate the `nukeide-full`
  toolchain manifest.
- Treat this as a leaf convenience image, not a parent: it is substantially
  larger than `radiation-transport` and carries the GPL-3.0 obligations of
  the inherited OpenFOAM/foamForNuclear/GeN-Foam/OFFBEAT stack.

## Work Guidance

- Prefer the separate `festim` and `openfoam` toolchains unless one server
  truly needs both.
- Keep build validation in the final stage covering both inherited OpenFOAM
  binaries and the FESTIM/DOLFINx imports.

## Verification

Run `./scripts/build.sh nukeide-full`; the `openfoam` parent image must already
be available under the target tag.

## Child NAD Index

- None
