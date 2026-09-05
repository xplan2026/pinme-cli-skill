#!/usr/bin/env bash
# pm-update.sh — 全栈 PinMe 项目的分层更新（需在含 pinme.toml 的项目根执行）
#
# 命令不消耗钱包余额（已实证 update-worker / update-web / update-db 均不扣费）。
# 会重新构建前端/后端，因此要求项目依赖完整（若缺 rollup 原生包请先补装）。
#
# 用法：
#   pm-update.sh web       # 仅重新构建并部署前端（frontend/dist）
#   pm-update.sh worker    # 仅重新构建并部署后端 Worker
#   pm-update.sh db        # 仅执行数据库 SQL 迁移（db/*.sql）
#   pm-update.sh all       # 依次执行 db → worker → web
#   pm-update.sh status    # 显示 pinme.toml 与项目信息（只读）
#
# 前置：进入含 pinme.toml 的项目目录后执行，或：
#   PM_PROJECT_ROOT=/path/to/project pm-update.sh web

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=pm-lib.sh
source "$SCRIPT_DIR/pm-lib.sh"

# 定位项目根（须含 pinme.toml）
find_project_root() {
  if [[ -n "${PM_PROJECT_ROOT:-}" && -f "$PM_PROJECT_ROOT/pinme.toml" ]]; then
    echo "$PM_PROJECT_ROOT"; return 0
  fi
  local d="$PWD"
  while [[ "$d" != "/" ]]; do
    if [[ -f "$d/pinme.toml" ]]; then echo "$d"; return 0; fi
    d="$(dirname "$d")"
  done
  return 1
}

PROJECT_ROOT="$(find_project_root)" || {
  echo "[pm-update] 错误：未找到含 pinme.toml 的 PinMe 项目根目录。" >&2
  echo "          请在项目内执行，或设置 PM_PROJECT_ROOT=/path/to/project" >&2
  exit 1
}
echo "[pm-update] 项目根目录: $PROJECT_ROOT"

mode="${1:-status}"
cd "$PROJECT_ROOT"

ensure_auth || exit 1

case "$mode" in
  status)
    pm_banner "项目信息 (pinme.toml)"
    cat pinme.toml 2>&1 || true
    echo ""
    echo "目录结构："
    ls -d frontend backend db 2>/dev/null || true
    ;;
  web)
    echo "[pm-update] 更新前端..."
    pinme update-web
    ;;
  worker)
    echo "[pm-update] 更新后端 Worker..."
    pinme update-worker
    ;;
  db)
    echo "[pm-update] 执行数据库迁移..."
    pinme update-db
    ;;
  all)
    echo "[pm-update] 依序更新 db → worker → web..."
    pinme update-db
    pinme update-worker
    pinme update-web
    ;;
  *)
    echo "用法: $0 [web|worker|db|all|status]" >&2
    exit 1
    ;;
esac
