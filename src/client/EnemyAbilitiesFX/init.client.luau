--!nolint
-- Efeitos das habilidades dos INIMIGOS (14/12). O servidor (EnemyAbilities) decide tempo, posicao e dano e envia
-- "EnemyAb" com "Id:etapa"; aqui so desenhamos. Cada modulo de area registra seus handlers em FX.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local R = require(ReplicatedStorage:WaitForChild("FXRuntime"))
local VFXKit = require(ReplicatedStorage:WaitForChild("VFXKit"))
local CombatConfig = require(ReplicatedStorage:WaitForChild("CombatConfig"))
local remotes = ReplicatedStorage:WaitForChild("RPGRemotes")
local CombatVFXEvent = remotes:WaitForChild("CombatVFXEvent")

local SFX = CombatConfig.AUDIO.SFX
local FX = {}

local function sfx(id, pos, vol, pitch)
	if not id or not R.near(pos, 170) then
		return
	end
	local p = R.part({ Transparency = 1, Size = Vector3.new(0.2, 0.2, 0.2), CFrame = CFrame.new(pos) })
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = vol or 0.6
	s.PlaybackSpeed = pitch or 1
	s.RollOffMaxDistance = 170
	s.Parent = p
	s:Play()
	task.delay(4, function()
		p:Destroy()
	end)
end

local function shake(pos, amp)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local d = (cam.CFrame.Position - pos).Magnitude
	if d < 120 then
		VFXKit.shake(amp * math.clamp(1 - d / 120, 0.15, 1))
	end
end

local function rootOf(model)
	return typeof(model) == "Instance" and model.Parent and model:FindFirstChild("HumanoidRootPart") or nil
end

local function groundY(pos)
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	local ex = { R.folder, VFXKit.folder() }
	local ef = Workspace:FindFirstChild("DreamcoreRPGEnemies")
	if ef then
		table.insert(ex, ef)
	end
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(ex, p.Character)
		end
	end
	rp.FilterDescendantsInstances = ex
	local hit = Workspace:Raycast(pos + Vector3.new(0, 6, 0), Vector3.new(0, -60, 0), rp)
	return if hit then hit.Position.Y else pos.Y - 3
end

local E = {
	FX = FX, R = R, VFXKit = VFXKit, TEX = VFXKit.TEX, SFX = SFX, sfx = sfx, shake = shake, rootOf = rootOf, groundY = groundY,
	lp = Players.LocalPlayer,
}
require(script:WaitForChild("FXSakura"))(E)
require(script:WaitForChild("FXSakuraMini"))(E)
require(script:WaitForChild("FXSakuraBoss"))(E)
require(script:WaitForChild("FXLava"))(E)
require(script:WaitForChild("FXInfernoEnemy"))(E)

CombatVFXEvent.OnClientEvent:Connect(function(kind, pos, color, arg1, arg2)
	if kind ~= "EnemyAb" or type(arg1) ~= "string" or typeof(arg2) ~= "table" then
		return
	end
	local id, stage = arg1:match("^(%w+):(%w+)$")
	if not id then
		return
	end
	local token = arg2.token
	if stage == "end" then
		local c = R.casts[token]
		-- efeitos que continuam depois da habilidade (invocacoes, poças) limpam sozinhos
		if c and c.keep and arg2.reason == "ok" then
			return
		end
		R.cleanup(token, true)
		return
	end
	local fn = FX[arg1]
	if fn then
		local ok, err = pcall(fn, arg2, token, pos, color)
		if not ok then
			warn("[EnemyAbilitiesFX]", arg1, err)
		end
	end
end)
