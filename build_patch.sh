#!/usr/bin/env bash
set -e

# ============================================================
#  FarmAndCharm — Patch & Build Script
#  Compatibilidade: Create Aeronautics (getRarity crash fix)
# ============================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUILD_DIR="$SCRIPT_DIR/FarmAndCharm-patched"
PATCH_FABRIC="$SCRIPT_DIR/patch/fabric/ItemStackMixin.java"
PATCH_NEOFORGE="$SCRIPT_DIR/patch/neoforge/ItemStackMixin.java"

# ── 1. Localizar Java 21 ─────────────────────────────────────
echo ""
echo "==> [1/4] Localizando Java 21..."

find_java21() {
  # 1. Tenta o java ja no PATH
  if command -v java &>/dev/null; then
    local v
    v=$(java -version 2>&1 | grep -oP '(?<=version ")(\d+)' | head -1)
    if [ "${v:-0}" -ge 21 ] 2>/dev/null; then
      echo "$(dirname "$(dirname "$(command -v java)")")"
      return 0
    fi
  fi

  # 2. Candidatos comuns no Windows (Git Bash usa /c/ para C:\)
  local candidates=(
    "/c/Program Files/Java/jdk-21"
    "/c/Program Files/Eclipse Adoptium/jdk-21"
    "/c/Program Files/Eclipse Adoptium/jre-21"
    "/c/Program Files/Microsoft/jdk-21"
    "/c/Program Files/Zulu/zulu-21"
    "/c/Program Files/OpenJDK/jdk-21"
    "/c/Program Files (x86)/Java/jdk-21"
  )

  for pattern in "${candidates[@]}"; do
    for dir in ${pattern}*; do
      local java_exe="$dir/bin/java.exe"
      [ -f "$java_exe" ] || continue
      local v
      v=$("$java_exe" -version 2>&1 | grep -oP '(?<=version ")(\d+)' | head -1)
      if [ "${v:-0}" -ge 21 ] 2>/dev/null; then
        echo "$dir"; return 0
      fi
    done
  done

  # 3. Busca em todos os subdiretorios de Program Files (ate 4 niveis)
  for base in "/c/Program Files" "/c/Program Files (x86)"; do
    while IFS= read -r java_exe; do
      local v
      v=$("$java_exe" -version 2>&1 | grep -oP '(?<=version ")(\d+)' | head -1)
      if [ "${v:-0}" -ge 21 ] 2>/dev/null; then
        echo "$(dirname "$(dirname "$java_exe")")"; return 0
      fi
    done < <(find "$base" -maxdepth 5 -name "java.exe" 2>/dev/null)
  done

  return 1
}

JAVA_HOME_FOUND=$(find_java21 || true)

if [ -z "$JAVA_HOME_FOUND" ]; then
  echo ""
  echo "  ERRO: Java 21 nao encontrado automaticamente."
  echo ""
  echo "  Opcoes:"
  echo "  1) Instale em: https://adoptium.net/temurin/releases/?version=21"
  echo "     (escolha Windows x64, JDK 21, .msi)"
  echo ""
  echo "  2) Ou defina o caminho manualmente antes de rodar:"
  echo "       export JAVA_HOME=\"/c/Program Files/Java/jdk-21.X.X\""
  echo "       bash build_patch.sh"
  exit 1
fi

export JAVA_HOME="$JAVA_HOME_FOUND"
export PATH="$JAVA_HOME/bin:$PATH"
echo "    Java encontrado: $JAVA_HOME"
java -version 2>&1 | head -1 | sed 's/^/    /'

# ── 2. Clonar repositório ────────────────────────────────────
echo ""
echo "==> [2/4] Clonando FarmAndCharm (branch 1.21.1)..."

if [ -d "$BUILD_DIR" ]; then
  echo "    Pasta ja existe, pulando clone."
else
  git clone --depth 1 --branch 1.21.1 \
    https://github.com/Let-s-Do-Collection/FarmAndCharm.git \
    "$BUILD_DIR"
fi

# ── 3. Aplicar patches ───────────────────────────────────────
echo ""
echo "==> [3/4] Aplicando patches..."

FABRIC_TARGET="$BUILD_DIR/fabric/src/main/java/net/satisfy/farm_and_charm/fabric/core/mixin/ItemStackMixin.java"
NEOFORGE_TARGET="$BUILD_DIR/neoforge/src/main/java/net/satisfy/farm_and_charm/neoforge/core/mixin/ItemStackMixin.java"

cp "$PATCH_FABRIC"   "$FABRIC_TARGET"
echo "    Fabric   — ItemStackMixin.java substituido"
cp "$PATCH_NEOFORGE" "$NEOFORGE_TARGET"
echo "    NeoForge — ItemStackMixin.java substituido"

# ── 4. Bu