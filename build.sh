#! /bin/bash

set -euo pipefail
IFS=$'\n\t'

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
VERSION_FILE="$SCRIPT_DIR/zimbra.ver"
CONFIG_FILE="$SCRIPT_DIR/config.build"

if [[ $EUID -ne 0 ]]; then
   echo "This script must be run as root" 1>&2
   exit 1
fi

usage() {
    cat <<EOF
Usage: $0 [--skip-build]

Options:
  --skip-build   solo instala dependencias y actualiza config.build, no ejecuta --build-zimbra
  --help         muestra esta ayuda
EOF
}

SKIP_BUILD=false
while [[ $# -gt 0 ]]; do
    case "$1" in
        --skip-build) SKIP_BUILD=true; shift ;;
        --help) usage; exit 0 ;;
        *) echo "Parámetro desconocido: $1"; usage; exit 1 ;;
    esac
done

if [[ ! -f "$VERSION_FILE" ]]; then
    echo "ERROR: no se encontró $VERSION_FILE" >&2
    exit 1
fi

if [[ ! -f "$CONFIG_FILE" ]]; then
    echo "ERROR: no se encontró $CONFIG_FILE" >&2
    exit 1
fi

source "$VERSION_FILE"
if [[ -z "${ZIMBRA_VER:-}" ]]; then
    echo "ERROR: ZIMBRA_VER no está definido en $VERSION_FILE" >&2
    exit 1
fi

BUILD_RELEASE=${BUILD_RELEASE:-DAFFODIL}
BUILD_NO=${BUILD_NO:-0001}

# update system
apt-get update

# install git + herramientas base
DEBIAN_FRONTEND=noninteractive apt-get install -y git lsb-release sudo tzdata curl

# create/enter workspace next to this script
mkdir -p "$SCRIPT_DIR/build-zimbra"
cd "$SCRIPT_DIR/build-zimbra"

# clone repository
if [ ! -d zimbra-build-scripts ]; then
    git clone https://github.com/ianw1974/zimbra-build-scripts
else
    echo "zimbra-build-scripts ya existe, actualizando..."
    cd zimbra-build-scripts
    git fetch --all --prune
    git reset --hard origin/main
    cd ..
fi

# prepare config.build
cp "$CONFIG_FILE" zimbra-build-scripts/config.build

# update vars in config.build
sed -i -E "s/^(BUILD_NO[[:space:]]*=).*/\1 $BUILD_NO/" zimbra-build-scripts/config.build
sed -i -E "s/^(BUILD_RELEASE[[:space:]]*=).*/\1 $BUILD_RELEASE/" zimbra-build-scripts/config.build
sed -i -E "s/^(BUILD_RELEASE_NO[[:space:]]*=).*/\1 $ZIMBRA_VER/" zimbra-build-scripts/config.build

# preserve defaults for other fields if no archivo principal
sed -i -E "s/^(BUILD_RELEASE_CANDIDATE[[:space:]]*=).*/\1 GA/" zimbra-build-scripts/config.build || true
sed -i -E "s/^(BUILD_TYPE[[:space:]]*=).*/\1 FOSS/" zimbra-build-scripts/config.build || true

cat <<EOF
Configuración aplicado:
  BUILD_NO=$BUILD_NO
  BUILD_RELEASE=$BUILD_RELEASE
  BUILD_RELEASE_NO=$ZIMBRA_VER
EOF

# install deps and build
zimbra-build-scripts/zimbra-build-helper.sh --install-deps
if [ "$SKIP_BUILD" = false ]; then
    zimbra-build-scripts/zimbra-build-helper.sh --build-zimbra
else
    echo "skip-build habilitado: no se ejecuta --build-zimbra"
fi
