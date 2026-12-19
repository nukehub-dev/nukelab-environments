# Copyright (c) NukeLab Development Team.
# Distributed under the terms of the BSD-2-Clause license.

ARG REGISTRY=ghcr.io/nukehub-dev
ARG BASE_TAG=latest
ARG BASE_IMAGE=${REGISTRY}/radiation-transport:${BASE_TAG}
ARG FESTIM_VERSION=2.2
ARG DOLFINX_VERSION=0.11
ARG IO4DOLFINX_VERSION=2.4.0
ARG OPENMPI_VERSION=5
ARG FOAM2DOLFINX_VERSION=1.1
ARG MATERIALS_VERSION=0.18

FROM $BASE_IMAGE

ARG FESTIM_VERSION
ARG DOLFINX_VERSION
ARG IO4DOLFINX_VERSION
ARG OPENMPI_VERSION
ARG FOAM2DOLFINX_VERSION
ARG MATERIALS_VERSION

# Extend the OpenMC interpreter so FESTIM can also read OpenMC statepoints.
# Resolve DOLFINx, PETSc, ADIOS2 and h5py against the same MPI implementation.
RUN --mount=type=cache,target=/var/cache/conda,sharing=locked \
    CONDA_OVERRIDE_CUDA="" CONDA_PKGS_DIRS=/var/cache/conda \
    conda install --yes --copy -p /opt/nuke \
        "festim=${FESTIM_VERSION}" \
        "fenics-dolfinx=${DOLFINX_VERSION}" \
        "io4dolfinx=${IO4DOLFINX_VERSION}" \
        "openmpi=${OPENMPI_VERSION}" \
        'h5py=*=mpi_openmpi_*' \
        mpi4py petsc4py scifem tqdm pyvista

RUN --mount=type=cache,target=/root/.cache/pip \
    /opt/nuke/bin/python -m pip install --no-deps "foam2dolfinx==${FOAM2DOLFINX_VERSION}" && \
    /opt/nuke/bin/python -m pip install "h-transport-materials==${MATERIALS_VERSION}.*"

RUN /opt/nuke/bin/python -c "import adios2, dolfinx, festim, foam2dolfinx, h5py, h_transport_materials, io4dolfinx, openmc, petsc4py, pyvista; assert h5py.get_config().mpi" && \
    openmc --version

# The inherited activation script already exposes the shared Python prefix,
# OpenMC, and its data paths.
ARG TOOLCHAIN_VERSION=dev
RUN nukelab-generate-toolchain-manifest \
    --name festim \
    --version "${TOOLCHAIN_VERSION}"
