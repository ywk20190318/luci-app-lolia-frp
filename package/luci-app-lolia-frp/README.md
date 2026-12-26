# luci-app-lolia-frp

架构无关（IPK `Architecture: all`）的 LuCI 管理应用，统一管理原版 FRP 与 Lolia-FRP。

## 界面语言

- **默认语言：简体中文**。首次安装时，如果 LuCI 尚未明确设置语言（为空或 `auto`），将默认切换为简体中文（`zh_cn`）。
- **支持语言：简体中文、English、日本語**。
- 不提供其他语言翻译。
- 如果用户已经明确设置了 LuCI 语言，安装时不会覆盖该设置。可在 LuCI 系统语言设置中切换；对应翻译包由 OpenWrt/ImmortalWrt 的 LuCI 翻译机制提供。

## 功能

- 单一 LuCI 菜单管理原版 FRP / Lolia-FRP。
- 可切换使用哪一套程序，客户端和服务端可分别启用。
- 客户端、服务端 TOML 独立编辑和持久化。
- 保存 TOML 前自动备份旧文件。
- 不使用 UCI 自动生成 TOML，避免覆盖手工配置。
- 检测四个可执行文件是否存在。

## 固定路径

- 原版：`/usr/bin/frpc`、`/usr/bin/frps`
- Lolia：`/usr/bin/lolia-frpc`、`/usr/bin/lolia-frps`
- UCI：`/etc/config/lolia-frp`
- TOML：`/etc/lolia-frp/frpc.toml`、`/etc/lolia-frp/frps.toml`
- 备份：`/etc/lolia-frp/backups/`

## 构建

将本目录放入 OpenWrt/ImmortalWrt SDK 的 package/ 目录，执行：

```sh
make package/luci-app-lolia-frp/compile V=s
```

本包只包含 LuCI、Lua、Shell 和配置文件，声明为架构无关；FRP 可执行文件由对应架构的软件包提供。
