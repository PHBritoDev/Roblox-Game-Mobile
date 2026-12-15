--!strict
-- EXEMPLO ISOLADO, para teste no CLIENTE. Coleta tempo de quadro e contagens; nao altera efeitos.
-- O tempo entre quadros inclui limite de FPS e vsync: serve para comparar antes/depois, nao como custo puro de CPU/GPU.
-- Uso: local R = medir(8, workspace:FindFirstChild("VFXKit_Live")); print(R)
local RunService = game:GetService("RunService")

local function count(root: Instance?): (number, number)
	if not root then
		return 0, 0
	end
	local all = root:GetDescendants()
	local pe = 0
	for _, x in all do
		if x:IsA("ParticleEmitter") then
			pe += 1
		end
	end
	return #all, pe
end

local function medir(seconds: number, root: Instance?): string
	local frames: { number } = {}
	local before = count(root)
	local peak, peakPe, lastScan = before, 0, 0
	local t0 = os.clock()
	local conn = RunService.PreRender:Connect(function(dt)
		table.insert(frames, dt * 1000)
		if os.clock() - lastScan > 0.25 then -- varrer todo quadro distorceria a medida
			lastScan = os.clock()
			local n, pe = count(root)
			peak = math.max(peak, n)
			peakPe = math.max(peakPe, pe)
		end
	end)
	while os.clock() - t0 < seconds do
		task.wait()
	end
	conn:Disconnect()
	local after = count(root)
	table.sort(frames)
	local sum = 0
	for _, v in frames do
		sum += v
	end
	local n = #frames
	if n == 0 then
		return "sem quadros"
	end
	return string.format(
		"quadros=%d media=%.2fms p95=%.2fms pior=%.2fms | instancias antes=%d pico=%d depois=%d | emissores pico=%d",
		n, sum / n, frames[math.max(1, math.ceil(n * 0.95))], frames[n], before, peak, after, peakPe
	)
end

return medir
