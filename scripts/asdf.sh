#!/usr/bin/env bash
# asdf (version manager) plus every tool in ~/.tool-versions (asdf/.tool-versions).
# To add a language: add its plugin below and a line to asdf/.tool-versions.
source "$(dirname -- "${BASH_SOURCE[0]}")/lib.sh"

readonly ASDF_VERSION="${ASDF_VERSION:-v0.20.2}"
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

changed_binary=0
if has asdf; then
	log "asdf already installed ($(asdf --version)), skipping binary"
else
	changed_binary=1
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
fi

# zsh completions (~/.zshrc puts this folder on fpath).
mkdir -p "$ASDF_DATA_DIR/completions"
asdf completion zsh > "$ASDF_DATA_DIR/completions/_asdf"

# One language failing (python builds from source and breaks the most) must
# not stop the others: each is tried and reported on its own line.
changed=$changed_binary
failed=()
readonly LOG_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/dotfiles"
mkdir -p "$LOG_DIR"

installed_plugins="$(asdf plugin list 2>/dev/null || true)"
for entry in "${PLUGINS[@]}"; do
	name="${entry%% *}"
	url="${entry#* }"
	if grep -qx "$name" <<< "$installed_plugins"; then
		log "plugin $name already added"
	elif log "adding plugin $name" && asdf plugin add "$name" "$url"; then
		changed=1
	else
		failed+=("$name plugin")
		report failed "asdf: $name" "couldn't add the plugin from $url"
	fi
done

# Every version in ~/.tool-versions; already-installed ones are skipped.
cd "$HOME"
while read -r name version _; do
	[[ -n $name && $name != \#* ]] || continue
	label="asdf: $name $version"
	if asdf where "$name" "$version" >/dev/null 2>&1; then
		log "$name $version already installed"
		report unchanged "$label"
		continue
	fi
	logfile="$LOG_DIR/asdf-$name.log"
	log "installing $name $version (log: $logfile)"
	if asdf install "$name" "$version" 2>&1 | tee "$logfile"; then
		changed=1
		report success "$label"
	else
		failed+=("$name $version")
		report failed "$label" "see $logfile"
	fi
done < "$HOME/.tool-versions"
asdf reshim

((${#failed[@]} == 0)) || fail "failed: ${failed[*]} (details in $LOG_DIR)"
((changed)) || unchanged "all plugins and versions present"
