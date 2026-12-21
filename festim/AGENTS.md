# FESTIM Toolchain

## Purpose

Run FESTIM Studio from the NukeLab workspace and support OpenMC statepoint
and saved OpenFOAM field handoffs.

## Ownership

All files under `festim/`.

## Local Contracts

- Extend `radiation-transport` and install FESTIM into its `/opt/nuke` Python
  prefix so the same interpreter can read OpenMC statepoints.
- Use one Conda MPI implementation for DOLFINx, PETSc, ADIOS2, and h5py.
- Reuse the parent activation script and generate the `festim` manifest.
- Keep FESTIM/DOLFINx/`foam2dolfinx`/`h-transport-materials` versions aligned
  with `nukeide-full/Dockerfile`.

## Work Guidance

- Keep PyVista and VTK in Conda. Install `foam2dolfinx` with its dependencies
  already supplied by the prefix.
- Check the version range against NukeIDE's FESTIM package registry when
  upgrading the solver or field readers.

## Verification

Run `./scripts/build.sh festim`. The build checks the Python imports,
MPI-enabled h5py, and the inherited OpenMC executable.

## Child NAD Index

- None.
