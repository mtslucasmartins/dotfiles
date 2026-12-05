#!/usr/bin/env bash
# Docker + Compose.
#   Linux: Docker Engine, buildx and the Compose plugin from Docker's apt repo
#          (https://docs.docker.com/engine/install/ubuntu/); adds you to the
#          docker group so docker runs without sudo (after you log back in).
#   macOS: Colima (the VM that runs the engine), the docker CLI and Compose
#          from Homebrew. Start the engine with `colima start`.
source "$(dirname -- "${BASH_SOURCE[0]}")/lib.sh"

changed=0

function has_compose { has docker && docker compose version >/dev/null 2>&1; }

if is_macos; then
	missing=()
	for pkg in colima docker docker-compose; do
		brew list --versions "$pkg" >/dev/null 2>&1 || missing+=("$pkg")
	done
	if ((${#missing[@]})); then
		log "installing: ${missing[*]}"
		brew_install "${missing[@]}"
		changed=1
	fi
	# Homebrew's compose is a standalone binary; link it where the docker CLI
	# looks for plugins so `docker compose` works (brew's own caveat).
	plugin="$HOME/.docker/cli-plugins/docker-compose"
	target="$(brew --prefix)/opt/docker-compose/bin/docker-compose"
	if [[ $(readlink "$plugin" 2>/dev/null) != "$target" ]]; then
		mkdir -p "${plugin%/*}"
		ln -sfn "$target" "$plugin"
		changed=1
	fi
else
	if ! has_compose; then
		. /etc/os-release
		case "$ID" in
			ubuntu|debian) ;;
			*) fail "unsupported distro: $ID (Docker's apt repo covers ubuntu and debian)" ;;
		esac
		codename="${UBUNTU_CODENAME:-$VERSION_CODENAME}"
		log "installing Docker Engine + Compose ($ID $codename)"
		add_apt_repo docker "https://download.docker.com/linux/$ID/gpg" \
			"deb [arch=$(dpkg --print-architecture) signed-by=KEYRING] https://download.docker.com/linux/$ID $codename stable"
		apt_install docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
		changed=1
	fi
	# Without this every docker command needs sudo.
	if ! id -nG "$USER" | tr ' ' '\n' | grep -x docker >/dev/null; then
		sudo usermod -aG docker "$USER"
		log "added $USER to the docker group (log out and back in to use docker without sudo)"
		changed=1
	fi
fi

has_compose || fail "docker or docker compose is not working after the install"
((changed)) || unchanged "docker and compose already installed ($(docker compose version --short)), skipping"
