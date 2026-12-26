local fs = require "nixio.fs"
local sys = require "luci.sys"
local util = require "luci.util"
local http = require "luci.http"
local uci = require "luci.model.uci".cursor()

local CONFIG_DIR = "/etc/lolia-frp"
local BACKUP_DIR = CONFIG_DIR .. "/backups"
local STAGE_DIR = "/etc/luci-uploads/lolia-frp"
local MAX_CONFIG_SIZE = 1024 * 1024

local m = Map("lolia-frp", translate("FRP / Lolia-FRP"),
	translate("在同一页面查看运行状态、粘贴或导入 TOML 配置，并保存、启动和管理客户端/服务端。"))

-- Runtime overview and service controls on the same page as configuration.
local runtime = m:section(SimpleSection, translate("运行状态"))
local selected_engine = uci:get("lolia-frp", "main", "engine") or "lolia"
local runtime_bins = selected_engine == "lolia" and
	{ client = "/usr/bin/lolia-frpc", server = "/usr/bin/lolia-frps" } or
	{ client = "/usr/bin/frpc", server = "/usr/bin/frps" }

local function runtime_value(role, title)
	local v = runtime:option(DummyValue, "runtime_" .. role, title)
	v.rawhtml = true
	v.cfgvalue = function()
		local path = runtime_bins[role]
		local binary = path:match("([^/]+)$")
		local installed = fs.access(path, "x")
		local pid = installed and sys.exec("pidof " .. binary .. " 2>/dev/null") or ""
		local running = pid and pid:match("%d") ~= nil
		local enabled = uci:get("lolia-frp", "main", role .. "_enable") == "1"
		local state = running and (translate("运行中") .. " · PID " .. util.pcdata(pid:gsub("%s+$", ""))) or
			(enabled and translate("已启用，当前未运行") or translate("未启用"))
		local color = running and "#16803c" or (installed and "#b45309" or "#b91c1c")
		local config = role == "client" and CONFIG_DIR .. "/frpc.toml" or CONFIG_DIR .. "/frps.toml"
		local stat = fs.stat(config)
		local config_state = stat and stat.size > 0 and translate("配置文件存在") or translate("配置文件为空或不存在")
		local binary_state = installed and translate("二进制已安装") or (translate("未找到二进制") .. "：" .. path)
		return "<div style='line-height:1.9'><strong style='color:" .. color .. "'>" ..
			util.pcdata(state) .. "</strong><br><span>" .. util.pcdata(binary_state) ..
			"</span><br><span>" .. util.pcdata(config) .. " · " .. util.pcdata(config_state) .. "</span></div>"
	end
end
runtime_value("client", translate("客户端 frpc"))
runtime_value("server", translate("服务端 frps"))

local controls = m:section(SimpleSection, translate("服务控制"))
local function service_button(name, title, command, style)
	local b = controls:option(Button, name, title)
	b.inputtitle = title
	b.inputstyle = style
	b.write = function()
		local rc = sys.call("/etc/init.d/lolia-frp " .. command .. " >/dev/null 2>&1")
		if rc ~= 0 then
			error(translate("服务操作失败，请检查启用状态、二进制文件和配置文件，并查看系统日志"))
		end
	end
end
service_button("start_service", translate("启动"), "start", "apply")
service_button("restart_service", translate("重启 / 应用配置"), "restart", "apply")
service_button("stop_service", translate("停止"), "stop", "reset")

local binary_controls = m:section(SimpleSection, translate("二进制程序管理"))
local sync = binary_controls:option(Button, "sync_binaries", translate("同步所选版本的客户端和服务端"))
sync.inputtitle = translate("自动同步上游最新版本")
sync.inputstyle = "apply"
sync.write = function()
	local selected = http.formvalue("cbid.lolia-frp.main.engine") or
		uci:get("lolia-frp", "main", "engine") or "lolia"
	if selected ~= "frp" and selected ~= "lolia" then
		error(translate("程序版本无效"))
	end
	local rc = sys.call("/bin/sh /usr/libexec/lolia-frp/binary-manager " .. selected .. " sync all")
	if rc ~= 0 then
		error(translate("自动同步失败，请检查设备架构、网络连接和上游 Release 资源"))
	end
end
local sync_hint = binary_controls:option(DummyValue, "_sync_hint")
sync_hint.rawhtml = true
sync_hint.cfgvalue = function()
	return translate("自动同步会识别设备 CPU 架构，从所选官方 Release 下载客户端和服务端压缩包，校验 SHA256、测试可执行性，再安装到对应路径。")
end

local s = m:section(NamedSection, "main", "main", translate("运行设置"))
s.addremove = false

local engine = s:option(ListValue, "engine", translate("程序版本"))
engine:value("frp", translate("原版 FRP"))
engine:value("lolia", translate("Lolia-FRP"))
engine.default = "lolia"

