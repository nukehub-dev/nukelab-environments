# NukeLab Environments

Scientific computing toolchain images for the NukeLab platform.

## Purpose

This repository contains **domain-specific toolchain images** that are mounted
into the NukeLab workspace runtime at container start time. Keeping them
separate from the main platform repository allows:

- Independent versioning and release cadence per environment
- Workspace/IDE updates without rebuilding heavy C++/Fortran scientific stacks
- Domain-specific maintainers and review rules
- Heavy CI runners dedicated to long compile jobs
- A clear contract between the platform runtime and the scientific software it
  hosts

## Runtime composition

NukeLab servers are created from two independent images:

1. **Runtime image** (`nukelab-environment-workspace`) — nginx, auth sidecar, IDE, conda
   base. Built in the main `nukelab/nukelab` repository.
2. **Toolchain image** (`nuclear-base`, `radiation-transport`,
   `gpu-toolkit`, etc.) — scientific software installed under
   `/opt/nuke`. Built in this repository.

At spawn time the backend:

- Creates a named volume from the toolchain image
- Mounts it at `/opt/nuke` inside the workspace container
- Injects the environment variables declared in the toolchain manifest

This means updating `nukelab-environment-workspace` (e.g., a new IDE version) does **not**
force MOAB, Geant4, or OpenMC to recompile.

## Image hierarchy

```text
ghcr.io/nukehub-dev/nukelab-environment-base
└── ghcr.io/nukehub-dev/nukelab-environment-conda-base    # shared conda/Python/build foundation
    ├── ghcr.io/nukehub-dev/nukelab-environment-workspace # runtime image (IDE)
    ├── ghcr.io/nukehub-dev/nuclear-base                  # MOAB, DAGMC (core), libMesh
    │   ├── ghcr.io/nukehub-dev/radiation-transport       # OpenMC, KDSource, ALARA, NJOY2016, data
    │   │   ├── ghcr.io/nukehub-dev/cardinal              # MOOSE stack, libtorch/NEML2, nekRS, Cardinal
    │   │   ├── ghcr.io/nukehub-dev/festim                # FESTIM Studio, FEniCSx, OpenMC handoff
    │   │   ├── ghcr.io/nukehub-dev/openfoam              # OpenFOAM, foamForNuclear, GeN-Foam, OFFBEAT
    │   │   │   └── ghcr.io/nukehub-dev/nukeide-full      # Opt-in full stack: OpenFOAM + FESTIM + OpenMC/CAD
    │   └── ghcr.io/nukehub-dev/geant4                    # Geant4 (+data), Double-Down, DAG-Geant4
    └── ghcr.io/nukehub-dev/gpu-toolkit                   # NVIDIA CUDA toolkit
```

`nukelab-environment-base` and `nukelab-environment-conda-base` are built and
published from the main `nukelab/nukelab` repository. All toolchain images in
this repo inherit from `ghcr.io/nukehub-dev/nukelab-environment-conda-base`,
directly for the root toolchains or through another toolchain image as shown
above.

## Toolchain contract

Every toolchain image must:

- Install software under `/opt/nuke` so the whole directory can be mounted as a
  single volume.
- Provide `/opt/nuke/etc/toolchain-env.sh`, which exports `PATH`,
  `LD_LIBRARY_PATH`, and any other required variables.
- Provide `/opt/nuke/nukelab-toolchain.json`, a manifest describing mounts and
  env vars. The manifest is generated during the image build by
  `nukelab-generate-toolchain-manifest` (installed at `/usr/local/bin/` by the
  conda-base ancestor image), which sources `toolchain-env.sh` in a clean
  environment (`env -i NUKE_DIR=/opt/nuke`) and captures the variables it
  sets, so all values are fully resolved (no `${...}` shell syntax).
  PATH-family variables (`PATH`, `LD_LIBRARY_PATH`, `LIBRARY_PATH`, `CPATH`,
  `C_INCLUDE_PATH`, `CPLUS_INCLUDE_PATH`, `PKG_CONFIG_PATH`, `PYTHONPATH`,
  `MANPATH`) go into `env_prepend`; all other script-set variables go into
  `env`. Invoke it right after copying the activation script:

  ```dockerfile
  ARG TOOLCHAIN_VERSION=dev
  RUN nukelab-generate-toolchain-manifest \
      --name <image-name> \
      --version "${TOOLCHAIN_VERSION}"
  ```

  `scripts/build.sh` passes `TOOLCHAIN_VERSION` (git describe, or `dev`).

Example manifest:

```json
{
  "name": "radiation-transport",
  "version": "v1.0.0-3-gdeadbee",
  "mounts": ["/opt/nuke"],
  "env": {
    "OPENMC_DATA_DIR": "/opt/nuke/data/openmc"
  },
  "env_prepend": {
    "PATH": "/opt/nuke/bin:/opt/nuke/moab/bin:...",
    "LD_LIBRARY_PATH": "/opt/nuke/moab/lib:..."
  }
}
```

## Repository layout

