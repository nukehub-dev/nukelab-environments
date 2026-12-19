# SPDX-FileCopyrightText: 2023-2026 NukeHub Developers
# SPDX-License-Identifier: BSD-2-Clause
# shellcheck shell=bash

# Activate the Cardinal multiphysics toolchain environment (extends
# radiation-transport, which extends nuclear-base).
NUKE_DIR="${NUKE_DIR:-/opt/nuke}"

PATH="${NUKE_DIR}/bin:${NUKE_DIR}/moab/bin:${NUKE_DIR}/dagmc/bin:${NUKE_DIR}/libmesh/bin:${NUKE_DIR}/openmc/bin:${NUKE_DIR}/kdsource/bin:${NUKE_DIR}/alara/bin:${NUKE_DIR}/njoy2016/bin:${NUKE_DIR}/petsc/bin:${NUKE_DIR}/wasp/bin:${NUKE_DIR}/conduit/bin:${NUKE_DIR}/mfem/bin:${NUKE_DIR}/nekrs/bin:${NUKE_DIR}/cardinal/bin${PATH:+:${PATH}}"
LD_LIBRARY_PATH="${NUKE_DIR}/moab/lib:${NUKE_DIR}/dagmc/lib:${NUKE_DIR}/libmesh/lib:${NUKE_DIR}/openmc/lib:${NUKE_DIR}/kdsource/lib:${NUKE_DIR}/petsc/lib:${NUKE_DIR}/wasp/lib:${NUKE_DIR}/conduit/lib:${NUKE_DIR}/mfem/lib:${NUKE_DIR}/pytorch/lib:${NUKE_DIR}/nekrs/lib:${NUKE_DIR}/cardinal/lib${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}"
OPENMC_DATA_DIR="${NUKE_DIR}/data/openmc"
OPENMC_CROSS_SECTIONS="${OPENMC_DATA_DIR}/lib80x_hdf5/cross_sections.xml"
OPENMC_CHAIN_FILE="${OPENMC_DATA_DIR}/chain/chain_endfb80_thermal.xml"
PETSC_DIR="${NUKE_DIR}/petsc"
WASP_DIR="${NUKE_DIR}/wasp"
CONDUIT_DIR="${NUKE_DIR}/conduit"
MFEM_DIR="${NUKE_DIR}/mfem"
LIBTORCH_DIR="${NUKE_DIR}/pytorch"
NEKRS_HOME="${NUKE_DIR}/nekrs"

export PATH LD_LIBRARY_PATH \
	OPENMC_DATA_DIR OPENMC_CROSS_SECTIONS OPENMC_CHAIN_FILE \
	PETSC_DIR WASP_DIR CONDUIT_DIR MFEM_DIR LIBTORCH_DIR NEKRS_HOME

# Activate the conda env in login/interactive shells.
if [ -d "${NUKE_DIR}/bin" ]; then
	conda activate "${NUKE_DIR}" >/dev/null 2>&1 || true
fi
