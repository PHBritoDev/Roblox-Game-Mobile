-- Progressao do jogador (servidor): nivel/XP, evolucoes do Tung Tung, energia, voo, Ecos Ancestrais,
-- nome personalizado e desbloqueio de regioes. Estado autoritativo SO no servidor; o cliente recebe atributos.
-- Persistencia: DataStore proprio "PlayerProgress_v1" (separado das configuracoes).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local TextService = game:GetService("TextService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Evolutions = require(ReplicatedStorage:WaitForChild("Evolutions"))
local WorldRegions = require(ReplicatedStorage:WaitForChild("WorldRegions"))
local AdminAllowlist = require(script.Parent:WaitForChild("AdminAllowlist"))

local Inventory=require(script.Parent:WaitForChild("Inventario"))
local P = {}
local EN = Evolutions.ENERGY

local store
do
	local ok, s = pcall(function()
		return DataStoreService:GetDataStore("PlayerProgress_v1")
	end)
	store = if ok then s else nil
end

local data = {} -- [player] = { level, xp, essence, evo, echoes = {}, echo, name, nameAt, region }
local live = {} -- [player] = { energy, lastSpend, flying, flyT, lastValid, lastValidAt, ... }
P.data = data
P.live = live

---------------------------------------------------------------------------
-- utilidades
---------------------------------------------------------------------------
function P.isAdmin(player)
	return AdminAllowlist.isAdmin(player)
end

local function regionOrderAt(pos)
	local r = WorldRegions.regionAt(pos)
	return if r then (r.order or 1) else 1
end
P.regionOrderAt = regionOrderAt

-- Segunda camada de protecao da progressao: o portao de cada regiao precisa estar aberto para que ela
-- conte como liberada. Contornar a barreira (voando, pulando de montanha, escalando a borda) nao libera nada.
local CollectionService = game:GetService("CollectionService")
local GATE_OF_ORDER = { [2] = "Vulcao", [3] = "Inferno", [4] = "Paraiso" }
local function gateOpen(order)
	local id = GATE_OF_ORDER[order]
	if not id then
		return true
	end
	local found = false
	for _, g in ipairs(CollectionService:GetTagged("ColossalGate")) do
		if g:GetAttribute("GateId") == id then
			found = true
			if g:GetAttribute("State") ~= "Closed" then
				return true
			end
		end
	end
	-- regiao ainda sendo gerada (portao nao existe): nao ha como entrar a pe; a regra de ordem continua valendo
	return not found
end
P.gateOpen = gateOpen
-- ordem da regiao so quando a posicao esta DENTRO da caixa da regiao (sem o "mais proximo ate 600 studs")
local function strictOrderAt(pos)
	if WorldRegions.inSakura(pos) then
		return 1
	end
	for _, r in ipairs(WorldRegions.LIST) do
		local dd = pos - r.origin
		if math.abs(dd.X) <= r.half and math.abs(dd.Z) <= r.half then
			return r.order or 1
		end
	end
	return 1
end

function P.evoOf(player)
	local d = data[player]
	local i = d and d.evo or 0
	return if i > 0 then Evolutions.LIST[i] else nil
end

function P.unlockedCount(player)
	local d = data[player]
	if not d then
		return 0
	end
	return math.max(d.unlocked or 0,Evolutions.unlockedCount(d.level))
end

function P.echoOf(player)
	local d = data[player]
	return d and d.echo and Evolutions.ECHO_BY_ID[d.echo] or nil
end

function P.dmgMult(player)
	local ev = P.evoOf(player)
	return if ev then ev.dmg else 1
end

function P.hpMult(player)
	local ev = P.evoOf(player)
	return if ev then ev.hp else 1
end

-- multiplicador de cadencia de ataque (1 = normal; 1.05 = 5% mais rapido)
function P.attackSpeedMult(player)
	local ec = P.echoOf(player)
	-- Tung Tung classico (sem evolucao): golpes 15% mais lentos (pedido do criador), mesmo estilo
	local base = if P.evoOf(player) then 1 else 0.85
	return base * (1 + (ec and ec.bonus.attackSpeed or 0))
end

function P.energyMax(player)
	local ev = P.evoOf(player)
	return if ev then ev.energy else EN.BaseMax
end

local function publishEnergy(player)
	local l = live[player]
	if not l then
		return
	end
	local mx = P.energyMax(player)
	l.energy = math.clamp(l.energy, 0, mx)
	player:SetAttribute("EnergyMax", mx)
	player:SetAttribute("Energy", math.floor(l.energy * 10 + 0.5) / 10)
end

function P.spendEnergy(player, amount)
	local l = live[player]
	if not l then
		return true
	end
	if l.energy + 0.01 < amount then
		return false
	end
	l.energy -= amount
	l.lastSpend = os.clock()
	publishEnergy(player)
	return true
end

function P.gainEnergy(player, amount)
	local l = live[player]
	if not l then
		return
	end
	l.energy = math.min(P.energyMax(player), l.energy + amount)
	publishEnergy(player)
end

---------------------------------------------------------------------------
-- publicacao de atributos
---------------------------------------------------------------------------
local function publishProgress(player)
	local d = data[player]
	if not d then
		return
	end
	player:SetAttribute("Level", d.level)
	player:SetAttribute("XP", d.xp)
	player:SetAttribute("XPNext", if d.level >= Evolutions.MAX_LEVEL then 0 else Evolutions.xpToNext(d.level))
	player:SetAttribute("Evo", d.evo)
	local unlocked=P.unlockedCount(player)
 player:SetAttribute("EvoUnlocked",unlocked)
 Inventory.publish(player,d,unlocked)
 if d.echo and Evolutions.ECHO_BY_ID[d.echo].evo~=d.evo then d.echo=nil end
	player:SetAttribute("EchoEquipped", d.echo or "")
	local owned = {}
	for id in pairs(d.echoes) do
		table.insert(owned, id)
	end
	table.sort(owned)
	player:SetAttribute("EchoesOwned", table.concat(owned, ","))
	player:SetAttribute("DisplayName", d.name or player.DisplayName)
	player:SetAttribute("RegionUnlocked", d.region)
	local ev = P.evoOf(player)
	player:SetAttribute("EvoHP", if ev then ev.hp else 1)
	player:SetAttribute("AttackSpeedMult", P.attackSpeedMult(player))
	publishEnergy(player)
end
P.publish = publishProgress

local function applyToCharacter(player)
	local char = player.Character
	if not char then
		return
	end
	local ev = P.evoOf(player)
	local skins = ReplicatedStorage:FindFirstChild("EnemySkins")
	local hasSkin = ev and skins and skins:FindFirstChild(ev.skin) ~= nil
	if char:GetAttribute("Evo")~=(if ev then ev.index else 0) then char:SetAttribute("LavaEdgeUntil",nil) end
 char:SetAttribute("Evo", if ev then ev.index else 0)
	char:SetAttribute("Skin", if hasSkin then ev.skin else nil)
	char:SetAttribute("SkinH", if hasSkin then ev.height / (ev.bodyFrac or 1) else nil)
	char:SetAttribute("Flying", false)
	local l = live[player]
	if l then
		l.flying = false
	end
	player:SetAttribute("Flying", false)
	player:SetAttribute("AirBoostUntil",nil)
	if l then l.boostEnd=nil l.boostPos=nil end
end
P.applyToCharacter = applyToCharacter

---------------------------------------------------------------------------
-- XP / nivel
---------------------------------------------------------------------------
function P.addXP(player, amount)
	local d = data[player]
	if not d or amount <= 0 then
		return
	end
	local before = P.unlockedCount(player)
	d.xp += math.floor(amount + 0.5)
	local leveled = false
	while d.level < Evolutions.MAX_LEVEL and d.xp >= Evolutions.xpToNext(d.level) do
		d.xp -= Evolutions.xpToNext(d.level)
		d.level += 1
		leveled = true
	end
	if d.level >= Evolutions.MAX_LEVEL then
		d.xp = 0
	end
	d.dirty = true
	publishProgress(player)
	if leveled then
		player:SetAttribute("LevelUpNonce", (player:GetAttribute("LevelUpNonce") or 0) + 1)
		local after = P.unlockedCount(player)
		if after > before then
			player:SetAttribute("EvoUnlockNonce", (player:GetAttribute("EvoUnlockNonce") or 0) + 1)
		end
	end
end

---------------------------------------------------------------------------
-- carregar / salvar
---------------------------------------------------------------------------
local function defaults()
	return { level = 1, xp = 0, essence = nil, evo = 0, echoes = {}, echo = nil, name = nil, nameAt = 0, region = 1 }
end

local function sanitize(raw)
	local d = defaults()
 Inventory.read(d,if type(raw)=="table" then raw else {})
	if type(raw) ~= "table" then
		return d
	end
	d.level = math.clamp(math.floor(tonumber(raw.level) or 1), 1, Evolutions.MAX_LEVEL)
	d.xp = math.max(0, math.floor(tonumber(raw.xp) or 0))
	d.essence = if tonumber(raw.essence) then math.max(0, math.floor(raw.essence)) else nil
	d.evo = math.clamp(math.floor(tonumber(raw.evo) or 0), 0, #Evolutions.LIST)
	if type(raw.echoes) == "table" then
		for id, v in pairs(raw.echoes) do
			if v == true and Evolutions.ECHO_BY_ID[id] then
				d.echoes[id] = true
			end
		end
	end
	if type(raw.echo) == "string" and d.echoes[raw.echo] then
		d.echo = raw.echo
	end
	if type(raw.name) == "string" and #raw.name <= Evolutions.NAME.max * 2 then
		d.name = raw.name
	end
	d.region = math.clamp(math.floor(tonumber(raw.region) or 1), 1, 4)
	return d
end

local function load(player)
	local raw
 local loaded=false
	if store then
		for attempt = 1, 3 do
			local ok, res = pcall(function()
				return store:GetAsync("u_" .. player.UserId)
			end)
			if ok then
				loaded=true
    raw = res
				break
			end
			task.wait(attempt)
		end
	end
	local d = sanitize(raw)
 d.loaded=loaded
 -- Preserva a forma já salva pelo proprietário sem liberar itens para teste.
 d.unlocked=if P.isAdmin(player) then math.clamp(math.floor(tonumber(type(raw)=="table" and raw.unlocked or nil) or d.evo),0,#Evolutions.LIST) else 0
 d.evo=math.min(d.evo,math.max(d.unlocked,Evolutions.unlockedCount(d.level)))
	return d
end

local function save(player)
	local d = data[player]
 if not d or not store or not d.loaded then return end
 if d.saving then
  repeat task.wait(.08) until not d.saving
  if data[player]~=d then return end
 end
 d.saving=true
 d.dirty=false
 d.essence=tonumber(player:GetAttribute("Essence")) or d.essence
 local payload={
  level=d.level,xp=d.xp,essence=d.essence,evo=d.evo,echoes=table.clone(d.echoes),echo=d.echo,
  name=d.name,region=d.region,unlocked=d.unlocked,purchases=table.clone(d.purchases),equipped=table.clone(d.equipped)
 }
 local ok
 for n=1,3 do
  ok=pcall(function() store:SetAsync("u_"..player.UserId,payload) end)
  if ok then break end
  task.wait(n)
 end
 d.saving=false
 if not ok then d.dirty=true warn("Falha ao salvar progresso",player.UserId) end
end
P.save = save

function P.onPlayerAdded(player)
	live[player] = { energy = EN.BaseMax, lastSpend = 0, flying = false, flyT = 0, lastValid = nil, outT = 0, altT = 0 }
	local d = load(player)
	if not player.Parent then
		return
	end
	data[player] = d
 player:SetAttribute("ShopPersistent",d.loaded)
	if d.essence then
		player:SetAttribute("Essence", d.essence)
	end
	live[player].energy = P.energyMax(player)
	publishProgress(player)
	player.CharacterAdded:Connect(function()
		task.defer(applyToCharacter, player)
		local l = live[player]
		if l then
			l.energy = P.energyMax(player)
			l.flying = false
			l.lastValid = nil
			publishEnergy(player)
		end
	end)
	if player.Character then
		applyToCharacter(player)
	end
end

function P.onPlayerRemoving(player)
	save(player)
	data[player] = nil
	live[player] = nil
end

---------------------------------------------------------------------------
-- acoes pedidas pelo cliente (todas validadas aqui)
---------------------------------------------------------------------------
local ALLOWED_NAME = "^[%w _%-%.]+$"

local function visit(player)
 local char=player.Character
 local hum=char and char:FindFirstChildOfClass("Humanoid")
 local root=char and char:FindFirstChild("HumanoidRootPart")
 if not hum or not root or hum.Health<=0 then return false,"Aguarde o renascimento." end
 if char:GetAttribute("GrabbedByEnemy") or (char:GetAttribute("AbilityLock") or 0)>workspace:GetServerTimeNow() or root.Anchored then
  return false,"Termine o movimento primeiro."
 end
 local prompt=workspace:FindFirstChild("UpgradeHousePrompt",true)
 if not prompt or not prompt.Parent:IsA("BasePart") then return false,"A loja está abrindo." end
 local pad=prompt.Parent
 local target=pad.Position+Vector3.new(3,hum.HipHeight+root.Size.Y/2-pad.Size.Y*.5+.7,0)
 if (root.Position-target).Magnitude>9 then
  P.requestFly(player,false)
  root.AssemblyLinearVelocity=Vector3.zero
  root.AssemblyAngularVelocity=Vector3.zero
  char:PivotTo(CFrame.lookAt(target,target-Vector3.xAxis))
  local l=live[player]
  if l then l.lastValid=target l.boostEnd=nil l.boostPos=nil end
 end
 return true
end
function P.canCast(p,id)
 return Inventory.active(data[p],id,P.unlockedCount(p))
end

function P.request(player, action, arg)
	local d = data[player]
	if not d then
		return false, "Carregando perfil..."
	end
	local admin = P.isAdmin(player)
	if action=="VisitShop" then return visit(player) end
 if (action=="SetName" or action=="ResetName") and not admin then return false,"Sem permissão." end
 if action=="BuyItem" or action=="EquipItem" or action=="RemoveItem" then
  if not d.loaded and not game:GetService("RunService"):IsStudio() then return false,"Perfil indisponível. Entre de novo." end
  if action~="BuyItem" and player.Character and (player.Character:GetAttribute("AbilityLock") or 0)>workspace:GetServerTimeNow() then return false,"Aguarde o fim do poder." end
  local ok,msg,left=Inventory.change(d,P.unlockedCount(player),action,arg,tonumber(player:GetAttribute("Essence")) or 0)
  if not ok then return false,msg end
  if left then player:SetAttribute("Essence",left) end
  if action=="RemoveItem" and player.Character then
   if arg=="VolcanicLeap" then player.Character:SetAttribute("LavaEdgeUntil",nil) end
   if arg=="DemonWeaponEmpower" then player:SetAttribute("AxeEmpowerUntil",nil) player.Character:SetAttribute("WeaponScale",nil) end
  end
  d.dirty=true
  publishProgress(player)
  if not d.queued then
   d.queued=true
   task.delay(5,function()
    d.queued=nil
    if data[player]==d and d.dirty then save(player) end
   end)
  end
  return true,msg
 end
 if action == "SetEvo" then
  if player.Character and (player.Character:GetAttribute("AbilityLock") or 0)>workspace:GetServerTimeNow() then return false,"Aguarde o fim do poder." end
		local i = tonumber(arg)
		if not i or i ~= math.floor(i) or i < 0 or i > #Evolutions.LIST then
			return false, "Evolucao invalida"
		end
		if i > P.unlockedCount(player) then
			return false, "Evolucao bloqueada"
		end
		d.evo = i
		d.dirty = true
		local l = live[player]
		if l then
			l.energy = math.min(l.energy, P.energyMax(player))
		end
		publishProgress(player)
		applyToCharacter(player)
		return true
	elseif action == "BuyEcho" then
		local ec = Evolutions.ECHO_BY_ID[arg]
		if not ec then
			return false, "Eco invalido"
		end
		if d.echoes[ec.id] then
			return false, "Ja possui"
		end
		if ec.evo > P.unlockedCount(player) then
			return false, "Desbloqueie a evolucao primeiro"
		end
		if ec.evo~=d.evo then return false,"Use a evolução deste Eco." end
		local es = tonumber(player:GetAttribute("Essence")) or 0
		if es < ec.price then
			return false, "Essencia insuficiente"
		end
		player:SetAttribute("Essence", es - ec.price)
		d.echoes[ec.id] = true
		d.echo = ec.id
		d.dirty = true
		publishProgress(player)
		return true
	elseif action == "EquipEcho" then
		if arg == nil or arg == "" then
			d.echo = nil
			d.dirty = true
			publishProgress(player)
			return true
		end
		local ec = Evolutions.ECHO_BY_ID[arg]
		if not ec then
			return false, "Eco invalido"
		end
		if ec.evo~=d.evo or ec.evo>P.unlockedCount(player) then return false,"Use a evolução deste Eco." end
  if not d.echoes[ec.id] then
			return false, "Compre o Eco primeiro"
		end
		d.echo=ec.id
  d.dirty=true
		publishProgress(player)
		return true
	elseif action == "SetName" then
		if type(arg) ~= "string" then
			return false, "Nome invalido"
		end
		local text = arg:gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", " ")
		if #text < Evolutions.NAME.min or utf8.len(text) == nil or utf8.len(text) > Evolutions.NAME.max then
			return false, ("Use de %d a %d caracteres"):format(Evolutions.NAME.min, Evolutions.NAME.max)
		end
		if not text:match(ALLOWED_NAME) then
			return false, "Use apenas letras, numeros, espaco, _ - ."
		end
		if os.clock() - (d.nameAt or 0) < Evolutions.NAME.cooldown and d.nameAt ~= 0 then
			return false, "Aguarde para trocar de nome novamente"
		end
		local ok, filtered = pcall(function()
			local res = TextService:FilterStringAsync(text, player.UserId, Enum.TextFilterContext.PublicChat)
			return res:GetNonChatStringForBroadcastAsync()
		end)
		if not ok or type(filtered) ~= "string" then
			return false, "Filtro indisponivel, tente de novo"
		end
		if filtered:find("#") then
			return false, "Nome bloqueado pelo filtro do Roblox"
		end
		d.name = filtered
		d.nameAt = os.clock()
		d.dirty = true
		publishProgress(player)
		return true
	elseif action == "ResetName" then
		d.name = nil
		d.dirty = true
		publishProgress(player)
		return true
	elseif action == "AdminSetLevel" then
		if not admin then
			return false, "Sem permissao"
		end
		local lv = tonumber(arg)
		if not lv then
			return false, "Nivel invalido"
		end
		d.level = math.clamp(math.floor(lv), 1, Evolutions.MAX_LEVEL)
  d.unlocked=0
  d.dirty=true
  if d.evo>P.unlockedCount(player) then d.evo=P.unlockedCount(player) applyToCharacter(player) end
		d.xp = 0
		publishProgress(player)
		return true
	end
	return false, "Acao desconhecida"
end

---------------------------------------------------------------------------
-- voo
---------------------------------------------------------------------------
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = false

local function groundBelow(char, pos, maxD)
	local ignore = { char }
	local ef = Workspace:FindFirstChild("DreamcoreRPGEnemies")
	if ef then
		table.insert(ignore, ef)
	end
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	rayParams.FilterDescendantsInstances = ignore
	local hit = Workspace:Raycast(pos, Vector3.new(0, -maxD, 0), rayParams)
	return if hit then pos.Y - hit.Position.Y else maxD, hit ~= nil
end
P.groundBelow = groundBelow

local boost=Evolutions.AIR_BOOST
local boostEvent=ReplicatedStorage:FindFirstChild("EvoAirBoost") or Instance.new("RemoteEvent")
boostEvent.Name="EvoAirBoost"
boostEvent.Parent=ReplicatedStorage
local function clearBoost(p,l)
 l.boostEnd=nil
 l.boostPos=nil
 p:SetAttribute("AirBoostUntil",nil)
end
local function within(pos,order)
 if WorldRegions.inSakura(pos) then return true end
 for _,r in WorldRegions.LIST do
  local d=pos-r.origin
  if math.abs(d.X)<=r.half and math.abs(d.Z)<=r.half and r.order<=order then return true end
 end
 return false
end
local function corridor(char,a,b,order)
 local delta=b-a
 if delta.Magnitude>55 then return false end
 local count=math.max(1,math.ceil(delta.Magnitude/3))
 for j=0,count do
  if not within(a:Lerp(b,j/count),order) then return false end
 end
 if delta.Magnitude<.02 then return true end
 local rp=RaycastParams.new()
 rp.RespectCanCollide=true
 rp.FilterDescendantsInstances={char,Workspace:FindFirstChild("DreamcoreRPGEnemies")}
 return not Workspace:Spherecast(a,1.25,delta,rp)
end
boostEvent.OnServerEvent:Connect(function(p)
 local l,d=live[p],data[p]
 local now=os.clock()
 if not l or not d or not l.flying or now<(l.boostNext or 0) or now<(l.checkNext or 0) then return end
 l.checkNext=now+.2
 local ev=P.evoOf(p)
 local char=p.Character
 local root=char and char:FindFirstChild("HumanoidRootPart")
 local hum=char and char:FindFirstChildOfClass("Humanoid")
 if not root or not hum or hum.Health<=0 or not ev or not ev.fly or char:GetAttribute("AbilityFlying") or (char:GetAttribute("AbilityLock") or 0)>Workspace:GetServerTimeNow() then return end
 local pos=root.Position
 local alt,found=groundBelow(char,pos,ev.fly.maxAlt+80)
 if not found or alt>ev.fly.maxAlt or not within(pos,d.region) or not P.spendEnergy(p,boost.cost) then return end
 l.boostPos=pos
 l.boostEnd=now+boost.duration
 l.boostNext=now+boost.cooldown
 local t=Workspace:GetServerTimeNow()
 p:SetAttribute("AirBoostReady",t+boost.cooldown)
 p:SetAttribute("AirBoostUntil",t+boost.duration)
end)
local function validateBoost(p,l,d,root,ev,alt,now)
 if not l.boostEnd then return end
 local a,b=l.boostPos,root.Position
 local v=root.AssemblyLinearVelocity
 local ok=corridor(root.Parent,a,b,d.region) and alt<=ev.fly.maxAlt+2
 if not ok or not corridor(root.Parent,b,b+v*.14,d.region) then
  clearBoost(p,l)
  if not ok then root.CFrame=CFrame.new(a)*root.CFrame.Rotation end
  root.AssemblyLinearVelocity=Vector3.zero
 elseif now>=l.boostEnd then clearBoost(p,l)
 else l.boostPos=b end
end
local function setFlying(player, on, reason)
	local l = live[player]
	if not l then
		return
	end
	if not on then clearBoost(player,l) end
	l.flying = on
	l.flyT = 0
	player:SetAttribute("Flying", on)
	player:SetAttribute("FlyStopReason", if on then "" else (reason or ""))
	local char = player.Character
	if char then
		char:SetAttribute("Flying", on)
	end
end
P.setFlying = setFlying

function P.requestFly(player, want)
	local l = live[player]
	local ev = P.evoOf(player)
	if not l then
		return
	end
	if want ~= true then
		if l.flying then
			setFlying(player, false, "manual")
		end
		return
	end
	if l.flying or not ev or not ev.fly then
		return
	end
	if os.clock() < (l.flyLockUntil or 0) then
		return
	end
	if l.energy < EN.FlyMinToStart then
		player:SetAttribute("FlyStopReason", "energia")
		return
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	-- nao decola dentro de uma regiao ainda nao liberada a pe
	local d = data[player]
	if d and not P.isAdmin(player) and regionOrderAt(root.Position) > d.region then
		return
	end
	setFlying(player, true)
end

---------------------------------------------------------------------------
-- laco de energia / voo / limites (10 Hz)
---------------------------------------------------------------------------
local STEP = 0.1
function P.tick()
	local now = os.clock()
	for player, l in pairs(live) do
		local d = data[player]
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not d or not root or not hum or hum.Health <= 0 then
			if l.flying then
				setFlying(player, false, "morte")
			end
			continue
		end
		local ev = P.evoOf(player)
		local mx = P.energyMax(player)
		local ec = P.echoOf(player)
		local pos = root.Position
		local admin = P.isAdmin(player)
		local grounded = hum.FloorMaterial ~= Enum.Material.Air
		local order = regionOrderAt(pos)
		-- desbloqueio de regiao: so conta pisando no chao (nunca voando por cima de montanhas/portoes)
		if grounded and not l.flying and order == d.region + 1 and gateOpen(order) then
			d.region = order
			d.dirty = true
			player:SetAttribute("RegionUnlocked", d.region)
		end
		-- pisou numa regiao nao liberada (barreira contornada, portao fechado ou regiao pulada): volta ao ultimo ponto valido
		if grounded and not admin and not l.flying and strictOrderAt(pos) > d.region and l.lastValid then
			char:PivotTo(CFrame.new(l.lastValid + Vector3.new(0, 4, 0)) * root.CFrame.Rotation)
			player:SetAttribute("FlyStopReason", "limite")
			task.delay(0.1, function()
				if player.Parent and player:GetAttribute("Flying") ~= true then
					player:SetAttribute("FlyStopReason", "")
				end
			end)
		end
		if grounded and not l.flying and order <= d.region then
			l.lastValid = pos
		end
		if grounded then
			l.refGroundY = pos.Y - (hum.HipHeight + root.Size.Y * 0.5)
		end
		if l.flying then
			if not ev or not ev.fly then
				setFlying(player, false, "forma")
			else
				l.flyT += STEP
				l.energy -= ev.fly.drain * STEP
				l.lastSpend = now
				-- altitude medida do ultimo chao visto: sobre o vazio (bordas das Ilhas do Ceu) o raio nao acha
				-- nada e antes isso contava como "80 studs acima do teto", puxando o jogador para baixo das nuvens
				local alt, found = groundBelow(char, pos, ev.fly.maxAlt + 80)
				if found then
					l.refGroundY = pos.Y - alt
				elseif l.refGroundY then
					alt = pos.Y - l.refGroundY
				else
					alt = 0
				end
				validateBoost(player,l,d,root,ev,alt,now)
				if alt > ev.fly.maxAlt + 4 then
					l.altT += STEP
				else
					l.altT = 0
				end
				local outOfBounds = (not admin) and order > d.region
				if l.energy <= 0 then
					l.energy = 0
					setFlying(player, false, "energia")
					l.flyLockUntil = now + 0.8
				elseif l.flyT >= ev.fly.maxTime then
					setFlying(player, false, "tempo")
					l.flyLockUntil = now + 0.8
				elseif outOfBounds then
					setFlying(player, false, "limite")
					l.flyLockUntil = now + 2
					if l.lastValid then
						char:PivotTo(CFrame.new(l.lastValid + Vector3.new(0, 4, 0)) * root.CFrame.Rotation)
					end
				end
				-- teto: tolera latencia; acima do limite por muito tempo, o servidor puxa para baixo
				if l.altT > 0.8 then
					l.altT = 0
					local over = alt - ev.fly.maxAlt
					if over > 2 then
						char:PivotTo(root.CFrame - Vector3.new(0, over, 0))
					end
				end
			end
		else
			l.altT = 0
			-- recarga: no chao e tambem no ar (pulo, dash, queda); so o voo pausa a recarga
			if now - l.lastSpend >= EN.RegenDelay then
				local regen = (if grounded then EN.GroundRegen else EN.AirRegen) * (1 + (ec and ec.bonus.energyRegen or 0))
				l.energy = math.min(mx, l.energy + regen * STEP)
			end
		end
		-- planando apos o voo acabar sem estar liberado: impede atravessar a fronteira em queda
		if not admin and not grounded and not l.flying and order > d.region and l.lastValid
			and (pos - l.lastValid).Magnitude > 40 and (player:GetAttribute("FlyStopReason") or "") ~= "" then
			char:PivotTo(CFrame.new(l.lastValid + Vector3.new(0, 4, 0)) * root.CFrame.Rotation)
			player:SetAttribute("FlyStopReason", "")
		end
		publishEnergy(player)
	end
end

function P.autosave()
	for player, d in pairs(data) do
		if d.dirty then
			save(player)
		end
	end
end

P.STEP = STEP
return P
