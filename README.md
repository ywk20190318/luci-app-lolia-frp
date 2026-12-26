# luci-app-lolia-frp — OpenWrt / ImmortalWrt LuCI 管理插件

本仓库交付一个架构无关的 LuCI 管理 IPK（`Architecture: all`），用于统一管理上游 FRP 与 Lolia-FRP。**本仓库不编译、不分发、不维护 frpc/frps 二进制文件**；请自行安装对应平台的程序文件。

## 功能

- 一个中文 LuCI 界面管理原版 FRP 与 Lolia-FRP。
- 客户端、服务端独立启停，独立 TOML 配置。
- 保存 TOML 时自动备份旧配置；启用中的对应服务会自动重启。
- 显示程序文件检测、客户端/服务端进程状态及最近系统日志。
- 配置与备份目录加入 sysupgrade 保留清单。
- 默认简体中文，支持简体中文、英文、日文。

## 程序文件（由用户自行提供）

| 版本 | 客户端 | 服务端 |
|---|---|---|
| 上游 FRP | `/usr/bin/frpc` | `/usr/bin/frps` |
| Lolia-FRP | `/usr/bin/lolia-frpc` | `/usr/bin/lolia-frps` |

选择的实现必须与配置文件格式兼容。程序缺失或配置为空时，服务不会启动。

## 配置与持久化

- UCI：`/etc/config/lolia-frp`
- 客户端 TOML：`/etc/lolia-frp/frpc.toml`
- 服务端 TOML：`/etc/lolia-frp/frps.toml`
- 自动备份：`/etc/lolia-frp/backups/`

TOML 是独立文件，不会由 UCI 自动生成或覆盖。每次通过 LuCI 保存时先备份旧文件。升级保留同时通过 `/etc/sysupgrade.conf` 维护。

## 构建

GitHub Actions 在 OpenWrt 24.10.7 SDK 下分别使用 aarch64_generic 和 x86_64 SDK 构建并检查 IPK 控制信息中的 `Architecture: all`。两种 SDK 构建出的包应保持架构无关。手动触发：Actions → Build LuCI IPK。

本地 SDK：

```sh
make package/luci-app-lolia-frp/compile V=s
```

构建成功与设备实测状态以 GitHub Actions 结果和实际安装测试为准；未通过验证前不宣称兼容性已完成。
