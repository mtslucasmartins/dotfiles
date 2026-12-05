#!/usr/bin/env bash
# Flatpak with the Flathub remote (system-wide). Linux only.
source "$(dirname -- "${BASH_SOURCE[0]}")/lib.sh"

is_linux || unchanged "Flatpak is Linux-only, skipping"
changed=0

if ! has flatpak; then
	has apt-get || fail "no apt-get to install flatpak with"
	log "installing flatpak"
	sudo apt-get update -qq
	apt_install flatpak
	changed=1
fi

# grep without -q, so flatpak isn't cut off mid-output (pipefail would fail it).
if ! flatpak remotes --system --columns=name | grep -x flathub >/dev/null; then
	log "adding the Flathub remote"
	sudo flatpak remote-add --system --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
	changed=1
fi

((changed)) || unchanged "flatpak and Flathub already set up, skipping"
