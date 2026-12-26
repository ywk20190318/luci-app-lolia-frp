# Lolia-FRP — OpenWrt 一体化 LuCI 管理包

本项目的核心交付物是 **一个完整的、架构无关的 LuCI 管理 IPK（all 版本）**，不是 FRPC/FRPS 二进制集合。

## 目标交付

- 单一 LuCI 中文管理界面，同时管理原版 FRP 与 Lolia-FRP。
- 在界面中选择使用原版 FRP 或 Lolia-FRP；客户端、服务端分别启停。
- 客户端与服务端 TOML 独立编辑、导入/粘贴、持久化和备份。
- TOML 不由 UCI 自动生成或覆盖。
- 一个 LuCI 包面向不同 OpenWrt 设备架构，使用 `Architecture: all`。
- 运行时检测四种可执行文件：`frpc`、`frps`、`lolia-frpc`、`lolia-frps`。

## 固定路径

| 用途 | 路径 |
|---|---|
| 原版客户端/服务端 | `/usr/bin/frpc`、`/usr/bin/frps` |
| Lolia 客户端/服务端 | `/usr/bin/lolia-frpc`、`/usr/bin/lolia-frps` |
| UCI 管理参数 | `/etc/config/lolia-frp` |
| 客户端 TOML | `/etc/lolia-frp/frpc.toml` |
| 服务端 TOML | `/etc/lolia-frp/frps.toml` |
| TOML 备份 | `/etc/lolia-frp/backups/` |

## 当前实现状态

已建立 `package/luci-app-lolia-frp/` 的 LuCI 包骨架，包括中文菜单、统一设置页、程序版本选择、客户端/服务端开关、TOML 文件编辑与备份、init 服务及升级保留规则。

**尚未完成正式 SDK 编译与设备实测。** 当前先完成 LuCI 功能，再验证 `Architecture: all` IPK。FRPC/FRPS 二进制属于可选运行时依赖，不是本项目的主要交付目标，也不会塞进这个 all 架构 LuCI 包。

## SDK 编译

在匹配的 OpenWrt/ImmortalWrt SDK 中：

```sh
make package/luci-app-lolia-frp/compile V=s
```

本包声明 `LUCI_PKGARCH:=all`。最终仍需用 SDK 检查生成 IPK 的控制信息确实为 `Architecture: all`。
