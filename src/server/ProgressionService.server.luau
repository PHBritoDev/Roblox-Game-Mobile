-- Liga o modulo Progression: jogadores, remotos validados, laco de energia/voo e salvamento.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Progression = require(script.Parent:WaitForChild("Progression"))

local remotes = ReplicatedStorage:FindFirstChild("EvoRemotes") or Instance.new("Folder")
remotes.Name = "EvoRemotes"
remotes.Parent = ReplicatedStorage

local function remote(class, name)
	local r = remotes:FindFirstChild(name)
	if not r then
		r = Instance.new(class)
		r.Name = name
		r.Parent = remotes
	end
	return r
end

local requestFn = remote("RemoteFunction", "EvoRequest")
local flyEvent = remote("RemoteEvent", "FlyRequest")

local lastCall = {}
requestFn.OnServerInvoke = function(player, action, arg)
	if type(action) ~= "string" or #action > 32 then
		return false, "Acao invalida"
	end
	if arg ~= nil and type(arg) ~= "string" and type(arg) ~= "number" then
		return false, "Argumento invalido"
	end
	if type(arg) == "string" and #arg > 80 then
		return false, "Texto muito longo"
	end
	local now = os.clock()
	if now - (lastCall[player] or 0) < 0.25 then
		return false, "Aguarde"
	end
	lastCall[player] = now
	local ok, a, b = pcall(Progression.request, player, action, arg)
	if not ok then
		warn("[Progression]", a)
		return false, "Erro no servidor"
	end
	return a, b
end

local lastFly = {}
flyEvent.OnServerEvent:Connect(function(player, want)
	if type(want) ~= "boolean" then
		return
	end
	local now = os.clock()
	if now - (lastFly[player] or 0) < 0.15 then
		return
	end
	lastFly[player] = now
	Progression.requestFly(player, want)
end)

Players.PlayerAdded:Connect(function(p)
	Progression.onPlayerAdded(p)
end)
for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(Progression.onPlayerAdded, p)
end
local pending={}
local function finish(p)
 if pending[p] then return end
 pending[p]=true
 lastCall[p]=nil
 lastFly[p]=nil
 Progression.onPlayerRemoving(p)
 pending[p]=nil
end
Players.PlayerRemoving:Connect(finish)
game:BindToClose(function()
 for _,p in Players:GetPlayers() do task.spawn(finish,p) end
 local deadline=os.clock()+25
 repeat task.wait(.1) until not next(pending) or os.clock()>deadline
end)

task.spawn(function()
	while true do
		task.wait(Progression.STEP)
		local ok, err = pcall(Progression.tick)
		if not ok then
			warn("[Progression] tick", err)
		end
	end
end)

task.spawn(function()
	while true do
		task.wait(90)
		Progression.autosave()
	end
end)
