-- Pull every src/ file into the open Studio place and verify it. Run the whole file through the
-- Studio MCP's execute_luau (Edit mode) while `python tools/studio_sync.py` is serving.
-- Creates missing ModuleScripts/Folders; never deletes. Returns a one-line report.

local HttpService = game:GetService("HttpService")
local BASE = "http://127.0.0.1:8765/"

local roots: { [string]: Instance } = {
	shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared"),
	server = game:GetService("ServerScriptService"):WaitForChild("Server"),
	client = game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts"):WaitForChild("Client"),
}

local manifest = HttpService:JSONDecode(HttpService:GetAsync(BASE .. "manifest"))
local updated, created, mismatched = {}, {}, {}
local seen: { [Instance]: boolean } = {}

for _, entry in manifest do
	local parts = string.split(entry.path, "/")
	local node = roots[parts[1]]
	for i = 2, #parts - 1 do
		local folder = node:FindFirstChild(parts[i])
		if not folder then
			folder = Instance.new("Folder")
			folder.Name = parts[i]
			folder.Parent = node
			table.insert(created, entry.path:match("^(.*)/") or parts[i])
		end
		node = folder
	end
	local name = parts[#parts]:gsub("%.luau$", "")
	local script: Instance
	if name == "init.server" or name == "init.client" or name == "init" then
		script = node -- the folder's own Script/LocalScript
	else
		script = node:FindFirstChild(name) :: Instance
		if not script then
			script = Instance.new("ModuleScript")
			script.Name = name
			script.Parent = node
			table.insert(created, entry.path)
		end
	end
	seen[script] = true
	local source = HttpService:GetAsync(BASE .. entry.path)
	if (script :: any).Source ~= source then
		(script :: any).Source = source
		table.insert(updated, entry.path)
	end
	if #(script :: any).Source ~= entry.bytes then
		table.insert(mismatched, entry.path)
	end
end

-- Scripts in Studio with no file in src/ (left alone, just reported).
local extra = {}
for _, root in roots do
	for _, d in root:GetDescendants() do
		if d:IsA("LuaSourceContainer") and not seen[d] then
			table.insert(extra, d:GetFullName())
		end
	end
end

return ("synced %d files | updated: %s | created: %s | size mismatch: %s | not in src: %s"):format(
	#manifest,
	#updated > 0 and table.concat(updated, ", ") or "none",
	#created > 0 and table.concat(created, ", ") or "none",
	#mismatched > 0 and table.concat(mismatched, ", ") or "none",
	#extra > 0 and table.concat(extra, ", ") or "none"
)
