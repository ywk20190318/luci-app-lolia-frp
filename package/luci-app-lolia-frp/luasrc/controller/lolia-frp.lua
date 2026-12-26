module("luci.controller.lolia-frp", package.seeall)

function index()
	if not nixio.fs.access("/etc/config/lolia-frp") then
		return
	end

	local root = entry({"admin", "services", "lolia-frp"}, cbi("lolia-frp/settings"), _("FRP 管理"), 60)
	root.dependent = false
	root.leaf = true
end
