#!/usr/bin/env bash
#
# install-nikki.sh -- integrate luci-app-nikki-concord into an OpenONU/OpenWrt
# build tree as a rootfs overlay.
#
# nikki-concord (https://github.com/user-7392/nikki-concord) is a packaging
# project that ships ready-made LuCI packages bundling the Rust Concord core
# and the Zashboard dashboard. It publishes prebuilt ipk/apk assets on its
# GitHub Releases; this script downloads the pinned aarch64_cortex-a53 ipk,
# verifies its SHA256, and merges the payload into the build tree's files/
# overlay so the firmware image contains everything out of the box.
#
# Usage: ./install-nikki.sh /path/to/openonu-tree
#
# Environment overrides:
#   NIKKI_VERSION     release tag   (default: v0.1.0-r52)
#   NIKKI_IPK_SHA256  expected sha256 of the ipk asset
#
set -euo pipefail

NIKKI_VERSION="${NIKKI_VERSION:-v0.1.0-r52}"
NIKKI_IPK_NAME="luci-app-nikki-concord-0.1.0-r52_aarch64_cortex-a53.ipk"
NIKKI_IPK_SHA256="${NIKKI_IPK_SHA256:-3feca92408c093bd77242f0d6e92a30c27649065d139b70f4ca15436aa7876ed}"

OPENONU_ROOT="${1:-.}"

# Resolve to an absolute path BEFORE any cd: the script changes CWD later
# (mktemp extraction dir), so relative paths would silently break.
OPENONU_ROOT="$(readlink -f "${OPENONU_ROOT}")"

if [ ! -f "${OPENONU_ROOT}/rules.mk" ]; then
    echo "ERROR: ${OPENONU_ROOT} does not look like an OpenWrt/OpenONU build tree (rules.mk not found)" >&2
    exit 1
fi

DL_DIR="${OPENONU_ROOT}/dl"
OVERLAY_DIR="${OPENONU_ROOT}/files"
mkdir -p "${DL_DIR}" "${OVERLAY_DIR}"

IPK_PATH="${DL_DIR}/${NIKKI_IPK_NAME}"
DOWNLOAD_URL="https://github.com/user-7392/nikki-concord/releases/download/${NIKKI_VERSION}/${NIKKI_IPK_NAME}"

if [ ! -f "${IPK_PATH}" ]; then
    echo ">> downloading ${DOWNLOAD_URL}"
    curl -fSL --retry 5 --retry-delay 3 --connect-timeout 30 \
        -o "${IPK_PATH}" "${DOWNLOAD_URL}"
fi

echo ">> verifying sha256"
echo "${NIKKI_IPK_SHA256}  ${IPK_PATH}" | sha256sum -c -

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "${TMP_DIR}"' EXIT

# An OpenWrt .ipk is a tar.gz containing control.tar.gz + data.tar.gz
# (+ debian-binary). Older builds used an ar archive. Handle both, and both
# data.tar compression variants (gz / zstd).
cd "${TMP_DIR}"
if tar tzf "${IPK_PATH}" >/dev/null 2>&1; then
    tar xzf "${IPK_PATH}"
else
    ar x "${IPK_PATH}"
fi

DATA_TAR="$(ls data.tar.* 2>/dev/null | head -n1 || true)"
if [ -z "${DATA_TAR}" ]; then
    echo "ERROR: no data.tar.* found inside ${NIKKI_IPK_NAME}" >&2
    exit 1
fi
echo ">> extracting ${DATA_TAR} into ${OVERLAY_DIR}"
case "${DATA_TAR}" in
    *.tar.gz)  tar xzf "${DATA_TAR}" -C "${OVERLAY_DIR}" ;;
    *.tar.zst) zstd -dq "${DATA_TAR}" -o data.tar && tar xf data.tar -C "${OVERLAY_DIR}" ;;
    *)         tar xf "${DATA_TAR}" -C "${OVERLAY_DIR}" ;;
esac

# Sanity check: the package must contain the procd init script and the LuCI
# menu definition, otherwise the overlay would silently miss the app.
for probe in etc/init.d etc/config usr/share/luci/menu.d; do
    if ! [ -d "${OVERLAY_DIR}/${probe}" ]; then
        echo "WARNING: expected directory '${probe}' missing from nikki-concord payload" >&2
    fi
done

echo ">> nikki-concord ${NIKKI_VERSION} merged into ${OVERLAY_DIR}"
find "${OVERLAY_DIR}" -maxdepth 2 -type d | sort | sed 's/^/   /'
