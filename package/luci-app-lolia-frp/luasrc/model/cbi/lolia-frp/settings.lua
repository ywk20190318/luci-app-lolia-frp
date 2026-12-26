local fs = require "nixio.fs"
local sys = require "luci.sys"
local uci = require "luci.model.uci".cursor()

local CONFIG_DIR = "/etc/lolia-frp"
local MAX_CONFIG_SIZE = 1024 * 1024

local m = Map("lolia-frp", translate("FRP / Lolia-FRP"),
	translate("直接编辑设备上的 TOML 配置文件。修改后点击页面底部的“保存并应用”，插件会写回文件并重启已启用的服务。"))

local s = m:section(NamedSection, "main", "main", translate("运行设置"))
s.addremove = false

local engine = s:option(ListValue, "engine", translate("程序版本"))
engine:value("lolia", translate("Lolia-FRP"))
engine:value("frp", translate("原版 FRP"))
engine.default = "lolia"

local client_enable = s:option(Flag, "client_enable", translate("启用客户端"))
client_enable.rmempty = false

local server_enable = s:option(Flag, "server_enable", translate("启用服务端"))
server_enable.rmempty = false

local function binary_for(role)
	local selected = uci:get("lolia-frp", "main", "engine") or "lolia"
	if selected == "frp" then
		return role == "client" and "/usr/bin/frpc" or "/usr/bin/frps"
	end
	return role == "client" and "/usr/bin/lolia-frpc" or "/usr/bin/lolia-frps"
end

local function validate_toml(role, value)
	if value == nil then
		value = ""
	end
	if type(value) ~= "string" then
		return nil, translate("配置内容格式无效")
	end
	-- Empty files are allowed while preparing the other side's configuration.
	if value == "" then
		return true
	end
	if #value > MAX_CONFIG_SIZE then
		return nil, translate("配置文件超过 1 MiB 限制")
	end

	local binary = binary_for(role)
	-- Configuration can be prepared before the optional binary is installed.
	if not fs.access(binary, "x") then
		return true
	end

	local tmp = "/tmp/lolia-frp-validate-" .. role .. ".toml"
	local log = "/tmp/lolia-frp-verify-" .. role .. ".log"
	if not fs.writefile(tmp, value) then
		return nil, translate("无法创建临时校验文件")
	end
	fs.chmod(tmp, "0600")
	local rc = sys.call(binary .. " verify -c " .. tmp .. " >" .. log .. " 2>&1")
	local output = fs.readfile(log) or ""
	fs.unlink(tmp)
	fs.unlink(log)
	if rc ~= 0 then
		return nil, output ~= "" and output or translate("TOML 校验失败")
	end
	return true
end

local function write_config(role, value)
	local filename = role == "client" and "frpc.toml" or "frps.toml"
	local path = CONFIG_DIR .. "/" .. filename
	local tmp = path .. ".tmp"

	local valid, err = validate_toml(role, value)
	if not valid then
		return nil, err
	end

	if not fs.mkdir(CONFIG_DIR) and not fs.access(CONFIG_DIR) then
		return nil, translate("无法创建配置目录")
	end
	if not fs.writefile(tmp, value) then
		return nil, translate("写入临时配置文件失败")
	end
	fs.chmod(tmp, "0600")
	if not fs.rename(tmp, path) then
		fs.unlink(tmp)
		return nil, translate("替换配置文件失败")
	end

	-- The TOML file is the source of truth. Restart only after a successful write.
	sys.call("/etc/init.d/lolia-frp restart >/dev/null 2>&1")
	return true
end

local function add_config_editor(option_name, title, filename, role, description)
	local option = s:option(TextValue, option_name, title)
	option.rows = 30
	option.wrap = "off"
	option.rmempty = false
	option.description = description .. " " ..
		translate("此处显示的就是设备上的实际配置文件；编辑后直接保存即可，不需要导入或导出。")
	option.cfgvalue = function()
		return fs.readfile(CONFIG_DIR .. "/" .. filename) or ""
	end
	option.write = function(self, section, value)
		local ok, err = write_config(role, value)
		if not ok then
			error(err)
		end
	end
	option.remove = function() end
	return option
end

add_config_editor("frpc_toml", translate("客户端配置：/etc/lolia-frp/frpc.toml"),
	"frpc.toml", "client", translate("客户端 frpc.toml"))
add_config_editor("frps_toml", translate("服务端配置：/etc/lolia-frp/frps.toml"),
	"frps.toml", "server", translate("服务端 frps.toml"))

return m
