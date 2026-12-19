# Copyright (c) NukeLab Development Team.
# Distributed under the terms of the BSD-2-Clause license.

ARG REGISTRY=ghcr.io/nukehub-dev
ARG BASE_TAG=latest
ARG BASE_IMAGE=${REGISTRY}/radiation-transport:${BASE_TAG}
ARG OPENFOAM_VERSION=v2606
ARG OPENFOAM_SHA256=2a1310e3ed192cc4c521e1d22dcc176f57bec61160c878dc4348f21d6672294d
ARG FFN_REF=e8808664bf226a9f18c7ac3d437d5a3be13af9cb
ARG OPENMPI_VERSION=5
ARG SCOTCH_VERSION=7
ARG CI_JOBS=4

FROM $BASE_IMAGE AS ffn-source

ARG FFN_REF

RUN git init /tmp/foamForNuclear && \
    git -C /tmp/foamForNuclear remote add origin https://gitlab.com/foamForNuclear/foamForNuclear.git && \
    git -C /tmp/foamForNuclear fetch --depth 1 origin "${FFN_REF}" && \
    git -C /tmp/foamForNuclear checkout --detach FETCH_HEAD && \
    git -C /tmp/foamForNuclear submodule update --init --recursive

FROM $BASE_IMAGE AS python-toolchain

ARG OPENMPI_VERSION
ARG SCOTCH_VERSION

# Keep Python's VTK bindings and MPI libraries in the mounted prefix.
RUN --mount=type=cache,target=/var/cache/conda,sharing=locked \
    CONDA_OVERRIDE_CUDA="" CONDA_PKGS_DIRS=/var/cache/conda \
    conda install --yes --copy -p /opt/nuke \
        "openmpi=${OPENMPI_VERSION}" fftw "scotch=${SCOTCH_VERSION}.*=int32_*" pyvista

RUN --mount=type=bind,from=ffn-source,source=/tmp/foamForNuclear/pythonapi,target=/tmp/ffn-python,rw \
    --mount=type=cache,target=/root/.cache/pip \
    /opt/nuke/bin/python -m pip install /tmp/ffn-python

FROM python-toolchain AS build

ARG OPENFOAM_VERSION
ARG OPENFOAM_SHA256
ARG CI_JOBS

RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt/lists,sharing=locked \
    apt-get update && \
    apt-get install -y --no-install-recommends bison ccache flex libfl-dev

RUN --mount=type=cache,target=/var/cache/openfoam,sharing=locked <<'BUILD'
#!/bin/bash
set -euo pipefail
archive="/var/cache/openfoam/OpenFOAM-${OPENFOAM_VERSION}.tgz"
if ! printf '%s  %s\n' "$OPENFOAM_SHA256" "$archive" | sha256sum --check --status; then
    wget -O "${archive}.tmp" "https://dl.openfoam.com/source/${OPENFOAM_VERSION}/OpenFOAM-${OPENFOAM_VERSION}.tgz"
    printf '%s  %s\n' "$OPENFOAM_SHA256" "${archive}.tmp" | sha256sum --check
    mv "${archive}.tmp" "$archive"
fi
mkdir -p /opt/nuke/openfoam
tar -xzf "$archive" --strip-components=1 -C /opt/nuke/openfoam
printf '%s\n' 'SCOTCH_VERSION=scotch-system' 'export SCOTCH_ARCH_PATH="${WM_PROJECT_DIR%/*}"' \
    > /opt/nuke/openfoam/etc/config.sh/scotch
BUILD

COPY openfoam-prefs.sh /opt/nuke/openfoam/etc/prefs.sh

RUN --mount=type=cache,target=/root/.ccache \
    --mount=type=bind,from=ffn-source,source=/tmp/foamForNuclear,target=/tmp/foamForNuclear,rw <<'BUILD'
#!/bin/bash
set -eo pipefail
export CCACHE_DIR=/root/.ccache
export PATH="/usr/lib/ccache:${PATH}"
export LD_LIBRARY_PATH="/opt/nuke/lib:${LD_LIBRARY_PATH}"
source /opt/nuke/openfoam/etc/bashrc || exit 1
test "$WM_PROJECT_VERSION" = "$OPENFOAM_VERSION"
test "${MPI_ARCH_PATH}" = /opt/nuke

(cd "$WM_PROJECT_DIR" && ./Allwmake -j"$CI_JOBS")
test -s "$FOAM_LIBBIN/libscotchDecomp.so"
TERM=xterm /tmp/foamForNuclear/Allwmake -j "$CI_JOBS" --apps all

# Keep the paths computed by OpenFOAM's build configuration for activation
# in the workspace, where the manifest generator starts with an empty PATH.
for variable in WM_PROJECT WM_PROJECT_DIR WM_PROJECT_VERSION WM_OPTIONS WM_MPLIB \
        FOAM_API FOAM_ETC FOAM_MPI FOAM_APPBIN FOAM_LIBBIN FOAM_USER_APPBIN FOAM_USER_LIBBIN FOAM_TUTORIALS; do
    printf 'export %s=%q\n' "$variable" "${!variable}"
done > /opt/nuke/etc/openfoam-paths.sh
BUILD

FROM python-toolchain

COPY --from=build /opt/nuke/openfoam /opt/nuke/openfoam
COPY --from=build /opt/nuke/etc/openfoam-paths.sh /opt/nuke/etc/openfoam-paths.sh
RUN cp /opt/nuke/etc/toolchain-env.sh /opt/nuke/etc/radiation-transport-env.sh
COPY nuke-env.sh /opt/nuke/etc/toolchain-env.sh

# Run against the final stage so build-only system libraries cannot mask an
# unresolved runtime dependency.
RUN bash -ec 'source /opt/nuke/etc/toolchain-env.sh; \
    for tool in blockMesh decomposePar GeN-Foam offbeat; do "$tool" -help >/dev/null; done; \
    openmc --version; \
    /opt/nuke/bin/python -c "import foamForNuclear, foamlib, openmc, pyvista"'

ARG TOOLCHAIN_VERSION=dev
RUN nukelab-generate-toolchain-manifest \
    --name openfoam \
    --version "${TOOLCHAIN_VERSION}"
