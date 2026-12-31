#!/usr/bin/env bash
# skill-butler 一键安装脚本：下载/读取压缩包（不依赖 git），构建 dist 并链接到 Agent 目录。
# 用法：curl -fsSL https://raw.githubusercontent.com/wanderxuhq/skill-butler/main/install.sh | bash
#       bash install.sh [--home DIR] [--ref REF] [--target DIR]... [--force]
set -euo pipefail

REPO="wanderxuhq/skill-butler"
REF="${SKILL_BUTLER_REF:-main}"
HOME_DIR="${SKILL_BUTLER_HOME:-$HOME/.local/share/skill-butler}"
FORCE=0
TARGETS=()

usage() {
  cat <<'EOF'
skill-butler 一键安装脚本（不需要 git，也不需要 Node）

用法：
  curl -fsSL https://raw.githubusercontent.com/wanderxuhq/skill-butler/main/install.sh | bash
  bash install.sh [选项]

选项：
  --home <dir>     安装目录（默认：~/.local/share/skill-butler；也可用 SKILL_BUTLER_HOME）
  --ref <ref>      下载的分支/tag（默认：main；也可用 SKILL_BUTLER_REF）
  --target <dir>   要链接到的 Agent 技能目录，可重复；默认 ~/.agents/skills 以及存在的 ~/.claude/skills、~/.cursor/skills
  --force          目标已有同名真实目录/外部软链时先备份再替换；~/.local/bin/skb 冲突时先备份
  -h, --help       显示本帮助

脚本会下载仓库压缩包到临时目录，复制到安装目录，构建 dist/，软链技能到 Agent 目录，并在 ~/.local/bin/skb 创建 CLI 软链，最后运行 skb doctor。
安装目录若已有同名软链（同一路径重装/升级）会直接沿用；指向其他位置的旧软链需要 --force。
本地执行脚本所在的仓库时，会直接使用本地源码而不是下载。
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --home)
      [ $# -ge 2 ] || { printf '错误：--home 需要一个目录\n' >&2; exit 2; }
      HOME_DIR="$2"
      shift 2
      ;;
    --home=*)
      HOME_DIR="${1#--home=}"
      shift
      ;;
    --ref)
      [ $# -ge 2 ] || { printf '错误：--ref 需要一个值\n' >&2; exit 2; }
      REF="$2"
      shift 2
      ;;
    --ref=*)
      REF="${1#--ref=}"
      shift
      ;;
    --target)
      [ $# -ge 2 ] || { printf '错误：--target 需要一个目录\n' >&2; exit 2; }
      TARGETS+=("$2")
      shift 2
      ;;
    --target=*)
      TARGETS+=("${1#--target=}")
      shift
      ;;
    --force)
      FORCE=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      printf '错误：未知参数 %s\n\n' "$1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

fail() {
  printf '错误：%s\n' "$*" >&2
  exit 1
}

