# luci-app-lolia-frp — OpenWrt / ImmortalWrt LuCI 管理插件

本仓库只交付 LuCI 管理界面安装包：**IPK（OpenWrt 24.10 / opkg）和 APK（OpenWrt 25.12 / apk）**。安装包为架构无关的界面包；不编译、不分发、不下载、不安装或更新任何 FRP/Lolia-FRP 二进制。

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

请根据设备 CPU 架构和系统环境下载程序。Lolia-FRP 的发布包中可执行文件默认名为 `frpc`；如需由本插件以 Lolia-FRP 模式管理，请将其放置为 `/usr/bin/lolia-frpc`。服务端对应文件为 `lolia-frps`。本插件不会代替用户下载或重命名二进制。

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