| Directory | Image | Kind | Description |
|-----------|-------|------|-------------|
| `nuclear-base/` | `ghcr.io/nukehub-dev/nuclear-base` | toolchain | MOAB, DAGMC (core), libMesh, shared visualization and CAD Python packages |
| `geant4/` | `ghcr.io/nukehub-dev/geant4` | toolchain | Geant4 + datasets, Double-Down, Geant4-enabled DAGMC |
| `radiation-transport/` | `ghcr.io/nukehub-dev/radiation-transport` | toolchain | OpenMC, KDSource, ALARA, NJOY2016, cross-section data |
| `cardinal/` | `ghcr.io/nukehub-dev/cardinal` | toolchain | MOOSE stack (PETSc, wasp, Conduit, MFEM, NEML2), libtorch, nekRS, Cardinal |
| `festim/` | `ghcr.io/nukehub-dev/festim` | toolchain | FESTIM 2.2, DOLFINx 0.11, MPI field I/O, OpenMC and CFD import |
| `openfoam/` | `ghcr.io/nukehub-dev/openfoam` | toolchain | ESI OpenFOAM v2606, foamForNuclear v2512, GeN-Foam, OFFBEAT, and OpenMC |
| `nukeide-full/` | `ghcr.io/nukehub-dev/nukeide-full` | toolchain | Opt-in full NukeIDE stack: OpenFOAM + FESTIM Studio + OpenMC/CAD |
| `gpu-toolkit/` | `ghcr.io/nukehub-dev/gpu-toolkit` | toolchain | NVIDIA CUDA toolkit |
| `scripts/` | — | — | Shared build helpers and CI entry points |

Dependency notes:

- `nuclear-base` is deliberately transport-code-free: DAGMC is built core-only
  (no Geant4 support). Both OpenMC and Geant4 couple to that same DAGMC.
- `nuclear-base` installs `build123d==0.9.1` with `nuclear-base/ocp_compat.py`
  and a site-packages `.pth` hook so `import build123d` works with conda OCP
  7.9; keep the shim in sync with
  `nuke-ide/extensions/nuke-cad/python/ocp_compat.py`. It also installs conda
  `calculix` (`ccx`) for NukeCAD FEM runs.
- `geant4/` and `radiation-transport/` are independent opt-in transport
  stacks; `cardinal/` extends `radiation-transport` so Cardinal links the
  exact OpenMC build exposed through Python. The Cardinal image introduces
  its own MPI stack (serial parents are linked in unchanged).
- Select the `festim` toolchain for FESTIM Studio. Its Python environment
  includes OpenMC for statepoint handoffs and `foam2dolfinx` for reading
  saved CFD case data.
- Select the `openfoam` toolchain to run OpenFOAM Studio and OpenMC Studio
  in one workspace. Both use the mounted `/opt/nuke/bin/python` interpreter.
  For explicit OpenFOAM toolchain registration, select
  `/opt/nuke/openfoam/etc/bashrc`.
- `nukeide-full` is an opt-in leaf image extending `openfoam` with the FESTIM
  Studio stack for workspaces that need OpenFOAM, FESTIM, OpenMC, and CAD
  together. Prefer the separate `festim` and `openfoam` toolchains otherwise;
  the full image is substantially larger and inherits the GPL-3.0 obligations
  of OpenFOAM/foamForNuclear/GeN-Foam/OFFBEAT. Keep its FESTIM stack versions
  aligned with `festim/Dockerfile`.
- Geant4 datasets stay inside the install tree (`${NUKE_DIR}/geant4/share/data`)
  because Geant4's data discovery machinery is tied to it — see the decision
  log note in `AGENTS.md`.

## Build locally

Set the parent image version you want to build against:

```bash
export BASE_TAG=latest
./scripts/build.sh radiation-transport
```

To build all images in dependency order:

```bash
./scripts/build.sh all
```

BuildKit cache mounts are used for C++ compilation. To disable the layer cache:

```bash
./scripts/build.sh radiation-transport --no-cache
```

## CI / Registry

Images are built and published by GitHub Actions to `ghcr.io/nukehub-dev/<image>`.
The workflow in `.github/workflows/build-images.yml` runs `./scripts/build.sh`,
which discovers Dockerfiles automatically, topologically sorts images by their
`ARG BASE_IMAGE` dependencies, and builds changed images and their descendants
on branch pushes. Tag pushes and `workflow_dispatch` with `image: all` build the
full set; dispatch can also target a single image.

Published builds first push immutable `sha-<short>` staging tags. The workflow
promotes them to `latest` or the release tag only after every targeted image
succeeds. The scheduled cleanup workflow discovers the same image list from
`./scripts/build.sh --list` and prunes old registry cache packages.

`radiation-transport` and its descendants need more disk than a default
GitHub-hosted runner provides. Set the repository variable
`NUKELAB_ENV_BUILD_RUNNER` to a larger or self-hosted runner label for those
builds. Both Docker and Podman are supported locally via auto-detection (or
`CONTAINER_ENGINE`). Adding a new image does not require editing the workflow or
build script.

## Adding a new environment

1. Create a new directory under this repo root.
2. Inherit from a published NukeLab parent image via `ARG BASE_IMAGE=...`.
3. Install everything under `/opt/nuke`.
4. Provide `toolchain-env.sh` and generate the manifest with
   `nukelab-generate-toolchain-manifest` (copy the two-line pattern from
   `nuclear-base/` or `radiation-transport/`).
5. Update the image hierarchy diagram in this README.

No workflow or build-script edits are required; both `./scripts/build.sh` and
`.github/workflows/build-images.yml` discover the new image automatically.
