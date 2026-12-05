-- v44: neblina de profundidade por altitude. No chao o mapa fica limpo; quando o jogador sobe num
-- lugar alto e olha para longe, a distancia ganha uma bruma nostalgica em camadas (atmosfera mais
-- proxima + brilho do sol na bruma) e um desfoque leve so no horizonte. Nao existe camada de
-- neblina numa altura fixa. Funciona em todas as areas: so soma um delta aos valores que o
-- controlador de luz de cada area escreveu (detecta quando eles mudam e reaplica por cima).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = false

local dof = Instance.new("DepthOfFieldEffect")
dof.Name = "NeblinaDeProfundidade"
dof.NearIntensity = 0
dof.FarIntensity = 0
dof.Enabled = false

local k, kTarget, lastRay = 0, 0, 0
local written = {} -- ultimo valor que ESTE script escreveu, por propriedade
local base = {}

local function smooth(a, b, x)
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function layer(atm, prop, fn)
	local cur = atm[prop]
	if written[prop] == nil or math.abs(cur - written[prop]) > 1e-4 then
		base[prop] = cur -- alguem (servidor/controlador da area) mudou: novo valor base
	end
	local v = fn(base[prop])
	atm[prop] = v
	written[prop] = atm[prop]
end

RunService.Heartbeat:Connect(function(dt)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local now = os.clock()
	if now - lastRay > 0.25 then
		lastRay = now
		local char = player.Character
		params.FilterDescendantsInstances = { char, cam }
		local p = cam.CFrame.Position
		local hit = Workspace:Raycast(p, Vector3.new(0, -1500, 0), params)
		local h = if hit then p.Y - hit.Position.Y else 400
		-- olhar para longe pesa: quem olha para baixo ve o proprio chao (sem bruma extra)
		local look = cam.CFrame.LookVector
		local horizon = 1 - smooth(0.35, 0.8, -look.Y)
		kTarget = smooth(35, 230, h) * horizon
	end
	k += (kTarget - k) * math.min(1, dt * 1.2)

	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	if atm then
		layer(atm, "Offset", function(b)
			return math.clamp(b * (1 - 0.55 * k), 0, 1)
		end)
		layer(atm, "Haze", function(b)
			return math.clamp(b + 1.3 * k, 0, 10)
		end)
		layer(atm, "Glare", function(b)
			return math.clamp(b + 0.45 * k, 0, 10)
		end)
	end

	local gfx = player:GetAttribute("GfxLevel") or 3
	if dof.Parent ~= cam then
		dof.Parent = cam
	end
	local on = gfx >= 2 and k > 0.02
	dof.Enabled = on
	if on then
		dof.FarIntensity = 0.28 * k
		dof.FocusDistance = 90 + 260 * k
		dof.InFocusRadius = 160 + 380 * k
	end
end)
