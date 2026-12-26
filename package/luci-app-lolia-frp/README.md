# luci-app-lolia-frp

架构无关的 LuCI 管理应用。只打包 LuCI、Lua、Shell 和配置文件，不包含任何 FRP/Lolia-FRP 可执行文件。

## 支持的包格式
- IPK：OpenWrt 24.10 / opkg 系列。
- APK：OpenWrt 25.12 / apk 系列。

## 功能
- 原版 FRP / Lolia-FRP 实现选择。
- 客户端、服务端独立启停与 TOML 文件。
- 保存、导入和恢复前调用所选二进制的 `verify -c` 校验 TOML；校验失败不会覆盖当前配置。
- 自动备份、备份恢复、客户端/服务端配置导入与导出。
- 上传文件限制为 1 MiB，使用独立暂存目录；服务启用时配置变更后自动重启对应实例。
- 进程状态、二进制存在性及 logread 日志查看。
- 界面提供 FRP、Lolia-FRP 官方仓库、网站、文档和 Release 链接。
- sysupgrade 配置保留。

## 二进制路径（用户自行下载和安装）
- `/usr/bin/frpc`
- `/usr/bin/frps`
- `/usr/bin/lolia-frpc`
- `/usr/bin/lolia-frps`

## 配置路径
- UCI：`/etc/config/lolia-frp`
- TOML：`/etc/lolia-frp/frpc.toml`、`/etc/lolia-frp/frps.toml`
- 备份：`/etc/lolia-frp/backups/`
- 导入暂存：`/etc/luci-uploads/lolia-frp/`

TOML 校验依赖所选二进制支持 `verify -c` 子命令。
