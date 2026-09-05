# PinMe CLI 实证参考（v2.0.12）

> 本文档基于在受限网络环境（可访问 `pinme.dev` API，但官网 `pinme.eth.limo` 页面/浏览器认证受限）下的真实实证结果整理。所有"已验证"条目均在本地实际执行通过。

## 安装与环境

| 项目 | 值 | 验证状态 |
|------|-----|---------|
| 全局安装 | `npm install -g pinme` | ✅ 成功 |
| 版本 | `pinme --version` → `2.0.12` | ✅ |
| Node 要求 | `>= 16.13.0`（实测 v22 可用） | ✅ |
| 后端 API | `https://pinme.dev/api/v4`（可覆盖） | ✅ 可达（HTTP 200） |
| IPFS/CAR API | `https://pinme.dev/api/v3` | ✅ 可达 |
| 本地配置目录 | `~/.pinme/`（`auth.json`、`device-id`） | ✅ |

## 认证机制（关键）

`pinme login` 会打开官网浏览器授权页 → **受网络白名单限制时不可用**。

替代方案 `pinme set-appkey`：
- AppKey 格式：`<钱包地址>-<JWT>`（第一个 `-` 前为地址，其余为 JWT）
- 校验仅检查格式，**不实时联网**
- 保存到 `~/.pinme/auth.json`（含 `{address, token}`）
- 保存后尝试 `POST /bind_anonymous` 合并匿名历史；token 失效会提示
- **注入方式**：`pinme set-appkey` 交互式读取，可通过 stdin 管道注入，避免密钥进 shell 历史

`pinme show-appkey` 显示脱敏 AppKey；`pinme logout` 清除本地会话。

## 命令矩阵（实证）

### 静态上传与 IPFS

| 命令 | 作用 | 扣费 | 验证 |
|------|------|------|------|
| `pinme upload <path>` | 上传文件/目录到 IPFS | 是（$0.010/次） | ✅ 返回 `https://xxx.pinit.eth.limo`，HTTP 200 可访问 |
| `pinme upload <path> --domain <name>` | 上传+绑定域名 | 是（绑定域名额外：子域名 $0.300 / DNS $0.001） | ✅ |
| `pinme bind <path> --domain <name>` | 上传并绑定域名 | 是 | ✅ 成功 |
| `pinme import <file.car>` | 导入 CAR | 否 | ⏳ |
| `pinme export <cid> -o <dir>` | 导出 CAR | 否 | ⚠️ 曾报 "Failed to request CAR export: fail"（后端限制） |
| `pinme rm <cid>` | 移除内容 | 否 | ✅ "Removal successful!" |

域名规则：含 `.` 视为 DNS 域名，无 `.` 视为 PinMe 子域名；`--dns` 强制 DNS 模式。

### 全栈项目（Project Workflow）

需在含 `pinme.toml` 的项目根执行。项目结构含 `frontend/`、`backend/`、`db/`。

| 命令 | 作用 | 验证 |
|------|------|------|
| `pinme create <name>` | 创建全栈项目（Worker+DB+前端） | ✅ 完整走通，返回 API Domain 与前端 URL |
| `pinme save` | 全量部署 | ⏳（逻辑同 create 后期） |
| `pinme update-web` | 仅更新前端 | ✅ 成功 |
| `pinme update-worker` | 仅更新 Worker | ✅ 成功（API code:200） |
| `pinme update-db` | 仅执行 DB 迁移 | ⏳ |
| `pinme delete <name> --force` | 删除项目（Worker+域名+DB，本地保留） | ✅ 成功 |

`pinme.toml` 内容示例：
```toml
project_name = "demo-4783"
frontend_url = "https://xxx.pinit.eth.limo"
api_url = "https://demo-4783.api.pinme.pro"
```

### 账户与查询

| 命令 | 作用 | 扣费 | 验证 |
|------|------|------|------|
| `pinme my-domains` | 列出绑定域名 | 否 | ✅ |
| `pinme wallet` | 钱包余额 | 否 | ✅ |
| `pinme list -l 5` | 上传历史 | 否 | ✅ |
| `pinme show-appkey` | 查看 AppKey | 否 | ✅ |
| `pinme set-appkey` | 设置 AppKey | 否 | ✅ |
| `pinme logout` | 退出登录 | 否 | ✅ |

## 网络与成本要点

- 关键域名：`pinme.dev`（API，**必须可达**）比官网 `pinme.eth.limo` 更重要；只要 API 可达，CLI 全部功能可用。
- 浏览器登录（`pinme login`）才需要官网页面；`set-appkey` 走 API 不受页面白名单影响。
- **扣费项（详见 [pinme-price.md](../pinme-price.md)）**：
  - `upload`（纯上传）：`$0.010`/次
  - `bind` / `upload --domain`（绑定 PinMe 子域名）：`$0.300`/次；绑定 DNS 域名 `$0.001`/次
  - `create`（全栈项目）：`$0.500`/次
  - `save` 会重复触发上传/建库等扣费
- **免费项**：`rm`、`list`、`wallet`、`my-domains`、`set-appkey`、`update-*`、`import`/`export`。
- 实证记录：`$5.00`（注册奖励）→ 经 3 次 upload($0.03) + create($0.50) + 子域名($0.30) 后约 `$4.17`。

## 已知坑

1. **rollup 原生依赖缺失**：`create` 后台安装依赖可能漏装 `@rollup/rollup-linux-x64-gnu`，导致 `update-web` 前端构建报 `MODULE_NOT_FOUND`。修复：
   ```bash
   cd <项目根> && npm install -D @rollup/rollup-linux-x64-gnu
   ```
2. **export 失败**：本环境曾返回 `Failed to request CAR export: fail`，疑似后端 CAR 服务限制。
3. **上传限制**：单文件 100MB，目录 500MB；`update-db` 单次 SQL ≤10MB。
4. **AppKey 有效期**：JWT 含 `exp`，过期后需更新 `.env` 中的 `Pinme_Account_AppKey` 并重新认证。

## GitHub Actions 自动部署（CI）

推荐在 CI（GitHub Actions）中用 AppKey 认证（浏览器登录在 CI 中不可行）。

### 凭据注入（secrets，安全）

- 在仓库 `Settings → Secrets and variables → Actions` 新增 secret，例如
  `PINME_APPKEY`，值为完整 AppKey `<address>-<JWT>`。
- **不要把 AppKey 写入仓库文件**（如 `.env` 或 workflow 中明文）。CI 中通过
  `${{ secrets.PINME_APPKEY }}` 注入为环境变量。

### 认证与部署

CI 中认证无需交互：直接调用脚本，或 `pinme set-appkey "$PINME_APPKEY"`。
发布静态站点使用 `pinme upload <dist>`（免费）；如需绑定域名才用
`--domain`（扣费）。

> 脚本工具集中的 `pm-auth.sh`、`pm-deploy-static.sh` 均可用于 CI。
> 在 CI 设置 `PM_FORCE=1` 可跳过交互式费用确认（仅在确实要发布/绑定时）。

### 官方文档

- [使用 PinMe 的 GitHub Actions 自动部署](https://pinme.eth.limo/#/docs?id=github-actions-deployment)
- [高级用法与最佳实践](https://pinme.eth.limo/#/docs?id=advanced-usage)

本仓库提供开箱即用的示例 workflow：`.github/workflows/deploy.yml`。
