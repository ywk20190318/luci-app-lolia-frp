# luci-app-lolia-frp — OpenWrt / ImmortalWrt LuCI 管理插件

本仓库只交付 LuCI 管理界面安装包：**IPK（OpenWrt 24.10 / opkg）和 APK（OpenWrt 25.12 / apk）**。安装包为架构无关的界面包；不编译、不分发，也不将 FRP/Lolia-FRP 二进制打入安装包或 Release。用户可在设备端通过 LuCI 自动同步上游二进制，或手动上传已有二进制。

## 功能

- 一个 LuCI 界面统一管理上游 FRP 与 Lolia-FRP。
- 客户端、服务端独立启停，独立 TOML 配置。
- 保存和导入 TOML 前调用当前所选 FRP/Lolia-FRP 二进制的 `verify -c` 校验；校验失败不覆盖现有配置。
- 保存、导入和恢复前自动备份旧配置；可从 LuCI 页面恢复最近备份。
- 支持客户端/服务端 TOML 分别导入与导出，上传文件限制为 1 MiB，并使用独立暂存目录。启用中的对应服务在配置变更后自动重启。
- 显示程序文件检测、客户端/服务端进程状态及最近系统日志。
- 显示上游 FRP 与 Lolia-FRP 的官方仓库、网站、文档和 Release 下载入口。
- 配置与备份目录加入 sysupgrade 保留清单。
- 默认简体中文，支持简体中文、英文、日文。

## 二进制文件由用户自行安装

| 实现 | 客户端 | 服务端 |
|---|---|---|
| 上游 FRP | `/usr/bin/frpc` | `/usr/bin/frps` |
| Lolia-FRP | `/usr/bin/lolia-frpc` | `/usr/bin/lolia-frps` |

官方来源：
- 上游 FRP：<https://github.com/fatedier/frp> · <https://gofrp.org/> · <https://github.com/fatedier/frp/releases>
- Lolia-FRP：<https://github.com/Lolia-FRP/lolia-frp> · <https://lolia.link/> · <https://docs.lolia.link/> · <https://github.com/Lolia-FRP/lolia-frp/releases>

在 LuCI 页面可选择“自动同步上游最新版本”，插件会识别设备 CPU 架构，下载所选官方 Release 的 Linux 压缩包，校验 SHA256，并测试客户端/服务端二进制后安装。也可分别手动上传客户端和服务端可执行文件；安装前会执行 `--version` 检查，失败不会覆盖原文件。旧文件会保留为 `.previous`。标准 FRP 与 Lolia-FRP 使用独立路径，切换程序类型不会混用二进制。自动同步需要设备具备 HTTPS 下载、`jsonfilter`、`tar` 和 `sha256sum`。

## 配置与持久化

- UCI：`/etc/config/lolia-frp`
- 客户端 TOML：`/etc/lolia-frp/frpc.toml`
- 服务端 TOML：`/etc/lolia-frp/frps.toml`
- 自动备份：`/etc/lolia-frp/backups/`
- 导入暂存：`/etc/luci-uploads/lolia-frp/`

配置校验依赖所选二进制提供 `verify -c` 子命令；请使用支持该命令的 FRP/Lolia-FRP 版本。导入的配置会先校验，再原子替换正式配置。

## 构建

GitHub Actions 分别使用 OpenWrt 24.10.7 x86_64 SDK 构建 IPK，以及 OpenWrt 25.12.0 x86_64 SDK 构建 APK；包声明 `Architecture: all`，不包含架构相关二进制。CI 同时检查 Lua、JSON 与 Shell 语法。安装包不包含 FRP 二进制。

构建成功后 workflow 会自动创建 GitHub Pre-release，并上传 IPK 与 APK；正式下载请进入仓库 Releases。Actions Artifacts 作为临时构建产物保留 30 天。手动触发：Actions → Build LuCI IPK and APK。
