include $(TOPDIR)/rules.mk

LUCI_TITLE:=LuCI support for FRP and Lolia-FRP
LUCI_DEPENDS:=+luci-base +luci-compat +uci
LUCI_PKGARCH:=all
PKG_NAME:=luci-app-lolia-frp
PKG_VERSION:=1.0.0
PKG_RELEASE:=1

include $(INCLUDE_DIR)/package.mk
include $(TOPDIR)/feeds/luci/luci.mk

# This is an architecture-independent LuCI application.
# FRP/Lolia-FRP executables are detected at runtime and packaged separately.
