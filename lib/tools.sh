# shellcheck shell=bash
# skill-butler - 软件 / CLI 类项目

# #44 Spec Kit --------------------------------------------------------------
install_spec_kit() {
  run env UV_LINK_MODE=copy uv tool install --upgrade specify-cli

  if [ "$DRY_RUN" = "1" ]; then return 0; fi
  if ! command -v specify >/dev/null 2>&1; then
    printf 'Spec Kit：安装后找不到 specify 命令\n'
    return 1
  fi
  specify --version >/dev/null 2>&1 || return 1
  note "Spec Kit：CLI 已装好；进入项目后运行 specify init <目录> --integration claude（或 codex / opencode）"
}

# #16 Graphify --------------------------------------------------------------
install_graphify() {
  run env UV_LINK_MODE=copy uv tool install --upgrade graphifyy

  if [ "$DRY_RUN" = "1" ]; then
    if has_agent claude-code; then run graphify install --platform claude; fi
    if has_agent codex; then run graphify install --platform codex; fi
    if has_agent opencode; then run graphify install --platform opencode; fi
    if has_agent gemini; then run graphify install --platform gemini; fi
    if has_agent cursor; then run graphify cursor install; fi
    if has_agent github-copilot; then run graphify install --platform copilot; fi
    return 0
  fi

  if ! command -v graphify >/dev/null 2>&1; then
    printf 'Graphify：安装后找不到 graphify 命令\n'
    return 1
  fi

  local did=0
  if has_agent claude-code; then did=1; run graphify install --platform claude; fi
  if has_agent codex; then did=1; run graphify install --platform codex; fi
  if has_agent opencode; then did=1; run graphify install --platform opencode; fi
  if has_agent gemini; then did=1; run graphify install --platform gemini; fi
  if has_agent cursor; then did=1; run graphify cursor install; fi
  if has_agent github-copilot; then did=1; run graphify install --platform copilot; fi

  if [ "$did" = "0" ]; then
    if [ -n "${AGENT_CSV:-}" ]; then
      run graphify install --platform agents
    else
      note "Graphify：CLI 已安装，但未检测到 Agent；之后可运行 graphify install --platform <平台>"
    fi
  fi

  if [ -n "${AGENT_CSV:-}" ] && ! skill_exists "graphify"; then
    printf 'Graphify：未找到已安装的 graphify skill\n'
    return 1
  fi
  note "Graphify：进入项目后运行 /graphify .（Codex 用 \$graphify .），之后可用 graphify query \"问题\""
}

# #25 Caveman ---------------------------------------------------------------
install_caveman() {
  run npx -y @caveman-ai/cli@5.1.0 setup --yes

  if [ "$DRY_RUN" = "1" ]; then return 0; fi
  if ! command -v caveman >/dev/null 2>&1; then
    printf 'Caveman：安装后找不到 caveman 命令\n'
    return 1
  fi
  caveman --version >/dev/null 2>&1 || return 1
  note "Caveman：skills / hooks / 本地代理已安装并启用；Auto 路由需要可选的 caveman login"
}

# #49 RTK -------------------------------------------------------------------
install_rtk() {
  local installer="$CACHE_DIR/rtk-install.sh"
  fetch "https://raw.githubusercontent.com/rtk-ai/rtk/refs/heads/master/install.sh" "$installer"
  run env RTK_INSTALL_DIR="$HOME/.local/bin" sh "$installer"

  if [ "$DRY_RUN" = "1" ]; then
    if has_agent claude-code; then run rtk init -g --agent claude --auto-patch --no-trust-filters; fi
    if has_agent codex; then run rtk init -g --codex --no-trust-filters; fi
    if has_agent opencode; then run rtk init -g --opencode --auto-patch --no-trust-filters; fi
    return 0
  fi

  if ! command -v rtk >/dev/null 2>&1; then
    printf 'RTK：安装后找不到 rtk 命令（请确认 ~/.local/bin 在 PATH 中）\n'
    return 1
  fi
  rtk --version >/dev/null 2>&1 || return 1

  local did=0
  if has_agent claude-code; then
    did=1
    run rtk init -g --agent claude --auto-patch --no-trust-filters
  fi
  if has_agent codex; then
    did=1
    run rtk init -g --codex --no-trust-filters
  fi
  if has_agent opencode; then
    did=1
    run rtk init -g --opencode --auto-patch --no-trust-filters
  fi
  if [ "$did" = "0" ]; then
    if [ -n "${AGENT_CSV:-}" ]; then
      note "RTK：已安装 CLI；其它 Agent 请手动运行 rtk init -g 选择集成方式"
    else
      note "RTK：CLI 已安装，但未检测到 Agent；之后可运行 rtk init -g"
    fi
  fi
  note "RTK：重启 Agent 后生效；用 rtk gain 查看省下的 token，rtk bypass <命令> 可绕过压缩"
}

# #31 Agent-Reach -----------------------------------------------------------
install_agent_reach() {
  run env UV_LINK_MODE=copy uv tool install --force \
    "https://github.com/Panniantong/Agent-Reach/releases/latest/download/agent-reach.zip"

  if [ "$DRY_RUN" = "1" ]; then
    run agent-reach setup
    return 0
  fi

  if ! command -v agent-reach >/dev/null 2>&1; then
    printf 'Agent-Reach：安装后找不到 agent-reach 命令\n'
    return 1
  fi
  run agent-reach setup
  agent-reach version >/dev/null 2>&1 || return 1
  note "Agent-Reach：默认渠道已就绪；需要小红书/Reddit 等可运行 agent-reach add <channel>；安装报告在 ~/.agent-reach/installation-report.md"
}
