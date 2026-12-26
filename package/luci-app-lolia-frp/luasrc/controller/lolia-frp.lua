module("luci.controller.lolia-frp", package.seeall)

function index()
	if not nixio.fs.access("/etc/config/lolia-frp") then
		return
	end

	entry({"admin", "services", "lolia-frp"}, firstchild(), _("FRP 管理"), 60).dependent = false
	entry({"admin", "services", "lolia-frp", "settings"}, cbi("lolia-frp/settings"), _("总览与配置"), 10)
end
