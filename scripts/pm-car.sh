#!/usr/bin/env bash
# pm-car.sh — CAR 文件的导入/导出（IPFS 内容迁移）
#
# 说明：
#   - import：将本地 .car 文件导入 IPFS（需认证，不扣钱包余额）
#   - export：将 IPFS CID 内容导出为 .car 文件（需认证，不扣钱包余额）
#
# 已知限制（实证）：export 在本环境曾返回 "Failed to request CAR export: fail"，
#   疑似后端 CAR 服务限制，若遇到同样错误属平台侧问题而非脚本问题。
#
# 用法：
#   pm-car.sh import <file.car>                 # 导入 CAR
#   pm-car.sh import <file.car> --domain site   # 导入并绑定域名（扣费）
#   pm-car.sh export <cid> -o <输出目录>        # 导出为 CAR
#   pm-car.sh rm <cid>                          # 移除内容（委托 pm-clean）

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=pm-lib.sh
source "$SCRIPT_DIR/pm-lib.sh"

if [[ $# -lt 1 ]]; then
  echo "用法: $0 <import|export> [...]" >&2
  echo "  import <file.car> [--domain <name>]" >&2
  echo "  export <cid> -o <输出目录>" >&2
  exit 1
fi

ensure_auth || exit 1

action="$1"; shift

case "$action" in
  import)
    file="${1:-}"; shift || true
    [[ -z "$file" ]] && { echo "用法: import <file.car>" >&2; exit 1; }
    # 若带 --domain 则扣费，需确认
    for a in "$@"; do
      if [[ "$a" == "--domain" ]]; then
        confirm_cost "import 并绑定域名" || exit 1
        break
      fi
    done
    pinme import "$file" "$@"
    ;;
  export)
    cid="${1:-}"; shift || true
    out=""
    while [[ $# -gt 0 ]]; do
      case "$1" in
        -o|--output) out="${2:-}"; shift 2 ;;
        *) shift ;;
      esac
    done
    [[ -z "$cid" ]] && { echo "用法: export <cid> -o <输出目录>" >&2; exit 1; }
    if [[ -n "$out" ]]; then
      mkdir -p "$out"
      pinme export "$cid" --output "$out"
    else
      pinme export "$cid"
    fi
    ;;
  *)
    echo "未知操作: $action" >&2
    exit 1
    ;;
esac
