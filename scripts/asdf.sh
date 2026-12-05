#!/usr/bin/env bash
# asdf (version manager) plus the languages named as arguments, at the
# versions pinned in asdf/.tool-versions (linked to ~/.tool-versions):
#   scripts/asdf.sh python nodejs      # default: every language in the file
# To add a language: add its plugin below and a line to asdf/.tool-versions.
source "$(dirname -- "${BASH_SOURCE[0]}")/lib.sh"

readonly ASDF_VERSION="${ASDF_VERSION:-v0.20.2}"
readonly TOOL_VERSIONS="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)/asdf/.tool-versions"
readonly LOG_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/dotfiles"
export ASDF_DATA_DIR="${ASDF_DATA_DIR:-$HOME/.asdf}"
export PATH="$ASDF_DATA_DIR/shims:$PATH"

# "name url" — URLs match what `asdf plugin list --urls` shows on the main machine.
readonly PLUGINS=(
	"java https://github.com/halcyon/asdf-java.git"
	"maven https://github.com/halcyon/asdf-maven.git"
	"nodejs https://github.com/asdf-vm/asdf-nodejs.git"
	"python https://github.com/danhper/asdf-python.git"
	"rust https://github.com/asdf-community/asdf-rust.git"
	"uv https://github.com/asdf-community/asdf-uv.git"
)

function plugin_url {
	local entry
	for entry in "${PLUGINS[@]}"; do
		[[ ${entry%% *} == "$1" ]] && { echo "${entry#* }"; return 0; }
	done
	return 1
}

# Python builds from source and needs these headers and libraries.
function python_build_deps {
	if is_macos; then
		install_packages openssl readline sqlite3 xz zlib tcl-tk || true
	else
		install_packages build-essential libssl-dev zlib1g-dev libbz2-dev libreadline-dev \
			libsqlite3-dev libncurses-dev xz-utils tk-dev libxml2-dev libffi-dev liblzma-dev || true
	fi
}

changed=0
failed=()
mkdir -p "$LOG_DIR"

if has asdf; then
	log "asdf already installed ($(asdf --version))"
else
	case "$(uname -m)" in
		x86_64|amd64) arch=amd64 ;;
		aarch64|arm64) arch=arm64 ;;
		*) fail "unsupported architecture: $(uname -m)" ;;
	esac
	os="$(uname -s | tr '[:upper:]' '[:lower:]')"
	log "installing asdf $ASDF_VERSION ($os-$arch)"
	mkdir -p "$HOME/.local/bin"
	curl -fsSL --retry 3 \
		"https://github.com/asdf-vm/asdf/releases/download/$ASDF_VERSION/asdf-$ASDF_VERSION-$os-$arch.tar.gz" \
		| tar -xz -C "$HOME/.local/bin" asdf
	changed=1
fi

# zsh completions (~/.zshrc puts this folder on fpath).
mkdir -p "$ASDF_DATA_DIR/completions"
asdf completion zsh > "$ASDF_DATA_DIR/completions/_asdf"

langs=("$@")
((${#langs[@]})) || langs=($(awk '$1 !~ /^#/ && NF { print $1 }' "$TOOL_VERSIONS"))
installed_plugins="$(asdf plugin list 2>/dev/null || true)"

# One language failing must not stop the others; each is tried on its own.
for name in "${langs[@]}"; do
	version="$(awk -v n="$name" '$1 == n { print $2 }' "$TOOL_VERSIONS")"
	if [[ -z $version ]]; then
		failed+=("$name (no version in asdf/.tool-versions)")
		continue
	fi
	if ! grep -x "$name" <<< "$installed_plugins" >/dev/null; then
		if ! url="$(plugin_url "$name")"; then
			failed+=("$name (no plugin listed in asdf.sh)")
			continue
		fi
		log "adding plugin $name"
		if ! asdf plugin add "$name" "$url"; then
			failed+=("$name (couldn't add the plugin from $url)")
			continue
		fi
		changed=1
	fi
	if asdf where "$name" "$version" >/dev/null 2>&1; then
		log "$name $version already installed"
		continue
	fi

	[[ $name == python ]] && python_build_deps
	logfile="$LOG_DIR/asdf-$name.log"
	log "installing $name $version (log: $logfile)"
	if asdf install "$name" "$version" 2>&1 | tee "$logfile"; then
		changed=1
	else
		failed+=("$name $version (see $logfile)")
	fi
done
asdf reshim

((${#failed[@]} == 0)) || fail "failed: ${failed[*]}"
((changed)) || unchanged "${langs[*]} already installed, skipping"
