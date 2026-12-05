#!/usr/bin/env bash
# Everyday command-line tools, by name (same names on apt and Homebrew):
#   scripts/common.sh vim jq      # default: all of them
source "$(dirname -- "${BASH_SOURCE[0]}")/lib.sh"

readonly ALL=(vim tmux tree jq)

pkgs=("$@")
((${#pkgs[@]})) || pkgs=("${ALL[@]}")
install_packages "${pkgs[@]}" || unchanged "${pkgs[*]} already installed, skipping"
