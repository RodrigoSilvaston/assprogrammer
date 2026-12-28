#!/usr/bin/env bash
set -euo pipefail

APP_NAME="AssProgrammer"
APP_VERSION="1.0.0+1"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ -f "${SCRIPT_DIR}/VERSION" ]]; then
  APP_VERSION="$(tr -d '[:space:]' < "${SCRIPT_DIR}/VERSION")"
fi

ROOT_DEST="${ASPROG_ROOT:-}"
INSTALL_DIR="${ROOT_DEST}/opt/assprogrammer"
LEGACY_DIR_1="${ROOT_DEST}/opt/assprog2"
LEGACY_DIR_2="${ROOT_DEST}/opt/asprogrammer"
BIN_LINK="${ROOT_DEST}/usr/local/bin/assprogrammer"
LEGACY_BIN_1="${ROOT_DEST}/usr/local/bin/assprog2"
LEGACY_BIN_2="${ROOT_DEST}/usr/local/bin/asprogrammer"
UNINSTALL_LINK="${ROOT_DEST}/usr/local/bin/assprogrammer-uninstall"
UPDATE_LINK="${ROOT_DEST}/usr/local/bin/assprogrammer-update"
LEGACY_UNINSTALL_1="${ROOT_DEST}/usr/local/bin/assprog2-uninstall"
LEGACY_UNINSTALL_2="${ROOT_DEST}/usr/local/bin/asprogrammer-uninstall"
DESKTOP_FILE="${ROOT_DEST}/usr/share/applications/assprogrammer.desktop"
LEGACY_DESKTOP_1="${ROOT_DEST}/usr/share/applications/assprog2.desktop"
LEGACY_DESKTOP_2="${ROOT_DEST}/usr/share/applications/asprogrammer.desktop"
UDEV_RULE_DST="${ROOT_DEST}/etc/udev/rules.d/99-ch341a-assprogrammer.rules"
LEGACY_UDEV_1="${ROOT_DEST}/etc/udev/rules.d/99-ch341a-assprog2.rules"
LEGACY_UDEV_2="${ROOT_DEST}/etc/udev/rules.d/99-ch341a-asprogrammer.rules"
ICON_BASE="${ROOT_DEST}/usr/share/icons/hicolor"

ASSUME_YES=0
CHECK_ONLY=0
SKIP_DEPS=0

for arg in "$@"; do
  case "$arg" in
    -y|--yes) ASSUME_YES=1 ;;
    --check) CHECK_ONLY=1 ;;
    --skip-deps) SKIP_DEPS=1 ;;
    -h|--help)
      echo "Uso: ./install.sh [-y|--yes] [--skip-deps] [--check]"
      echo "  -y, --yes    Responde 'Sim' automaticamente aos prompts"
      echo "  --skip-deps  Pula verificacao/instalacao via gerenciador de pacotes"
      echo "  --check      Apenas verifica se o AssProgrammer ja esta instalado e o estado da CH341A"
      exit 0
      ;;
  esac
done

BOLD="\033[1m"
GREEN="\033[1;32m"
YELLOW="\033[1;33m"
CYAN="\033[1;36m"
RED="\033[1;31m"
RESET="\033[0m"

info()  { echo -e "${CYAN}[INFO]${RESET} $*"; }
ok()    { echo -e "${GREEN}[OK]${RESET} $*"; }
warn()  { echo -e "${YELLOW}[AVISO]${RESET} $*"; }
err()   { echo -e "${RED}[ERRO]${RESET} $*" >&2; }

detect_existing_install() {
  if [[ -x "${INSTALL_DIR}/AssProgrammer" ]] || [[ -x "${LEGACY_DIR_1}/AssProg2" ]] || [[ -x "${LEGACY_DIR_2}/AsProgrammer" ]] || \
     [[ -e "${BIN_LINK}" ]] || [[ -e "${LEGACY_BIN_1}" ]] || \
     [[ -f "${DESKTOP_FILE}" ]] || [[ -f "${LEGACY_DESKTOP_1}" ]] || [[ -f "${LEGACY_DESKTOP_2}" ]]; then
    return 0
  fi
  return 1
}

