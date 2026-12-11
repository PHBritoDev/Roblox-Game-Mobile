-- v43: servicos de interface validados no servidor.
--  * AdminAurora (RemoteFunction): liga/desliga o evento de auroras. So responde a quem passa na
--    AdminAllowlist (servidor). Nunca confia em nada vindo do cliente alem da acao pedida.
--  * Settings (RemoteFunction): carrega/salva configuracoes de video/audio em DataStore PROPRIO
--    (separado do progresso). Valores sao validados e limitados aqui.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local ServerScriptService = game:GetService("ServerScriptService")

local AdminAllowlist = require(script.Parent:WaitForChild("AdminAllowlist"))

local remotes = ReplicatedStorage:FindFirstChild("GameRemotes") or Instance.new("Folder")
remotes.Name = "GameRemotes"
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

---------------------------------------------------------------------------
-- Admin: evento de auroras
---------------------------------------------------------------------------
local adminAurora = remote("RemoteFunction", "AdminAurora")
local auroraScript = ServerScriptService:WaitForChild("AuroraEvent", 30)
local auroraControl = auroraScript and auroraScript:WaitForChild("AuroraControl", 30)
local lastAdminCall = {}

Players.PlayerAdded:Connect(function(p)
	-- so a interface do admin aparece; a permissao continua sendo checada a cada chamada
	p:SetAttribute("IsAdmin", AdminAllowlist.isAdmin(p))
end)
for _, p in ipairs(Players:GetPlayers()) do
	p:SetAttribute("IsAdmin", AdminAllowlist.isAdmin(p))
end

-- Regeneracao infinita do admin: cura instantanea a cada dano e a cada quadro (lava, golpes, quedas).
-- O atributo so e ligado pelo remoto acima (checado na allowlist); aqui confirmamos de novo antes de curar.
local regenConns = {}
local function watchRegen(p)
	local function bind(ch)
		local hum = ch:WaitForChild("Humanoid", 10)
		if not hum then
			return
		end
		if regenConns[p] then
			regenConns[p]:Disconnect()
		end
		regenConns[p] = hum.HealthChanged:Connect(function(h)
			if p:GetAttribute("AdminInfiniteRegen") == true and h < hum.MaxHealth and h > 0 and AdminAllowlist.isAdmin(p) then
				hum.Health = hum.MaxHealth
			end
		end)
	end
	p.CharacterAdded:Connect(bind)
	if p.Character then
		task.spawn(bind, p.Character)
	end
end
Players.PlayerAdded:Connect(watchRegen)
for _, p in ipairs(Players:GetPlayers()) do
	watchRegen(p)
end
Players.PlayerRemoving:Connect(function(p)
	if regenConns[p] then
		regenConns[p]:Disconnect()
		regenConns[p] = nil
	end
end)
game:GetService("RunService").Heartbeat:Connect(function()
	for _, p in ipairs(Players:GetPlayers()) do
		if p:GetAttribute("AdminInfiniteRegen") == true then
			local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 and hum.Health < hum.MaxHealth then
				hum.Health = hum.MaxHealth
			end
		end
	end
end)

local function auroraStatus()
	local st = ReplicatedStorage:GetAttribute("AuroraEventState") or "Idle"
	return { state = st, on = st ~= "Idle" and st ~= "Fading" }
end

adminAurora.OnServerInvoke = function(player, action)
	if not AdminAllowlist.isAdmin(player) then
		return { ok = false, err = "sem permissao" }
	end
	if action == "Status" then
		local s = auroraStatus()
		s.ok = true
		return s
	end
	if action == "ToggleNoCooldown" then
		-- 10/12: habilidades sem tempo de recarga (so admin; o servidor de habilidades confere de novo a permissao)
		local on = not (player:GetAttribute("AdminNoCooldown") == true)
		player:SetAttribute("AdminNoCooldown", on)
		return { ok = true, nocd = on }
	end
	if action == "ToggleRegen" then
		local on = not (player:GetAttribute("AdminInfiniteRegen") == true)
		player:SetAttribute("AdminInfiniteRegen", on)
		return { ok = true, regen = on }
	end
	if action ~= "Toggle" then
		return { ok = false, err = "acao invalida" }
	end
	local now = os.clock()
	if now - (lastAdminCall[player] or 0) < 1.5 then
		return { ok = false, err = "aguarde" }
	end
	lastAdminCall[player] = now
	if not auroraControl then
		return { ok = false, err = "evento indisponivel" }
	end
	local s = auroraStatus()
	auroraControl:Fire(if s.on or s.state == "Warning" then "Stop" else "Start")
	task.wait(0.6)
	s = auroraStatus()
	s.ok = true
	return s
end

---------------------------------------------------------------------------
-- Configuracoes do jogador (video/audio), persistidas sem tocar no progresso
---------------------------------------------------------------------------
local settingsFn = remote("RemoteFunction", "Settings")
local store = nil
pcall(function()
	store = DataStoreService:GetDataStore("PlayerSettings_v1")
end)

local QUALITY = { Auto = true, Max = true, Med = true, Low = true }
local VOLUME_KEYS = { "Geral", "Musica", "Efeitos", "Ambiente", "Interface" }
local DEFAULTS = { quality = "Auto", vol = { Geral = 1, Musica = 0.8, Efeitos = 1, Ambiente = 0.9, Interface = 0.9 } }

local cache = {}
local lastSave = {}
local pending = {}

local function sanitize(t)
	local out = { quality = DEFAULTS.quality, vol = table.clone(DEFAULTS.vol) }
	if type(t) ~= "table" then
		return out
	end
	if type(t.quality) == "string" and QUALITY[t.quality] then
		out.quality = t.quality
	end
	if type(t.vol) == "table" then
		for _, k in ipairs(VOLUME_KEYS) do
			local v = t.vol[k]
			if type(v) == "number" and v == v then
				out.vol[k] = math.clamp(math.floor(v * 100 + 0.5) / 100, 0, 1)
			end
		end
	end
	return out
end

local function load(player)
	if cache[player] then
		return cache[player]
	end
	local data = nil
	if store then
		local ok, res = pcall(function()
			return store:GetAsync("u_" .. player.UserId)
		end)
		if ok then
			data = res
		end
	end
	cache[player] = sanitize(data)
	return cache[player]
end

local function flush(player)
	local data = cache[player]
	if not store or not data then
		return
	end
	pending[player] = nil
	lastSave[player] = os.clock()
	pcall(function()
		store:SetAsync("u_" .. player.UserId, data)
	end)
end

settingsFn.OnServerInvoke = function(player, action, payload)
	if action == "Load" then
		return load(player)
	elseif action == "Save" then
		cache[player] = sanitize(payload)
		-- grava no maximo a cada 8 s por jogador (os sliders podem disparar muitas vezes)
		if not pending[player] then
			pending[player] = true
			task.delay(math.max(0, 8 - (os.clock() - (lastSave[player] or 0))), function()
				if pending[player] and player.Parent then
					flush(player)
				end
			end)
		end
		return true
	end
	return nil
end

Players.PlayerRemoving:Connect(function(p)
	if pending[p] then
		flush(p)
	end
	cache[p], lastSave[p], pending[p], lastAdminCall[p] = nil, nil, nil, nil
end)
