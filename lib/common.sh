# shellcheck shell=bash
# skill-butler - 公共函数（需由 install.sh source）

info() { printf '%s\n' "$*"; }

note() {
  printf '[note] %s\n' "$*"
  if [ -n "${NOTES_FILE:-}" ]; then
    printf '• %s\n' "$*" >> "$NOTES_FILE"
  fi
}

die() {
  printf '错误：%s\n' "$*" >&2
  exit 1
}

# 支持 --dry-run：只打印将执行的命令
run() {
  if [ "${DRY_RUN:-0}" = "1" ]; then
    printf '[dry-run]'
    printf ' %s' "$@"
    printf '\n'
    return 0
  fi
  "$@"
}

fetch() { # fetch <url> <dest>
  if [ "${DRY_RUN:-0}" = "1" ]; then
    printf '[dry-run] curl -fsSL %s -o %s\n' "$1" "$2"
    return 0
  fi
  curl -fsSL "$1" -o "$2"
}

# ---------- Agent 探测 ----------

AGENT_CSV="${AGENT_CSV:-}"
AGENTS_OVERRIDE="${AGENTS_OVERRIDE:-}"

append_agent() {
  case ",$AGENT_CSV," in
    *",$1,"*) ;;
    *) AGENT_CSV="${AGENT_CSV:+$AGENT_CSV,}$1" ;;
  esac
}

has_agent() {
  case ",${AGENT_CSV:-}," in
    *",$1,"*) return 0 ;;
    *) return 1 ;;
  esac
}

detect_agents() {
  AGENT_CSV=""
  if [ -n "$AGENTS_OVERRIDE" ]; then
    local raw=() a
    IFS=',' read -r -a raw <<< "$AGENTS_OVERRIDE"
    for a in "${raw[@]}"; do
      a="$(printf '%s' "$a" | tr -d '[:space:]')"
      [ -z "$a" ] && continue
      case "$a" in
        claude) a="claude-code" ;;
        copilot) a="github-copilot" ;;
      esac
      case "$a" in
        claude-code|codex|opencode|gemini|cursor|github-copilot) ;;
        *) die "不支持的 Agent: $a（可选：claude-code, codex, opencode, gemini, cursor, github-copilot）" ;;
      esac
      append_agent "$a"
    done
    return 0
  fi

  if command -v claude >/dev/null 2>&1; then append_agent claude-code; fi
  if command -v codex >/dev/null 2>&1; then append_agent codex; fi
  if command -v opencode >/dev/null 2>&1; then append_agent opencode; fi
  if command -v gemini >/dev/null 2>&1 || [ -d "$HOME/.gemini" ]; then append_agent gemini; fi
  if command -v cursor >/dev/null 2>&1 || [ -d "$HOME/.cursor" ]; then append_agent cursor; fi
  if command -v copilot >/dev/null 2>&1 || [ -d "$HOME/.copilot" ]; then append_agent github-copilot; fi
}

require_agents() { # require_agents <显示名>
  if [ -z "${AGENT_CSV:-}" ]; then
    note "$1：未检测到支持的 Agent，已跳过技能安装（可用 --agents 手动指定）"
    return 1
  fi
  return 0
}

# ---------- 环境检查与基础依赖 ----------

