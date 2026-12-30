# shellcheck shell=bash
# 交互式安装向导。由 install.sh 在终端无参数运行或 -i/--interactive 时调用。
# 依赖 lib/common.sh 的 detect_agents / has_agent / detect_project_root，
# 以及 install.sh 中的 token_in_list / is_in_tokens / validate_tokens。

_i_trim() {
  printf '%s' "$1" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//'
}

_i_read() {
  local prompt="$1"
  printf '%s' "$prompt"
  if ! IFS= read -r REPLY; then
    printf '\n错误：交互输入结束（可加 -y 或直接传参数进行非交互安装）\n' >&2
    exit 2
  fi
}

_i_valid_agents() {
  local list="$1" a
  local arr=()
  [ -z "$list" ] && return 1
  IFS=',' read -r -a arr <<< "$list"
  for a in "${arr[@]}"; do
    case "$a" in
      claude|claude-code|codex|opencode|gemini|cursor|copilot|github-copilot) ;;
      *) return 1 ;;
    esac
  done
  return 0
}

run_interactive_wizard() {
  printf '\n──────────────── 交互式安装向导 ────────────────\n'
  printf '（直接回车使用方括号/圆括号里的默认值；Ctrl-C 取消）\n'

  # 1) Agent 选择
  local detected="${AGENT_CSV:-}" initial_override="${AGENTS_OVERRIDE:-}"
  local choice agent_input
  while :; do
    printf '\n1) 安装到哪些 Agent？\n'
    printf '   当前检测到：%s\n' "${detected:-（无）}"
    _i_read "   回车=使用检测到的；或输入逗号分隔的列表（claude-code,codex,opencode,gemini,cursor,github-copilot）："
    choice="$(_i_trim "$REPLY")"
    if [ -z "$choice" ]; then
      AGENTS_OVERRIDE="$initial_override"
      break
    fi
    agent_input="$(printf '%s' "$choice" | tr -d '[:space:]')"
    if _i_valid_agents "$agent_input"; then
      AGENTS_OVERRIDE="$agent_input"
      break
    fi
    printf '   无效的 Agent 列表，请重试。\n'
  done
  export AGENTS_OVERRIDE
  detect_agents

  # 2) 组件选择
  local comp_choice cand
  while :; do
    printf '\n2) 安装哪些组件？\n'
    printf '   1) 全部（11 个项目 + skill-butler）[默认]\n'
    printf '   2) 只装技能/插件（6 个技能/插件项目 + skill-butler）\n'
    printf '   3) 只装软件/CLI（5 个工具/CLI 项目）\n'
    printf '   4) 自定义（输入 id / #排名 / 分组，如 ecc,graphify,skill-butler）\n'
    _i_read "   选择 [1-4，回车=1]："
    comp_choice="$(_i_trim "$REPLY")"
    [ -z "$comp_choice" ] && comp_choice="1"
    case "$comp_choice" in
      1) ONLY=""; break ;;
      2) ONLY="skills"; break ;;
      3) ONLY="tools"; break ;;
      4)
        _i_read "   输入组件列表："
        cand="$(printf '%s' "$REPLY" | tr -d '[:space:]')"
        if [ -z "$cand" ]; then
          printf '   不能为空，请重试。\n'
          continue
        fi
        if ( validate_tokens "--only" "$cand" ) 2>/dev/null; then
          ONLY="$cand"
          break
        fi
        printf '   列表无效，请重试（可先运行 ./install.sh --list 查看 id）。\n'
        ;;
      *) printf '   请输入 1-4。\n' ;;
    esac
  done

  # 3) skill-butler 启动钩子（仅在会安装/更新 skill-butler 时询问）
  local sb_selected=1
  if [ -n "$SKIP" ]; then
    if token_in_list "skill-butler" "$SKIP" || token_in_list "meta" "$SKIP" || token_in_list "router" "$SKIP" || token_in_list "all" "$SKIP"; then
      sb_selected=0
    fi
  fi
  if [ "$sb_selected" = "1" ] && [ -n "$ONLY" ]; then
    if ! { token_in_list "skill-butler" "$ONLY" || token_in_list "meta" "$ONLY" || token_in_list "router" "$ONLY" || token_in_list "all" "$ONLY" || token_in_list "skills" "$ONLY"; }; then
      sb_selected=0
    fi
  fi
  if [ "$sb_selected" = "1" ]; then
    printf '\n3) skill-butler 启动刷新钩子？\n'
    printf '   会写入 Claude/Codex/OpenCode/Pi/DSH 的启动钩子（Codex 之后需在 /hooks 信任一次）。\n'
    _i_read "   安装启动钩子？[Y/n]："
    case "$(_i_trim "$REPLY")" in
      n|N|no|No|NO) NO_HOOKS=1 ;;
      *) NO_HOOKS=0 ;;
    esac
  fi

  # 4) OpenCode 版 ECC 项目级安装
  local selected_ecc=0
  if [ -z "$ONLY" ] || is_in_tokens "ecc" "5" "tool" "$ONLY"; then
    if [ -n "$SKIP" ] && is_in_tokens "ecc" "5" "tool" "$SKIP"; then
      selected_ecc=0
    else
      selected_ecc=1
    fi
  fi
  PROJECT_DIR=""
  SKIP_ECC_OPENCODE=0
  if [ "$selected_ecc" = "1" ] && has_agent opencode; then
    local default_proj="" proj_input
    default_proj="$(detect_project_root || true)"
    printf '\n4) OpenCode 版 ECC 项目级安装\n'
    if [ -n "$default_proj" ]; then
      printf '   当前项目：%s\n' "$default_proj"
      printf '   回车=安装到当前项目 .opencode/；或输入其它项目目录；输入 skip 跳过 OpenCode 版 ECC\n'
    else
      printf '   当前不在项目目录。\n'
      printf '   输入项目目录（安装到 <目录>/.opencode/）；回车或输入 skip=跳过 OpenCode 版 ECC\n'
    fi
    while :; do
      _i_read "   项目目录 [回车=${default_proj:-跳过}]："
      proj_input="$(_i_trim "$REPLY")"
      case "$proj_input" in
        "")
          if [ -n "$default_proj" ]; then PROJECT_DIR="$default_proj"; else SKIP_ECC_OPENCODE=1; fi
          break
          ;;
        skip|SKIP|n|N|no)
          SKIP_ECC_OPENCODE=1
          break
          ;;
        *)
          case "$proj_input" in
            "~") proj_input="$HOME" ;;
            "~/"*) proj_input="$HOME/${proj_input#\~/}" ;;
          esac
          if [ -d "$proj_input" ]; then
            PROJECT_DIR="$(cd "$proj_input" && pwd)"
            break
          fi
          printf '   目录不存在：%s，请重试。\n' "$proj_input"
          ;;
      esac
    done
  fi

  # 5) 汇总确认
  local show_components show_hooks show_proj
  if [ -z "$ONLY" ]; then show_components="全部（11 项 + skill-butler）"; else show_components="$ONLY"; fi
  if [ -n "$SKIP" ]; then show_components="$show_components（跳过：$SKIP）"; fi
  if [ "$NO_HOOKS" = "1" ]; then
    show_hooks="不安装（--no-hooks）"
  else
    show_hooks="安装（默认五家；显式限定 Agent 时仅选中的 Claude/Codex/OpenCode）"
  fi
  if [ "$selected_ecc" = "1" ] && has_agent opencode; then
    if [ "$SKIP_ECC_OPENCODE" = "1" ]; then
      show_proj="跳过 OpenCode 版 ECC"
    else
      show_proj="${PROJECT_DIR:-（自动识别）}/.opencode"
    fi
  else
    show_proj="不适用（未选择 ECC 或 OpenCode）"
  fi
  printf '\n即将执行：\n'
  printf '  Agent：%s\n' "${AGENT_CSV:-（未检测到任何 Agent）}"
  printf '  组件：%s\n' "$show_components"
  printf '  skill-butler 钩子：%s\n' "$show_hooks"
  printf '  ECC OpenCode 项目：%s\n' "$show_proj"
  if [ "$DRY_RUN" = "1" ]; then printf '  模式：dry-run（只预览，不修改）\n'; fi
  _i_read "开始？[Y/n]："
  case "$(_i_trim "$REPLY")" in
    n|N|no|No|NO)
      printf '已取消。\n'
      exit 0
      ;;
  esac
  printf '──────────────────────────────────────────────\n\n'
}
