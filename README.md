# Lolia-FRP for OpenWrt

独立的 OpenWrt / ImmortalWrt 软件包项目，目标是分别提供：

- 原版 FRP（frpc / frps）
- Lolia-FRP（lolia-frpc / lolia-frps）
- 独立的 LuCI 中文管理界面
- TOML 粘贴、导入、校验、备份和持久化管理

## 当前阶段

本仓库先验证上游 Lolia-FRP 源码的交叉编译链路。当前 CI 会构建 Linux 多架构 FRPC/FRPS，并上传 GitHub Actions artifacts。后续再接入 OpenWrt SDK，生成对应 target / ABI 的 IPK。

## 配置持久化规划

- `/etc/lolia-frp/frpc.toml`
- `/etc/lolia-frp/frps.toml`
- `/etc/lolia-frp/backups/`

TOML 是用户维护的独立配置文件，不由 UCI 自动生成或覆盖。UCI 只保存 LuCI 管理界面所需的运行选项。

## 二进制隔离规划

- 原版 FRP：`/usr/bin/frpc`、`/usr/bin/frps`
- Lolia-FRP：`/usr/bin/lolia-frpc`、`/usr/bin/lolia-frps`

两套程序使用独立 init 服务和配置文件，避免互相覆盖。

## 构建

GitHub Actions 工作流 `.github/workflows/build-lolia.yml` 支持手动触发和源码更新触发。首轮验证构建 Linux arm64、amd64、armv7、mips、mipsle 的 frpc/frps。

> 注意：普通 Linux 交叉编译产物不等于可直接安装的 OpenWrt IPK。正式 IPK 必须使用匹配 OpenWrt 版本、target、架构和 ABI 的 SDK 构建。
