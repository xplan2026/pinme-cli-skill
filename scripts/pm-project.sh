#!/usr/bin/env bash
# pm-project.sh — 全栈 PinMe 项目的创建与全量部署
#
# 注意：以下操作会在 PinMe 平台创建/更新 Worker、D1 数据库等资源。
#       create 创建全栈项目扣费 $0.500/次（见 docs/pinme-price.md），
#       save 会重复触发上传等扣费。请谨慎，余额有限时勿频繁执行。
#       本脚本对 create/save 强制成本确认，除非设置 PM_FORCE=1。
#
# 用法：
#   pm-project.sh create <name>          # 创建全栈项目（扣费/资源，需确认）
#   pm-project.sh save                   # 在项目根执行全量部署（需确认）
#   PM_FORCE=1 pm-project.sh create x    # 跳过确认
#
# create 成功后会：生成项目模板、安装依赖、部署 Worker+DB、构建并上传前端。

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=pm-lib.sh
source "$SCRIPT_DIR/pm-lib.sh"

if [[ $# -lt 1 ]]; then
  echo "用法: $0 <create|save> [name]" >&2
  exit 1
fi

action="$1"
shift

ensure_auth || exit 1

case "$action" in
  create)
    name="${1:-}"
    [[ -z "$name" ]] && { echo "用法: $0 create <name>" >&2; exit 1; }
    echo "[pm-project] 将创建全栈项目: $name"
    echo "            ⚠ 该操作会在平台创建 Worker + D1 数据库并部署，可能消耗账户额度。"
    confirm_cost "create 全栈项目（消耗额度）" || exit 1
    if [[ -z "${PM_FORCE:-}" ]]; then
      read -r -p "确认创建项目 '$name'？[y/N] " ans
      [[ "$ans" == "y" || "$ans" == "Y" ]] || { echo "已取消。"; exit 1; }
    fi
    pinme create "$name"
    ;;
  save)
    echo "[pm-project] 将在当前项目根执行全量部署 (save)。"
    echo "            ⚠ 会重新构建并部署 Worker/DB/前端，可能消耗账户额度。"
    confirm_cost "save 全量部署（消耗额度）" || exit 1
    if [[ -z "${PM_FORCE:-}" ]]; then
      read -r -p "确认执行 save？[y/N] " ans
      [[ "$ans" == "y" || "$ans" == "Y" ]] || { echo "已取消。"; exit 1; }
    fi
    pinme save "$@"
    ;;
  *)
    echo "用法: $0 <create|save> [name]" >&2
    exit 1
    ;;
esac
