# Copyright (c) NukeLab Development Team.
# Distributed under the terms of the BSD-2-Clause license.

# Opt-in full NukeIDE toolchain: radiation-transport + FESTIM Studio +
# OpenFOAM Studio in one workspace toolchain. Extends openfoam so the
# OpenFOAM/foamForNuclear build and OpenMC/CAD stack are inherited, then adds
# the FESTIM stack into the same /opt/nuke prefix.

ARG REGISTRY=ghcr.io/nukehub-dev
ARG BASE_TAG=latest
ARG BASE_IMAGE=${REGISTRY}/openfoam:${BASE_TAG}
ARG FESTIM_VERSION=2.2
ARG DOLFINX_VERSION=0.11
ARG IO4DOLFINX_VERSION=2.4.0
ARG OPENMPI_VERSION=5
ARG SCOTCH_VERSION=7
ARG FOAM2DOLFINX_VERSION=1.1
ARG MATERIALS_VERSION=0.18
ARG MICROMAMBA_VERSION=2.10.0

FROM $BASE_IMAGE

ARG FESTIM_VERSION
ARG DOLFINX_VERSION
ARG IO4DOLFINX_VERSION
ARG OPENMPI_VERSION
ARG SCOTCH_VERSION
ARG FOAM2DOLFINX_VERSION
ARG MATERIALS_VERSION
ARG MICROMAMBA_VERSION

# Keep these FESTIM/DOLFINx/foam2dolfinx/h-transport-materials versions in
# step with festim/Dockerfile. The inherited openfoam image already provides
# OpenMPI 5 and PyVista; resolving against that prefix keeps DOLFINx, PETSc,
# ADIOS2, h5py, and OpenFOAM linked consistently.
# The large inherited prefix makes conda's solver stall; micromamba's solver
# resolves the same transaction in bounded time.
RUN --mount=type=cache,target=/var/cache/conda,sharing=locked \
    --mount=type=cache,target=/var/cache/micromamba,sharing=locked \
    set -eux; \
    CONDA_OVERRIDE_CUDA="" CONDA_PKGS_DIRS=/var/cache/conda \
        /opt/conda/bin/conda create --yes --copy --prefix /tmp/micromamba-pkg \
        -c conda-forge --override-channels "micromamba=${MICROMAMBA_VERSION}"; \
    MAMBA_ROOT_PREFIX=/var/cache/micromamba/root \
        /tmp/micromamba-pkg/bin/micromamba install --yes --prefix /opt/nuke \
        -c conda-forge --override-channels \
        "festim=${FESTIM_VERSION}" \
        "fenics-dolfinx=${DOLFINX_VERSION}" \
        "io4dolfinx=${IO4DOLFINX_VERSION}" \
        "openmpi=${OPENMPI_VERSION}" \
        fftw "scotch=${SCOTCH_VERSION}.*=int32_*" \
        'h5py=*=mpi_openmpi_*' \
        mpi4py petsc4py scifem tqdm pyvista; \
    rm -rf /tmp/micromamba-pkg

RUN --mount=type=cache,target=/root/.cache/pip \
    /opt/nuke/bin/python -m pip install --no-deps "foam2dolfinx==${FOAM2DOLFINX_VERSION}" && \
    /opt/nuke/bin/python -m pip install "h-transport-materials==${MATERIALS_VERSION}.*"

# Run against the final stage so the inherited OpenFOAM binaries, the FESTIM
# Python stack, and the shared OpenMC/CAD toolchain are all exercised together.
RUN bash -ec 'source /opt/nuke/etc/toolchain-env.sh; \
    for tool in blockMesh decomposePar GeN-Foam offbeat; do "$tool" -help >/dev/null; done; \
    ccx -v 2>&1 | grep -q "Version"; \
    openmc --version; \
    /opt/nuke/bin/python -c "import adios2, dolfinx, festim, foam2dolfinx, foamForNuclear, foamlib, h5py, h_transport_materials, io4dolfinx, openmc, petsc4py, pyvista; assert h5py.get_config().mpi"'

ARG TOOLCHAIN_VERSION=dev
RUN nukelab-generate-toolchain-manifest \
    --name nukeide-full \
    --version "${TOOLCHAIN_VERSION}"
