local fs = require "nixio.fs"
local sys = require "luci.sys"
local m = Map("lolia-frp", translate("FRP / Lolia-FRP"), translate("统一管理原版 FRP 与 Lolia-FRP。两套程序独立选择，客户端和服务端 TOML 分别保存。"))

local s = m:section(NamedSection, "main", "main", translate("运行设置"))
s.addremove = false

local engine = s:option(ListValue, "engine", translate("程序版本"))
engine:value("frp", translate("原版 FRP"))
engine:value("lolia", translate("Lolia-FRP"))
engine.default = "frp"

local client = s:option(Flag, "client_enable", translate("启用客户端"))
client.rmempty = false
local server = s:option(Flag, "server_enable", translate("启用服务端"))
server.rmempty = false

local function toml_option(title, filename, description)
	local o = m:section(TypedSection, "main", title)
	o.addremove = false
	o.anonymous = true
	local v = o:option(TextValue, "toml_" .. filename, title)
	v.rows = 20
	v.wrap = "off"
	v.description = description
	v.cfgvalue = function()
		return fs.readfile("/etc/lolia-frp/" .. filename) or ""
	end
	v.write = function(self, section, value)
		local dir = "/etc/lolia-frp"
		fs.mkdir(dir)
		fs.mkdir(dir .. "/backups")
		local path = dir .. "/" .. filename
		local old = fs.readfile(path)
		if old then
			local stamp = os.date("%Y%m%d-%H%M%S")
			fs.writefile(dir .. "/backups/" .. filename .. "." .. stamp .. ".bak", old)
		end
		fs.writefile(path, value or "")
	end
	v.remove = function() end
	return v
end

toml_option(translate("客户端 TOML"), "frpc.toml", translate("独立保存，不会由 UCI 自动生成或覆盖。"))
toml_option(translate("服务端 TOML"), "frps.toml", translate("独立保存，不会由 UCI 自动生成或覆盖。"))

local status = m:section(SimpleSection)
local st = status:option(DummyValue, "_binaries", translate("程序检测"))
st.rawhtml = true
st.cfgvalue = function()
	local paths = {
		"/usr/bin/frpc", "/usr/bin/frps",
		"/usr/bin/lolia-frpc", "/usr/bin/lolia-frps"
	}
	local out = {}
	for _, p in ipairs(paths) do
		out[#out + 1] = (fs.access(p, "x") and "<span style='color:green'>" or "<span style='color:red'>") .. p .. (fs.access(p, "x") and " 已安装" or " 未安装") .. "</span>"
	end
	return table.concat(out, "<br>")
end

return m
