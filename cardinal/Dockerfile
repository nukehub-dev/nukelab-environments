# Copyright (c) NukeLab Development Team.
# Distributed under the terms of the BSD-2-Clause license.

# Cardinal multiphysics toolchain (MOOSE-based).
# Extends radiation-transport so Cardinal links the exact OpenMC build that is
# exposed to users through Python. Adds an MPI-enabled MOOSE stack (PETSc,
# libMesh rebuild, wasp, Conduit, MFEM), PyTorch C++ (libtorch), NEML2 (the
# submodule vendored by MOOSE's solid_mechanics module), nekRS, and Cardinal
# itself.
#
# Note on parallelism: nuclear-base/radiation-transport are intentionally
# serial (serial DAGMC/OpenMC/libMesh). This image introduces the MPI stack
# for the MOOSE/Cardinal/nekRS side; the serial parent libraries are linked
# in unchanged, so OpenMC solves within a single rank during coupled runs.
# All software lives under /opt/nuke so the image can be mounted as a single
# toolchain volume into the workspace runtime.
ARG REGISTRY=ghcr.io/nukehub-dev
ARG BASE_TAG=latest
ARG BASE_IMAGE=${REGISTRY}/radiation-transport:${BASE_TAG}
ARG CI_JOBS=4

# Branches are pinned for reproducibility.
ARG MOOSE_BRANCH="2025-09-05-release"
ARG PYTORCH_BRANCH="v2.8.0"
ARG NEKRS_BRANCH="next"
ARG CARDINAL_REPO="https://github.com/ahnaf-tahmid-chowdhury/cardinal.git"
ARG CARDINAL_BRANCH="skip-build"

# NEML2 comes from the submodule vendored by MOOSE and is compiled into the
# app against libtorch. Set to NO to build without it if the pinned NEML2
# ever stops compiling against the pinned PyTorch.
ARG ENABLE_NEML2=YES

FROM $BASE_IMAGE

WORKDIR /tmp

ARG CI_JOBS

ARG MOOSE_BRANCH
ARG PYTORCH_BRANCH
ARG NEKRS_BRANCH
ARG CARDINAL_REPO
ARG CARDINAL_BRANCH
ARG ENABLE_NEML2

