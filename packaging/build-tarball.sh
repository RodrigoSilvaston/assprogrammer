#!/usr/bin/env bash
# ==============================================================================
# AssProgrammer - Empacotador .tar.xz Universal Linux (Qt6 + fallback Qt5)
# Le VERSION (SemVer X.Y.Z+B), compila os binarios e gera dist/*.tar.xz + .sha256
# ==============================================================================
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RAW_VERSION="1.0.0+1"
if [[ -f "${ROOT_DIR}/VERSION" ]]; then
  RAW_VERSION="$(tr -d '[:space:]' < "${ROOT_DIR}/VERSION")"
fi
VERSION="${RAW_VERSION%%+*}"
ARCH="$(uname -m)"
PKG_NAME="AssProgrammer-linux-${ARCH}"
ARCHIVE_NAME="AssProgrammer-v${VERSION}-linux-${ARCH}.tar.xz"
DIST_DIR="${ROOT_DIR}/dist"
STAGE_DIR="${DIST_DIR}/${PKG_NAME}"
ARCHIVE_PATH="${DIST_DIR}/${ARCHIVE_NAME}"

LAZBUILD_BIN="${LAZBUILD:-$(command -v lazbuild || true)}"
FPC_WRAPPER="${FPC_COMPILER:-}"

if [[ -z "${LAZBUILD_BIN}" ]]; then
  echo "[ERRO] 'lazbuild' nao encontrado no PATH. Defina LAZBUILD=/caminho/lazbuild." >&2
  exit 1
fi

run_lazbuild() {
  local ws="$1"
  local compiler_bin="$2"
  local -a args=(--ws="${ws}" --bm=Release "${ROOT_DIR}/src/AsProgrammer.lpi")
  [[ -n "${LAZARUS_DIR:-}" ]] && args=(--lazarusdir="${LAZARUS_DIR}" "${args[@]}")
  [[ -n "${compiler_bin}" ]] && args=(--compiler="${compiler_bin}" "${args[@]}")
  [[ -n "${LAZ_CFG_DIR:-}" ]] && args=(--primary-config-path="${LAZ_CFG_DIR}" "${args[@]}")
  "${LAZBUILD_BIN}" -B "${args[@]}"
}

echo "[1/4] Compilando AssProgrammer v${RAW_VERSION} (Release / LCL Qt6)..."
run_lazbuild qt6 "${FPC_WRAPPER}"
cp -f "${ROOT_DIR}/src/AssProgrammer" "${ROOT_DIR}/src/AssProgrammer-qt6"
chmod 0755 "${ROOT_DIR}/src/AssProgrammer-qt6"

echo "[2/4] Compilando AssProgrammer fallback (Release / LCL Qt5)..."
QT5_BIN_BUILT=0
QT5_PAS_OK=0
for cand in /usr/lib/libQt5Pas.so.1 /usr/lib/x86_64-linux-gnu/libQt5Pas.so.1 \
            "${LAZ_PREFIX:-/tmp/asprog-tc/root}/usr/lib/libQt5Pas.so.1"; do
  if [[ -f "$cand" ]]; then
    QT5_PAS_OK=1
    break
  fi
done

if [[ "${QT5_PAS_OK}" -eq 1 ]]; then
  TMP_QT5_WRAPPER="$(mktemp /tmp/fpc-qt5-XXXXXX.sh)"
  trap 'rm -f "${TMP_QT5_WRAPPER:-}"' EXIT
  BASE_FPC="${FPC_WRAPPER:-$(command -v fpc)}"
  cat > "${TMP_QT5_WRAPPER}" <<EOF
#!/usr/bin/env bash
exec "${BASE_FPC}" -k--allow-shlib-undefined "\$@"
EOF
  chmod 0755 "${TMP_QT5_WRAPPER}"
  if run_lazbuild qt5 "${TMP_QT5_WRAPPER}"; then
    mv -f "${ROOT_DIR}/src/AssProgrammer" "${ROOT_DIR}/src/AssProgrammer-qt5"
    chmod 0755 "${ROOT_DIR}/src/AssProgrammer-qt5"
    QT5_BIN_BUILT=1
  fi
fi

mv -f "${ROOT_DIR}/src/AssProgrammer-qt6" "${ROOT_DIR}/src/AssProgrammer"

echo "[3/4] Preparando staging em ${STAGE_DIR}..."
rm -rf "${STAGE_DIR}"
mkdir -p "${STAGE_DIR}/lib" "${STAGE_DIR}/lib-bundled" "${STAGE_DIR}/lang" "${STAGE_DIR}/scripts" "${STAGE_DIR}/icons" "${STAGE_DIR}/udev"

install -m 0755 "${ROOT_DIR}/src/AssProgrammer" "${STAGE_DIR}/AssProgrammer"
if [[ "${QT5_BIN_BUILT}" -eq 1 ]]; then
  install -m 0755 "${ROOT_DIR}/src/AssProgrammer-qt5" "${STAGE_DIR}/AssProgrammer-qt5"
