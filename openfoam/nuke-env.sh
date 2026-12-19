# SPDX-FileCopyrightText: 2023-2026 NukeHub Developers
# SPDX-License-Identifier: BSD-2-Clause
# shellcheck shell=bash

NUKE_DIR="${NUKE_DIR:-/opt/nuke}"

# shellcheck source=/dev/null
source "${NUKE_DIR}/etc/radiation-transport-env.sh" || return
# shellcheck source=/dev/null
source "${NUKE_DIR}/etc/openfoam-paths.sh" || return

export PATH="${FOAM_USER_APPBIN}:${FOAM_APPBIN}:${WM_PROJECT_DIR}/bin${PATH:+:${PATH}}"
export LD_LIBRARY_PATH="${FOAM_USER_LIBBIN}:${FOAM_LIBBIN}/${FOAM_MPI}:${FOAM_LIBBIN}:${NUKE_DIR}/lib:${FOAM_LIBBIN}/dummy${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}"
