# Copyright (c) NukeLab Development Team.
# Distributed under the terms of the BSD-2-Clause license.

# Shared nuclear simulation toolchain.
# Extends the NukeLab conda-base image with MOAB, DAGMC (core), and libMesh.
# Deliberately free of any particle-transport code: OpenMC lives in
# radiation-transport and Geant4 in the geant4 image, both of which extend
# this one. All software lives under /opt/nuke so the image can be mounted as
# a single toolchain volume into the workspace runtime.
ARG REGISTRY=ghcr.io/nukehub-dev
ARG BASE_TAG=latest
ARG BASE_IMAGE=${REGISTRY}/nukelab-environment-conda-base:${BASE_TAG}
ARG PYTHON_VERSION=3.13
ARG CI_JOBS=4

ARG OCP_VERSION=7.9.3.1
ARG BUILD123D_VERSION=0.9.1
ARG OCPSVG_VERSION=0.6.0
ARG PY_LIB3MF_VERSION=2.3.1
ARG CALCULIX_VERSION=2.22

ARG MOAB_BRANCH="5.5.1"
ARG DAGMC_BRANCH="v3.2.4"
ARG LIBMESH_BRANCH="v1.8.4"

FROM $BASE_IMAGE

WORKDIR /tmp

ARG PYTHON_VERSION
ARG CI_JOBS

ARG OCP_VERSION
ARG BUILD123D_VERSION
ARG OCPSVG_VERSION
ARG PY_LIB3MF_VERSION
ARG CALCULIX_VERSION

ARG MOAB_BRANCH
ARG DAGMC_BRANCH
ARG LIBMESH_BRANCH

# All nuclear tooling is installed under /opt/nuke so a single volume mount
# (/opt/nuke) brings the entire toolchain into the workspace container.
ENV NUKE_DIR=/opt/nuke
ENV MOAB_ROOT=${NUKE_DIR}/moab \
    DAGMC_ROOT=${NUKE_DIR}/dagmc \
    LIBMESH_ROOT=${NUKE_DIR}/libmesh

ENV PATH="${NUKE_DIR}/bin:${MOAB_ROOT}/bin:${DAGMC_ROOT}/bin:${LIBMESH_ROOT}/bin:${PATH}" \
    LD_LIBRARY_PATH="${MOAB_ROOT}/lib:${DAGMC_ROOT}/lib:${LIBMESH_ROOT}/lib"

# NukeIDE converts files with VTK and renders in the browser. Its CAD
# backends use OCP and Gmsh directly. Use CPU packages in the shared prefix.
RUN --mount=type=cache,target=/var/cache/conda,sharing=locked \
    CONDA_OVERRIDE_CUDA="" CONDA_PKGS_DIRS=/var/cache/conda \
    conda create --yes --copy -p "${NUKE_DIR}" \
        "python=${PYTHON_VERSION}" \
        pip \
        ipykernel \
        'ipython>=8,<9' \
        numpy \
        scipy \
        'shapely>=2,<3' \
        h5py \
        matplotlib-base \
        pandas \
        pyyaml \
        vtk \
        "ocp=${OCP_VERSION}" \
        pythonocc-core \
        python-gmsh \
        meshio \
        netcdf4 \
        svgpathtools \
        svgelements \
        anytree \
        ezdxf \
        trianglesolver

# Keep conda's OCP and VTK bindings together. NukeCAD applies its OCP 7.9
# compatibility shim before importing build123d in the IDE.
RUN --mount=type=cache,target=/root/.cache/pip \
    "${NUKE_DIR}/bin/python" -m pip install --no-deps \
        "build123d==${BUILD123D_VERSION}" \
        "ocpsvg==${OCPSVG_VERSION}" \
        "py-lib3mf==${PY_LIB3MF_VERSION}"

# Register /opt/nuke as a system-wide envs_dir so the runtime user sees it.
RUN conda config --system --append envs_dirs /opt/nuke

# Activation script used by the runtime container after mounting /opt/nuke.
RUN mkdir -p /opt/nuke/etc
COPY nuke-env.sh /opt/nuke/etc/toolchain-env.sh

# Generate the toolchain manifest by sourcing the activation script in a clean
# environment. The generator is installed by the conda-base ancestor image as
# /usr/local/bin/nukelab-generate-toolchain-manifest.
ARG TOOLCHAIN_VERSION=dev
RUN nukelab-generate-toolchain-manifest \
    --name nuclear-base \
    --version "${TOOLCHAIN_VERSION}"

# Install MOAB
RUN --mount=type=cache,target=/root/.ccache \
    git clone -b ${MOAB_BRANCH} --depth 1 https://bitbucket.org/fathomteam/moab && \
    cd moab && \
    mkdir build && cd build && \
    pip install --no-cache-dir cython && \
    cmake ../ \
        -DCMAKE_INSTALL_PREFIX=${MOAB_ROOT} \
        -DENABLE_HDF5=ON \
        -DBUILD_SHARED_LIBS=ON \
        -DENABLE_PYMOAB=OFF && \
    make -j${CI_JOBS} && make install && \
    pip uninstall --yes cython && \
    rm -rf /tmp/moab

# Install DAGMC (core only: no Geant4/Double-Down support, which lives in the
# geant4 toolchain image; OpenMC needs exactly this core build).
RUN --mount=type=cache,target=/root/.ccache \
    git clone -b ${DAGMC_BRANCH} https://github.com/svalinn/DAGMC.git && \
    cd DAGMC && \
    mkdir build && cd build && \
    cmake ../ \
        -DCMAKE_INSTALL_PREFIX=${DAGMC_ROOT} \
        -DMOAB_DIR=${MOAB_ROOT} \
        -DBUILD_TALLY=ON && \
    make -j${CI_JOBS} && make install && \
    rm -rf /tmp/DAGMC

# Install LibMesh
RUN --mount=type=cache,target=/root/.ccache \
    git clone --depth 1 -b ${LIBMESH_BRANCH} https://github.com/libMesh/libmesh.git && \
    cd libmesh && \
    git submodule update --init --recursive && \
    mkdir build && cd build && \
    ../configure \
        --prefix=${LIBMESH_ROOT} \
        --disable-mpi && \
    make -j${CI_JOBS} && make install && \
    rm -rf /tmp/libmesh

# Install CalculiX so NukeCAD's FEM analysis panel can resolve ccx on PATH.
RUN --mount=type=cache,target=/var/cache/conda,sharing=locked \
    CONDA_OVERRIDE_CUDA="" CONDA_PKGS_DIRS=/var/cache/conda \
    conda install --yes --copy -p "${NUKE_DIR}" \
        "calculix=${CALCULIX_VERSION}" && \
    ccx -v 2>&1 | grep -q "Version ${CALCULIX_VERSION}"

# build123d 0.9.1 expects OCP 7.8 TopoDS *_s downcast aliases that conda OCP
# 7.9 removed. Install the shared compatibility shim and activate it at Python
# startup via a site-packages .pth hook so NukeIDE document builds, user
# scripts, and terminals can all import build123d from /opt/nuke.
COPY ocp_compat.py /opt/nuke/lib/python3.13/site-packages/ocp_compat.py
RUN printf '%s\n' \
        'import ocp_compat; ocp_compat.install_build123d_import_hook()' \
        > /opt/nuke/lib/python3.13/site-packages/_nuke_ocp79.pth && \
    /opt/nuke/bin/python -c "from build123d import Box; assert Box(1, 1, 1).volume > 0"
