# AssProgrammer — Gravador Nativo Linux de BIOS & EEPROM (CH341A / SPI / I2C / Microwire)

> **Recompilação nativa para Linux (`v1.0.0`)** do **AssProgrammer** original, portada para Free Pascal / Lazarus LCL com comunicação USB direta via **`libusb-1.0`**, suporte a 12 idiomas e atualização automática pelo GitHub Releases (`sistemasistec/AssProgrammer`).

---

## Sobre o Projeto

O **AssProgrammer** mantém a interface prática e os recursos completos da versão original, trazendo portabilidade nativa para qualquer Linux (`x86_64`) — **sem Wine** — com correções importantes validadas em hardware real:

- **Interface nativa Linux (Qt6 com fallback automático Qt5)**: layout responsivo, tema claro/escuro automático, editor hexadecimal (`MPHexEditorEx`), editor de Status Registers (`SREG1 / SREG2 / SREG3`) e editor/executor de scripts Pascal.
- **Multilíngue completo (12 idiomas prontos)**: Português (BR e PT), English, Español, Français, Italiano, Polski, Türkçe, Русский, Japanese (日本語), Chinese Simplified (简体中文) e Chinese Traditional (繁體中文).
- **Atualização automática pelo GitHub (`sistemasistec/AssProgrammer`)**:
  - Verificação em segundo plano ao iniciar (configurável em **Opções → Verificar atualizações ao iniciar**) ou manual em **Opções → Verificar atualizações agora (GitHub)...**
  - Validação criptográfica **SHA-256** obrigatória antes de aplicar qualquer pacote baixado do GitHub Releases.
  - Também disponível via terminal com `assprogrammer --check-update` e `assprogrammer --update`.
- **Botão `Verificar` inteligente**: detecta automaticamente o chip inserido na gravadora via SPI (`0x9F`, `0x90`, `0xAB`, `0x15`) ou barramento I2C (`0xA0..0xAE`) e lista os modelos compatíveis para seleção rápida.
- **Suporte completo a chips de 16 MB a 256 MB+ (3-Byte e 4-Byte Addressing)**:
  - Endereçamento SPI **24-bit** e **32-bit** (`EN4B 0xB7` / `EX4B 0xE9`), comandos `4READ (0x13)` / `4PP (0x12)` (Cypress/Spansion), reset de `EAR (0xC5)` e suporte a memórias *stacked-die* (`W25M512JV`).
  - Banco `chiplist.xml` ampliado com **990 chips** (incluindo **151 chips de 16 MB a 256 MB** em **3.3V** e **1.8V**).
- **Robustez real para adaptadores 1.8V na CH341A**:
  - Controle explícito de CS idle alto antes das transações SPI.
  - Temporização segura de `0xC7` (Chip Erase) com verificação de setores de 4 KB e **fallback automático para apagamento por blocos de 64 KB (`0xD8`)** caso o chip aborte por queda de tensão no adaptador 1.8V.
- **Sem precisar rodar como `root`**:
  - Regras `udev` (`MODE="0666"`, `GROUP="plugdev"`, `TAG+="uaccess"`) para **CH341A (`1a86:5512`)**, **CH347**, **USBasp**, **AVRISP mkII** e **FT232H**, além de *auto-detach* de drivers de kernel (`ch341` / `spi-ch341`).

---

## Compatibilidade no Linux

| Camada | Compatibilidade |
|---|---|
| **Distribuições (`x86_64`)** | Ubuntu (`22.04+`), Debian (`12+`), Linux Mint (`21+`), Pop!\_OS, Fedora (`38+`), Arch Linux, Manjaro, CachyOS, EndeavourOS, openSUSE |
| **Servidor Gráfico** | **X11 (Xorg)** e **Wayland** (XWayland `xcb` estável ou `wayland` puro automático) |
| **Ambientes Desktop** | **KDE Plasma**, **GNOME**, **MATE**, **XFCE**, **Cinnamon**, LXQt, i3, Sway, Hyprland |
| **Kernels Linux** | **Normal** (genérico), **LTS**, **Linux Zen**, Liquorix, CachyOS |
| **Gravadoras USB** | CH341A (`1a86:5512`), CH347T/F, USBasp, AVRISP mkII, Arduino ISP, FT232H |

