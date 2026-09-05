#!/usr/bin/env bash
# pm-clean.sh — 清理 PinMe 上的内容/项目（删除操作，带确认保护）
#
# 支持：
#   rm <cid|value>          从 IPFS 移除已上传的内容（不扣钱包余额）
#   delete [project]        删除平台侧全栈项目（Worker+域名+D1 数据库），
#                           本地文件保留（删除项目资源不可逆）
#
# 用法：
#   pm-clean.sh rm <cid>                 # 删除上传内容
#   pm-clean.sh delete <project_name>    # 删除项目（带确认）
#   PM_FORCE=1 pm-clean.sh delete proj   # 跳过交互确认

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=pm-lib.sh
source "$SCRIPT_DIR/pm-lib.sh"

if [[ $# -lt 2 ]]; then
  echo "用法: $0 <rm|delete> <target>" >&2
  echo "  rm <cid>          移除 IPFS 上传内容" >&2
  echo "  delete <project>  删除全栈项目（Worker+域名+DB）" >&2
  exit 1
fi

action="$1"
target="$2"

ensure_auth || exit 1

case "$action" in
  rm)
    echo "[pm-clean] 将移除 IPFS 内容: $target"
    confirm_cost "rm 不消耗钱包余额，但会永久移除该内容引用" || exit 1
    pinme rm "$target"
    ;;
  delete)
    echo "[pm-clean] 将删除项目: $target"
    echo "          该操作会移除平台侧 Worker / 域名绑定 / D1 数据库，且不可逆。"
    confirm_cost "删除项目资源（不可逆）" || exit 1
    # 若 PM_FORCE 已设（confirm_cost 已放行）或交互确认通过
    if [[ -z "${PM_FORCE:-}" ]]; then
      read -r -p "确认删除项目 '$target' ？此操作不可逆 [yes/N] " ans
      [[ "$ans" == "yes" ]] || { echo "已取消。"; exit 1; }
    fi
    pinme delete "$target" --force
    ;;
  *)
    echo "未知操作: $action" >&2
    exit 1
    ;;
esac
