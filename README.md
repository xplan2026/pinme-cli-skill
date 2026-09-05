<p align="center">
  <h1 align="center">pinme-cli-skill</h1>
  <p align="center">
    PinMe CLI 部署与运维工具集 —— 支持受限网络 AppKey 认证、静态部署与 GitHub Actions 自动发布
  </p>
</p>

<p align="center">
  <a href="./LICENSE"><img alt="License: MIT" src="https://img.shields.io/badge/License-MIT-yellow.svg"></a>
  <img alt="Platform: Shell" src="https://img.shields.io/badge/platform-Shell%2Fbash-blue">
  <img alt="PinMe CLI v2" src="https://img.shields.io/badge/PinMe%20CLI-%3E%3D2.0-blue">
</p>

---

## 简介

`pinme-cli-skill` 是一套开箱即用的 **PinMe（[glitternetwork/pinme](https://github.com/glitternetwork/pinme)）部署与运维工具集**。

它解决三个核心痛点：

1. **受限网络下的认证**：浏览器登录（`pinme login`）依赖官网页面，易被网络白名单拦截。
   本工具用 **AppKey**（`pinme set-appkey`）走 `pinme.dev` API 完成认证，**不依赖官网页面**。
2. **成本安全**：PinMe 账户余额为真实额度。所有扣费操作（绑定域名 / create / save）默认被
   拦截，需显式确认或设置 `PM_FORCE=1`。
3. **CI/自动化**：提供可直接复用的 **GitHub Actions workflow**，实现 push 即发布到 PinMe。

> 定位：作为**独立开源工具仓库**分发。脚本与 workflow 可被任意其它项目复制、引用，
> 也可作为 Agent（CodeBuddy / Claude 等）的 skill 触发使用。

## 特性

- **AppKey 认证**（幂等，stdin 注入防密钥泄漏）
- **静态部署**到 IPFS，获取公网 `.eth.limo` URL（每次上传 $0.010，见 [计费](./docs/pinme-price.md)）
- **域名绑定**（PinMe 子域名 `$0.300` / 自有 DNS 域名 `$0.001`，可选）
- **全栈项目管理**（`pinme create` 生成的 Worker + D1 + 前端的分层更新与清理）
- **GitHub Actions 自动部署**示例（push 即发布）
- **成本保护**：扣费操作默认拦截
- **凭据不入库**：从 `.env` / 环境变量 / GitHub Secrets 读取

## 目录结构

```
.
├── SKILL.md                    # Agent skill 触发引导（供 CodeBuddy 等加载）
├── scripts/                    # Shell 工具集（核心）
│   ├── pm-lib.sh               #   共享库：凭据读取 / 认证 / 成本保护
│   ├── pm-auth.sh              #   认证（幂等）
│   ├── pm-status.sh            #   只读查询（认证/钱包/域名/历史）
│   ├── pm-deploy-static.sh     #   静态部署（可选绑定域名）
│   ├── pm-project.sh           #   全栈项目 create / save
│   ├── pm-update.sh            #   分层更新 web / worker / db
│   ├── pm-clean.sh             #   移除内容 / 删除项目
│   └── pm-car.sh               #   CAR 导入/导出
├── .github/workflows/deploy.yml # GitHub Actions 静态部署示例
├── docs/references/cli-reference.md  # 实证命令矩阵 / 网络与成本要点 / 已知坑
└── .env.example                # 凭据模板（复制为 .env 使用）
```

## 快速开始（本地）

前置：`Node.js >= 16.13`，已全局安装 CLI：

```bash
npm install -g pinme && pinme --version   # 期望 v2.x
```

### 1. 配置凭据

复制模板并填写（**.env 不会入库**）：

```bash
cp .env.example .env
# 编辑 .env：Pinme_Account_AppKey=<钱包地址>-<JWT>
```

也可通过环境变量 `Pinme_Account_AppKey` 提供。

### 2. 认证与查看状态

```bash
scripts/pm-auth.sh            # AppKey 认证（幂等）
scripts/pm-status.sh all      # 查看认证 / 钱包 / 域名 / 历史（只读）
```

### 3. 部署静态站点

```bash
# 纯发布（免费），返回公网 URL
scripts/pm-deploy-static.sh ./dist

# 发布并绑定 PinMe 子域名（扣费，需确认）
scripts/pm-deploy-static.sh ./dist --domain my-site
```

### 4. 全栈项目分层更新

```bash
# 在含 pinme.toml 的项目根执行
scripts/pm-update.sh web       # 仅更新前端
scripts/pm-update.sh worker    # 仅更新 Worker
scripts/pm-update.sh db        # 仅执行数据库迁移
scripts/pm-update.sh all
```

## GitHub Actions 自动部署

未来大部分项目会采用 **GitHub Pages / Actions** 发布。本仓库提供开箱即用的
示例 workflow：[`.github/workflows/deploy.yml`](./.github/workflows/deploy.yml)。

**在目标仓库启用（3 步）：**

1. 复制 `deploy.yml` 到你的仓库 `.github/workflows/`。
2. 在仓库 `Settings → Secrets and variables → Actions` 新增 secret：
   - **名称**：`PINME_APPKEY`
   - **值**：`<钱包地址>-<JWT>`（等价于 `.env` 的 `Pinme_Account_AppKey`）
3. 触发：推送 `main`/`master` 分支，或手动 `Run workflow`（可填构建目录、可选绑定域名）。

> **安全**：AppKey 只通过 GitHub Secrets 注入，绝不写入仓库文件。
> 纯发布（不填 `bind_domain`）不扣费；绑定域名会扣费，请谨慎。

## 脚本一览

| 脚本 | 用途 | 扣费 |
|------|------|------|
| `pm-auth.sh` | AppKey 认证（幂等） | 否 |
| `pm-status.sh` | 只读查询认证/钱包/域名/历史 | 否 |
| `pm-deploy-static.sh` | 静态部署（`--domain` 才扣费） | 视参数 |
| `pm-project.sh` | 全栈项目 create / save | 是 |
| `pm-update.sh` | 分层更新 web / worker / db | 否 |
| `pm-clean.sh` | 移除内容 / 删除项目 | 否（删除不可逆） |
| `pm-car.sh` | CAR 导入/导出 | 否 |

## 文档与参考

- 命令矩阵 / 网络与成本要点 / 已知坑：[`docs/references/cli-reference.md`](./docs/references/cli-reference.md)
- PinMe 计费规则：[`docs/pinme-price.md`](./docs/pinme-price.md)
- Agent skill 说明：[`SKILL.md`](./SKILL.md)
- PinMe 官方 GitHub Actions 文档：
  - [使用 PinMe 的 GitHub Actions 自动部署](https://pinme.eth.limo/#/docs?id=github-actions-deployment)
  - [高级用法与最佳实践](https://pinme.eth.limo/#/docs?id=advanced-usage)
- PinMe 官网：https://pinme.eth.limo/
- PinMe GitHub：https://github.com/glitternetwork/pinme

## 已知要点（实证）

- AppKey 格式 `<address>-<JWT>`；`set-appkey` 校验仅查格式，不实时联网。
- 关键域名是 **`pinme.dev`（API）**，官网 `pinme.eth.limo` 不可达时仍可用 CLI。
- 部署 URL 形如 `https://<hash>.pinit.eth.limo`（公网可访问）。
- 绑定 PinMe 子域名（无点域名）扣费 `$0.300`/次，DNS 域名（含点域名）`$0.001`/次；
  纯上传每次 `$0.010`。完整计费见 [`docs/pinme-price.md`](./docs/pinme-price.md)。
- `create` 后台安装依赖可能漏装 `@rollup/rollup-linux-x64-gnu` 导致前端构建失败；
  修复：`npm install -D @rollup/rollup-linux-x64-gnu`。
- `pinme export` 在本环境曾失败，疑似后端 CAR 服务限制。

## 许可证

[MIT](./LICENSE)
