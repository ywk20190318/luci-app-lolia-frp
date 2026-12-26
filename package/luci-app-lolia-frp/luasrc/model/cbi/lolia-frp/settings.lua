local fs = require "nixio.fs"
local sys = require "luci.sys"
local uci = require "luci.model.uci".cursor()

local CONFIG_DIR = "/etc/lolia-frp"
local LOG_DIR = "/var/log/lolia-frp"
local MAX_CONFIG_SIZE = 1024 * 1024

local m = Map("lolia-frp", translate("FRP / Lolia-FRP"),
	translate("统一管理程序版本、上游同步、TOML 配置、运行状态和日志。配置直接保存到设备上的实际文件。"))

local s = m:section(NamedSection, "main", "main", translate("基础设置"))
s.addremove = false

local engine = s:option(ListValue, "engine", translate("程序版本"))
engine:value("lolia", translate("Lolia-FRP"))
engine:value("frp", translate("原版 FRP"))
engine.default = "lolia"
engine.description = translate("选择后，客户端和服务端均使用对应版本的独立二进制文件。")

local function binary_for(role)
	local selected = uci:get("lolia-frp", "main", "engine") or "lolia"
	if selected == "frp" then
		return role == "client" and "/usr/bin/frpc" or "/usr/bin/frps"
	end
	return role == "client" and "/usr/bin/lolia-frpc" or "/usr/bin/lolia-frps"
end

local client_enable = s:option(Flag, "client_enable", translate("启用客户端"))
client_enable.rmempty = false
local server_enable = s:option(Flag, "server_enable", translate("启用服务端"))
server_enable.rmempty = false

local function add_info(option_name, title, callback)
	local option = s:option(DummyValue, option_name, title)
	option.rawhtml = false
	option.cfgvalue = function()
		return callback()
	end
	return option
end

local function binary_info(role)
	local path = binary_for(role)
	if fs.access(path, "x") then
		local version = sys.exec(path .. " --version 2>/dev/null")
		version = (version or ""):gsub("[\r\n]+$", "")
		return translate("已安装") .. " — " .. path .. (version ~= "" and (" — " .. version) or "")
	end
	return translate("未安装") .. " — " .. path
end

add_info("client_binary_info", translate("客户端程序文件"), function() return binary_info("client") end)
add_info("server_binary_info", translate("服务端程序文件"), function() return binary_info("server") end)
add_info("config_dir_info", translate("配置文件目录"), function()
	return CONFIG_DIR .. "/frpc.toml  |  " .. CONFIG_DIR .. "/frps.toml"
end)

local sync = s:option(Button, "sync_upstream", translate("同步上游程序"))
sync.inputtitle = translate("立即同步客户端和服务端")
sync.inputstyle = "apply"
sync.description = translate("从所选程序的上游 GitHub Release 下载适配本机架构的客户端和服务端，校验 SHA256 与 --version 后安装。不会把二进制打包进 LuCI 插件。")
sync.write = function()
	local selected = uci:get("lolia-frp", "main", "engine") or "lolia"
	fs.mkdir(LOG_DIR)
	local log = LOG_DIR .. "/sync.log"
	local command = "/bin/sh /usr/libexec/lolia-frp/binary-manager " ..
		selected .. " sync all >" .. log .. " 2>&1"
	local rc = sys.call(command)
	local output = fs.readfile(log) or ""
	if rc ~= 0 then
		error(translate("上游同步失败：") .. output)
	end
end

local function service_state(role)
	local raw = sys.exec("ubus call service list '{\"name\":\"lolia-frp\",\"verbose\":true}' 2>/dev/null") or ""
	local instance = '"' .. role .. '"'
	local start_at = raw:find(instance, 1, true)
	if start_at then
		local block = raw:sub(start_at, math.min(#raw, start_at + 600))
		if block:find('"running"%s*:%s*true') then
			return true
		end
	end
	return false
end

local function link_state(role)
	local log = LOG_DIR .. "/" .. (role == "client" and "frpc.log" or "frps.log")
	local content = fs.readfile(log) or ""
	if role == "server" then
		return service_state(role) and translate("服务运行中") or translate("服务未运行")
	end
	if content:find("login to server success", 1, true) or
		content:find("start proxy success", 1, true) or
		content:find("start working", 1, true) then
		return service_state(role) and translate("已连接（根据运行日志判断）") or translate("曾连接，当前进程未运行")
	end
	if content:find("start error", 1, true) or
		content:find("connection refused", 1, true) or
		content:find("i/o timeout", 1, true) or
		content:find("network is unreachable", 1, true) then
		return service_state(role) and translate("运行中，但连接异常（请查看日志）") or translate("连接失败 / 进程未运行")
	end
	return service_state(role) and translate("进程运行中，尚未确认连接") or translate("未运行")
end

add_info("client_status", translate("客户端连接状态"), function() return link_state("client") end)
add_info("server_status", translate("服务端运行状态"), function() return link_state("server") end)
add_info("log_dir_info", translate("日志目录"), function()
	return LOG_DIR .. "/frpc.log  |  " .. LOG_DIR .. "/frps.log  |  " .. LOG_DIR .. "/sync.log"
end)

local function validate_toml(role, value)
	if value == nil then value = "" end
	if type(value) ~= "string" then
		return nil, translate("配置内容格式无效")
	end
	if value == "" then return true end
	if #value > MAX_CONFIG_SIZE then
		return nil, translate("配置文件超过 1 MiB 限制")
	end
	local binary = binary_for(role)
	if not fs.access(binary, "x") then return true end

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
	if not valid then return nil, err end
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
	sys.call("/etc/init.d/lolia-frp restart >/dev/null 2>&1")
	return true
end

local function add_config_editor(option_name, title, filename, role)
	local option = s:option(TextValue, option_name, title)
	option.rows = 28
	option.wrap = "off"
	option.rmempty = false
	option.description = translate("直接编辑并保存设备上的实际文件：") .. CONFIG_DIR .. "/" .. filename
	option.cfgvalue = function()
		return fs.readfile(CONFIG_DIR .. "/" .. filename) or ""
	end
	option.write = function(self, section, value)
		local ok, err = write_config(role, value)
		if not ok then error(err) end
	end
	option.remove = function() end
	return option
end

add_config_editor("frpc_toml", translate("客户端 TOML 配置"), "frpc.toml", "client")
add_config_editor("frps_toml", translate("服务端 TOML 配置"), "frps.toml", "server")

return m
