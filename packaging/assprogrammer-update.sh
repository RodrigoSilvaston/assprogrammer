#!/usr/bin/env bash
# Atualizador CLI do AssProgrammer via GitHub Releases (sistemasistec/AssProgrammer)
set -euo pipefail

SELF_PATH="$(readlink -f "${BASH_SOURCE[0]}")"
APP_DIR="$(cd "$(dirname "${SELF_PATH}")" && pwd)"

REPO="${ASSPROGRAMMER_GITHUB_REPO:-sistemasistec/AssProgrammer}"
MODE="check"
for arg in "$@"; do
  case "$arg" in
    --apply|--update) MODE="apply" ;;
    --check|--check-update) MODE="check" ;;
  esac
done

LOCAL_VER="1.0.0"
if [[ -f "${APP_DIR}/VERSION" ]]; then
  RAW_V="$(tr -d '[:space:]' < "${APP_DIR}/VERSION")"
  LOCAL_VER="${RAW_V%%+*}"
fi

API_URL="https://api.github.com/repos/${REPO}/releases/latest"
TMP_JSON="$(mktemp /tmp/assprog-rel-XXXXXX.json)"
trap 'rm -f "${TMP_JSON:-}"' EXIT

HTTP_CODE="$(curl -sSL -m 15 -w '%{http_code}' -o "$TMP_JSON" \
  -H "Accept: application/vnd.github+json" \
  -H "User-Agent: AssProgrammer/${LOCAL_VER}" \
  "$API_URL" || echo "000")"

if [[ "$HTTP_CODE" == "404" ]]; then
  echo "[INFO] Nenhuma release publicada encontrada em https://github.com/${REPO}/releases (versao atual: v${LOCAL_VER})."
  exit 0
elif [[ "$HTTP_CODE" != "200" ]]; then
  echo "[ERRO] Falha ao consultar GitHub API (HTTP ${HTTP_CODE}) para ${REPO}." >&2
  exit 1
fi

PARSED="$(python3 - "$TMP_JSON" "$LOCAL_VER" <<'PYEOF'
import json, re, sys

data = json.load(open(sys.argv[1], encoding="utf-8"))
local_ver = sys.argv[2]

def ver_tuple(v):
    v = v.strip().lstrip("vV").split("+")[0].split("-")[0]
    nums = [int(x) for x in re.findall(r"\d+", v)[:3]]
    while len(nums) < 3:
        nums.append(0)
    return tuple(nums)

tag = data.get("tag_name", "")
remote_ver = tag.lstrip("vV").split("+")[0]
tar_url = tar_name = sum_url = digest = ""
for a in data.get("assets", []):
    name = a.get("name", "")
    url = a.get("browser_download_url", "")
    nl = name.lower()
    if nl.endswith(".tar.xz") and not nl.endswith(".sha256"):
        if "x86_64" in nl or not tar_url:
            tar_url, tar_name = url, name
            d = (a.get("digest") or "").lower()
            if d.startswith("sha256:"):
                digest = d[7:]
    elif "sha256sums" in nl or nl.endswith(".sha256"):
        if not sum_url or "sha256sums" in nl:
            sum_url = url

has_upd = "1" if tag and ver_tuple(remote_ver) > ver_tuple(local_ver) else "0"
print(f"{has_upd}\t{tag}\t{remote_ver}\t{tar_name}\t{tar_url}\t{sum_url}\t{digest}")
PYEOF
)"

IFS=$'\t' read -r HAS_UPD TAG REMOTE_VER TAR_NAME TAR_URL SUM_URL ASSET_DIGEST <<< "$PARSED"

if [[ "$HAS_UPD" != "1" ]]; then
  echo "[OK] AssProgrammer v${LOCAL_VER} ja esta atualizado (${REPO})."
  exit 0
fi

echo "[NOVA VERSAO] Disponivel em ${REPO}: ${TAG} (instalada: v${LOCAL_VER})"
echo "  Pacote: ${TAR_NAME}"

if [[ "$MODE" != "apply" ]]; then
  echo "Execute 'assprogrammer --update' (ou pelo menu Opcoes -> Verificar atualizacoes) para instalar."
  exit 0
fi

if [[ -z "$TAR_URL" ]]; then
  echo "[ERRO] Nenhum asset .tar.xz encontrado na release ${TAG}." >&2
  exit 1
fi

UPD_DIR="/tmp/assprogrammer-update"
rm -rf "$UPD_DIR" && mkdir -p "$UPD_DIR"
TAR_PATH="${UPD_DIR}/${TAR_NAME}"

echo "[INFO] Baixando ${TAR_URL}..."
curl -fsSL -L --max-time 120 -o "$TAR_PATH" "$TAR_URL"

EXPECTED_SHA="$ASSET_DIGEST"
if [[ -n "$SUM_URL" ]]; then
  curl -fsSL -L --max-time 30 -o "${UPD_DIR}/SHA256SUMS.txt" "$SUM_URL" || true
  if [[ -f "${UPD_DIR}/SHA256SUMS.txt" ]]; then
    MATCH_LINE="$(grep -F "$TAR_NAME" "${UPD_DIR}/SHA256SUMS.txt" | head -n 1 || head -n 1 "${UPD_DIR}/SHA256SUMS.txt")"
    CAND_SHA="$(echo "$MATCH_LINE" | awk '{print $1}' | tr '[:upper:]' '[:lower:]')"
    [[ ${#CAND_SHA} -eq 64 ]] && EXPECTED_SHA="$CAND_SHA"
  fi
fi

if [[ -n "$EXPECTED_SHA" ]]; then
  ACTUAL_SHA="$(sha256sum "$TAR_PATH" | awk '{print $1}' | tr '[:upper:]' '[:lower:]')"
  if [[ "$ACTUAL_SHA" != "$EXPECTED_SHA" ]]; then
    echo "[ERRO] Falha na verificacao SHA-256! Esperado=${EXPECTED_SHA} Obtido=${ACTUAL_SHA}" >&2
    exit 1
  fi
  echo "[OK] SHA-256 verificado com sucesso (${ACTUAL_SHA})."
fi

tar -C "$UPD_DIR" -xJf "$TAR_PATH"
INST_SCRIPT="${UPD_DIR}/AssProgrammer-linux-x86_64/install.sh"
if [[ ! -f "$INST_SCRIPT" ]]; then
  echo "[ERRO] install.sh nao encontrado dentro do pacote baixado." >&2
  exit 1
fi

exec bash "$INST_SCRIPT" -y
