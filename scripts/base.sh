#!/usr/bin/env bash
# Prerequisites the other steps rely on. Always runs, whatever was selected.
#   macOS: Homebrew (installing it also brings git and curl).
#   Linux: curl, CA certificates, git and unzip from apt.
source "$(dirname -- "${BASH_SOURCE[0]}")/lib.sh"

if is_macos; then
	has brew && unchanged "Homebrew already installed, skipping"
	log "installing Homebrew"
	# Non-interactive needs sudo already cached: ./install asks for it upfront.
	NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" \
		|| fail "Homebrew install failed (it needs an admin account and sudo)"
	eval "$(/opt/homebrew/bin/brew shellenv 2>/dev/null || /usr/local/bin/brew shellenv)"
	has brew || fail "Homebrew installed, but brew is not on PATH"
elif is_linux && has apt-get; then
	install_packages curl ca-certificates git unzip || unchanged "base packages present, skipping"
else
	fail "unsupported system: $(uname -s) (need apt or macOS)"
fi