bin_resolves_with() {
  local bin="$1"
  local extra_lib="$2"
  [[ -x "$bin" ]] || return 1
  local out=""
  if [[ -n "$extra_lib" && -d "$extra_lib" ]]; then
    out="$(LC_ALL=C LD_LIBRARY_PATH="${extra_lib}${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}" ldd -r "$bin" 2>&1 || true)"
  else
    out="$(LC_ALL=C ldd -r "$bin" 2>&1 || true)"
  fi
  if [[ -z "$out" || "$out" == *"not found"* || "$out" == *"undefined symbol"* || "$out" == *"symbol lookup error"* ]]; then
    return 1
  fi
  return 0
}

check_ch341a_hardware() {
  echo ""
  info "Verificando gravadora CH341A no barramento USB e modulos do kernel ($(uname -r))..."
  local found_prog=0
  local found_uart=0
  local dev_node=""

  for d in /sys/bus/usb/devices/*; do
    [[ -f "$d/idVendor" && -f "$d/idProduct" ]] || continue
    local vid pid busnum devnum
    vid="$(tr '[:upper:]' '[:lower:]' < "$d/idVendor")"
    pid="$(tr '[:upper:]' '[:lower:]' < "$d/idProduct")"
    if [[ "$vid" == "1a86" && "$pid" == "5512" ]]; then
      found_prog=1
      busnum="$(printf '%03d' "$(cat "$d/busnum" 2>/dev/null || echo 0)")"
      devnum="$(printf '%03d' "$(cat "$d/devnum" 2>/dev/null || echo 0)")"
      dev_node="/dev/bus/usb/${busnum}/${devnum}"
      ok "Gravadora CH341A detectada em MODO PROGRAMADOR (SPI/I2C/MEM) -> USB ID 1a86:5512 (Bus ${busnum} Device ${devnum})"
      if [[ -e "$dev_node" ]]; then
        info "No USB do dispositivo: $(ls -l "$dev_node")"
      fi
      local intf_base
      intf_base="$(basename "$d"):1.0"
      if [[ -L "$d/$intf_base/driver" ]]; then
        local kdrv
        kdrv="$(basename "$(readlink "$d/$intf_base/driver")")"
        info "Driver de kernel atualmente vinculado a interface USB ($intf_base): ${kdrv}"
        if [[ "$kdrv" == "spi-ch341" || "$kdrv" == "ch341" || "$kdrv" == "ch341-core" ]]; then
          info "Nota: O ${APP_NAME} usa libusb_set_auto_detach_kernel_driver() em qualquer kernel (Normal, LTS, Zen) para desanexar '${kdrv}' automaticamente."
          if [[ "${EUID}" -eq 0 && -z "${ROOT_DEST}" && -w "/sys/bus/usb/drivers/${kdrv}/unbind" ]]; then
            echo "$intf_base" > "/sys/bus/usb/drivers/${kdrv}/unbind" 2>/dev/null && \
              ok "Interface ${intf_base} liberada preventivamente do modulo '${kdrv}'." || true
          fi
        fi
      fi
    elif [[ "$vid" == "1a86" && ( "$pid" == "5523" || "$pid" == "7523" ) ]]; then
      found_uart=1
    fi
  done

  if [[ "$found_prog" -eq 0 ]]; then
    if [[ "$found_uart" -eq 1 ]]; then
      warn "CH341A detectada em MODO SERIAL/UART (1a86:5523 ou 1a86:7523)!"
      warn "Mude o jumper da gravadora para os pinos 1-2 (programacao SPI/I2C) e reconecte ao USB."
    else
      info "Nenhuma CH341A (1a86:5512) conectada neste momento (as regras udev ja ficarao configuradas)."
    fi
  fi
}

install_runtime_dependencies() {
  [[ "${SKIP_DEPS}" -eq 1 || -n "${ROOT_DEST}" ]] && return 0

  info "Verificando dependencias de runtime (libusb-1.0, Qt6/Qt5, X11 + Wayland)..."
  local ld_cache=""
  ld_cache="$(ldconfig -p 2>/dev/null || true)"
  local need_usb=0
  [[ "$ld_cache" == *"libusb-1.0.so.0"* ]] || \
    [[ -e /usr/lib/libusb-1.0.so.0 || -e /usr/lib/x86_64-linux-gnu/libusb-1.0.so.0 || -e /lib64/libusb-1.0.so.0 ]] || need_usb=1

  if [[ "$need_usb" -eq 0 ]]; then
    if bin_resolves_with "${SCRIPT_DIR}/AssProgrammer" "" || bin_resolves_with "${SCRIPT_DIR}/AssProgrammer" "${SCRIPT_DIR}/lib-bundled"; then
      if [[ "$ld_cache" == *"libQt6WaylandClient.so.6"* ]]; then
        ok "Dependencias Qt6 + X11/Wayland + libusb-1.0 ja satisfeitas no sistema."
        return 0
      fi
    fi
    if [[ -x "${SCRIPT_DIR}/AssProgrammer-qt5" ]] && bin_resolves_with "${SCRIPT_DIR}/AssProgrammer-qt5" ""; then
      ok "Dependencias Qt5 + libusb-1.0 ja satisfeitas no sistema."
      return 0
    fi
  fi

  if command -v apt-get >/dev/null 2>&1; then
    apt-get update || true
    if apt-cache show libqt6pas6 >/dev/null 2>&1; then
      DEBIAN_FRONTEND=noninteractive apt-get install -y libusb-1.0-0 libqt6pas6 libqt6widgets6 libqt6gui6 libqt6core6 libqt6printsupport6 qt6-wayland || true
    else
      info "Repositorio sem libqt6pas6; instalando suporte nativo Qt5 (libqt5pas1)..."
      DEBIAN_FRONTEND=noninteractive apt-get install -y libusb-1.0-0 libqt5pas1 libqt5widgets5 libqt5gui5 libqt5core5a libqt5printsupport5 libqt5x11extras5 qtwayland5 || true
    fi
  elif command -v pacman >/dev/null 2>&1; then
    local pkgs=()
    [[ "$need_usb" -eq 1 ]] && pkgs+=("libusb")
    [[ "$ld_cache" == *"libQt6Widgets.so.6"* ]] || pkgs+=("qt6-base")
    [[ "$ld_cache" == *"libQt6WaylandClient.so.6"* ]] || pkgs+=("qt6-wayland")
    [[ "$ld_cache" == *"libQt6Pas.so.6"* ]] || pkgs+=("qt6pas")
    [[ "${#pkgs[@]}" -gt 0 ]] && pacman -S --needed --noconfirm "${pkgs[@]}" || true
  elif command -v dnf >/dev/null 2>&1; then
    dnf install -y libusb1 qt6pas qt6-qtbase-gui qt6-qtwayland || \
    dnf install -y libusb1 qt5pas qt5-qtbase-gui qt5-qtwayland || true
  elif command -v zypper >/dev/null 2>&1; then
    zypper --non-interactive install libusb-1_0-0 libQt6Widgets6 libqt6pas6 qt6-wayland || \
    zypper --non-interactive install libusb-1_0-0 libQt5Widgets5 libQt5Pas1 libqt5-qtwayland || true
  else
    warn "Gerenciador de pacotes nao reconhecido automaticamente; certifique-se de ter 'libusb-1.0' e Qt6 ('qt6pas') ou Qt5 ('qt5pas')."
  fi
}

echo -e "${BOLD}==============================================================${RESET}"
echo -e "${BOLD}  Instalador Universal ${APP_NAME} ${APP_VERSION} (Linux x86_64)  ${RESET}"
echo -e "${BOLD}==============================================================${RESET}"

IS_INSTALLED=0
if detect_existing_install; then
  IS_INSTALLED=1
fi

if [[ "${CHECK_ONLY}" -eq 1 ]]; then
  if [[ "${IS_INSTALLED}" -eq 1 ]]; then
    warn "Instalacao existente do ${APP_NAME} DETECTADA no sistema!"
  else
    info "O ${APP_NAME} NAO esta instalado em: ${INSTALL_DIR}"
  fi
  check_ch341a_hardware
  exit 0
fi

if [[ "${IS_INSTALLED}" -eq 1 ]]; then
  echo ""
  warn "Uma instalacao existente foi detectada no sistema:"
  [[ -x "${INSTALL_DIR}/AssProgrammer" ]] && echo "  - Binario: ${INSTALL_DIR}/AssProgrammer"
  [[ -x "${LEGACY_DIR_1}/AssProg2" ]] && echo "  - Versao anterior (AssProg 2): ${LEGACY_DIR_1}/AssProg2 (sera migrada para AssProgrammer)"
  [[ -x "${LEGACY_DIR_2}/AsProgrammer" ]] && echo "  - Versao anterior (AsProgrammer): ${LEGACY_DIR_2}/AsProgrammer (sera migrada para AssProgrammer)"
  [[ -e "${BIN_LINK}" || -e "${LEGACY_BIN_1}" ]] && echo "  - Atalho CLI encontrado"
  [[ -f "${DESKTOP_FILE}" || -f "${LEGACY_DESKTOP_1}" ]] && echo "  - Atalho de menu Desktop encontrado"
  info "Suas configuracoes pessoais (~/.config/assprogrammer/settings.xml) serao preservadas."
  if [[ "${ASSUME_YES}" -eq 0 ]]; then
    read -r -p "Deseja atualizar/reinstalar o ${APP_NAME} por cima da instalacao atual? [S/n]: " REPLY
    REPLY="${REPLY:-S}"
    if [[ ! "${REPLY}" =~ ^[SsYy]$ ]]; then
      info "Atualizacao/reinstalacao cancelada pelo usuario."
      exit 0
    fi
  else
    info "Modo automatico (-y): prosseguindo com atualizacao..."
  fi
else
  echo ""
  info "Nenhuma instalacao previa do ${APP_NAME} foi encontrada."
  if [[ "${ASSUME_YES}" -eq 0 ]]; then
    read -r -p "Deseja realizar a instalacao completa do ${APP_NAME} (binario, chiplist, menu e regra udev CH341A)? [S/n]: " REPLY
    REPLY="${REPLY:-S}"
    if [[ ! "${REPLY}" =~ ^[SsYy]$ ]]; then
      info "Instalacao cancelada pelo usuario."
      exit 0
    fi
  else
    info "Modo automatico (-y): prosseguindo com instalacao completa..."
  fi
fi

if [[ -z "${ROOT_DEST}" && "${EUID}" -ne 0 && "${ASPROG_SKIP_ROOT:-0}" != "1" ]]; then
  info "Solicitando permissao administrativa (sudo) para instalar em /opt/assprogrammer e /etc/udev/rules.d..."
  exec sudo -E bash "${BASH_SOURCE[0]}" -y $([[ "${SKIP_DEPS}" -eq 1 ]] && echo "--skip-deps")
fi

REAL_USER="${SUDO_USER:-${USER:-root}}"
REAL_HOME="$(getent passwd "${REAL_USER}" 2>/dev/null | cut -d: -f6 || echo "${HOME:-/root}")"

install_runtime_dependencies

# Remove instalacoes antigas (AssProg 2 / AsProgrammer) para nao duplicar atalhos nem conflitar RPATH
if [[ -d "${LEGACY_DIR_1}" || -d "${LEGACY_DIR_2}" || -f "${LEGACY_DESKTOP_1}" || -f "${LEGACY_DESKTOP_2}" || -f "${LEGACY_UDEV_1}" ]]; then
  info "Migrando e limpando arquivos das versoes anteriores (AssProg 2 / AsProgrammer)..."
  rm -rf "${LEGACY_DIR_1}" "${LEGACY_DIR_2}"
  rm -f "${LEGACY_DESKTOP_1}" "${LEGACY_DESKTOP_2}" "${LEGACY_UDEV_1}" "${LEGACY_UDEV_2}" "${LEGACY_UNINSTALL_1}" "${LEGACY_UNINSTALL_2}"
  rm -f "${ICON_BASE}/48x48/apps/asprogrammer.png" "${ICON_BASE}/64x64/apps/asprogrammer.png" "${ICON_BASE}/128x128/apps/asprogrammer.png" \
        "${ICON_BASE}/48x48/apps/assprog2.png" "${ICON_BASE}/64x64/apps/assprog2.png" "${ICON_BASE}/128x128/apps/assprog2.png"
fi

info "Instalando arquivos do ${APP_NAME} em ${INSTALL_DIR}..."
mkdir -p "${INSTALL_DIR}" "${INSTALL_DIR}/lib" "${INSTALL_DIR}/lib-bundled" "${INSTALL_DIR}/lang" "${INSTALL_DIR}/scripts" "${INSTALL_DIR}/icons"
mkdir -p "$(dirname "${BIN_LINK}")" "$(dirname "${DESKTOP_FILE}")" "$(dirname "${UDEV_RULE_DST}")"
mkdir -p "${ICON_BASE}/48x48/apps" "${ICON_BASE}/64x64/apps" "${ICON_BASE}/128x128/apps"

install -m 0755 "${SCRIPT_DIR}/AssProgrammer" "${INSTALL_DIR}/AssProgrammer"
if [[ -x "${SCRIPT_DIR}/AssProgrammer-qt5" ]]; then
  install -m 0755 "${SCRIPT_DIR}/AssProgrammer-qt5" "${INSTALL_DIR}/AssProgrammer-qt5"
fi
install -m 0755 "${SCRIPT_DIR}/assprogrammer-run.sh" "${INSTALL_DIR}/assprogrammer-run.sh"
[[ -f "${SCRIPT_DIR}/assprogrammer-update.sh" ]] && install -m 0755 "${SCRIPT_DIR}/assprogrammer-update.sh" "${INSTALL_DIR}/assprogrammer-update.sh"
[[ -f "${SCRIPT_DIR}/VERSION" ]] && install -m 0644 "${SCRIPT_DIR}/VERSION" "${INSTALL_DIR}/VERSION"
install -m 0644 "${SCRIPT_DIR}/chiplist.xml" "${INSTALL_DIR}/chiplist.xml"
install -m 0644 "${SCRIPT_DIR}/settings.xml" "${INSTALL_DIR}/settings.xml"
install -m 0755 "${SCRIPT_DIR}/uninstall.sh" "${INSTALL_DIR}/uninstall.sh"

[[ -f "${SCRIPT_DIR}/LICENSE" ]] && install -m 0644 "${SCRIPT_DIR}/LICENSE" "${INSTALL_DIR}/LICENSE"
[[ -f "${SCRIPT_DIR}/README-LINUX.md" ]] && install -m 0644 "${SCRIPT_DIR}/README-LINUX.md" "${INSTALL_DIR}/README-LINUX.md"
[[ -f "${SCRIPT_DIR}/kb9012pins.txt" ]] && install -m 0644 "${SCRIPT_DIR}/kb9012pins.txt" "${INSTALL_DIR}/kb9012pins.txt"

for img in "${SCRIPT_DIR}"/*.gif "${SCRIPT_DIR}"/*.jpg; do
  [[ -f "$img" ]] && install -m 0644 "$img" "${INSTALL_DIR}/$(basename "$img")"
done

cp -a "${SCRIPT_DIR}/lib-bundled/." "${INSTALL_DIR}/lib-bundled/" 2>/dev/null || true

# Seleciona em lib/ apenas as libs compativeis com esta distro (evita conflito de ABI Qt6/glibc em Ubuntu/Debian/Fedora)
rm -f "${INSTALL_DIR}/lib/"*
if ! bin_resolves_with "${INSTALL_DIR}/AssProgrammer" ""; then
  if bin_resolves_with "${INSTALL_DIR}/AssProgrammer" "${INSTALL_DIR}/lib-bundled"; then
    cp -a "${INSTALL_DIR}/lib-bundled/libQt6Pas.so"* "${INSTALL_DIR}/lib/" 2>/dev/null || true
  fi
fi
if [[ -x "${INSTALL_DIR}/AssProgrammer-qt5" ]] && ! bin_resolves_with "${INSTALL_DIR}/AssProgrammer-qt5" ""; then
  if bin_resolves_with "${INSTALL_DIR}/AssProgrammer-qt5" "${INSTALL_DIR}/lib-bundled"; then
    cp -a "${INSTALL_DIR}/lib-bundled/libQt5Pas.so"* "${INSTALL_DIR}/lib/" 2>/dev/null || true
  fi
fi
if [[ -z "${ROOT_DEST}" && "${EUID}" -eq 0 ]]; then
  chown -R root:root "${INSTALL_DIR}/lib" "${INSTALL_DIR}/lib-bundled" 2>/dev/null || true
fi

cp -n "${SCRIPT_DIR}/scripts/"* "${INSTALL_DIR}/scripts/" 2>/dev/null || true
cp -f "${SCRIPT_DIR}/scripts/"*.pas "${SCRIPT_DIR}/scripts/"*.TXT "${SCRIPT_DIR}/scripts/"*.html "${INSTALL_DIR}/scripts/" 2>/dev/null || true
cp -f "${SCRIPT_DIR}/lang/"*.po "${INSTALL_DIR}/lang/"
cp -f "${SCRIPT_DIR}/icons/"*.png "${INSTALL_DIR}/icons/"

USER_CFG_DIR="${REAL_HOME}/.config/assprogrammer"
LEGACY_CFG_1="${REAL_HOME}/.config/assprog2"
LEGACY_CFG_2="${REAL_HOME}/.config/asprogrammer"
if [[ -n "${ROOT_DEST}" ]]; then
  USER_CFG_DIR="${ROOT_DEST}${REAL_HOME}/.config/assprogrammer"
  LEGACY_CFG_1="${ROOT_DEST}${REAL_HOME}/.config/assprog2"
  LEGACY_CFG_2="${ROOT_DEST}${REAL_HOME}/.config/asprogrammer"
fi

if [[ -f "${USER_CFG_DIR}/settings.xml" ]]; then
  ok "Configuracao existente do usuario preservada em: ${USER_CFG_DIR}/settings.xml"
elif [[ -f "${LEGACY_CFG_1}/settings.xml" ]]; then
  mkdir -p "${USER_CFG_DIR}"
  cp -a "${LEGACY_CFG_1}/settings.xml" "${USER_CFG_DIR}/settings.xml"
  ok "Configuracao migrada de ~/.config/assprog2 para ${USER_CFG_DIR}/settings.xml"
elif [[ -f "${LEGACY_CFG_2}/settings.xml" ]]; then
  mkdir -p "${USER_CFG_DIR}"
  cp -a "${LEGACY_CFG_2}/settings.xml" "${USER_CFG_DIR}/settings.xml"
  ok "Configuracao migrada de ~/.config/asprogrammer para ${USER_CFG_DIR}/settings.xml"
else
  mkdir -p "${USER_CFG_DIR}"
  install -m 0644 "${SCRIPT_DIR}/settings.xml" "${USER_CFG_DIR}/settings.xml"
fi
if [[ -z "${ROOT_DEST}" && "${EUID}" -eq 0 && "${REAL_USER}" != "root" && -d "${USER_CFG_DIR}" ]]; then
  chown -R "${REAL_USER}:$(id -gn "${REAL_USER}" 2>/dev/null || echo "${REAL_USER}")" "${USER_CFG_DIR}" || true
fi

ln -sfn "/opt/assprogrammer/assprogrammer-run.sh" "${BIN_LINK}"
ln -sfn "assprogrammer" "${LEGACY_BIN_1}"
ln -sfn "assprogrammer" "${LEGACY_BIN_2}"
ln -sfn "/opt/assprogrammer/uninstall.sh" "${UNINSTALL_LINK}"
[[ -x "${INSTALL_DIR}/assprogrammer-update.sh" ]] && ln -sfn "/opt/assprogrammer/assprogrammer-update.sh" "${UPDATE_LINK}"

install -m 0644 "${SCRIPT_DIR}/icons/assprogrammer-48.png" "${ICON_BASE}/48x48/apps/assprogrammer.png"
install -m 0644 "${SCRIPT_DIR}/icons/assprogrammer-64.png" "${ICON_BASE}/64x64/apps/assprogrammer.png"
install -m 0644 "${SCRIPT_DIR}/icons/assprogrammer-128.png" "${ICON_BASE}/128x128/apps/assprogrammer.png"
install -m 0644 "${SCRIPT_DIR}/assprogrammer.desktop" "${DESKTOP_FILE}"

info "Configurando permissoes USB (regra udev) para CH341A (1a86:5512)..."
install -m 0644 "${SCRIPT_DIR}/udev/99-ch341a-assprogrammer.rules" "${UDEV_RULE_DST}"

if [[ -z "${ROOT_DEST}" && "${EUID}" -eq 0 ]]; then
  command -v groupadd >/dev/null 2>&1 && groupadd -f plugdev || true
  if [[ "${REAL_USER}" != "root" ]] && command -v usermod >/dev/null 2>&1; then
    usermod -aG plugdev "${REAL_USER}" 2>/dev/null || true
    getent group uucp >/dev/null 2>&1 && usermod -aG uucp "${REAL_USER}" 2>/dev/null || true
    getent group dialout >/dev/null 2>&1 && usermod -aG dialout "${REAL_USER}" 2>/dev/null || true
  fi
  if command -v udevadm >/dev/null 2>&1; then
    udevadm control --reload-rules && udevadm trigger --subsystem-match=usb --attr-match=idVendor=1a86 || udevadm trigger
    udevadm settle --timeout=3 2>/dev/null || true
    ok "Regras udev recarregadas e aplicadas imediatamente!"
  fi
  command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database /usr/share/applications 2>/dev/null || true
  command -v gtk-update-icon-cache >/dev/null 2>&1 && gtk-update-icon-cache -f -t /usr/share/icons/hicolor 2>/dev/null || true
fi

if command -v fc-list >/dev/null 2>&1 && [[ -z "$(fc-list :lang=zh 2>/dev/null | grep -viE 'DejaVu' | head -n 1)" ]]; then
  info "Dica opcional: para exibir glifos Chines/Japones na interface ao escolher idiomas CJK, instale 'noto-fonts-cjk' / 'fonts-noto-cjk'."
fi

check_ch341a_hardware

echo ""
echo -e "${GREEN}${BOLD}==============================================================${RESET}"
if [[ "${IS_INSTALLED}" -eq 1 ]]; then
  echo -e "${GREEN}${BOLD}   ${APP_NAME} atualizado/reinstalado com sucesso!            ${RESET}"
else
  echo -e "${GREEN}${BOLD}   ${APP_NAME} instalado com sucesso!                        ${RESET}"
fi
echo -e "${GREEN}${BOLD}==============================================================${RESET}"
echo "  - Executar pelo terminal : assprogrammer"
echo "  - Executar pelo menu     : Procure por 'AssProgrammer'"
echo "  - Backend ativo na distro: $(if bin_resolves_with "${INSTALL_DIR}/AssProgrammer" "${INSTALL_DIR}/lib"; then echo "Qt6 nativo (fallback Qt5 disponivel)"; else echo "Qt5 nativo"; fi)"
echo "  - Banco de chips         : /opt/assprogrammer/chiplist.xml (suporte 3-byte e 4-byte 16MB-256MB)"
echo "  - Desinstalar            : sudo /opt/assprogrammer/uninstall.sh (ou assprogrammer-uninstall)"
