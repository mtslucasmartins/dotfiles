#!/usr/bin/env bash
# Base system packages. Everything else builds on these.
source "$(dirname -- "${BASH_SOURCE[0]}")/lib.sh"

readonly APT_PACKAGES=(
	zsh git curl ca-certificates unzip fontconfig vim tmux tree jq
	# asdf python builds from source and needs these:
	build-essential libssl-dev zlib1g-dev libbz2-dev libreadline-dev libsqlite3-dev
	libncurses-dev xz-utils tk-dev libxml2-dev libffi-dev liblzma-dev
)
readonly BREW_PACKAGES=(zsh git curl vim tmux tree jq openssl readline sqlite3 xz zlib tcl-tk)

if is_linux && has apt-get; then
	missing=()
	for pkg in "${APT_PACKAGES[@]}"; do
		dpkg-query -W -f='${Status}' "$pkg" 2>/dev/null | grep -q 'install ok installed' || missing+=("$pkg")
	done
	if ((${#missing[@]} == 0)); then
		unchanged "all packages present, skipping"
	fi
	log "installing: ${missing[*]}"
	sudo apt-get update -qq
	sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends "${missing[@]}" >/dev/null
elif is_macos; then
	if ! has brew; then
		log "installing Homebrew"
		# Non-interactive needs sudo already cached: ./install asks for it upfront.
		NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" \
			|| fail "Homebrew install failed (it needs an admin account and sudo)"
		eval "$(/opt/homebrew/bin/brew shellenv 2>/dev/null || /usr/local/bin/brew shellenv)"
	fi
	missing=()
	for pkg in "${BREW_PACKAGES[@]}"; do
		brew list --versions "$pkg" >/dev/null 2>&1 || missing+=("$pkg")
	done
	((${#missing[@]})) || unchanged "all packages present, skipping"
	log "installing: ${missing[*]}"
	brew_install "${missing[@]}"
else
	fail "unsupported system: $(uname -s) (need apt or macOS)"
fi