---

## Como Instalar (a partir do `.tar.xz`)

### 1. Baixar e extrair o pacote
Baixe `AssProgrammer-v1.0.0-linux-x86_64.tar.xz` na aba [Releases](https://github.com/sistemasistec/AssProgrammer/releases) e extraia no terminal:

```bash
tar -xJf AssProgrammer-v1.0.0-linux-x86_64.tar.xz
cd AssProgrammer-linux-x86_64
```

*(Opcional)* Confira a integridade do pacote usando `SHA256SUMS.txt` ou `.sha256`:

```bash
sha256sum -c SHA256SUMS.txt
```

### 2. Executar o instalador (`install.sh`)

```bash
./install.sh
```

O `install.sh` realiza tudo automaticamente:
1. Detecta instalações anteriores (`AssProgrammer`, `AsProgrammer`, etc.), perguntando se deseja instalar ou atualizar preservando suas configurações em `~/.config/assprogrammer/settings.xml`.
2. Instala dependências nativas (`libusb-1.0`, Qt6 + `qt6pas` ou fallback automático Qt5 + `qt5pas` + Wayland/X11) via `apt`, `pacman`, `dnf` ou `zypper`.
3. Instala o programa em `/opt/assprogrammer`, cria os comandos `assprogrammer` e `assprogrammer-update`, e registra o atalho **AssProgrammer** no menu.
4. Configura o acesso USB sem `root` em `/etc/udev/rules.d/99-ch341a-assprogrammer.rules` e recarrega o `udevadm`.

> **Dica:** use `./install.sh -y` para instalação automática ou `./install.sh --check` para validar a instalação e a CH341A conectada.

### 3. Executar

- Menu de aplicativos: procure por **AssProgrammer**
- Terminal:
  ```bash
  assprogrammer
  ```
- Checar ou instalar atualização via terminal:
  ```bash
  assprogrammer --check-update
  assprogrammer --update
  ```

---

## Como Testar o Reconhecimento da CH341A

1. Conecte a gravadora CH341A na porta USB com o **jumper nos pinos 1-2** (modo programador SPI/I2C).
2. Confirme no terminal:
   ```bash
   lsusb | grep 1a86
   ./install.sh --check
   ```
   Saída esperada: `1a86:5512 QinHeng Electronics CH341 in EPP/MEM/I2C mode`.
3. Abra o **AssProgrammer**, selecione `Gravadora -> CH341` e clique em **`Verificar`**.

---

## Desinstalação

```bash
sudo /opt/assprogrammer/uninstall.sh
# ou:
assprogrammer-uninstall
# Para remover também ~/.config/assprogrammer:
sudo /opt/assprogrammer/uninstall.sh --purge
```

---

## Versionamento e Releases (SemVer)

Este projeto segue **Semantic Versioning (`MAJOR.MINOR.PATCH+BUILD`)** controlado pelo arquivo `VERSION` (`src/appversion.pas`) e automatizado por `historico/Scripts/gerar-release.sh` e `historico/Scripts/publicar-no-github.sh`.

```text
Github/Repositorio/
├── VERSION       # Fonte única da versão (ex.: 1.0.0+1)
├── CHANGELOG.md  # Histórico de mudanças por release
├── assets/       # Diagramas de ligação (SPI, I2C, Microwire, FT232H, CH347, KB9012)
├── data/         # chiplist.xml e settings.xml padrão
├── docs/         # Documentação complementar Linux
├── packaging/    # build-tarball.sh, install.sh, uninstall.sh, assprogrammer-run.sh, assprogrammer-update.sh, .desktop e udev
├── scripts/      # Scripts Pascal de exemplo
└── src/          # Código-fonte Free Pascal / Lazarus LCL (Qt6 + Qt5) e traduções (.po)
```
