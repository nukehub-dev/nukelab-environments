# Nuke Agent Doc (NAD) Framework

## Purpose

Binding work contract for AI agents and human contributors working on NukeLab
Environments. This repository builds scientific computing toolchain images
that NukeLab mounts as volumes into the `nukelab-environment-workspace` runtime
container.

## Ownership

This root `AGENTS.md` owns the repository-wide workflow, the shared toolchain
contracts, and the Child NAD Index. It also owns every path without a child
`AGENTS.md` in its ancestry.

## NAD Core Contract

- Each `AGENTS.md` defines the work contract for its subtree. Work products,
  source materials, instructions, records, assets, and durable documentation
  must be understandable from the nearest applicable doc and its ancestors.

### Read Before Editing

1. Read the root `AGENTS.md` and identify the paths you expect to touch.
2. Walk from the root to each path and read every applicable `AGENTS.md`.
   Follow the Child NAD Index for any child that covers the path.
3. Use the nearest doc for local details and its ancestors for shared rules.
   Shared NAD rules apply at every level.

### Update After Editing

Review the NAD chain after every meaningful change. Update the closest owning
`AGENTS.md` when a change affects purpose, ownership, structure, workflows,
contracts, inputs, outputs, permissions, constraints, side effects, artifacts,
or durable user preferences.

Update parent docs when shared rules or child ownership change. Update child
docs when parent changes affect local work. Refresh the affected indexes
whenever an `AGENTS.md` is added, removed, moved, or renamed. Remove stale or
contradictory instructions.

## Hierarchy

- The root doc defines repository-wide rules and indexes its direct children.
- Child docs own domain-specific guidance and index their direct children.
- Each parent describes the scope of its children and the work it owns.
- Keep shared rules in the parent and put specific guidance near the work.

## Child Doc Shape

Create a child `AGENTS.md` when a folder has a durable purpose, workflow,
responsibility, or quality standard that needs its own guidance. Use this
section order.

- Purpose
- Ownership
- Local Contracts
- Work Guidance
- Verification
- Child NAD Index

## Style

- Keep guidance concise, current, and practical.
- Document durable contracts and use explicit names and paths.
- Keep each rule in the closest appropriate doc. Remove stale and repeated
  instructions.

## Closeout

1. Recheck the changed paths against their NAD chain.
2. Update the owning docs, affected parents or children, and their indexes.
3. Remove stale or contradictory text and run verification relevant to the
   change.
4. Report any relevant docs left unchanged and why.

## User Preferences

Record durable user preferences in the root or the relevant child doc. Use the
git-ignored `.research/` workspace with `studies/`, `plans/`, and `clones/`
for local research, working plans, and reference checkouts. Keep temporary
plans and progress records there. Use durable technical names in tracked files
and keep those files independent of local research. When creating the
workspace, add a local `.research/AGENTS.md` for its materials and verification.

## NukeLab Environments Project Guidance

### Local Contracts

- Each top-level directory with a `Dockerfile` defines one published
  toolchain image.
- Toolchain images must inherit from a published NukeLab parent image
  (`ghcr.io/nukehub-dev/nukelab-environment-conda-base` for roots, or another published toolchain
  image for extensions). They must never depend on local-only tags.
- Every toolchain image installs software under `/opt/nuke` so the whole
  directory can be mounted as a single volume into the workspace runtime.
- Every toolchain image must provide:
  - `/opt/nuke/etc/toolchain-env.sh` — activation script exporting `PATH`,
    `LD_LIBRARY_PATH`, and any required variables.
  - `/opt/nuke/nukelab-toolchain.json` — manifest generated during the image
    build by `nukelab-generate-toolchain-manifest --name <name> --version
    "${TOOLCHAIN_VERSION}"` (installed at `/usr/local/bin/` by the conda-base
    ancestor image). The generator sources the activation script in a clean
    environment and captures the variables it sets. PATH-family variables
    (`PATH`, `LD_LIBRARY_PATH`, etc.) go to `env_prepend`, all other
    script-set variables to `env`; values are fully resolved absolute values
    (no `${...}` shell syntax). `TOOLCHAIN_VERSION` is passed by
    `scripts/build.sh` (git describe, or `dev`).
- `nuclear-base/` owns MOAB, core DAGMC, libMesh, CalculiX (`ccx`), and the
  shared Python visualization and CAD packages. It installs the
  `ocp_compat.py` OCP 7.9 hook and `.pth` activation required by `build123d`
  0.9.1 and verifies `import build123d` at build time; keep the shim in sync
  with NukeIDE's `extensions/nuke-cad/python/ocp_compat.py`. It is the direct
  parent of `geant4/` and `radiation-transport/`. The `cardinal/`, `festim/`,
  and `openfoam/` images extend `radiation-transport/`. Changes to a parent
  trigger rebuilds of its descendants. `nukeide-full/` is an opt-in leaf image
  extending `openfoam/` with the FESTIM stack; keep its FESTIM versions aligned
  with `festim/Dockerfile`.
- Large data downloads (cross-sections, chain files, Geant4 data) must use
  separate scripts or cache mounts so layer rebuilds are incremental.
- Build scripts live in `scripts/` and must be POSIX/Bash 4+ compatible.
- CI pushes immutable `sha-<short>` staging tags first and promotes
  `latest`/release tags only after every targeted image builds. Branch pushes
  build changed images and their descendants; `scripts/build.sh --list` is the
  shared discovery source for workflows.
- Large toolchains (`radiation-transport` and descendants) require a runner
  with sufficient disk; set `NUKELAB_ENV_BUILD_RUNNER` to a larger or
  self-hosted runner label when needed.

### Work Guidance

- Keep images minimal; use multi-stage builds where the build toolchain can be
  separated from the runtime image.
- Use BuildKit cache mounts (`--mount=type=cache`) for C++ compilation and
  package managers.
- Pin upstream versions with `ARG`s at the top of each Dockerfile.
- Large datasets (cross-sections, chain files) live under `/opt/nuke/data/<name>`
  so data is visibly separate from code; Geant4 datasets are the exception and
  stay at Geant4's native `${NUKE_DIR}/geant4/share/data` (its discovery
  machinery is tied to the install tree). A future enhancement may move big
  datasets to a dedicated shared data volume so code and data refresh
  independently — see the main repo `docs/plan/DECISION-LOG.md` (2026-08-15).
- Do not bake secrets or credentials into images.
- Update this `AGENTS.md` and `README.md` when adding, removing, or reparenting
  an environment image.

### Verification

```bash
./scripts/build.sh all
```

## Child NAD Index

- `festim/AGENTS.md` — FESTIM, FEniCSx, and the shared OpenMC Python prefix.
- `openfoam/AGENTS.md` — OpenFOAM Studio's native tools and Python API.
- `nukeide-full/AGENTS.md` — Opt-in combined OpenFOAM + FESTIM NukeIDE stack.
- `.research/AGENTS.md` — Local-only research and working plans, when the
  workspace exists. The root guidance applies before it is created.