# MPI development wrappers and the linear-algebra/HDF5 libraries referenced
# by the PETSc configure flags below (Debian paths).
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        mpi-default-dev \
        libopenblas-dev \
        libhdf5-openmpi-dev \
        libscalapack-openmpi-dev \
        libtrilinos-ml-dev && \
    apt-get clean && rm -rf /var/lib/apt/lists/*

# Extend the radiation-transport environment variables with the MOOSE stack.
ENV NUKE_DIR=/opt/nuke
ENV MOAB_ROOT=${NUKE_DIR}/moab \
    DAGMC_ROOT=${NUKE_DIR}/dagmc \
    LIBMESH_ROOT=${NUKE_DIR}/libmesh \
    OPENMC_ROOT=${NUKE_DIR}/openmc \
    KDSOURCE_ROOT=${NUKE_DIR}/kdsource \
    ALARA_ROOT=${NUKE_DIR}/alara \
    NJOY2016_ROOT=${NUKE_DIR}/njoy2016 \
    PETSC_ROOT=${NUKE_DIR}/petsc \
    WASP_ROOT=${NUKE_DIR}/wasp \
    CONDUIT_ROOT=${NUKE_DIR}/conduit \
    MFEM_ROOT=${NUKE_DIR}/mfem \
    PYTORCH_ROOT=${NUKE_DIR}/pytorch \
    NEKRS_ROOT=${NUKE_DIR}/nekrs \
    CARDINAL_ROOT=${NUKE_DIR}/cardinal

# Extend the toolchain activation script and regenerate the manifest so the
# spawner sees the fully resolved MOOSE/Cardinal paths on top of the
# radiation-transport ones.
COPY nuke-env.sh /opt/nuke/etc/toolchain-env.sh
ARG TOOLCHAIN_VERSION=dev
RUN nukelab-generate-toolchain-manifest \
    --name cardinal \
    --version "${TOOLCHAIN_VERSION}"

# Install PyTorch C++ (libtorch) without the Python bindings. NEML2 and MOOSE
# link against this tree via LIBTORCH_DIR.
RUN --mount=type=cache,target=/root/.ccache \
    git clone -b ${PYTORCH_BRANCH} --depth 1 --single-branch --recursive https://github.com/pytorch/pytorch.git && \
    cd pytorch && \
    mkdir build && cd build && \
    cmake ../ \
        -DCMAKE_INSTALL_PREFIX=${PYTORCH_ROOT} \
        -DBUILD_PYTHON=OFF \
        -DUSE_BLAS=ON \
        -DBLAS=OpenBLAS \
        -DUSE_LAPACK=ON \
        -DUSE_MPI=ON \
        -DUSE_SYSTEM_NCCL=ON \
        -DUSE_CUDA=OFF && \
    make -j${CI_JOBS} && make install && \
    rm -rf /tmp/pytorch

# Build the MOOSE dependency stack using MOOSE's own scripts so every version
# stays aligned with the pinned MOOSE release. PETSc, libMesh, wasp, Conduit,
# and MFEM land under their own /opt/nuke roots; the libMesh rebuild
# intentionally overwrites the serial one from nuclear-base with an
# MPI-enabled build, which is what MOOSE links against.
#
# NEML2 is not installed separately: MOOSE compiles it from the submodule it
# vendors under modules/solid_mechanics/contrib/neml2 during the app build.
# That submodule is only initialized (and MOOSE only configured with
# --with-libtorch) when ENABLE_NEML2=YES; otherwise MOOSE builds without it.
RUN --mount=type=cache,target=/root/.ccache \
    git clone -b ${MOOSE_BRANCH} --depth 1 https://github.com/idaholab/moose.git && \
    cd moose && \
    if [ "${ENABLE_NEML2}" = "YES" ]; then \
        git submodule update --init --depth 1 modules/solid_mechanics/contrib/neml2 && \
        ./configure --with-libtorch=${PYTORCH_ROOT}; \
    fi && \
    export CC=mpicc CXX=mpicxx FC=mpif90 F90=mpif90 F77=mpif77 && \
    export PETSC_PREFIX=${PETSC_ROOT} && \
    export CONDUIT_DIR=${CONDUIT_ROOT} && \
    export LIBMESH_DIR=${LIBMESH_ROOT} && \
    export LIBTORCH_DIR=${PYTORCH_ROOT} && \
    export MFEM_DIR=${MFEM_ROOT} && \
    export MOOSE_JOBS=${CI_JOBS} && \
    # PETSc against the system OpenMPI/OpenBLAS/HDF5/ScaLAPACK/Trilinos-ML
    PETSC_PREFIX=${PETSC_ROOT} ./scripts/update_and_rebuild_petsc.sh \
        --with-hdf5-include=/usr/include/hdf5/openmpi \
        --with-hdf5-lib=/usr/lib/x86_64-linux-gnu/libhdf5_openmpi.so \
        --download-hdf5=0 \
        --with-openblas=1 \
        --with-openblas-include=/usr/include/x86_64-linux-gnu/openblas-serial \
        --with-openblas-lib=/usr/lib/x86_64-linux-gnu/openblas-serial/libopenblas.so \
        --with-ml=1 \
        --with-ml-include=/usr/include/trilinos \
        --with-ml-lib=/usr/lib/x86_64-linux-gnu/libtrilinos_ml.so \
        --with-scalapack=1 \
        --with-scalapack-lib=/usr/lib/x86_64-linux-gnu/libscalapack-openmpi.so \
        --download-scalapack=0 \
        --download-fblaslapack=0 && \
    export PETSC_DIR=${PETSC_ROOT} && \
    # libMesh (MPI build, overwrites the serial nuclear-base one)
    ./scripts/update_and_rebuild_libmesh.sh && \
    # Wasp
    ./scripts/update_and_rebuild_wasp.sh \
        -D CMAKE_INSTALL_PREFIX=${WASP_ROOT} && \
    # Conduit
    ./scripts/update_and_rebuild_conduit.sh && \
    # MFEM against the system HDF5
    ./scripts/update_and_rebuild_mfem.sh \
        -D CMAKE_INSTALL_PREFIX=${MFEM_ROOT} \
        -D HDF5_INCLUDE_DIRS=/usr/include/hdf5/openmpi \
        -D __HDF5_LIBRARY=/usr/lib/x86_64-linux-gnu/libhdf5_openmpi.so \
        -D __HDF5_HL_LIBRARY=/usr/lib/x86_64-linux-gnu/libhdf5_openmpi_hl.so

# Install nekRS
RUN --mount=type=cache,target=/root/.ccache \
    git clone -b ${NEKRS_BRANCH} https://github.com/Nek5000/nekRS.git && \
    cd nekRS && \
    mkdir build && cd build && \
    cmake ../ \
        -DCMAKE_INSTALL_PREFIX=${NEKRS_ROOT} \
        -DCMAKE_C_COMPILER=mpicc \
        -DCMAKE_CXX_COMPILER=mpicxx \
        -DCMAKE_Fortran_COMPILER=mpif90 \
        -DCMAKE_BUILD_TYPE=Release \
        -DNEK5000_PPLIST="PARRSB DPROCMAP" \
        -DLIBP_DEFINES="-DUSE_NULL_PROJECTION=1" \
        -DUSE_OCCA_MEM_BYTE_ALIGN="64" \
        -DOCCA_CXX="mpicc" \
        -DOCCA_CXXFLAGS="-O2 -ftree-vectorize -funroll-loops -march=native -mtune=native" && \
    make -j${CI_JOBS} && make install && \
    rm -rf /tmp/nekRS

# Install Cardinal. The app build compiles the MOOSE framework and modules it
# consumes; the MOOSE source tree itself is not kept in the final image.
RUN --mount=type=cache,target=/root/.ccache \
    git clone -b ${CARDINAL_BRANCH} ${CARDINAL_REPO} && \
    cd cardinal && \
    export CC=mpicc && \
    export CXX=mpicxx && \
    export FC=mpif90 && \
    export F90=mpif90 && \
    export F77=mpif77 && \
    export PREFIX=${CARDINAL_ROOT} && \
    export MOOSE_SKIP_DOCS=ON && \
    export MOOSE_DIR=/tmp/moose && \
    export HDF5_INCLUDE_DIR=/usr/include/hdf5/openmpi && \
    export HDF5_LIBDIR=/usr/lib/x86_64-linux-gnu && \
    export HDF5_LIBS="/usr/lib/x86_64-linux-gnu/libhdf5_openmpi.so /usr/lib/x86_64-linux-gnu/libhdf5_openmpi_hl.so" && \
    export OPENMC_DIR=${OPENMC_ROOT} && \
    export BUILD_OPENMC=NO && \
    export NEKRS_DIR=${NEKRS_ROOT} && \
    export BUILD_NEKRS=NO && \
    export ENABLE_NEK=YES && \
    export WASP_DIR=${WASP_ROOT} && \
    export LIBMESH_DIR=${LIBMESH_ROOT} && \
    export PETSC_DIR=${PETSC_ROOT} && \
    export MFEM_ENABLED=1 && \
    export MFEM_DIR=${MFEM_ROOT} && \
    export METHOD=opt && \
    make -j${CI_JOBS} && \
    make -j${CI_JOBS} install && \
    cd /tmp && rm -rf cardinal moose
