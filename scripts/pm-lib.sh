#!/usr/bin/env bash
# pm-lib.sh — PinMe CLI 工具集共享库
#
# 职责：
#   1. 定位并加载 PinMe AppKey（从目标项目 .env 或环境变量，绝不硬编码）
#   2. 自动完成 pinme set-appkey 认证（幂等）
#   3. 提供会扣费操作的成本确认保护（防止误消耗账户余额）
#   4. 统一日志与错误处理
#
# 使用方法：在其它脚本顶部 source 本文件
#   source "$(dirname "${BASH_SOURCE[0]}")/pm-lib.sh"
#
# 环境约定（变量名与 /workspace/.env 保持一致）：
#   Pinme_Account          （可选）PinMe 账户地址
#   Pinme_Account_AppKey   （必需）PinMe AppKey，格式 <address>-<JWT>
#   PM_PROJECT_ROOT        （可选）目标项目根目录，默认取调用脚本时所在的目录
#
# 说明：本工具集默认要求 AppKey 从项目 .env 读取，避免凭据进入共享脚本/CI。

set -Eeuo pipefail

# ---------------------------------------------------------------- 基础配置
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# 若未显式指定，尝试从以下位置解析目标项目根目录（用于读取 .env）
#   优先级：$PM_PROJECT_ROOT > $PINME_ENV_FILE > 当前目录 .env > 上层目录 .env
resolve_env_file() {
  local candidates=()
  if [[ -n "${PINME_ENV_FILE:-}" && -f "$PINME_ENV_FILE" ]]; then
    candidates+=("$PINME_ENV_FILE")
  fi
  if [[ -n "${PM_PROJECT_ROOT:-}" && -f "$PM_PROJECT_ROOT/.env" ]]; then
    candidates+=("$PM_PROJECT_ROOT/.env")
  fi
  if [[ -f ".env" ]]; then candidates+=("$PWD/.env"); fi

  # 若仍未找到，尝试沿当前目录向上寻找 .env（适配在项目子目录执行）
  if [[ ${#candidates[@]} -eq 0 ]]; then
    local d="$PWD"
    while [[ "$d" != "/" ]]; do
      if [[ -f "$d/.env" ]]; then candidates+=("$d/.env"); break; fi
      d="$(dirname "$d")"
    done
  fi

  for f in "${candidates[@]}"; do
    if [[ -f "$f" ]]; then
      ENV_FILE="$f"
      return 0
    fi
  done
  ENV_FILE=""
  return 1
}

# 解析 .env 中的键值（兼容 `KEY=value`、`KEY = value`、带引号的值）
dotenv_get() {
  local file="$1" key="$2" line val
  while IFS= read -r line || [[ -n "$line" ]]; do
    line="${line//[$'\r']/}"
    [[ "$line" =~ ^[[:space:]]*# ]] && continue
    [[ -z "$line" ]] && continue
    if [[ "$line" =~ ^[[:space:]]*([A-Za-z_][A-Za-z0-9_]*)[[:space:]]*=[[:space:]]*(.*)$ ]]; then
      if [[ "${BASH_REMATCH[1]}" == "$key" ]]; then
        val="${BASH_REMATCH[2]}"
        # 去除首尾空白与包裹引号
        val="${val#"${val%%[![:space:]]*}"}"
        val="${val%"${val##*[![:space:]]}"}"
        val="${val%\"}"; val="${val#\"}"
        val="${val%\'}"; val="${val#\'}"
        printf '%s' "$val"
        return 0
      fi
    fi
  done < "$file"
  return 1
}

# 获取 AppKey：优先级 环境变量 > .env
get_appkey() {
  if [[ -n "${Pinme_Account_AppKey:-}" ]]; then
    APPKEY="$Pinme_Account_AppKey"
    ENV_SOURCE="environment variable"
    return 0
  fi
  if resolve_env_file; then
    local k
    if k="$(dotenv_get "$ENV_FILE" Pinme_Account_AppKey)" && [[ -n "$k" ]]; then
      APPKEY="$k"
      ENV_SOURCE="$ENV_FILE"
      return 0
    fi
  fi
  echo "[pm-lib] 错误：未找到 PinMe AppKey。" >&2
  echo "        请设置环境变量 Pinme_Account_AppKey，或提供含以下键的 .env 文件：" >&2
  echo "          Pinme_Account_AppKey=<address>-<JWT>" >&2
  echo "        可临时指定目标 .env：PINME_ENV_FILE=/path/to/.env 再运行本脚本。" >&2
  return 1
}

# 断言 pinme CLI 已安装
require_pinme() {
  if ! command -v pinme >/dev/null 2>&1; then
    echo "[pm-lib] 错误：未找到 pinme 命令。请先执行：npm install -g pinme" >&2
    exit 1
  fi
}

# 判断是否已认证（存在 ~/.pinme/auth.json 且 address/token 齐全）
is_authenticated() {
  local auth="${HOME}/.pinme/auth.json"
  [[ -f "$auth" ]] || return 1
  local addr token
  addr="$(dotenv_get "$auth" address 2>/dev/null || true)"
  token="$(dotenv_get "$auth" token 2>/dev/null || true)"
  [[ -n "$addr" && -n "$token" ]]
}

# 认证（幂等）：已认证则跳过；否则用 AppKey 执行 set-appkey
# 参数：--force 强制重新认证
ensure_auth() {
  require_pinme
  get_appkey || return 1

  if [[ "${1:-}" != "--force" ]] && is_authenticated; then
    echo "[pm-lib] 已存在有效认证（~/.pinme/auth.json），跳过重新认证。"
    echo "        如需切换账户，请使用：$0 --force"
    return 0
  fi

  echo "[pm-lib] 使用来自 ${ENV_SOURCE} 的 AppKey 进行认证..."
  # 通过 stdin 注入，避免密钥出现在进程命令行参数与 shell 历史中
  if ! printf '%s\n' "$APPKEY" | pinme set-appkey >/dev/null 2>&1; then
    echo "[pm-lib] 错误：set-appkey 失败。请检查 AppKey 是否有效/过期。" >&2
    return 1
  fi
  echo "[pm-lib] 认证完成。"
}

# 成本确认保护：仅当操作可能扣费时调用，需用户输入 y 才继续
# 参数 $1 = 操作说明文本
# 用法： confirm_cost "此操作将绑定域名并消耗少量余额，是否继续？" || exit 1
confirm_cost() {
  if [[ -n "${PM_FORCE:-}" ]]; then return 0; fi
  echo "------------------------------------------------------------"
  echo "[pm-lib] ⚠ 操作可能消耗账户余额：$1"
  echo "        当前脚本在只读/无费用模式下应避免触发扣费命令。"
  echo "        如需强制继续，请设置环境变量 PM_FORCE=1 后重试。"
  echo "------------------------------------------------------------"
  return 1
}

# 只读 API 探测：不调用任何扣费命令
probe_balance() {
  require_pinme || return 1
  pinme wallet 2>/dev/null | grep -E 'USD|\$' | head -1 || true
}

# 统一命令执行封装（自动前置认证）
pm_run() {
  require_pinme || return 1
  ensure_auth || return 1
  pinme "$@"
}

# 打印分隔线工具
pm_banner() {
  echo ""
  echo "============================================================"
  echo " $1"
  echo "============================================================"
}
