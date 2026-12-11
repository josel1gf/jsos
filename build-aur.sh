#!/usr/bin/env bash
# Compila os pacotes do AUR (Calamares, Brave, Minecraft Launcher, Modrinth) num repo local.
# Rode como USUARIO NORMAL (nao root) num Arch Linux com: base-devel git
set -euo pipefail
[ "$EUID" -eq 0 ] && { echo "Rode como usuario normal, nao root."; exit 1; }
cd "$(dirname "$0")"
REPO="$PWD/aur-repo"; mkdir -p "$REPO" aur-src
while read -r pkg; do
  [[ -z "$pkg" || "$pkg" == \#* ]] && continue
  echo "==> $pkg"
  [ -d "aur-src/$pkg" ] || git clone "https://aur.archlinux.org/$pkg.git" "aur-src/$pkg"
  ( cd "aur-src/$pkg" && makepkg -sf --noconfirm --needed && cp -f ./*.pkg.tar.* "$REPO"/ )
done <<'LISTA'
calamares
brave-bin
minecraft-launcher
modrinth-app-bin
LISTA
repo-add "$REPO/jsos-local.db.tar.gz" "$REPO"/*.pkg.tar.*
echo "Repo local pronto em $REPO"
