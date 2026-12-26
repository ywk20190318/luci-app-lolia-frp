# luci-app-lolia-frp

架构无关的 LuCI 管理应用，统一管理上游 FRP 与 Lolia-FRP。此包仅包含 LuCI、Lua、Shell 和配置文件，不包含任何 frpc/frps 二进制。

## 功能
- 原版 FRP / Lolia-FRP 实现选择。
- 客户端、服务端独立启停与 TOML 文件。
- 保存时自动备份 TOML；服务启用时自动重启对应实例。
- 进程状态、二进制存在性及 logread 日志查看。
- sysupgrade 配置保留。

## 语言
默认简体中文（仅在 LuCI 语言未设置或为 auto 时设置），支持简体中文、英文和日文。

## 路径
- UCI：`/etc/config/lolia-frp`
- TOML：`/etc/lolia-frp/frpc.toml`、`/etc/lolia-frp/frps.toml`
- 备份：`/etc/lolia-frp/backups/`
- 二进制由用户自行安装：`/usr/bin/frpc`、`/usr/bin/frps`、`/usr/bin/lolia-frpc`、`/usr/bin/lolia-frps`

## 构建
`make package/luci-app-lolia-frp/compile V=s`
