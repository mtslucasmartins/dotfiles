#!/usr/bin/env bash
# Zed editor, from Zed's installer: /Applications on macOS, ~/.local/zed.app on
# Linux; the `zed` CLI is linked into ~/.local/bin either way.
source "$(dirname -- "${BASH_SOURCE[0]}")/lib.sh"
skip_if_installed zed

curl -fsSL https://zed.dev/install.sh | sh
has zed || fail "installer ran, but zed is not on PATH"
