# shellcheck shell=bash
# Agent 懒人包 - 内置元技能 skill-butler（技能管家）
# 依赖 lib/common.sh 中的 has_agent / note；install.sh 提供 NO_HOOKS / AGENTS_OVERRIDE

ROUTER_RUNTIME="$HOME/.local/share/agent-lazy-pack"

router_is_installed() {
  [ -f "$ROUTER_RUNTIME/refresh-launcher.mjs" ] && [ -f "$ROUTER_RUNTIME/refresh-worker.mjs" ] && [ -f "$HOME/.agents/skills/skill-butler/SKILL.md" ]
}

router_hook_agents() {
  local a out=""
  for a in claude-code codex opencode; do
    if has_agent "$a"; then out="${out:+$out,}$a"; fi
  done
  printf '%s' "$out"
}

install_skill_butler() {
  local src="$PACK_DIR/router"
  local runtime="$ROUTER_RUNTIME"
  local rules_dir="${XDG_CONFIG_HOME:-$HOME/.config}/skill-butler"
  local rules_file="$rules_dir/rules.md"
  local scripts=(refresh-common.mjs refresh-launcher.mjs refresh-worker.mjs install-hooks.mjs find.mjs status.mjs uninstall.mjs agent-install.sh)
  local hook_mode="default"
  local hook_agents=""

  if [ "${NO_HOOKS:-0}" = "1" ]; then
    hook_mode="none"
  elif [ -n "${AGENTS_OVERRIDE:-}" ]; then
    hook_agents="$(router_hook_agents)"
    if [ -n "$hook_agents" ]; then hook_mode="agents"; else hook_mode="none"; fi
  fi

  if [ "$DRY_RUN" = "1" ]; then
    printf '[dry-run] mkdir -p %s/logs %s/.agents/skills/skill-butler/references\n' "$runtime" "$HOME"
    printf '[dry-run] cp %s/scripts/{refresh-common,refresh-launcher,refresh-worker,install-hooks,find,status,uninstall}.mjs + agent-install.sh + hooks/ -> %s/\n' "$src" "$runtime"
    if [ "$hook_mode" = "none" ]; then
      printf '[dry-run] node %s/scripts/install-hooks.mjs %s --no-hooks   # 不安装/移除启动钩子\n' "$src" "$runtime"
    elif [ "$hook_mode" = "agents" ]; then
      printf '[dry-run] node %s/scripts/install-hooks.mjs %s --agents %s   # 仅选中的 Agent 装钩子\n' "$src" "$runtime" "$hook_agents"
    else
      printf '[dry-run] node %s/scripts/install-hooks.mjs %s   # Claude/Codex/OpenCode/Pi/DSH 启动钩子\n' "$src" "$runtime"
    fi
    if has_agent claude-code; then
      printf '[dry-run] cp %s/SKILL.md + references/flows.md -> %s/.claude/skills/skill-butler/\n' "$src" "$HOME"
    fi
    if has_agent cursor; then
      printf '[dry-run] cp %s/SKILL.md + references/flows.md -> %s/.cursor/skills/skill-butler/\n' "$src" "$HOME"
    fi
    printf '[dry-run] 确保自定义规则模板存在：%s\n' "$rules_file"
    printf '[dry-run] write %s/config.json；node %s/refresh-worker.mjs 生成各 Agent catalog\n' "$runtime" "$runtime"
    return 0
  fi

  [ -f "$src/SKILL.md" ] || { printf 'skill-butler：缺少 %s/SKILL.md\n' "$src"; return 1; }
  [ -f "$src/references/flows.md" ] || { printf 'skill-butler：缺少 %s/references/flows.md\n' "$src"; return 1; }
  local f
  for f in "${scripts[@]}"; do
    [ -f "$src/scripts/$f" ] || { printf 'skill-butler：缺少 %s\n' "$f"; return 1; }
  done
  for f in opencode-plugin.js pi-extension.ts dsh-plugin.mjs; do
    [ -f "$src/hooks/$f" ] || { printf 'skill-butler：缺少 hooks/%s\n' "$f"; return 1; }
  done

  mkdir -p "$runtime/logs" "$runtime/hooks"
  for f in "${scripts[@]}"; do
    cp "$src/scripts/$f" "$runtime/$f"
  done
  cp "$src/hooks/"* "$runtime/hooks/"
  chmod 755 "$runtime/refresh-launcher.mjs" "$runtime/refresh-worker.mjs" "$runtime/find.mjs" "$runtime/status.mjs" "$runtime/uninstall.mjs" "$runtime/agent-install.sh"

  # 启动刷新 hooks：默认五家；--no-hooks 则移除；显式 --agents 只留选中的 Claude/Codex/OpenCode
  if [ "$hook_mode" = "none" ]; then
    node "$src/scripts/install-hooks.mjs" "$runtime" --no-hooks
  elif [ "$hook_mode" = "agents" ]; then
    node "$src/scripts/install-hooks.mjs" "$runtime" --agents "$hook_agents"
  else
    node "$src/scripts/install-hooks.mjs" "$runtime"
  fi

  # 技能目录：共享 .agents/skills（Codex/OpenCode/Pi/DSH/Gemini/Copilot 等）+ Claude 独立目录 + Cursor（如检测到）
  local dirs=()
  dirs+=("$HOME/.agents/skills/skill-butler")
  if has_agent claude-code; then
    dirs+=("${CLAUDE_CONFIG_DIR:-$HOME/.claude}/skills/skill-butler")
  fi
  if has_agent cursor; then
    dirs+=("$HOME/.cursor/skills/skill-butler")
  fi

  local d
  for d in "${dirs[@]}"; do
    mkdir -p "$d/references"
    cp "$src/SKILL.md" "$d/SKILL.md"
    cp "$src/references/flows.md" "$d/references/flows.md"
  done

  # 自定义规则模板：只在不存在时创建，不覆盖用户修改
  mkdir -p "$rules_dir"
  if [ ! -f "$rules_file" ]; then
    cat > "$rules_file" <<'RULES_EOF'
# skill-butler custom routing rules
# Long-term preferences here override the default routing rules (an explicit user request and project conventions still rank higher).
# One rule per line, keep it short. Examples:
# - Prefer ponytail-review for code review (unless the user explicitly names code-review)
# - Always use archify for architecture diagrams; do not hand-write Mermaid
# - Use grill-with-docs first for ambiguous requirements
RULES_EOF
  fi

  # 写 config.json（skillDirs 告知 worker 把 catalog 原子写到哪些已安装目录）
  node -e '
const fs = require("node:fs");
const out = process.argv[1];
const packDir = process.argv[2];
const dirs = process.argv.slice(3);
const agents = ["claude-code", "codex", "opencode", "pi", "dsh", "gemini", "cursor", "github-copilot"];
fs.writeFileSync(out, JSON.stringify({ skillDirs: dirs, packDir, agents, minIntervalMs: 120000 }, null, 2) + "\n");
' "$runtime/config.json" "$PACK_DIR" "${dirs[@]}"

  # 安装/更新时同步生成一次初始索引，保证首次使用前 catalog 已存在
  node "$runtime/refresh-worker.mjs"

  if [ ! -f "$runtime/state.json" ] || [ ! -f "$HOME/.agents/skills/skill-butler/references/catalog.md" ]; then
    printf 'skill-butler：索引生成后未找到 catalog/state 文件\n'
    return 1
  fi

  case "$hook_mode" in
    none)
      note "skill-butler：元技能已安装；已按 --no-hooks / --agents 跳过启动钩子（仅安装时和手动刷新）"
      ;;
    agents)
      note "skill-butler：元技能已安装；启动钩子只写入：$hook_agents"
      case ",$hook_agents," in *",codex,"*) note "skill-butler：Codex 需要进 /hooks 信任新增的 skill-butler SessionStart hook" ;; esac
      ;;
    *)
      note "skill-butler：元技能已安装；启动刷新钩子已写入 Claude/Codex/OpenCode/Pi/DSH"
      note "skill-butler：Codex 需要进 /hooks 信任新增的 skill-butler SessionStart hook；Pi/DSH 的钩子已预置，首次安装后生效"
      ;;
  esac
  note "skill-butler：自定义路由规则模板：$rules_file（可编辑；已存在则不覆盖）"
}

refresh_skill_butler_index() {
  local runtime="$ROUTER_RUNTIME"
  if [ "$DRY_RUN" = "1" ]; then
    printf '[dry-run] node %s/refresh-worker.mjs（若已安装 skill-butler 则刷新索引）\n' "$runtime"
    return 0
  fi
  if [ -f "$runtime/refresh-worker.mjs" ] && [ -f "$runtime/config.json" ]; then
    if ! node "$runtime/refresh-worker.mjs" >> "$RUN_DIR/skill-butler-refresh.log" 2>&1; then
      note "skill-butler：索引同步刷新失败，保留旧索引（日志：$RUN_DIR/skill-butler-refresh.log）"
    fi
  fi
}
