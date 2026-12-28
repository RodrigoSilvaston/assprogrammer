#!/usr/bin/env bash
# Launcher universal do AssProgrammer para qualquer distro Linux, X11, Wayland, KDE, GNOME, MATE, XFCE, etc.
set -euo pipefail

SELF_PATH="$(readlink -f "${BASH_SOURCE[0]}")"
APP_DIR="$(cd "$(dirname "${SELF_PATH}")" && pwd)"

FORCE_BACKEND=""
PASS_ARGS=()
for arg in "$@"; do
  case "$arg" in
    --check-update) exec "${APP_DIR}/assprogrammer-update.sh" --check ;;
    --update)       exec "${APP_DIR}/assprogrammer-update.sh" --apply ;;
    --qt6) FORCE_BACKEND="qt6" ;;
    --qt5) FORCE_BACKEND="qt5" ;;
    *) PASS_ARGS+=("$arg") ;;
  esac
done

# Configura backend grafico seguro (X11 nativo, XWayland em Wayland para popups LCL estaveis, fallback Wayland puro)
if [[ -z "${QT_QPA_PLATFORM:-}" ]]; then
  if [[ -n "${DISPLAY:-}" ]]; then
    export QT_QPA_PLATFORM="xcb;wayland"
  elif [[ -n "${WAYLAND_DISPLAY:-}" ]]; then
    export QT_QPA_PLATFORM="wayland;xcb"
  fi
fi

# Em ambientes GTK (GNOME, MATE, XFCE, Cinnamon, i3, Sway), garante estilo Fusion limpo se nao houver tema Qt configurado
if [[ "${XDG_CURRENT_DESKTOP:-}" != *KDE* && "${XDG_SESSION_DESKTOP:-}" != *KDE* && "${DESKTOP_SESSION:-}" != *plasma* ]]; then
  if [[ -z "${QT_STYLE_OVERRIDE:-}" && -z "${QT_QPA_PLATFORMTHEME:-}" ]]; then
    export QT_STYLE_OVERRIDE="Fusion"
  fi
fi

# Testa se um binario resolve todas as libs e versoes de simbolos (GLIBC / Qt_6.x / Qt_5.x) sem erro
bin_resolves_cleanly() {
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

launch_qt6() {
  local bin="${APP_DIR}/AssProgrammer"
  [[ -x "$bin" ]] || return 1
  if bin_resolves_cleanly "$bin" "${APP_DIR}/lib"; then
    exec "$bin" "${PASS_ARGS[@]}"
  elif bin_resolves_cleanly "$bin" "${APP_DIR}/lib-bundled"; then
    export LD_LIBRARY_PATH="${APP_DIR}/lib-bundled${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}"
    exec "$bin" "${PASS_ARGS[@]}"
  fi
  return 1
}

launch_qt5() {
  local bin="${APP_DIR}/AssProgrammer-qt5"
  [[ -x "$bin" ]] || return 1
  if bin_resolves_cleanly "$bin" "${APP_DIR}/lib"; then
    exec "$bin" "${PASS_ARGS[@]}"
  elif bin_resolves_cleanly "$bin" "${APP_DIR}/lib-bundled"; then
    export LD_LIBRARY_PATH="${APP_DIR}/lib-bundled${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}"
    exec "$bin" "${PASS_ARGS[@]}"
  fi
  return 1
}

if [[ "$FORCE_BACKEND" == "qt5" ]]; then
  launch_qt5
elif [[ "$FORCE_BACKEND" == "qt6" ]]; then
  launch_qt6
else
  # Em distros atuais usa Qt6; em LTS antigas (Ubuntu 22.04 / Debian 12 / Mint 21) cai automaticamente para Qt5
  launch_qt6 || launch_qt5
fi

echo "[ERRO] Nao foi possivel carregar as bibliotecas graficas Qt6 ou Qt5 do AssProgrammer." >&2
echo "Execute o instalador (./install.sh) ou instale 'libqt6pas6' / 'libqt5pas1' e 'libusb-1.0'." >&2
exit 1
