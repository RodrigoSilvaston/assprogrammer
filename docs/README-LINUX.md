# AssProgrammer (v1.0.0) — Guia Rápido Linux (`x86_64`)

Recompilação nativa para Linux do **AssProgrammer** original, com comunicação USB direta via **`libusb-1.0`**, suporte a endereçamento SPI **3-byte e 4-byte (16 MB – 256 MB)**, 12 idiomas completos, atualização automática via GitHub Releases (`sistemasistec/AssProgrammer`), suporte a **X11 / Wayland**, **KDE / GNOME / MATE / XFCE / Cinnamon** e kernels **Normal / LTS / Zen**.

## Instalação / Atualização via `.tar.xz`

```bash
tar -xJf AssProgrammer-v1.0.0-linux-x86_64.tar.xz
cd AssProgrammer-linux-x86_64
./install.sh
```

- Preserva suas configurações em `~/.config/assprogrammer/settings.xml`.
- Configura `/etc/udev/rules.d/99-ch341a-assprogrammer.rules` para acesso à CH341A (`1a86:5512`) sem `root`.

## Execução e Atualização

- Terminal: `assprogrammer` (ou `assprogrammer --qt5` / `assprogrammer --qt6`)
- Menu de aplicativos: **AssProgrammer**
- Verificar atualização manualmente: menu **Opções → Verificar atualizações agora (GitHub)...** ou `assprogrammer --update`

## Desinstalação

```bash
sudo /opt/assprogrammer/uninstall.sh
# Com --purge para remover também ~/.config/assprogrammer:
sudo /opt/assprogrammer/uninstall.sh --purge
```
