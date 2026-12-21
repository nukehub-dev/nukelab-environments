# OpenFOAM Toolchain

## Purpose

Run OpenFOAM Studio and OpenMC Studio in the same NukeLab workspace.

## Ownership

All files under `openfoam/`.

## Local Contracts

- Install the native solver tree under `/opt/nuke/openfoam` and the
  foamForNuclear Python API into the shared `/opt/nuke` Conda prefix.
- Extend `radiation-transport` and source its activation script so OpenMC
  and its data paths are available in the workspace.
- Use the same Open MPI installation for the build and mounted runtime.
- Support both manifest activation and IDE registration through the
  installed OpenFOAM `etc/bashrc`.
- `nukeide-full/` extends this image; keep the OpenFOAM/FFN build contract and
  activation output compatible with that leaf.

## Work Guidance

- Keep the OpenFOAM release and the foamForNuclear commit aligned with the
  OpenFOAM Studio installer and readiness probe.
- Install compiler-only dependencies in the build stage. Keep libraries
  needed by the runtime inside the mounted prefix.

## Verification

Run `./scripts/build.sh openfoam`. The final stage checks `blockMesh`,
`decomposePar`, `GeN-Foam`, `offbeat`, `openmc`, and the Python APIs.

## Child NAD Index

- None.
