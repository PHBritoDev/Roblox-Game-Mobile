--!nolint
-- EXEMPLO ISOLADO. Nao e carregado pelo jogo. Mostra o formato de um modulo de habilidade deste projeto.
-- "ExemploId" nao existe em EvoAbilities. As texturas vem de VFXKit.TEX: nenhum ID novo foi inventado.
-- Conceito de demonstracao: duas placas de pedra se fecham sobre o ponto, travam e soltam po.
return function(E)
	local FX = E.FX
	local V3, CF, clamp, rand = E.V3, E.CF, E.clamp, E.rand
	local own, castOf, cleanup = E.own, E.castOf, E.cleanup
	local part, every, emitter, ns = E.part, E.every, E.emitter, E.ns
	local isMe, shake, sfx = E.isMe, E.shake, E.sfx
	local VFXKit, TEX, Workspace = E.VFXKit, E.TEX, E.Workspace

	local STONE = Color3.fromRGB(88, 80, 76)
	local DUST = Color3.fromRGB(190, 176, 158)

	-- detalhe 0..1: distancia e autoria; nao le SavedQualityLevel
	local function detail(pos, d)
		local cam = Workspace.CurrentCamera
		local dist = if cam then (cam.CFrame.Position - pos).Magnitude else 0
		local k = clamp(1 - (dist - 60) / 160, 0.25, 1)
		return if isMe(d) then math.max(k, 0.7) else k * 0.75
	end

	-- servidor: ctx:fx("close", { pos = alvo, dur = tempoAteODano })
	FX["ExemploId:close"] = function(d, token)
		local pos, dur = d.pos, tonumber(d.dur) or 0.6
		if typeof(pos) ~= "Vector3" then
			return
		end
		local c = castOf(token)
		c.data.slabs = {}
		for side = -1, 1, 2 do
			local p = own(token, part({ Size = V3(2, 12, 10), Color = STONE, Material = Enum.Material.Slate, CFrame = CF(pos + V3(side * 16, 0, 0)) }))
			p.Material = Enum.Material.Slate
			c.data.slabs[side] = p
		end
		-- um laco para as duas pecas: recua devagar (peso), depois fecha com aceleracao
		every(token, dur, function(a)
			local back = math.sin(clamp(a / 0.45, 0, 1) * math.pi * 0.5) * 3
			local hit = clamp((a - 0.45) / 0.55, 0, 1) ^ 4
			for side, p in pairs(c.data.slabs) do
				p.CFrame = CF(pos + V3(side * ((16 + back) * (1 - hit) + 1.2 * hit), 0, 0))
			end
		end)
	end

	-- servidor: no mesmo instante do dano
	FX["ExemploId:impact"] = function(d, token)
		local pos = d.pos
		if typeof(pos) ~= "Vector3" then
			return
		end
		local c = castOf(token)
		c.keep = true -- o po continua depois da trava: a limpeza passa a ser nossa
		task.delay(1.6, function()
			cleanup(token)
		end)
		local k = detail(pos, d)
		local host = own(token, part({ Transparency = 1, Size = V3(0.5, 10, 8), CFrame = CF(pos) }))
		local dust = emitter(host, {
			Texture = TEX.Smoke,
			Color = ColorSequence.new(DUST),
			LightEmission = 0, -- materia, nao luz
			LightInfluence = 1,
			Size = ns(1.5, 5, 6),
			Transparency = ns(1, 0.45, 1),
			Lifetime = NumberRange.new(0.6, 1.2),
			Speed = NumberRange.new(10, 22),
			Drag = 5,
			Rotation = NumberRange.new(0, 360),
			EmissionDirection = Enum.NormalId.Top,
			SpreadAngle = Vector2.new(20, 180),
		})
		dust:Emit(math.floor(4 + 10 * k))
		-- tremor da propria pedra: o peso aparece no objeto, nao em outro clarao
		for side, p in pairs(c.data.slabs or {}) do
			local base = p.CFrame
			every(token, 0.9, function(a, _, t)
				local amp = 0.35 * math.exp(-t * 9)
				p.CFrame = base * CF(amp * math.sin(t * 70), 0, 0) * CFrame.Angles(0, 0, side * -0.5 * clamp((a - 0.4) / 0.6, 0, 1) ^ 2)
				p.Transparency = clamp((a - 0.6) / 0.4, 0, 1)
			end)
		end
		shake(pos, 1.4)
		sfx(E.BOOM, pos, 0.9, 0.7 + rand() * 0.1)
		if isMe(d) then
			VFXKit.hitStop(0.08)
		end
	end
end
