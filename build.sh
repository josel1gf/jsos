#!/usr/bin/env bash
# ============================================================
# JS OS — Gera a ISO
# Rode como ROOT num Arch Linux (ou VM) com archiso instalado:
#   pacman -S --needed archiso
# Antes de rodar este script:
#   1. ./build-aur.sh   (como usuário normal)
#   2. Coloque o jsos-files.tar.gz (ou jsos-improved.tar.gz) nesta pasta
# ============================================================
set -euo pipefail

cd "$(dirname "$0")"
ROOT="$PWD"

if [[ "$EUID" -ne 0 ]]; then
  echo "Erro: rode como root →  sudo ./build.sh"
  exit 1
fi

# ---------- 0. Arquivos do sistema ----------
FILES_TAR=""
for candidate in jsos-improved.tar.gz jsos-files.tar.gz; do
  if [[ -f "$candidate" ]]; then
    FILES_TAR="$candidate"
    break
  fi
done

if [[ -z "$FILES_TAR" ]]; then
  echo "ERRO: não encontrei jsos-improved.tar.gz nem jsos-files.tar.gz"
  exit 1
fi

echo "==> Usando overlay: $FILES_TAR"
rm -rf overlay packages
tar xzf "$FILES_TAR"

if [[ ! -d overlay/skel-config || ! -d overlay/airootfs ]]; then
  echo "ERRO: $FILES_TAR está incompleto (falta overlay/skel-config ou airootfs)."
  exit 1
fi

if [[ ! -d aur-repo ]]; then
  echo "ERRO: pasta aur-repo não existe. Rode ./build-aur.sh primeiro (como usuário normal)."
  exit 1
fi

# ---------- 1. Profile base (releng) ----------
P="$ROOT/work-profile"
rm -rf "$P" "$ROOT/work"
cp -a /usr/share/archiso/configs/releng "$P"

# ---------- 2. Identidade da ISO ----------
sed -i \
  -e 's/^iso_name=.*/iso_name="jsos"/' \
  -e 's/^iso_label=.*/iso_label="JSOS"/' \
  -e 's/^iso_publisher=.*/iso_publisher="JS OS"/' \
  -e 's/^iso_application=.*/iso_application="JS OS Live\/Install"/' \
  "$P/profiledef.sh"

# ---------- 3. pacman.conf (multilib + repo local) ----------
# Habilita multilib (necessário pro Steam e libs 32-bit)
sed -i '/^#\[multilib\]/,/^#Include/ s/^#//' "$P/pacman.conf"

cat >> "$P/pacman.conf" <<EOT

[jsos-local]
SigLevel = Optional TrustAll
Server = file://$ROOT/aur-repo
EOT

# ---------- 4. Lista de pacotes ----------
# Pacotes extras do JS OS
if [[ -f packages/packages.extra ]]; then
  grep -vE '^\s*(#|$)' packages/packages.extra >> "$P/packages.x86_64"
fi

# Pacotes AUR
echo "calamares"           >> "$P/packages.x86_64"
echo "brave-bin"           >> "$P/packages.x86_64"
echo "minecraft-launcher"  >> "$P/packages.x86_64"
echo "modrinth-app-bin"    >> "$P/packages.x86_64"

# Remove pacotes pesados/desnecessários do releng padrão
sed -i -E '/^(openssh|nvme-cli|mc|vim|emacs|zsh|grml-zsh-config)$/d' "$P/packages.x86_64" || true

# Garante nano (leve) e remove duplicatas
printf 'nano\n' >> "$P/packages.x86_64"
sort -u "$P/packages.x86_64" -o "$P/packages.x86_64"

# Remove pacotes que não existem mais nos repositórios (evita falha por 1 nome)
if command -v pacman >/dev/null; then
  pacman --config "$P/pacman.conf" -Sy --noconfirm >/dev/null 2>&1 || true
  while read -r pkg; do
    [[ -z "$pkg" ]] && continue
    if pacman --config "$P/pacman.conf" -Si "$pkg" >/dev/null 2>&1; then
      echo "$pkg"
    else
      echo "AVISO: pacote '$pkg' não encontrado, removido da lista" >&2
    fi
  done < "$P/packages.x86_64" > "$P/pk.tmp"
  mv "$P/pk.tmp" "$P/packages.x86_64"
fi

# ---------- 5. Overlay (scripts, tema, configs) ----------
cp -a overlay/airootfs/. "$P/airootfs/"

# Configurações do usuário (liveuser + skel para instalações futuras)
install -d "$P/airootfs/home/liveuser/.config"
install -d "$P/airootfs/etc/skel/.config"
cp -a overlay/skel-config/. "$P/airootfs/home/liveuser/.config/"
cp -a overlay/skel-config/. "$P/airootfs/etc/skel/.config/"

# Permissões dos scripts
chmod 755 "$P"/airootfs/usr/local/bin/*

# Scripts que precisam de root
chmod 755 "$P/airootfs/usr/local/bin/jsos-mode-root" 2>/dev/null || true

# ---------- 6. Usuário live + autologin ----------
printf 'liveuser:x:1000:1000::/home/liveuser:/bin/bash\n' >> "$P/airootfs/etc/passwd"
printf 'liveuser::14871::::::\n'                           >> "$P/airootfs/etc/shadow"
printf 'liveuser:x:1000:\nautologin:x:970:liveuser\nnopasswdlogin:x:971:liveuser\n' >> "$P/airootfs/etc/group"
printf 'liveuser:!*::\nautologin:!*::\nnopasswdlogin:!*::\n' >> "$P/airootfs/etc/gshadow"

# Ajustes no profiledef.sh (permissões especiais)
sed -i 's#^)$#  ["/home/liveuser"]="1000:1000:750"\n  ["/usr/local/bin/jsos-mode"]="0:0:755"\n  ["/usr/local/bin/jsos-mode-root"]="0:0:755"\n  ["/usr/local/bin/jsos-blacklist"]="0:0:755"\n  ["/usr/local/bin/jsos-optimize"]="0:0:755"\n)#' "$P/profiledef.sh"

# ---------- 7. Serviços ----------
W="$P/airootfs/etc/systemd/system"
mkdir -p "$W/multi-user.target.wants" "$W/bluetooth.target.wants"

ln -sf /usr/lib/systemd/system/NetworkManager.service   "$W/multi-user.target.wants/NetworkManager.service"
ln -sf /usr/lib/systemd/system/bluetooth.service        "$W/bluetooth.target.wants/bluetooth.service"
ln -sf /usr/lib/systemd/system/lightdm.service           "$W/display-manager.service"
ln -sf /usr/lib/systemd/system/systemd-resolved.service "$W/multi-user.target.wants/systemd-resolved.service"

# Serviço do antivírus do JS OS (se existir)
if [[ -f "$P/airootfs/etc/systemd/system/jsos-av.service" ]]; then
  ln -sf /etc/systemd/system/jsos-av.service "$W/multi-user.target.wants/jsos-av.service"
fi

# ---------- 8. Gera a ISO ----------
echo "==> Gerando ISO (isso demora)..."
mkarchiso -v -w "$ROOT/work" -o "$ROOT/out" "$P"

echo ""
echo "✓ ISO pronta em: $ROOT/out"
ls -lh "$ROOT/out"/*.iso 2>/dev/null || true
