--!strict
-- EXEMPLO ISOLADO. Um unico laco atualiza varias camadas, com prioridade e limite.
-- Uso: local s = Scheduler.new(24); local stop = s:add(0.5, 2, function(a, dt) ... end, aoTerminar)
-- Integrar ao jogo exige missao propria: hoje o projeto usa every().
local RunService = game:GetService("RunService")

export type Update = (alpha: number, dt: number) -> ()
type Task = { t: number, dur: number, priority: number, update: Update, done: (() -> ())?, alive: boolean }

local Scheduler = {}
Scheduler.__index = Scheduler

function Scheduler.new(maxTasks: number?)
	return setmetatable({
		tasks = {} :: { Task },
		max = maxTasks or 48,
		conn = nil :: RBXScriptConnection?,
	}, Scheduler)
end

local function finish(task_: Task)
	if not task_.alive then
		return
	end
	task_.alive = false
	if task_.done then
		task.spawn(task_.done)
	end
end

function Scheduler.step(self: any, dt: number)
	local list: { Task } = self.tasks
	for i = #list, 1, -1 do
		local item = list[i]
		if item.alive then
			item.t += dt
			local a = math.clamp(item.t / item.dur, 0, 1)
			local ok, err = pcall(item.update, a, dt)
			if not ok then
				warn("[VFX]", err)
			end
			if not ok or a >= 1 then
				finish(item)
			end
		end
		if not item.alive then
			list[i] = list[#list]
			list[#list] = nil
		end
	end
	if #list == 0 and self.conn then
		self.conn:Disconnect()
		self.conn = nil
	end
end

-- prioridade maior = mais importante. Cheio: cede lugar a menos importante ou recusa a nova.
function Scheduler.add(self: any, dur: number, priority: number, update: Update, done: (() -> ())?): () -> ()
	local list: { Task } = self.tasks
	-- itens encerrados so saem da lista no proximo quadro: conte apenas os vivos
	local alive, low = 0, nil :: Task?
	for _, item in list do
		if item.alive then
			alive += 1
			if low == nil or item.priority < (low :: Task).priority then
				low = item
			end
		end
	end
	if alive >= self.max then
		if low == nil or (low :: Task).priority >= priority then
			if done then
				task.spawn(done)
			end
			return function() end
		end
		finish(low :: Task)
	end
	local item: Task = { t = 0, dur = math.max(dur, 1 / 240), priority = priority, update = update, done = done, alive = true }
	table.insert(list, item)
	if not self.conn then
		self.conn = RunService.PreRender:Connect(function(dt)
			self:step(dt)
		end)
	end
	return function()
		finish(item)
	end
end

return Scheduler
