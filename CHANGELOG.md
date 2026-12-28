# Changelog — AssProgrammer (Linux)

Todas as mudanças relevantes deste projeto são documentadas neste arquivo.
O formato segue [Keep a Changelog](https://keepachangelog.com/pt-BR/1.1.0/) e [Semantic Versioning](https://semver.org/lang/pt-BR/).

---

## [1.0.0] - 2026-12-28

### Adicionado
- **Porte nativo completo para Linux (`x86_64`)**: compilado em Free Pascal / Lazarus LCL (Qt6 primário + fallback automático Qt5) sem necessidade de Wine.
- **Comunicação USB nativa (`libusb-1.0`)**: suporte direto a gravadoras **CH341A (`1a86:5512`)**, CH347, USBasp, AVRISP mkII, Arduino ISP e FT232H com *auto-detach* automático de módulos do kernel (`ch341`, `spi-ch341`).
- **Botão `Verificar`**: detecção automática de chips SPI (`0x9F`, `0x90`, `0xAB`, `0x15`) e I2C (`0xA0..0xAE`) com seleção interativa em `ChipSearchForm`.
- **Suporte SPI 3-Byte e 4-Byte (16 MB – 256 MB+)**: `EN4B (0xB7)` / `EX4B (0xE9)`, `4READ (0x13)` / `4PP (0x12)`, reset de `EAR (0xC5)`, *stacked-die* (`W25M512JV`) e banco `chiplist.xml` com 990 chips (151 de 16 MB a 256 MB).
- **Atualizador automático via GitHub Releases (`sistemasistec/AssProgrammer`)**: verificação automática opcional na inicialização, checagem manual em **Opções → Verificar atualizações agora (GitHub)...**, validação obrigatória de **SHA-256** e CLI `assprogrammer --check-update` / `--update`.
- **Portabilidade universal Linux**: script launcher (`assprogrammer-run.sh`) compatível com X11, Wayland, KDE, GNOME, MATE, XFCE, Cinnamon e kernels Normal/LTS/Zen, além de instalador multi-distro (`apt`, `pacman`, `dnf`, `zypper`) com regras `udev`.
- **12 idiomas completos (140 chaves cada)**: Português (BR/PT), English, Español, Français, Italiano, Polski, Türkçe, Русский, Japanese, Chinese Simplified e Chinese Traditional, com rótulos legíveis no menu mesmo sem fontes CJK instaladas.

### Corrigido
- **CS idle alto em `ch341hw.pas`**: inicialização/finalização correta dos pinos CS0..CS2 para leitura a frio confiável.
- **Apagamento confiável em adaptadores 1.8V (`0xC7` → `0xD8`)**: verificação automática pós-`0xC7` por setores de 4 KB e fallback automático de apagamento por blocos de 64 KB (`0xD8`) quando ocorre *brown-out* em 1.8V.
- **Blank Check a partir de `0x000000`**: correção em `VerifyFlash(BlankCheck)` para iniciar sempre do endereço zero.
- **Scripts de instalação e execução (`install.sh` / `assprogrammer-run.sh`)**: corrigido `SIGPIPE` sob `set -o pipefail` ao inspecionar bibliotecas via `ldd -r` e `ldconfig -p`.
