include $(TOPDIR)/rules.mk

LUCI_TITLE:=LuCI manager for FRP and Lolia-FRP
LUCI_DEPENDS:=+luci-base +luci-compat +uci +rpcd-mod-file +uclient-fetch +jsonfilter
LUCI_PKGARCH:=all
LUCI_DESCRIPTION:=Architecture-independent LuCI manager for upstream FRP and Lolia-FRP. Binaries are provided separately.

PKG_VERSION:=1.0.2
PKG_RELEASE:=6

include $(TOPDIR)/feeds/luci/luci.mk

# Feed scanner marker: luci.mk expands BuildPackage indirectly.
# $(call BuildPackage)
