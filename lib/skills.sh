# shellcheck shell=bash
# skill-butler - 技能包 / 插件类项目

skill_exists() { # skill_exists <skill-dir-name>
  local base
  for base in \
    "$HOME/.agents/skills" \
    "$HOME/.claude/skills" \
    "$HOME/.config/opencode/skills" \
    "$HOME/.codex/skills" \
    "$HOME/.copilot/skills" \
    "$HOME/.cursor/skills" \
    "$HOME/.gemini/skills"; do
    if [ -f "$base/$1/SKILL.md" ]; then
      return 0
    fi
  done
  return 1
}

# #3 Matt 的 skills ---------------------------------------------------------
install_matt_skills() {
  require_agents "Matt 的 skills" || return 0
  skills_add "mattpocock/skills"

  if [ "$DRY_RUN" = "1" ]; then return 0; fi
  if skill_exists "setup-matt-pocock-skills" || skill_exists "grill-me"; then
    return 0
  fi
  printf 'Matt 的 skills 安装后未找到对应 skill 文件\n'
  return 1
}

# #5 ECC -------------------------------------------------------------------
install_ecc() {
  local handled=0

  if has_agent claude-code; then
    handled=1
    run claude plugin marketplace add affaan-m/ECC
    run claude plugin install ecc@ecc -y
  fi

  if has_agent codex; then
    handled=1
    run codex plugin marketplace add affaan-m/ECC
    run codex plugin add ecc@ecc
  fi

  if has_agent opencode && [ "${SKIP_ECC_OPENCODE:-0}" = "1" ]; then
    note "ECC：已按选择跳过 OpenCode 项目级安装"
  elif has_agent opencode; then
    local project_root=""
    if project_root="$(detect_project_root)"; then
      if [ "$DRY_RUN" = "1" ]; then
        printf '[dry-run] bash %s/scripts/install-ecc-opencode.sh %s\n' "$PACK_DIR" "$project_root"
        handled=1
      else
        run bash "$PACK_DIR/scripts/install-ecc-opencode.sh" "$project_root"
        if [ ! -f "$project_root/.opencode/opencode.json" ] || [ ! -f "$project_root/.opencode/dist/index.js" ]; then
          printf 'ECC：OpenCode 项目级安装后缺少 .opencode/opencode.json 或 .opencode/dist/index.js\n'
          return 1
        fi
        handled=1
        note "ECC：OpenCode 项目级适配已安装到 $project_root/.opencode"
      fi
    else
      note "ECC：OpenCode 需要项目级安装；请进入项目目录后重跑，或运行 ./install.sh --only ecc --project <项目目录>"
    fi
  fi

  if [ "$handled" = "0" ]; then
    note "ECC：未检测到 Claude Code / Codex / OpenCode，已跳过"
  fi
}

# #8 Karpathy Skills --------------------------------------------------------
install_karpathy_skills() {
  require_agents "Karpathy Skills" || return 0

  local targets="${AGENT_CSV:-}"
  if has_agent claude-code && command -v claude >/dev/null 2>&1; then
    if claude plugin list --json 2>/dev/null | grep -q 'karpathy'; then
      note "Karpathy Skills：Claude Code 已安装同名插件，跳过 Claude 的重复安装"
      targets="$(agents_without claude-code)"
    fi
  fi

  _skills_add_impl "multica-ai/andrej-karpathy-skills" "$targets" --skill 'karpathy-guidelines'

  if [ "$DRY_RUN" = "1" ]; then return 0; fi
  if [ -n "$targets" ]; then
    skill_exists "karpathy-guidelines" || return 1
  fi
  note "Karpathy Skills：单文件模板在 templates/karpathy-CLAUDE.md，可追加到项目的 CLAUDE.md / AGENTS.md"
}

# #9 Ponytail ---------------------------------------------------------------
install_ponytail() {
  require_agents "Ponytail" || return 0

  local handled=0
  if has_agent claude-code; then
    handled=1
    run claude plugin marketplace add DietrichGebert/ponytail
    run claude plugin install ponytail@ponytail -y
  fi

  if has_agent codex; then
    handled=1
    run codex plugin marketplace add DietrichGebert/ponytail
    run codex plugin add ponytail@ponytail
    note "Ponytail：Codex 装完后请在 Codex 里打开 /hooks 信任它的两个生命周期 hooks"
  fi

  if has_agent opencode; then
    handled=1
    run opencode plugin add @dietrichgebert/ponytail
  fi

  # 其它 Agent 用 skills CLI 兜底（只装 skills，不带插件 hooks）
  local extras="" a
  local arr=()
  IFS=',' read -r -a arr <<< "${AGENT_CSV:-}"
  for a in "${arr[@]}"; do
    [ -z "$a" ] && continue
    case "$a" in
      claude-code|codex|opencode) ;;
      *) extras="${extras:+$extras,}$a" ;;
    esac
  done
  if [ -n "$extras" ]; then
    handled=1
    _skills_add_impl "DietrichGebert/ponytail" "$extras"
    note "Ponytail：非 Claude/Codex/OpenCode 的 Agent 只安装了 skills，不含 hooks；需要常驻规则请参考项目 INSTALL.md"
  fi

  if [ "$handled" = "0" ]; then
    note "Ponytail：没有可用的安装目标"
  fi
}

# #34 Archify ---------------------------------------------------------------
install_archify() {
  require_agents "Archify" || return 0
  skills_add "https://archify.si" --skill archify --skill archify-pr

  if [ "$DRY_RUN" = "1" ]; then return 0; fi
  skill_exists "archify" || return 1
}

# #45 Understand-Anything ---------------------------------------------------
install_understand_anything() {
  require_agents "Understand-Anything" || return 0

  local handled=0
  if has_agent claude-code; then
    handled=1
    run claude plugin marketplace add KnowifyLab/Understand-Anything
    run claude plugin install understand-anything -y
  fi

  local platforms="" p
  if has_agent codex; then platforms="${platforms:+$platforms,}codex"; fi
  if has_agent opencode; then platforms="${platforms:+$platforms,}opencode"; fi
  if has_agent gemini; then platforms="${platforms:+$platforms,}gemini"; fi
  if has_agent github-copilot; then platforms="${platforms:+$platforms,}vscode"; fi

  if [ -n "$platforms" ]; then
    handled=1
    local installer="$CACHE_DIR/understand-anything-install.sh"
    fetch "https://raw.githubusercontent.com/KnowifyLab/Understand-Anything/main/install.sh" "$installer"
    local arr=()
    IFS=',' read -r -a arr <<< "$platforms"
    for p in "${arr[@]}"; do
      [ -z "$p" ] && continue
      run bash "$installer" "$p"
    done
  fi

  if has_agent cursor; then
    note "Understand-Anything：Cursor 可从 ~/.understand-anything/repo 直接打开自动发现，或自行 clone 该仓库（未单独自动配置）"
  fi

  if [ "$handled" = "0" ]; then
    note "Understand-Anything：没有可自动安装的平台（支持 Claude Code / Codex / OpenCode / Gemini / VS Code Copilot）"
    return 0
  fi

  if [ "$DRY_RUN" = "1" ]; then return 0; fi
  if [ -n "$platforms" ] && [ ! -f "$HOME/.agents/skills/understand/SKILL.md" ]; then
    printf 'Understand-Anything：未找到已链接的 understand skill\n'
    return 1
  fi
}