case "$HOME_DIR" in
  /*) ;;
  *) HOME_DIR="$(pwd -P)/$HOME_DIR" ;;
esac

# 1. 找到源码：本地仓库执行时直接用本地源码；管道/单独脚本执行时下载压缩包
SCRIPT_PATH="${BASH_SOURCE[0]:-}"
SCRIPT_DIR=""
if [ -n "$SCRIPT_PATH" ] && [ -f "$SCRIPT_PATH" ]; then
  SCRIPT_DIR="$(cd "$(dirname "$SCRIPT_PATH")" && pwd -P)"
fi

TMP_DIR="$(mktemp -d)"
STAGE=""
trap 'rm -rf "$TMP_DIR" ${STAGE:+"$STAGE"}' EXIT

if [ -n "$SCRIPT_DIR" ] && [ -d "$SCRIPT_DIR/skills" ] && [ -d "$SCRIPT_DIR/bin" ] && [ -f "$SCRIPT_DIR/scripts/dev-link.sh" ]; then
  SRC="$SCRIPT_DIR"
  printf '使用本地源码：%s\n' "$SRC"
else
  URL="${SKILL_BUTLER_TARBALL_URL:-https://github.com/${REPO}/archive/${REF}.tar.gz}"
  ARCHIVE="$TMP_DIR/source.tar.gz"
  printf '下载 %s\n' "$URL"
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL "$URL" -o "$ARCHIVE" || fail "下载失败：$URL"
  elif command -v wget >/dev/null 2>&1; then
    wget -qO "$ARCHIVE" "$URL" || fail "下载失败：$URL"
  else
    fail "需要 curl 或 wget 来下载安装包"
  fi
  mkdir -p "$TMP_DIR/extract"
  tar -xzf "$ARCHIVE" -C "$TMP_DIR/extract" || fail "解压安装包失败"
  SRC="$(find "$TMP_DIR/extract" -mindepth 1 -maxdepth 1 -type d | head -n 1)"
  [ -n "$SRC" ] && [ -d "$SRC/skills" ] && [ -d "$SRC/bin" ] && [ -f "$SRC/scripts/dev-link.sh" ] || fail "下载的压缩包结构不正确（缺少 skills/、bin/ 或 scripts/dev-link.sh）"
fi

if [ -e "$HOME_DIR" ]; then
  if [ "$(cd "$HOME_DIR" && pwd -P)" = "$(cd "$SRC" && pwd -P)" ]; then
    fail "安装目录不能和源码目录相同：$HOME_DIR；请换一个 --home 或直接使用 ./scripts/dev-link.sh"
  fi
fi

# 2. 组装 staging 目录并构建 dist
STAGE="${HOME_DIR}.stage.$$"
rm -rf "$STAGE"
mkdir -p "$STAGE/bin" "$STAGE/scripts" "$STAGE/tools/skb"
cp -R "$SRC/skills" "$STAGE/skills"
cp -R "$SRC/shared" "$STAGE/shared"
cp "$SRC/scripts/dev-link.sh" "$STAGE/scripts/dev-link.sh"
chmod 755 "$STAGE/scripts/dev-link.sh"
if [ -d "$SRC/tools/skb/src" ]; then
  cp -R "$SRC/tools/skb/src" "$STAGE/tools/skb/src"
  cp "$SRC/tools/skb/Cargo.toml" "$STAGE/tools/skb/Cargo.toml"
  [ -f "$SRC/tools/skb/Cargo.lock" ] && cp "$SRC/tools/skb/Cargo.lock" "$STAGE/tools/skb/Cargo.lock"
fi
[ -f "$SRC/README.md" ] && cp "$SRC/README.md" "$STAGE/README.md"

# 自动选择当前平台可用的 skb：先找按平台命名的预编译文件，再试通用 bin/skb，最后用 cargo 编译
os="$(uname -s | tr '[:upper:]' '[:lower:]')"
arch="$(uname -m)"
case "$arch" in arm64|aarch64) arch="aarch64" ;; x86_64|amd64) arch="x86_64" ;; esac
prebuilt=""
for candidate in "$SRC/bin/skb-${os}-${arch}" "$SRC/bin/skb"; do
  if [ -f "$candidate" ] && [ -x "$candidate" ] && "$candidate" --version >/dev/null 2>&1; then
    prebuilt="$candidate"
    break
  fi
done
if [ -n "$prebuilt" ]; then
  cp "$prebuilt" "$STAGE/bin/skb"
  chmod 755 "$STAGE/bin/skb"
else
  printf '使用 cargo 编译当前平台的 skb……\n'
  if command -v cargo >/dev/null 2>&1 && [ -f "$STAGE/tools/skb/Cargo.toml" ]; then
    cargo build --release --quiet --manifest-path "$STAGE/tools/skb/Cargo.toml" || { rm -rf "$STAGE"; fail "cargo 编译 skb 失败"; }
    cp "$STAGE/tools/skb/target/release/skb" "$STAGE/bin/skb"
    chmod 755 "$STAGE/bin/skb"
    rm -rf "$STAGE/tools/skb/target"
  else
    fail "当前平台没有可用的预编译 skb，且未找到 cargo；请安装 Rust 工具链后重试"
  fi
fi
"$STAGE/bin/skb" --root "$STAGE" build || { rm -rf "$STAGE"; fail "构建 dist 失败"; }

# 3. 原子替换安装目录（失败时保留旧目录）
mkdir -p "$(dirname "$HOME_DIR")"
BACKUP=""
if [ -e "$HOME_DIR" ]; then
  BACKUP="${HOME_DIR}.old.$$"
  rm -rf "$BACKUP"
  mv "$HOME_DIR" "$BACKUP" || { rm -rf "$STAGE"; fail "无法备份旧安装目录：$HOME_DIR"; }
fi
if ! mv "$STAGE" "$HOME_DIR"; then
  [ -n "$BACKUP" ] && mv "$BACKUP" "$HOME_DIR"
  fail "无法写入安装目录：$HOME_DIR"
fi
[ -n "$BACKUP" ] && rm -rf "$BACKUP"

# 4. 创建 ~/.local/bin/skb（安全处理已有文件）
BIN_DIR="${XDG_BIN_HOME:-$HOME/.local/bin}"
mkdir -p "$BIN_DIR"
BIN_LINK="$BIN_DIR/skb"
if [ -e "$BIN_LINK" ] || [ -L "$BIN_LINK" ]; then
  current="$(readlink -f "$BIN_LINK" 2>/dev/null || true)"
  desired="$(readlink -f "$HOME_DIR/bin/skb" 2>/dev/null || true)"
  if [ "$current" != "$desired" ]; then
    if [ "$FORCE" = "1" ]; then
      mv "$BIN_LINK" "${BIN_LINK}.bak.$(date +%Y%m%d-%H%M%S)"
      ln -s "$HOME_DIR/bin/skb" "$BIN_LINK"
    else
      printf '提示：%s 已存在（不是本套件的链接），未覆盖；可直接使用 %s/bin/skb，或加 --force 重试\n' "$BIN_LINK" "$HOME_DIR" >&2
    fi
  fi
else
  ln -s "$HOME_DIR/bin/skb" "$BIN_LINK"
fi

# 5. 链接技能到 Agent 目录并检查
link_args=(--no-build)
[ "$FORCE" = "1" ] && link_args+=(--force)
for t in "${TARGETS[@]}"; do link_args+=(--target "$t"); done
"$HOME_DIR/scripts/dev-link.sh" "${link_args[@]}"

doctor_args=()
for t in "${TARGETS[@]}"; do doctor_args+=(--target "$t"); done
"$HOME_DIR/bin/skb" --root "$HOME_DIR" doctor "${doctor_args[@]}" || fail "安装后检查未通过；可运行 $HOME_DIR/bin/skb doctor 查看详情"

printf '\n安装完成：\n'
printf '  套件目录：%s\n' "$HOME_DIR"
printf '  CLI：%s（若 PATH 包含 %s，可直接运行 skb）\n' "$HOME_DIR/bin/skb" "$BIN_DIR"
printf '  入口 skill：ss（旧名 skill-butler）\n'
printf '  重新打开 Agent 或新开会话后生效。\n'
