# Copyright (c) NukeLab Development Team.
# Distributed under the terms of the BSD-2-Clause license.

# Geant4 toolchain.
# Extends nuclear-base with Geant4 (+ datasets), Double-Down, and a
# Geant4-enabled rebuild of DAGMC so CAD geometries work inside Geant4.
# Kept separate from radiation-transport/cardinal so the ~GB of Geant4 data
# and its Embree/X11 dependencies are opt-in. All software lives under
# /opt/nuke so the image can be mounted as a single toolchain volume into the
# workspace runtime.
ARG REGISTRY=ghcr.io/nukehub-dev
ARG BASE_TAG=latest
ARG BASE_IMAGE=${REGISTRY}/nuclear-base:${BASE_TAG}
ARG CI_JOBS=4

ARG GEANT4_BRANCH="v11.4.2"
ARG DOUBLE_DOWN_BRANCH="v1.1.0"
ARG DAGMC_BRANCH="v3.2.4"

ARG DOWNLOAD_GEANT4_DATA=ON

FROM $BASE_IMAGE

WORKDIR /tmp

ARG CI_JOBS

ARG GEANT4_BRANCH
ARG DOUBLE_DOWN_BRANCH
ARG DAGMC_BRANCH

ARG DOWNLOAD_GEANT4_DATA

# Graphics libraries used by Geant4; libembree-dev is required by Double-Down
# (the MOAB ray-tracing bridge used by the DAGMC Geant4 integration).
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        libxft-dev \
        libxext-dev \
        libglu1-mesa-dev \
        libembree-dev && \
    apt-get clean && rm -rf /var/lib/apt/lists/*

# Extend the nuclear-base environment variables with the Geant4 stack.
ENV NUKE_DIR=/opt/nuke
ENV GEANT4_ROOT=${NUKE_DIR}/geant4 \
    DOUBLE_DOWN_ROOT=${NUKE_DIR}/double-down \
    DAGMC_ROOT=${NUKE_DIR}/dagmc \
    MOAB_ROOT=${NUKE_DIR}/moab \
    LIBMESH_ROOT=${NUKE_DIR}/libmesh

ENV PATH="${GEANT4_ROOT}/bin:${DOUBLE_DOWN_ROOT}/lib:${DAGMC_ROOT}/bin:${MOAB_ROOT}/bin:${LIBMESH_ROOT}/bin:${PATH}" \
    LD_LIBRARY_PATH="${GEANT4_ROOT}/lib:${DOUBLE_DOWN_ROOT}/lib:${DAGMC_ROOT}/lib:${MOAB_ROOT}/lib:${LIBMESH_ROOT}/lib:${LD_LIBRARY_PATH}"

# Extend the toolchain activation script and regenerate the manifest so the
# spawner sees the fully resolved Geant4 paths on top of the nuclear-base ones.
COPY nuke-env.sh /opt/nuke/etc/toolchain-env.sh
ARG TOOLCHAIN_VERSION=dev
RUN nukelab-generate-toolchain-manifest \
    --name geant4 \
    --version "${TOOLCHAIN_VERSION}"

# Install Geant4. Datasets stay inside the install tree (share/data) because
# Geant4's data discovery machinery is tied to it — see AGENTS.md.
ENV GEANT4_DATA_DIR=${GEANT4_ROOT}/share/data
RUN --mount=type=cache,target=/root/.ccache \
    mkdir geant4 && cd geant4 && \
    wget https://github.com/Geant4/geant4/archive/refs/tags/${GEANT4_BRANCH}.tar.gz && \
    tar -xzvf ${GEANT4_BRANCH}.tar.gz && \
    cd $(tar tzf ${GEANT4_BRANCH}.tar.gz | head -1 | cut -f1 -d"/") && \
    mkdir -p build && cd build && \
    cmake ../ \
        -DCMAKE_INSTALL_PREFIX=${GEANT4_ROOT} \
        -DGEANT4_USE_QT=OFF \
        -DGEANT4_USE_OPENGL_X11=OFF \
        -DGEANT4_USE_SYSTEM_EXPAT=OFF \
        -DGEANT4_BUILD_TLS_MODEL=global-dynamic \
        -DGEANT4_BUILD_MULTITHREADED=ON \
        -DGEANT4_INSTALL_DATA=${DOWNLOAD_GEANT4_DATA} \
        -DGEANT4_INSTALL_DATADIR=${GEANT4_DATA_DIR} \
        -DGEANT4_INSTALL_DATA_TIMEOUT=0 && \
    make -j${CI_JOBS} && make install && \
    rm -rf /tmp/geant4

# Install Double-Down (MOAB + Geant4 ray-tracing bridge).
RUN --mount=type=cache,target=/root/.ccache \
    git clone -b ${DOUBLE_DOWN_BRANCH} https://github.com/pshriwise/double-down.git && \
    cd double-down && \
    mkdir build && cd build && \
    cmake ../ \
        -DCMAKE_INSTALL_PREFIX=${DOUBLE_DOWN_ROOT} \
        -DMOAB_DIR=${MOAB_ROOT} && \
    make -j${CI_JOBS} && make install && \
    rm -rf /tmp/double-down

# Rebuild DAGMC with Geant4 support on top of the core install from
# nuclear-base, overwriting the same prefix. The DAGMC core libraries remain
# usable unchanged by OpenMC; this only adds the DAG-Geant4/DagSolid parts.
RUN --mount=type=cache,target=/root/.ccache \
    git clone -b ${DAGMC_BRANCH} https://github.com/svalinn/DAGMC.git && \
    cd DAGMC && \
    mkdir build && cd build && \
    cmake ../ \
        -DCMAKE_INSTALL_PREFIX=${DAGMC_ROOT} \
        -DMOAB_DIR=${MOAB_ROOT} \
        -DBUILD_TALLY=ON \
        -DBUILD_GEANT4=ON \
        -DGEANT4_DIR=${GEANT4_ROOT} \
        -DDOUBLE_DOWN=ON \
        -Ddd_ROOT=${DOUBLE_DOWN_ROOT} && \
    make -j${CI_JOBS} && make install && \
    rm -rf /tmp/DAGMC

# Python bindings for Geant4.
RUN pip install --no-cache-dir geant4-pybind