local client = s:option(Flag, "client_enable", translate("启用客户端"))
client.rmempty = false
local server = s:option(Flag, "server_enable", translate("启用服务端"))
server.rmempty = false

local function binary_for(role)
	local selected = http.formvalue("cbid.lolia-frp.main.engine") or
	uci:get("lolia-frp", "main", "engine") or "lolia"
	if selected == "lolia" then
		return role == "client" and "/usr/bin/lolia-frpc" or "/usr/bin/lolia-frps"
	end
	return role == "client" and "/usr/bin/frpc" or "/usr/bin/frps"
end

local function validate_toml(role, value)
	if type(value) ~= "string" or value == "" then
		return nil, translate("配置内容不能为空")
	end
	if #value > MAX_CONFIG_SIZE then
		return nil, translate("配置文件超过 1 MiB 限制")
	end

	local binary = binary_for(role)
	-- Allow editing and saving before the optional FRP binary is installed.
	-- If present, its verify command remains mandatory.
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

local function make_backup(filename, old)
	if not old then
		return true
	end
	if not fs.mkdir(BACKUP_DIR) and not fs.access(BACKUP_DIR) then
		return nil, translate("无法创建备份目录")
	end
	local stamp = os.date("%Y%m%d-%H%M%S")
	local backup = BACKUP_DIR .. "/" .. filename .. "." .. stamp .. ".bak"
	local suffix = 0
	while fs.access(backup) do
		suffix = suffix + 1
		backup = BACKUP_DIR .. "/" .. filename .. "." .. stamp .. "-" .. suffix .. ".bak"
	end
	if not fs.writefile(backup, old) then
		return nil, translate("创建配置备份失败")
	end
	fs.chmod(backup, "0600")
	return true
end

local function atomic_write(filename, value)
	local path = CONFIG_DIR .. "/" .. filename
	local tmp = path .. ".tmp"
	if not fs.writefile(tmp, value) then
		return nil, translate("写入临时配置文件失败")
	end
	fs.chmod(tmp, "0600")
	if not fs.rename(tmp, path) then
		fs.unlink(tmp)
		return nil, translate("替换配置文件失败")
	end
	return true
end

local function restart_if_enabled(role)
	local option = role == "client" and "client_enable" or "server_enable"
	local enabled = http.formvalue("cbid.lolia-frp.main." .. option)
	if enabled == nil then
		enabled = uci:get("lolia-frp", "main", option)
	end
	if enabled == "1" then
		sys.call("/etc/init.d/lolia-frp restart >/dev/null 2>&1")
	end
end

local function save_config(role, value)
	local filename = role == "client" and "frpc.toml" or "frps.toml"
	local valid, err = validate_toml(role, value)
	if not valid then
		return nil, err
	end
	local old = fs.readfile(CONFIG_DIR .. "/" .. filename)
	local ok, backup_err = make_backup(filename, old)
	if not ok then
		return nil, backup_err
	end
	local written, write_err = atomic_write(filename, value)
	if not written then
		return nil, write_err
	end
	restart_if_enabled(role)
	return true
end

local function toml_option(title, filename, role, description)
	-- Keep the text field and its action button in the real UCI NamedSection.
	-- SimpleSection has no stable UCI section id for Button parsing on all LuCI
	-- releases, which can leave CBI's local section value nil.
	local section = s
	local option_name = role == "client" and "client_config_text" or "server_config_text"
	local v = section:option(TextValue, option_name, title .. "（可直接粘贴完整 TOML 文本）")
	v.rows = 28
	v.wrap = "off"
	v.description = description .. " " .. translate("可直接在下方粘贴或编辑完整 TOML 文本后保存。若对应二进制已安装，保存前会调用 verify 校验；未安装时允许先保存，安装二进制后再启动。校验失败不会覆盖原配置。")
	v.rmempty = false
	v.cfgvalue = function()
		return fs.readfile(CONFIG_DIR .. "/" .. filename) or ""
	end
	v.write = function() end
	v.remove = function() end

	local save = section:option(Button, "save_" .. role .. "_config", translate("保存配置"))
	save.inputtitle = translate("保存配置")
	save.inputstyle = "apply"
	save.write = function()
		local value = http.formvalue("cbid.lolia-frp.main." .. option_name)
		if type(value) ~= "string" then
			error(translate("没有收到配置文本，请重新编辑后保存"))
		end
		local ok, err = save_config(role, value)
		if not ok then
			error(err)
		end
	end
	return v
end

toml_option(translate("客户端 TOML"), "frpc.toml", "client",
	translate("独立保存。保存前自动备份旧文件；启用客户端时保存后自动重启服务。"))
toml_option(translate("服务端 TOML"), "frps.toml", "server",
	translate("独立保存。保存前自动备份旧文件；启用服务端时保存后自动重启服务。"))

