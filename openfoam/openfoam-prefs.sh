# SPDX-FileCopyrightText: 2023-2026 NukeHub Developers
# SPDX-License-Identifier: BSD-2-Clause
# shellcheck shell=bash

# Install foamForNuclear applications into the mounted OpenFOAM tree.
export WM_PROJECT_USER_DIR="${WM_PROJECT_DIR}/ffn"
export FFTW_ARCH_PATH="${WM_PROJECT_DIR%/*}"
export PATH="${WM_PROJECT_DIR%/*}/bin${PATH:+:${PATH}}"
