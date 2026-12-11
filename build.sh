#!/usr/bin/env bash
# Gera a ISO do JS OS. Rode como ROOT num Arch Linux (ou VM Arch) com: pacman -S archiso
# Antes, rode ./build-aur.sh como usuario normal.
set -euo pipefail
cd "$(dirname "$0")"; ROOT="$PWD"
[ "$EUID" -ne 0 ] && { echo "Rode como root: sudo ./build.sh"; exit 1; }
# extrai os arquivos do sistema (um unico pacote, imune a falhas de upload)
[ -f jsos-files.tar.gz ] || { echo "ERRO: falta jsos-files.tar.gz no repositorio."; exit 1; }
rm -rf overlay packages; tar xzf jsos-files.tar.gz
[ -d overlay/skel-config ] && [ -d overlay/airootfs ] || { echo "ERRO: jsos-files.tar.gz incompleto."; exit 1; }
[ -d aur-repo ] || { echo "Rode ./build-aur.sh primeiro."; exit 1; }
P="$ROOT/work-profile"; rm -rf "$P" "$ROOT/work" ; cp -r /usr/share/archiso/configs/releng "$P"

# 1) identidade
sed -i 's/^iso_name=.*/iso_name="jsos"/; s/^iso_label=.*/iso_label="JSOS"/; s/^iso_publisher=.*/iso_publisher="JS OS"/; s/^iso_application=.*/iso_application="JS OS Live\/Install"/' "$P/profiledef.sh"

# 2) pacman.conf: multilib (Steam) + repo local
sed -i '/^#\[multilib\]/,/^#Include/ s/^#//' "$P/pacman.conf"
cat >> "$P/pacman.conf" <<EOT

[jsos-local]
SigLevel = Optional TrustAll
Server = file://$ROOT/aur-repo
EOT

# 3) pacotes
grep -vE '^\s*(#|$)' packages/packages.extra >> "$P/packages.x86_64"
echo calamares >> "$P/packages.x86_64"
echo brave-bin >> "$P/packages.x86_64"; echo minecraft-launcher >> "$P/packages.x86_64"; echo modrinth-app-bin >> "$P/packages.x86_64"
# remove o que o JS OS nao usa (deixa mais leve)
sed -i '/^\(openssh\|nvme-cli\|mc\|vim\|nano\|emacs\|zsh\|grml-zsh-config\)$/d' "$P/packages.x86_64" || true
printf 'nano\n' >> "$P/packages.x86_64"
# 3b) remove pacotes que nao existem mais nos repositorios (evita falhar por 1 nome)
if command -v pacman >/dev/null; then
  pacman --config "$P/pacman.conf" -Sy --noconfirm >/dev/null 2>&1 || true
  sort -u "$P/packages.x86_64" | while read -r pkg; do
    [ -z "$pkg" ] && continue
    if pacman --config "$P/pacman.conf" -Si "$pkg" >/dev/null 2>&1; then echo "$pkg"; else echo "AVISO: pacote '$pkg' nao existe, removido" >&2; fi
  done > "$P/pk.tmp"; mv "$P/pk.tmp" "$P/packages.x86_64"
fi

# 4) overlay (scripts, tema, configs)
cp -r overlay/airootfs/. "$P/airootfs/"
install -d "$P/airootfs/home/liveuser/.config" "$P/airootfs/etc/skel/.config"
cp -r overlay/skel-config/. "$P/airootfs/home/liveuser/.config/"
cp -r overlay/skel-config/. "$P/airootfs/etc/skel/.config/"
chmod +x "$P"/airootfs/usr/local/bin/*

# 5) usuario live + autologin
printf 'liveuser:x:1000:1000::/home/liveuser:/bin/bash\n' >> "$P/airootfs/etc/passwd"
printf 'liveuser::14871::::::\n' >> "$P/airootfs/etc/shadow"
printf 'liveuser:x:1000:\nautologin:x:970:liveuser\nnopasswdlogin:x:971:liveuser\n' >> "$P/airootfs/etc/group"
printf 'liveuser:!*::\nautologin:!*::\nnopasswdlogin:!*::\n' >> "$P/airootfs/etc/gshadow"
sed -i 's#^)$#  ["/home/liveuser"]="1000:1000:750"\n  ["/usr/local/bin/jsos-mode"]="0:0:755"\n  ["/usr/local/bin/jsos-mode-root"]="0:0:755"\n)#' "$P/profiledef.sh"

# 6) servicos
W="$P/airootfs/etc/systemd/system"; mkdir -p "$W/multi-user.target.wants" "$W/bluetooth.target.wants"
ln -sf /usr/lib/systemd/system/NetworkManager.service "$W/multi-user.target.wants/NetworkManager.service"
ln -sf /usr/lib/systemd/system/bluetooth.service "$W/bluetooth.target.wants/bluetooth.service"
ln -sf /usr/lib/systemd/system/lightdm.service "$W/display-manager.service"
ln -sf /etc/systemd/system/jsos-av.service "$W/multi-user.target.wants/jsos-av.service"
ln -sf /usr/lib/systemd/system/systemd-resolved.service "$W/multi-user.target.wants/systemd-resolved.service"

# 7) gera a ISO
mkarchiso -v -w "$ROOT/work" -o "$ROOT/out" "$P"
echo "ISO pronta em: $ROOT/out"
