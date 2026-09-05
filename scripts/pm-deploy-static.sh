#!/usr/bin/env bash
# pm-deploy-static.sh — 静态站点部署到 IPFS（PinMe）
#
# 支持两种模式：
#   A. 纯上传（默认，$0.010/次）：仅将构建产物发布到 IPFS，返回公网 .eth.limo URL
#   B. 上传并绑定域名：附加 --domain，绑定 PinMe 子域名或自有 DNS 域名
#
# 费用说明（详见 docs/pinme-price.md）：
#   - 纯 upload 每次收取 $0.010
#   - 绑定 PinMe 子域名（无点域名）$0.300/次（一次性）
#   - 绑定自有 DNS 域名（含点域名）$0.001/次
#   本脚本对任何绑定域名操作内置确认保护；可用 PM_FORCE=1 跳过。
#
# 用法：
#   pm-deploy-static.sh <dist目录>                       # 纯上传（$0.010）
#   pm-deploy-static.sh <dist目录> --domain mysite       # 上传+绑定 PinMe 子域名（$0.300）
#   pm-deploy-static.sh <dist目录> --domain example.com  # 上传+绑定 DNS 域名（$0.001）
#   PM_FORCE=1 pm-deploy-static.sh <dist> --domain x     # 跳过确认强制绑定

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=pm-lib.sh
source "$SCRIPT_DIR/pm-lib.sh"

if [[ $# -lt 1 ]]; then
  echo "用法: $0 <dist目录> [--domain <name>] [--dns]" >&2
  echo "  <dist目录>   待发布的静态构建目录（应含 index.html）" >&2
  echo "  --domain     绑定域名（可选，会扣费）" >&2
  echo "  --dns        强制视为 DNS 域名（可选，配合 --domain）" >&2
  exit 1
fi

DIST_PATH="$1"
shift

DOMAIN=""
DNS_FLAG=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    --domain) DOMAIN="${2:-}"; shift 2 ;;
    --dns) DNS_FLAG=(--dns); shift ;;
    *) echo "未知参数: $1" >&2; exit 1 ;;
  esac
done

# 校验目录
if [[ ! -d "$DIST_PATH" ]]; then
  echo "[pm-deploy-static] 错误：目录不存在：$DIST_PATH" >&2
  exit 1
fi
if [[ ! -f "$DIST_PATH/index.html" ]]; then
  echo "[pm-deploy-static] 警告：$DIST_PATH 中未发现 index.html，可能不是有效的静态站点根目录。" >&2
  read -r -p "是否仍继续上传？[y/N] " ans
  [[ "$ans" == "y" || "$ans" == "Y" ]] || exit 1
fi

# 认证
ensure_auth || exit 1

# 域名绑定属于扣费操作，需确认
if [[ -n "$DOMAIN" ]]; then
  # 判断：含点=DNS域名($0.001)，无点=PinMe子域名($0.300)
  if [[ "$DOMAIN" == *.* ]]; then
    confirm_cost "绑定 DNS 域名 '${DOMAIN}'（\$0.001/次）" || exit 1
  else
    confirm_cost "绑定 PinMe 子域名 '${DOMAIN}'（\$0.300/次）" || exit 1
  fi
fi

echo ""
pm_banner "静态部署到 PinMe"
echo "  目录: $DIST_PATH"
[[ -n "$DOMAIN" ]] && echo "  域名: $DOMAIN"
echo ""

if [[ -n "$DOMAIN" ]]; then
  # 上传并绑定（扣费）
  pinme upload "$DIST_PATH" --domain "$DOMAIN" "${DNS_FLAG[@]}"
else
  # 纯上传（不扣费）
  pinme upload "$DIST_PATH"
fi

echo ""
echo "[pm-deploy-static] 部署完成。可在输出中查看公网 URL。"