-- Uploads are confined to STAGE_DIR and imported only after validation.
fs.mkdir("/etc/luci-uploads")
fs.mkdir(STAGE_DIR)
local import_target = s:option(ListValue, "import_target", translate("导入目标"))
import_target:value("client", translate("客户端 frpc.toml"))
import_target:value("server", translate("服务端 frps.toml"))
import_target.rmempty = false
import_target.default = "client"
import_target.write = function() end

local import_file = s:option(FileUpload, "import_file", translate("选择要导入的 TOML 文件"))
import_file.root_directory = STAGE_DIR
import_file.enable_upload = true
import_file.enable_remove = false
import_file.enable_download = false
import_file.rmempty = true
import_file.write = function() end

local function add_binary_import(role, title)
	local field_name = role == "client" and "client_binary_upload" or "server_binary_upload"
	local upload = s:option(FileUpload, field_name, title)
	upload.root_directory = STAGE_DIR
	upload.enable_upload = true
	upload.enable_remove = false
	upload.enable_download = false
	upload.rmempty = true
	upload.write = function() end

	local button = s:option(Button, "install_" .. role .. "_binary", translate("安装上传的二进制"))
	button.inputtitle = translate("校验并安装")
	button.inputstyle = "apply"
	button.write = function()
		local selected = http.formvalue("cbid.lolia-frp.main.engine") or
			uci:get("lolia-frp", "main", "engine") or "lolia"
		if selected ~= "frp" and selected ~= "lolia" then
			error(translate("程序版本无效"))
		end
		local source = http.formvalue("cbid.lolia-frp.main." .. field_name)
		if type(source) ~= "string" or
			not source:match("^" .. STAGE_DIR:gsub("([^%w])", "%%%1") .. "/[%w%._%-]+$") then
			error(translate("请先上传对应的客户端或服务端可执行文件"))
		end
		local command = "/bin/sh /usr/libexec/lolia-frp/binary-manager " ..
			selected .. " install " .. role .. " " .. source
		if sys.call(command) ~= 0 then
			error(translate("二进制校验或安装失败；原有程序不会因校验失败而被替换"))
		end
	end
end

add_binary_import("client", translate("手动上传客户端二进制"))
add_binary_import("server", translate("手动上传服务端二进制"))

