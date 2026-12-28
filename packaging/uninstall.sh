#!/usr/bin/env bash
set -euo pipefail

APP_NAME="AssProgrammer"
ROOT_DEST="${ASPROG_ROOT:-}"
INSTALL_DIR="${ROOT_DEST}/opt/assprogrammer"
LEGACY_DIR_1="${ROOT_DEST}/opt/assprog2"
BIN_LINK="${ROOT_DEST}/usr/local/bin/assprogrammer"
LEGACY_BIN_1="${ROOT_DEST}/usr/local/bin/assprog2"
LEGACY_BIN_2="${ROOT_DEST}/usr/local/bin/asprogrammer"
UNINSTALL_LINK="${ROOT_DEST}/usr/local/bin/assprogrammer-uninstall"
UPDATE_LINK="${ROOT_DEST}/usr/local/bin/assprogrammer-update"
DESKTOP_FILE="${ROOT_DEST}/usr/share/applications/assprogrammer.desktop"
UDEV_RULE_DST="${ROOT_DEST}/etc/udev/rules.d/99-ch341a-assprogrammer.rules"
ICON_BASE="${ROOT_DEST}/usr/share/icons/hicolor"

ASSUME_YES=0
PURGE_CONFIG=0
for arg in "$@"; do
  case "$arg" in
    -y|--yes) ASSUME_YES=1 ;;
    --purge) PURGE_CONFIG=1 ;;
  esac
done

CYAN="\033[1;36m"
GREEN="\033[1;32m"
YELLOW="\033[1;33m"
RESET="\033[0m"

if [[ ! -d "${INSTALL_DIR}" && ! -d "${LEGACY_DIR_1}" && ! -e "${BIN_LINK}" && ! -f "${DESKTOP_FILE}" && ! -f "${UDEV_RULE_DST}" ]]; then
  echo -e "${YELLOW}[AVISO]${RESET} O ${APP_NAME} nao parece estar instalado no sistema."
  exit 0
fi

if [[ "${ASSUME_YES}" -eq 0 ]]; then
  read -r -p "Deseja remover o ${APP_NAME} e suas regras udev do sistema? [s/N]: " REPLY
  if [[ ! "${REPLY:-N}" =~ ^[SsYy]$ ]]; then
    echo "Desinstalacao cancelada."
    exit 0
  fi
fi

if [[ -z "${ROOT_DEST}" && "${EUID}" -ne 0 && "${ASPROG_SKIP_ROOT:-0}" != "1" ]]; then
  exec sudo -E bash "${BASH_SOURCE[0]}" -y $([[ "${PURGE_CONFIG}" -eq 1 ]] && echo "--purge")
fi

echo -e "${CYAN}[INFO]${RESET} Removendo arquivos do ${APP_NAME}..."
rm -rf "${INSTALL_DIR}" "${LEGACY_DIR_1}"
rm -f "${BIN_LINK}" "${LEGACY_BIN_1}" "${LEGACY_BIN_2}" "${UNINSTALL_LINK}" "${UPDATE_LINK}" "${DESKTOP_FILE}" "${UDEV_RULE_DST}"
rm -f "${ICON_BASE}/48x48/apps/assprogrammer.png" \
      "${ICON_BASE}/64x64/apps/assprogrammer.png" \
      "${ICON_BASE}/128x128/apps/assprogrammer.png"

if [[ -z "${ROOT_DEST}" && "${EUID}" -eq 0 ]]; then
  command -v udevadm >/dev/null 2>&1 && udevadm control --reload-rules && udevadm trigger || true
  command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database /usr/share/applications 2>/dev/null || true
  command -v gtk-update-icon-cache >/dev/null 2>&1 && gtk-update-icon-cache -f -t /usr/share/icons/hicolor 2>/dev/null || true
fi

REAL_USER="${SUDO_USER:-${USER:-root}}"
REAL_HOME="$(getent passwd "${REAL_USER}" 2>/dev/null | cut -d: -f6 || echo "${HOME:-/root}")"
USER_CFG_DIR="${ROOT_DEST}${REAL_HOME}/.config/assprogrammer"

if [[ "${PURGE_CONFIG}" -eq 1 ]]; then
  rm -rf "${USER_CFG_DIR}"
  echo -e "${GREEN}[OK]${RESET} Configuracoes de usuario removidas (${USER_CFG_DIR})."
elif [[ -d "${USER_CFG_DIR}" ]]; then
  echo -e "${CYAN}[INFO]${RESET} Configuracoes do usuario mantidas em ${USER_CFG_DIR} (use --purge para remover)."
fi

echo -e "${GREEN}[OK]${RESET} ${APP_NAME} removido com sucesso!"