fi
install -m 0755 "${ROOT_DIR}/packaging/assprogrammer-run.sh" "${STAGE_DIR}/assprogrammer-run.sh"
install -m 0755 "${ROOT_DIR}/packaging/assprogrammer-update.sh" "${STAGE_DIR}/assprogrammer-update.sh"
echo "${RAW_VERSION}" > "${STAGE_DIR}/VERSION"

QT6PAS_SRC=""
for cand in "${ROOT_DIR}/src/lib/libQt6Pas.so.6.2.10" \
            "${ROOT_DIR}/src/lib/libQt6Pas.so.6" \
            "/tmp/asprog-tc/root/usr/lib/libQt6Pas.so.6" \
            "/usr/lib/libQt6Pas.so.6" \
            "/usr/lib/x86_64-linux-gnu/libQt6Pas.so.6"; do
  if [[ -f "$cand" ]]; then
    QT6PAS_SRC="$(readlink -f "$cand")"
    break
  fi
done
if [[ -n "${QT6PAS_SRC}" ]]; then
  QT6PAS_BASE="$(basename "${QT6PAS_SRC}")"
  install -m 0755 "${QT6PAS_SRC}" "${STAGE_DIR}/lib-bundled/${QT6PAS_BASE}"
  ln -sfn "${QT6PAS_BASE}" "${STAGE_DIR}/lib-bundled/libQt6Pas.so.6"
  ln -sfn "${QT6PAS_BASE}" "${STAGE_DIR}/lib-bundled/libQt6Pas.so"
fi

QT5PAS_SRC=""
for cand in "/tmp/asprog-tc/root/usr/lib/libQt5Pas.so.1" \
            "/usr/lib/libQt5Pas.so.1" \
            "/usr/lib/x86_64-linux-gnu/libQt5Pas.so.1"; do
  if [[ -f "$cand" ]]; then
    QT5PAS_SRC="$(readlink -f "$cand")"
    break
  fi
done
if [[ -n "${QT5PAS_SRC}" ]]; then
  QT5PAS_BASE="$(basename "${QT5PAS_SRC}")"
  install -m 0755 "${QT5PAS_SRC}" "${STAGE_DIR}/lib-bundled/${QT5PAS_BASE}"
  ln -sfn "${QT5PAS_BASE}" "${STAGE_DIR}/lib-bundled/libQt5Pas.so.1"
  ln -sfn "${QT5PAS_BASE}" "${STAGE_DIR}/lib-bundled/libQt5Pas.so"
fi

install -m 0644 "${ROOT_DIR}/data/chiplist.xml" "${STAGE_DIR}/chiplist.xml"
install -m 0644 "${ROOT_DIR}/data/settings.xml" "${STAGE_DIR}/settings.xml"
install -m 0644 "${ROOT_DIR}/LICENSE" "${STAGE_DIR}/LICENSE"
install -m 0644 "${ROOT_DIR}/docs/README-LINUX.md" "${STAGE_DIR}/README-LINUX.md"
install -m 0644 "${ROOT_DIR}/assets/kb9012pins.txt" "${STAGE_DIR}/kb9012pins.txt"
install -m 0644 "${ROOT_DIR}/assets/"*.gif "${ROOT_DIR}/assets/"*.jpg "${STAGE_DIR}/"

cp -f "${ROOT_DIR}/src/lang/"*.po "${STAGE_DIR}/lang/"
cp -f "${ROOT_DIR}/scripts/"* "${STAGE_DIR}/scripts/"
cp -f "${ROOT_DIR}/src/icons/"*.png "${STAGE_DIR}/icons/"
cp -f "${ROOT_DIR}/packaging/icons/"*.png "${STAGE_DIR}/icons/"

install -m 0644 "${ROOT_DIR}/packaging/99-ch341a-assprogrammer.rules" "${STAGE_DIR}/udev/99-ch341a-assprogrammer.rules"
install -m 0644 "${ROOT_DIR}/packaging/assprogrammer.desktop" "${STAGE_DIR}/assprogrammer.desktop"
install -m 0755 "${ROOT_DIR}/packaging/install.sh" "${STAGE_DIR}/install.sh"
install -m 0755 "${ROOT_DIR}/packaging/uninstall.sh" "${STAGE_DIR}/uninstall.sh"

echo "[4/4] Gerando ${ARCHIVE_PATH} e checksum SHA-256..."
rm -rf "${DIST_DIR}/AssProgrammer-"*.tar.xz* "${DIST_DIR}/AssProg2-"* "${ARCHIVE_PATH}" "${ARCHIVE_PATH}.sha256"
XZ_OPT="-9e -T0" tar -C "${DIST_DIR}" -cJf "${ARCHIVE_PATH}" "${PKG_NAME}"
(cd "${DIST_DIR}" && sha256sum "${ARCHIVE_NAME}" > "${ARCHIVE_NAME}.sha256")
rm -rf "${STAGE_DIR}"

echo ""
echo "[OK] Pacote gerado com sucesso:"
ls -lh "${ARCHIVE_PATH}" "${ARCHIVE_PATH}.sha256"
