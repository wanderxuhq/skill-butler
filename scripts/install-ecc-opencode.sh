#!/usr/bin/env bash
# 把 ECC 的 OpenCode 适配安装到指定项目（项目级 .opencode/），供 install.sh 与 agent-install.sh 调用
# 用法：scripts/install-ecc-opencode.sh <项目目录>
# 环境变量：
#   AGENT_LAZY_PACK_ECC_DIR  覆盖 ECC 源码缓存目录（默认 ${XDG_CACHE_HOME:-~/.cache}/agent-lazy-pack/ecc）
#   ECC_OPENCODE_PROFILE     ECC profile（默认 full）
set -euo pipefail

die() {
  printf 'ECC OpenCode：%s\n' "$*" >&2
  exit 1
}

[ $# -ge 1 ] || die "用法：install-ecc-opencode.sh <项目目录>"
project_dir="$(cd "$1" 2>/dev/null && pwd)" || die "项目目录不存在：$1"

for cmd in git npm node; do
  command -v "$cmd" >/dev/null 2>&1 || die "缺少依赖：$cmd（需要 git 和 Node.js/npm）"
done

cache_dir="${AGENT_LAZY_PACK_ECC_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/agent-lazy-pack/ecc}"
profile="${ECC_OPENCODE_PROFILE:-full}"

if [ ! -d "$cache_dir/.git" ]; then
  mkdir -p "$(dirname "$cache_dir")"
  printf '→ 首次安装 ECC OpenCode：克隆 ECC 到 %s\n' "$cache_dir"
  git clone --depth 1 https://github.com/affaan-m/ECC.git "$cache_dir"
else
  # 拉取更新失败不阻塞（离线也可用现有缓存）
  if ! git -C "$cache_dir" pull --ff-only >/dev/null 2>&1; then
    printf 'ECC OpenCode：拉取 ECC 更新失败，使用现有缓存继续\n' >&2
  fi
fi

# 依赖：node_modules 不存在或 package.json 比安装记录新时安装（--ignore-scripts 与官方一致）
if [ ! -d "$cache_dir/node_modules" ] || [ "$cache_dir/package.json" -nt "$cache_dir/node_modules/.package-lock.json" ]; then
  printf '→ 安装 ECC 构建依赖（首次可能需要几分钟）...\n'
  ( cd "$cache_dir" && npm install --ignore-scripts --no-audit --no-fund --loglevel=error )
fi

# 插件必须先构建出 .opencode/dist，否则 OpenCode 只认命令、不加载 hooks/tools
( cd "$cache_dir" && npm run build:opencode >/dev/null )

# 官方安装器：target opencode 的目标目录由 OPENCODE_CONFIG_DIR 决定；指向项目 .opencode 即项目级安装
printf '→ 安装 ECC OpenCode 适配到 %s/.opencode\n' "$project_dir"
( cd "$cache_dir" && OPENCODE_CONFIG_DIR="$project_dir/.opencode" node scripts/install-apply.js --target opencode --profile "$profile" --enable-hooks )

[ -f "$project_dir/.opencode/opencode.json" ] || die "安装后未找到 $project_dir/.opencode/opencode.json"
[ -f "$project_dir/.opencode/dist/index.js" ] || die "安装后未找到 $project_dir/.opencode/dist/index.js（插件未构建）"
printf 'ECC OpenCode 已安装到：%s/.opencode\n' "$project_dir"
