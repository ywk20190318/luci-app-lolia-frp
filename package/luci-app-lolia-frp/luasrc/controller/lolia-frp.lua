module("luci.controller.lolia-frp", package.seeall)

function index()
	if not nixio.fs.access("/etc/config/lolia-frp") then
		return
	end

	local root = entry({"admin", "services", "lolia-frp"}, firstchild(), _("FRP 管理"), 60)
	root.dependent = false
	entry({"admin", "services", "lolia-frp", "status"}, cbi("lolia-frp/status"), _("运行状态"), 10)
	entry({"admin", "services", "lolia-frp", "settings"}, cbi("lolia-frp/settings"), _("配置管理"), 20)
end
