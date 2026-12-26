local fs = require "nixio.fs"
local sys = require "luci.sys"
local util = require "luci.util"
local uci = require "luci.model.uci".cursor()

local m = Map("lolia-frp", translate("FRP 运行状态"),
	translate("查看客户端、服务端运行情况，执行服务控制并查看系统日志。"))

local s = m:section(SimpleSection)
s.template = "cbi/nullsection"

local engine = uci:get("lolia-frp", "main", "engine") or "frp"
local names = {
	frp = { client = "frpc", server = "frps" },
	lolia = { client = "lolia-frpc", server = "lolia-frps" }
}
local selected = names[engine] or names.frp

local function process_state(binary)
	local pid = sys.exec("pidof " .. binary .. " 2>/dev/null")
	if pid and pid:match("%d") then
		return translate("运行中") .. " (PID: " .. util.pcdata(pid:gsub("%s+$", "")) .. ")"
	end
	return translate("未运行")
end

local function add_state(key, title, binary)
	local v = s:option(DummyValue, key, title)
	v.rawhtml = true
	v.cfgvalue = function()
		local exists = fs.access("/usr/bin/" .. binary, "x")
		local status = process_state(binary)
		local color = exists and (status:find(translate("运行中"), 1, true) and "#16803c" or "#b45309") or "#b91c1c"
		local label = exists and status or translate("未安装") .. ": /usr/bin/" .. binary
		return "<span style='color:" .. color .. ";font-weight:bold'>" .. label .. "</span>"
	end
end

add_state("client_state", translate("客户端"), selected.client)
add_state("server_state", translate("服务端"), selected.server)

local control = m:section(SimpleSection, translate("服务控制"))
local function add_button(name, title, command, style)
	local b = control:option(Button, name, title)
	b.inputtitle = title
	b.inputstyle = style
	b.write = function()
		sys.call("/etc/init.d/lolia-frp " .. command .. " >/dev/null 2>&1")
	end
end
add_button("start", translate("启动"), "start", "apply")
add_button("stop", translate("停止"), "stop", "reset")
add_button("restart", translate("重启"), "restart", "apply")

local logs = m:section(SimpleSection, translate("最近日志"))
local log = logs:option(DummyValue, "logread", translate("系统日志（最近 100 行）"))
log.rawhtml = true
log.cfgvalue = function()
	local output = sys.exec("logread 2>/dev/null | grep -E 'lolia-frp|frpc|frps' | tail -n 100")
	if not output or output == "" then
		output = translate("暂无相关日志")
	end
	return "<pre style='white-space:pre-wrap;max-height:480px;overflow:auto'>" ..
		util.pcdata(output) .. "</pre>"
end

return m
