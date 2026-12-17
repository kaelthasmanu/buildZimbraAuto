#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

if [[ ! -f "$SCRIPT_DIR/zimbra.ver" ]]; then
    echo "ERROR: no se encontró $SCRIPT_DIR/zimbra.ver" >&2
    exit 1
fi

# zimbra.ver is the single source of truth for the image tag.
source "$SCRIPT_DIR/zimbra.ver"
if [[ -z "${ZIMBRA_VER:-}" ]]; then
    echo "ERROR: ZIMBRA_VER no está definido en zimbra.ver" >&2
    exit 1
fi

cd "$SCRIPT_DIR"
export ZIMBRA_VER
exec docker compose "$@"
