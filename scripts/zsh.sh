#!/usr/bin/env bash
# zsh itself (macOS already ships it at /bin/zsh).
source "$(dirname -- "${BASH_SOURCE[0]}")/lib.sh"
skip_if_installed zsh

install_packages zsh
has zsh || fail "installed, but zsh is not on PATH"
