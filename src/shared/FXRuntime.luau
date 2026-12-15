--!nolint
-- Ciclo de vida de efeitos no cliente (14/12), compartilhado pelos efeitos de inimigos.
-- Cada conjuracao tem um token: tudo que nasce (pecas, conexoes) fica registrado e morre no fim, no cancelamento ou
-- pela varredura de seguranca. Um unico laco por quadro atualiza todas as animacoes (com orcamento e prioridade).
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")

local R = {}

local folder = Workspace:FindFirstChild("EnemyAbilityFX")
if not folder then
	folder = Instance.new("Folder")
	folder.Name = "EnemyAbilityFX"
	folder.Parent = Workspace
end
R.folder = folder

local casts = {}
R.casts = casts

function R.castOf(token)
	local c = casts[token]
	if not c then
		c = { objs = {}, conns = {}, data = {}, t0 = os.clock() }
		casts[token] = c
	end
	return c
end

function R.own(token, inst)
	if token and inst then
		table.insert(R.castOf(token).objs, inst)
	end
	return inst
end

function R.ownConn(token, conn)
	if token then
		table.insert(R.castOf(token).conns, conn)
	end
	return conn
end

-- laco unico: tarefas { fn(a, dt, t), dur, t0, token, onDone }
local tasks = {}
local conn = nil
local function step(dt)
	local now = os.clock()
	local scale = tonumber(Workspace:GetAttribute("VFXTimeScale")) or 1
	for i = #tasks, 1, -1 do
		local k = tasks[i]
		local dead = k.dead or (k.token and not casts[k.token])
		if not dead then
			local t = (now - k.t0) / scale
			local a = if k.dur > 0 then math.clamp(t / k.dur, 0, 1) else 1
			local ok, err = pcall(k.fn, a, dt / scale, t)
			if not ok then
				warn("[FX]", err)
				dead = true
			elseif a >= 1 then
				dead = true
				if k.onDone then
					local ok2, err2 = pcall(k.onDone)
					if not ok2 then
						warn("[FX] fim", err2)
					end
				end
			end
		end
		if dead then
			k.dead = true
			tasks[i] = tasks[#tasks]
			tasks[#tasks] = nil
		end
	end
	if #tasks == 0 and conn then
		conn:Disconnect()
		conn = nil
	end
end

-- anima fn(a, dt, t) por dur segundos; termina sozinha se a conjuracao for limpa
function R.every(token, dur, fn, onDone)
	local k = { fn = fn, dur = dur, t0 = os.clock(), token = token, onDone = onDone }
	table.insert(tasks, k)
	if not conn then
		conn = RunService.PreRender:Connect(step)
	end
	return k
end
function R.stop(k)
	if k then
		k.dead = true
	end
end
function R.activeTasks()
	return #tasks
end

function R.cleanup(token, fade)
	local c = casts[token]
	if not c then
		return
	end
	casts[token] = nil
	for _, cn in ipairs(c.conns) do
		cn:Disconnect()
	end
	for _, o in ipairs(c.objs) do
		if o.Parent then
			if fade and o:IsA("BasePart") and o.Transparency < 1 then
				TweenService:Create(o, TweenInfo.new(0.3), { Transparency = 1 }):Play()
				task.delay(0.32, function()
					o:Destroy()
				end)
			else
				o:Destroy()
			end
		end
	end
	if c.onEnd then
		pcall(c.onEnd)
	end
end

-- varredura de seguranca: conjuracao sem fim recebido
task.spawn(function()
	while true do
		task.wait(4)
		local now = os.clock()
		for token, c in pairs(casts) do
			if now - c.t0 > (c.maxLife or 25) then
				R.cleanup(token)
			end
		end
	end
end)

function R.part(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		p[k] = v
	end
	p.Parent = folder
	return p
end

-- elipsoide (bloco com malha esferica): petalas grossas, folhas, gotas
function R.ellipsoid(props)
	local size = props.Size or Vector3.one
	props.Size = size
	local p = R.part(props)
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Sphere
	m.Parent = p
	return p, m
end

function R.emitter(parent, props)
	local pe = Instance.new("ParticleEmitter")
	pe.LightEmission = 1
	pe.LightInfluence = 0
	pe.Rate = 0
	for k, v in pairs(props) do
		pe[k] = v
	end
	pe.Parent = parent
	return pe
end

function R.ns(...)
	local a = { ... }
	if #a == 1 then
		return NumberSequence.new(a[1])
	end
	local kp = {}
	for i, v in ipairs(a) do
		table.insert(kp, NumberSequenceKeypoint.new((i - 1) / (#a - 1), v))
	end
	return NumberSequence.new(kp)
end

function R.light(parent, color, range, bright)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range or 12
	l.Brightness = bright or 2
	l.Shadows = false
	l.Parent = parent
	return l
end

function R.trail(host, w, props)
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, w * 0.5, 0)
	a0.Parent = host
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -w * 0.5, 0)
	a1.Parent = host
	local tr = Instance.new("Trail")
	tr.Attachment0, tr.Attachment1 = a0, a1
	tr.LightInfluence = 0
	for k, v in pairs(props) do
		tr[k] = v
	end
	tr.Parent = host
	return tr, a0, a1
end

-- detalhe por distancia e quantidade de efeitos (nao usa SavedQualityLevel, desaconselhado pela Roblox)
function R.detail(pos, mine)
	local cam = Workspace.CurrentCamera
	local dist = if cam then (cam.CFrame.Position - pos).Magnitude else 0
	local k = math.clamp(1 - (dist - 50) / 150, 0.2, 1)
	if #tasks > 120 then
		k *= 0.6
	end
	return if mine then math.max(k, 0.7) else k
end

function R.near(pos, d)
	local cam = Workspace.CurrentCamera
	return cam ~= nil and (cam.CFrame.Position - pos).Magnitude < (d or 220)
end

function R.smooth(x)
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
function R.seg(t, a, b)
	return math.clamp((t - a) / (b - a), 0, 1)
end
function R.backOut(x)
	local c1 = 1.70158
	return 1 + (c1 + 1) * (x - 1) ^ 3 + c1 * (x - 1) ^ 2
end

return R