prepare_environment() {
  export PATH="$HOME/.local/bin:$HOME/.cargo/bin:$PATH"
  if command -v npm >/dev/null 2>&1; then
    local npm_prefix npm_bin
    npm_prefix="$(npm config get prefix 2>/dev/null || true)"
    if [ -n "$npm_prefix" ]; then
      npm_bin="$npm_prefix/bin"
      case ":$PATH:" in
        *":$npm_bin:"*) ;;
        *) export PATH="$npm_bin:$PATH" ;;
      esac
    fi
  fi

  local c
  for c in git curl; do
    if ! command -v "$c" >/dev/null 2>&1; then
      if [ "$DRY_RUN" = "1" ]; then
        info "[dry-run] 缺少依赖：$c（实际安装前需要先安装）"
      else
        die "缺少依赖：$c，请先安装后重试"
      fi
    fi
  done

  if ! command -v node >/dev/null 2>&1; then
    if [ "$DRY_RUN" = "1" ]; then
      info "[dry-run] 未找到 Node.js（需要 >= 22.13）"
    else
      die "未找到 Node.js。请先安装 Node.js >= 22.13（推荐 nvm 或 https://nodejs.org）"
    fi
  else
    local major minor
    major="$(node -p "process.versions.node.split('.')[0]")"
    minor="$(node -p "process.versions.node.split('.')[1]")"
    if [ "$major" -lt 22 ] || { [ "$major" -eq 22 ] && [ "$minor" -lt 13 ]; }; then
      if [ "$DRY_RUN" = "1" ]; then
        info "[dry-run] 当前 Node $(node -v) 低于 22.13，实际安装前需升级"
      else
        die "Node.js 版本过低（当前 $(node -v)），需要 >= 22.13"
      fi
    fi
  fi

  if ! command -v npm >/dev/null 2>&1 || ! command -v npx >/dev/null 2>&1; then
    if [ "$DRY_RUN" = "1" ]; then
      info "[dry-run] 未找到 npm/npx（随 Node.js 安装）"
    else
      die "未找到 npm/npx，请安装 Node.js（附带 npm）后重试"
    fi
  fi

  if ! command -v uv >/dev/null 2>&1; then
    if [ "$DRY_RUN" = "1" ]; then
      info "[dry-run] 将安装 uv（curl -LsSf https://astral.sh/uv/install.sh | sh）"
    else
      info "→ 未找到 uv，正在安装 uv..."
      local uv_installer="$CACHE_DIR/uv-install.sh"
      fetch "https://astral.sh/uv/install.sh" "$uv_installer"
      sh "$uv_installer"
      export PATH="$HOME/.local/bin:$PATH"
      if ! command -v uv >/dev/null 2>&1; then
        die "uv 安装后仍不可用，请手动安装：https://docs.astral.sh/uv/"
      fi
    fi
  fi

  # 本机文件系统上 uv 默认硬链接会导致部分 Python 工具复制文件失败，统一使用拷贝模式
  export UV_LINK_MODE=copy
}

# ---------- skills.sh CLI 通用安装 ----------

_skills_add_impl() { # _skills_add_impl <source> <agent_csv> [extra skills args...]
  local src="$1"
  local agent_csv="$2"
  shift 2
  if [ -z "$agent_csv" ]; then
    return 0
  fi
  local args=()
  local a
  local arr=()
  IFS=',' read -r -a arr <<< "$agent_csv"
  args=(add "$src" --global --copy --yes --no-telemetry)
  for a in "${arr[@]}"; do
    [ -z "$a" ] && continue
    args+=(--agent "$a")
  done
  if [ "$#" -gt 0 ]; then
    args+=("$@")
  else
    args+=(--skill '*')
  fi
  run npx -y "skills@latest" "${args[@]}"
}

skills_add() { # skills_add <source> [extra skills args...]
  local src="$1"
  shift
  _skills_add_impl "$src" "${AGENT_CSV:-}" "$@"
}

detect_project_root() {
  if [ -n "${PROJECT_DIR:-}" ]; then
    if [ -d "$PROJECT_DIR" ]; then
      ( cd "$PROJECT_DIR" && pwd )
      return 0
    fi
    return 1
  fi
  local top=""
  if command -v git >/dev/null 2>&1; then
    top="$(git -C "$PWD" rev-parse --show-toplevel 2>/dev/null || true)"
  fi
  if [ -n "$top" ] && [ -d "$top" ]; then
    printf '%s\n' "$top"
    return 0
  fi
  # 非 git 项目：当前目录有常见项目标记时当作项目根
  if [ -f "$PWD/package.json" ] || [ -f "$PWD/pyproject.toml" ] || [ -f "$PWD/Cargo.toml" ] \
    || [ -f "$PWD/go.mod" ] || [ -f "$PWD/pom.xml" ] || [ -f "$PWD/build.gradle" ] \
    || [ -f "$PWD/Makefile" ] || [ -f "$PWD/AGENTS.md" ] || [ -f "$PWD/CLAUDE.md" ]; then
    printf '%s\n' "$PWD"
    return 0
  fi
  return 1
}

agents_without() { # agents_without <agent_id> -> 逗号分隔字符串
  local out="" a
  local arr=()
  [ -z "${AGENT_CSV:-}" ] && { printf ''; return 0; }
  IFS=',' read -r -a arr <<< "$AGENT_CSV"
  for a in "${arr[@]}"; do
    [ -z "$a" ] && continue
    [ "$a" = "$1" ] && continue
    out="${out:+$out,}$a"
  done
  printf '%s' "$out"
}
