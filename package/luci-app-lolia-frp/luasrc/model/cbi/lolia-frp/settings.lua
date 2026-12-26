local fs = require "nixio.fs"
local sys = require "luci.sys"
local util = require "luci.util"

local m = Map("lolia-frp", translate("FRP / Lolia-FRP"),
	translate("统一管理原版 FRP 与 Lolia-FRP。客户端和服务端 TOML 独立保存，不由 UCI 生成。"))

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
	local section = m:section(SimpleSection)
	local v = section:option(TextValue, "toml_" .. filename, title)
	v.rows = 24
	v.wrap = "off"
	v.description = description
	v.rmempty = false
	v.cfgvalue = function()
		return fs.readfile("/etc/lolia-frp/" .. filename) or ""
	end
	v.write = function(self, section_id, value)
		local dir = "/etc/lolia-frp"
		if not fs.mkdir(dir) then
			-- Existing directory is also a successful state.
		end
		fs.mkdir(dir .. "/backups")
		local path = dir .. "/" .. filename
		local old = fs.readfile(path)
		if old then
			local stamp = os.date("%Y%m%d-%H%M%S")
			local backup = dir .. "/backups/" .. filename .. "." .. stamp .. ".bak"
			local suffix = 0
			while fs.access(backup) do
				suffix = suffix + 1
				backup = dir .. "/backups/" .. filename .. "." .. stamp .. "-" .. suffix .. ".bak"
			end
			if not fs.writefile(backup, old) then
				error(translate("创建配置备份失败"))
			end
			fs.chmod(backup, 384)
		end
		local tmp = path .. ".tmp"
		if not fs.writefile(tmp, value or "") then
			error(translate("写入临时配置文件失败"))
		end
		fs.chmod(tmp, 384)
		if not fs.rename(tmp, path) then
			fs.unlink(tmp)
			error(translate("替换配置文件失败"))
		end
		local enabled = sys.call("uci -q get lolia-frp.main." ..
			(filename == "frpc.toml" and "client_enable" or "server_enable") .. " | grep -qx 1") == 0
		if enabled then
			sys.call("/etc/init.d/lolia-frp restart >/dev/null 2>&1")
		end
	end
	v.remove = function() end
	return v
end

toml_option(translate("客户端 TOML"), "frpc.toml",
	translate("独立保存。保存前自动备份旧文件；启用客户端时保存后自动重启服务。"))
toml_option(translate("服务端 TOML"), "frps.toml",
	translate("独立保存。保存前自动备份旧文件；启用服务端时保存后自动重启服务。"))

local downloads = m:section(SimpleSection, translate("程序下载与安装指引"))
local links = downloads:option(DummyValue, "_download_links", translate("官方项目链接"))
links.rawhtml = true
links.cfgvalue = function()
	return [[
<div class="cbi-value-description">
<p>]] .. translate("本插件仅提供 LuCI 管理界面，不包含 FRP 或 Lolia-FRP 可执行文件。请从项目官方发布页面下载适合设备架构的程序，并手动安装到下方指定路径。") .. [[</p>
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

local backup = m:section(SimpleSection, translate("配置备份"))
local listing = backup:option(DummyValue, "_backups", translate("备份文件列表"))
listing.rawhtml = true
listing.cfgvalue = function()
	local dir = "/etc/lolia-frp/backups"
	local items = {}
	if fs.access(dir) then
		for name in fs.dir(dir) do
			if name:match("%.bak$") then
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

return m
