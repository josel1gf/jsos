#!/usr/bin/env bash
# ============================================================
# JS OS — Compila pacotes do AUR em repositório local
# Rode como USUÁRIO NORMAL (não root) num Arch Linux com:
#   pacman -S --needed base-devel git
# ============================================================
set -euo pipefail

if [[ "$EUID" -eq 0 ]]; then
  echo "Erro: rode como usuário normal, NÃO como root."
  exit 1
fi

cd "$(dirname "$0")"
REPO="$PWD/aur-repo"
SRC="$PWD/aur-src"
mkdir -p "$REPO" "$SRC"

# Lista de pacotes AUR necessários
PKGS=(
  calamares
  brave-bin
  minecraft-launcher
  modrinth-app-bin
  # Descomente se quiser o Prism Launcher (melhor suporte a mods):
  # prismlauncher-bin
)

for pkg in "${PKGS[@]}"; do
  echo "==> Construindo: $pkg"
  if [[ ! -d "$SRC/$pkg" ]]; then
    git clone --depth 1 "https://aur.archlinux.org/$pkg.git" "$SRC/$pkg"
  else
    (cd "$SRC/$pkg" && git pull --ff-only || true)
  fi

  (
    cd "$SRC/$pkg"
    # Limpa builds antigos parciais
    rm -f ./*.pkg.tar.* 2>/dev/null || true
    makepkg -sf --noconfirm --needed
    cp -f ./*.pkg.tar.zst "$REPO"/ 2>/dev/null || cp -f ./*.pkg.tar.xz "$REPO"/ 2>/dev/null || true
  )
done

# Atualiza o banco do repositório local
rm -f "$REPO"/jsos-local.db* "$REPO"/jsos-local.files* 2>/dev/null || true
repo-add "$REPO/jsos-local.db.tar.gz" "$REPO"/*.pkg.tar.* 

echo ""
echo "✓ Repo local pronto em: $REPO"
ls -lh "$REPO"/*.pkg.tar.* 2>/dev/null || echo "(nenhum pacote encontrado)"