local import_button = s:option(Button, "_import", translate("导入配置"))
import_button.inputtitle = translate("校验并导入")
import_button.inputstyle = "apply"
import_button.write = function()
	local target = http.formvalue("cbid.lolia-frp.main.import_target")
	local source = http.formvalue("cbid.lolia-frp.main.import_file")
	if target ~= "client" and target ~= "server" then
		error(translate("导入目标无效"))
	end
	if type(source) ~= "string" or source:sub(1, #STAGE_DIR + 1) ~= STAGE_DIR .. "/" or
		not source:match("/[%w%._%-]+%.toml$") then
		error(translate("请先上传并选择一个 TOML 文件"))
	end
	local stat = fs.stat(source)
	if not stat or stat.size > MAX_CONFIG_SIZE then
		error(translate("导入文件不存在或超过 1 MiB 限制"))
	end
	local value = fs.readfile(source)
	local ok, err = save_config(target, value or "")
	if not ok then
		error(translate("导入失败") .. "：" .. tostring(err))
	end
end

local exports = m:section(SimpleSection, translate("导出配置"))
local function export_option(name, filename, title)
	local v = exports:option(FileUpload, name, title)
	v.root_directory = STAGE_DIR
	v.browser = true
	v.enable_upload = false
	v.enable_remove = false
	v.enable_download = true
	v.cfgvalue = function()
		local value = fs.readfile(CONFIG_DIR .. "/" .. filename) or ""
		local path = STAGE_DIR .. "/" .. name .. ".toml"
		if value ~= "" then
			fs.writefile(path, value)
			fs.chmod(path, "0600")
			return path
		end
		fs.unlink(path)
		return nil
	end
	v.write = function() end
	return v
end
export_option("export-frpc", "frpc.toml", translate("下载客户端配置"))
export_option("export-frps", "frps.toml", translate("下载服务端配置"))

local downloads = m:section(SimpleSection, translate("程序下载与安装指引"))
local links = downloads:option(DummyValue, "_download_links", translate("官方项目链接"))
links.rawhtml = true
links.cfgvalue = function()
	return [[
<div class="cbi-value-description">
<p>]] .. translate("本插件仅提供 LuCI 管理界面，不将 FRP 或 Lolia-FRP 可执行文件打入安装包。可使用上方自动同步功能，或手动上传已有的客户端/服务端二进制。") .. [[</p>
<ul>
<li><strong>]] .. translate("上游 FRP") .. [[</strong>：
<a href="https://github.com/fatedier/frp" target="_blank" rel="noopener">]] .. translate("官方仓库") .. [[</a> ·
<a href="https://gofrp.org/" target="_blank" rel="noopener">]] .. translate("官方网站与文档") .. [[</a> ·
<a href="https://github.com/fatedier/frp/releases" target="_blank" rel="noopener">]] .. translate("下载发布版本") .. [[</a>
</li>
<li><strong>Lolia-FRP</strong>：
<a href="https://github.com/Lolia-FRP/lolia-frp" target="_blank" rel="noopener">]] .. translate("官方仓库") .. [[</a> ·
<a href="https://lolia.link/" target="_blank" rel="noopener">]] .. translate("官方网站") .. [[</a> ·
<a href="https://docs.lolia.link/" target="_blank" rel="noopener">]] .. translate("官方文档") .. [[</a> ·
<a href="https://github.com/Lolia-FRP/lolia-frp/releases" target="_blank" rel="noopener">]] .. translate("下载发布版本") .. [[</a>
</li>
</ul>
<p><strong>]] .. translate("安装路径") .. [[</strong></p>
<ul>
<li><code>/usr/bin/frpc</code> — ]] .. translate("上游 FRP 客户端") .. [[</li>
<li><code>/usr/bin/frps</code> — ]] .. translate("上游 FRP 服务端") .. [[</li>
<li><code>/usr/bin/lolia-frpc</code> — ]] .. translate("Lolia-FRP 客户端（请按此文件名放置）") .. [[</li>
<li><code>/usr/bin/lolia-frps</code> — ]] .. translate("Lolia-FRP 服务端（请按此文件名放置）") .. [[</li>
</ul>
</div>]]
end

local info = m:section(SimpleSection, translate("程序文件检测"))
local detect = info:option(DummyValue, "_binaries", translate("可执行文件"))
detect.rawhtml = true
detect.cfgvalue = function()
	local paths = { "/usr/bin/frpc", "/usr/bin/frps", "/usr/bin/lolia-frpc", "/usr/bin/lolia-frps" }
	local out = {}
	for _, path in ipairs(paths) do
		local exists = fs.access(path, "x")
		local color = exists and "#16803c" or "#b91c1c"
		local state = exists and translate("已安装") or translate("未安装")
		out[#out + 1] = "<div><code>" .. util.pcdata(path) .. "</code>：" ..
			"<span style='color:" .. color .. ";font-weight:bold'>" .. state .. "</span></div>"
	end
	return table.concat(out)
end

local backup = m:section(SimpleSection, translate("配置备份与恢复"))
local listing = backup:option(DummyValue, "_backups", translate("备份文件列表"))
listing.rawhtml = true
listing.cfgvalue = function()
	local items = {}
	if fs.access(BACKUP_DIR) then
		for name in fs.dir(BACKUP_DIR) do
			if (name:match("^frpc%.toml%.%d%d%d%d%d%d%d%d%-%d%d%d%d%d%d") or
				name:match("^frps%.toml%.%d%d%d%d%d%d%d%d%-%d%d%d%d%d%d")) and name:match("%.bak$") then
				items[#items + 1] = name
			end
		end
	end
	table.sort(items)
	local out = {}
	for i = #items, math.max(1, #items - 49), -1 do
		out[#out + 1] = "<div><code>" .. util.pcdata(items[i]) .. "</code></div>"
	end
	if #out == 0 then
		return translate("暂无备份文件")
	end
	return table.concat(out)
end

if fs.access(BACKUP_DIR) then
	local items = {}
	for name in fs.dir(BACKUP_DIR) do
		if (name:match("^frpc%.toml%.") or name:match("^frps%.toml%.")) and name:match("%.bak$") then
			items[#items + 1] = name
		end
	end
	table.sort(items)
	for i = #items, math.max(1, #items - 19), -1 do
		local name = items[i]
		local role = name:match("^frpc%.toml%.") and "client" or "server"
		local filename = role == "client" and "frpc.toml" or "frps.toml"
		local restore = backup:option(Button, "_restore_" .. tostring(i), translate("恢复") .. " " .. name)
		restore.inputtitle = translate("恢复此备份")
		restore.inputstyle = "reset"
		restore.write = function()
			local source = BACKUP_DIR .. "/" .. name
			local value = fs.readfile(source)
			if not value then
				error(translate("备份文件读取失败"))
			end
			local valid, err = validate_toml(role, value)
			if not valid then
				error(translate("备份校验失败") .. "：" .. tostring(err))
			end
			local old = fs.readfile(CONFIG_DIR .. "/" .. filename)
			local ok, backup_err = make_backup(filename, old)
			if not ok then
				error(backup_err)
			end
			local written, write_err = atomic_write(filename, value)
			if not written then
				error(write_err)
			end
			restart_if_enabled(role)
		end
	end
end

return m
