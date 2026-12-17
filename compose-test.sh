#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ENV_FILE="$SCRIPT_DIR/.env"

if [[ ! -f "$ENV_FILE" ]]; then
    echo "ERROR: no se encontró $ENV_FILE" >&2
    echo "Copia .env.test.example a .env para crear el entorno de prueba." >&2
    exit 1
fi

set -a
source "$ENV_FILE"
set +a

if [[ "${ZIMBRA_HOSTNAME:-}" != "mail.zimbra.test" ||
      "${ZIMBRA_DOMAIN:-}" != "zimbra.test" ]]; then
    echo "ERROR: este compose solo acepta ZIMBRA_HOSTNAME=mail.zimbra.test" >&2
    echo "       y ZIMBRA_DOMAIN=zimbra.test" >&2
    exit 1
fi

source "$SCRIPT_DIR/zimbra.ver"
if [[ -z "${ZIMBRA_VER:-}" ]]; then
    echo "ERROR: ZIMBRA_VER no está definido en zimbra.ver" >&2
    exit 1
fi

cd "$SCRIPT_DIR"
export ZIMBRA_VER
exec docker compose \
    --project-name buildzimbraauto-test \
    --file compose.yaml \
    --file compose.test.yaml \
    "$@"
