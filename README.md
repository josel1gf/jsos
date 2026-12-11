# JS OS

Sistema baseado em Arch Linux, feito para ser leve (XFCE enxuto em X11, ~500-700 MB de RAM em repouso),
compativel com jogos (Steam/Proton, Vulkan RADV, Gamemode, MangoHud, Gamescope), Discord e OBS.

## Como gerar a ISO (num Arch Linux ou VM Arch, com internet)
    sudo pacman -S --needed archiso base-devel git
    ./build-aur.sh        # como usuario normal: compila Calamares, Brave, Minecraft Launcher, Modrinth
    sudo ./build.sh       # gera out/jsos-*.iso
Teste primeiro em VM (QEMU/VirtualBox) antes de gravar em pendrive.

## O que vem pronto
| Item | Detalhe |
|---|---|
| Kernel | `linux` (mais recente do Arch, 6.x/7.x) + sysctl de jogos, BBR, zram (zstd) |
| Drivers | AMD (amdgpu+Mesa+RADV) e Intel ja inclusos. NVIDIA: `jsos-drivers` instala nvidia-open no 1o login |
| Rede | NetworkManager (Wi-Fi) + BlueZ/Blueman (Bluetooth) + firmwares e microcodigo |
| Audio | PipeWire (+ pulse/alsa/jack) |
| Jogos | Steam, Gamemode, MangoHud, Gamescope, Minecraft Launcher, Modrinth |
| Apps | Brave, Discord, OBS (com replay buffer no lugar do Medal), VS Code, Claude (web app via Brave) |
| Instalador | Calamares |

## Comandos do JS OS
    jsos-mode game|performance|economy|status   # ou botoes na Central JS OS
    jsos-center                                  # central grafica
    jsos-monitor                                 # CPU/GPU/RAM/zram/disco/rede
    jsos-bench cpu|ram|cache|gpu|disk|net|all    # benchmarks e stress
    jsos-drivers                                 # detecta GPU e instala driver
    jsos-vpn server-init --endpoint IP | add-peer NOME | import ARQ | up | down | status | killswitch on|off
    jsos-av scan [PASTA] [--quarantine] | watch | list | restore ID | update --hashes ARQ | status

## Modos
- **Jogo:** governor performance, GPU em `high`, compositor off, gamemoded, DPMS off, sem tumbler.
- **Desempenho:** performance + efeitos visuais ligados.
- **Economia:** CPU em powersave limitada a 60% do clock, GPU em `low`, brilho 40%, compositor off;
  em notebook tambem volume 40% e 1280x720. O `jsos-freeze` pausa (SIGSTOP) tudo que nao esta em foco.
  Congelar com salvamento em SSD (CRIU) e undervolt dependem do hardware e ficam como proxima etapa
  (notebook: `ryzenadj` para Ryzen mobile).

## Limites conhecidos (seja honesto com voce mesmo)
- Este projeto **nao foi compilado em ISO** nem testado em boot real. Espere ajustar detalhes no primeiro build.
- **JS VPN** usa o protocolo WireGuard; o JS OS escreve o gerenciador, o servidor, o kill switch e o DNS.
  Criptografia propria nao e segura. Precisa de um servidor seu (VPS) com `jsos-vpn server-init`.
- **JS Shield** e um antivirus escrito do zero e funcional, mas comeca com base minima. Ele so e forte com
  assinaturas: importe listas de hashes com `jsos-av update`. Nao substitui bom senso.
- **Medal** nao tem cliente Linux oficial; **Claude** nao tem app oficial Linux (usa a versao web).
