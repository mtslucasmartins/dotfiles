#!/usr/bin/env bash
# .NET SDK from Microsoft's dotnet-install.sh into ~/.dotnet (no sudo; on PATH
# via ~/.zshrc). Pinned: bump DOTNET_CHANNEL on purpose. Other SDKs can sit
# next to it (re-run with DOTNET_CHANNEL=11.0); projects pick theirs with
# global.json. Not asdf: its dotnet plugins are archived or unmaintained.
source "$(dirname -- "${BASH_SOURCE[0]}")/lib.sh"

readonly DOTNET_CHANNEL="${DOTNET_CHANNEL:-10.0}"
readonly DOTNET_DIR="${DOTNET_ROOT:-$HOME/.dotnet}"

# True when the dotnet in DIR has an SDK from our channel.
function has_sdk {
	[[ -x $1/dotnet ]] && "$1/dotnet" --list-sdks 2>/dev/null | grep "^${DOTNET_CHANNEL//./\\.}\." >/dev/null
}

# Linux: .NET needs ICU, and the package name carries its version (libicu74 on
# Ubuntu 24.04, newer on 26.04), so take the newest one apt offers.
function ensure_icu {
	is_linux || return 0
	# grep without -q: -q exits at the first match, ldconfig then dies of
	# SIGPIPE, and pipefail turns a found library into "missing".
	ldconfig -p 2>/dev/null | grep 'libicuuc\.so' >/dev/null && return 0
	has apt-get || fail "ICU library missing and no apt-get to install it"

	local pkg
	pkg="$(apt-cache pkgnames libicu 2>/dev/null | grep -E '^libicu[0-9]+$' | sort -V | tail -n 1)"
	if [[ -z $pkg ]]; then
		sudo apt-get update -qq
		pkg="$(apt-cache pkgnames libicu | grep -E '^libicu[0-9]+$' | sort -V | tail -n 1)"
	fi
	[[ -n $pkg ]] || fail "no libicuNN package found in apt"
	log "installing $pkg (ICU, needed by .NET)"
	apt_install "$pkg"
	changed=1
}

changed=0
ensure_icu

if has_sdk "$DOTNET_DIR"; then
	((changed)) || unchanged ".NET $DOTNET_CHANNEL SDK already installed in $DOTNET_DIR, skipping"
	exit 0
fi

log "installing .NET $DOTNET_CHANNEL SDK into $DOTNET_DIR"
tmp="$(mktemp -d)"
curl -fsSL --retry 3 -o "$tmp/dotnet-install.sh" https://dot.net/v1/dotnet-install.sh
bash "$tmp/dotnet-install.sh" --channel "$DOTNET_CHANNEL" --install-dir "$DOTNET_DIR" --no-path
rm -rf "$tmp"
has_sdk "$DOTNET_DIR" || fail "installer ran, but no $DOTNET_CHANNEL SDK in $DOTNET_DIR"
"$DOTNET_DIR/dotnet" --list-sdks
