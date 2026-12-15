--!strict
-- EXEMPLO ISOLADO. Reserva de emissores presos a Attachments, para rajadas frequentes com Emit().
-- Nao usar formas Sphere/Cylinder aqui: o guia oficial diz que elas nao funcionam bem em Attachment.
local Pool = {}
Pool.__index = Pool

-- build cria um ParticleEmitter configurado (Enabled = false). life = maior vida da particula.
function Pool.new(parent: BasePart, size: number, life: number, build: () -> ParticleEmitter)
	local slots = {}
	for i = 1, size do
		local att = Instance.new("Attachment")
		att.Name = "VFXSlot" .. i
		local pe = build()
		pe.Enabled = false
		pe.Parent = att
		att.Parent = parent
		slots[i] = { att = att, pe = pe, freeAt = 0 }
	end
	return setmetatable({ slots = slots, life = life }, Pool)
end

-- devolve false se todos ainda tem particulas vivas: perder uma rajada e melhor que mover as antigas
function Pool.burst(self: any, cf: CFrame, count: number): boolean
	local now = os.clock()
	for _, slot in self.slots do
		if slot.freeAt <= now then
			slot.freeAt = now + self.life
			slot.att.WorldCFrame = cf
			slot.pe:Emit(count)
			return true
		end
	end
	return false
end

function Pool.destroy(self: any)
	for _, slot in self.slots do
		slot.att:Destroy()
	end
	table.clear(self.slots)
end

return Pool
