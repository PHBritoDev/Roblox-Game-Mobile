-- Perfil do jogador (nivel, evolucoes, Ecos Ancestrais, nome personalizado) e placa acima da cabeca
-- (nome, vida e energia). Toda acao passa por EvoRequest e e validada no servidor (Progression.request).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local Evolutions = require(ReplicatedStorage:WaitForChild("Evolutions"))
local remotes = ReplicatedStorage:WaitForChild("EvoRemotes", 60)
local EvoRequest = remotes and remotes:WaitForChild("EvoRequest", 30)

local THEME = {
	panel = Color3.fromRGB(24, 16, 36),
	card = Color3.fromRGB(40, 28, 58),
	text = Color3.fromRGB(255, 244, 236),
	dim = Color3.fromRGB(190, 172, 200),
	accent = Color3.fromRGB(255, 214, 150),
	ok = Color3.fromRGB(120, 210, 150),
	bad = Color3.fromRGB(240, 120, 130),
}
local REGION_NAME = { Sakura = "Floresta Sakura", Lava = "Vulcao", Volcano = "Vulcao", Inferno = "Inferno", Sky = "Reino do Ceu", Ceu = "Reino do Ceu" }
local ROMAN = { "I", "II", "III", "IV", "V", "VI", "VII", "VIII" }

local function evoColors(i)
	local ev = Evolutions.LIST[i or 0]
	if ev then
		return ev.fx.a, ev.fx.a2 or ev.fx.core
	end
	return Color3.fromRGB(255, 196, 120), Color3.fromRGB(255, 236, 200)
end

---------------------------------------------------------------------------
-- placa acima da cabeca (todos os jogadores)
---------------------------------------------------------------------------
local plates = {} -- [character] = { gui, name, hp, en, evoLbl, plr }

local function bar(parent, y, h, bg)
	local back = Instance.new("Frame")
	back.Size = UDim2.new(1, 0, 0, h)
	back.Position = UDim2.fromOffset(0, y)
	back.BackgroundColor3 = bg
	back.BackgroundTransparency = 0.25
	back.BorderSizePixel = 0
	back.Parent = parent
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = back
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.new(1, 1, 1)
	fill.BorderSizePixel = 0
	fill.Parent = back
	local c2 = Instance.new("UICorner")
	c2.CornerRadius = UDim.new(1, 0)
	c2.Parent = fill
	local g = Instance.new("UIGradient")
	g.Parent = fill
	local s = Instance.new("UIStroke")
	s.Color = Color3.new(0, 0, 0)
	s.Transparency = 0.5
	s.Thickness = 1
	s.Parent = back
	return back, fill, g, s
end

local function plateFor(plr, char)
	local root = char:WaitForChild("HumanoidRootPart", 10)
	local hum = char:WaitForChild("Humanoid", 10)
	if not root or not hum or plates[char] then
		return
	end
	-- a placa propria substitui o nome/vida padrao do Roblox
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	local bb = Instance.new("BillboardGui")
	bb.Name = "EvoPlate"
	bb.Size = UDim2.fromOffset(150, 44)
	bb.MaxDistance = 140
	bb.LightInfluence = 0
	bb.ResetOnSpawn = false
	bb.Adornee = root
	bb.StudsOffsetWorldSpace = Vector3.new(0, 6, 0)
	local name = Instance.new("TextLabel")
	name.Size = UDim2.new(1, 0, 0, 18)
	name.BackgroundTransparency = 1
	name.Font = Enum.Font.GothamBold
	name.TextSize = 14
	name.TextColor3 = THEME.text
	name.TextStrokeTransparency = 0.35
	name.Parent = bb
	local evoLbl = Instance.new("TextLabel")
	evoLbl.Size = UDim2.fromOffset(22, 14)
	evoLbl.Position = UDim2.new(0, -24, 0, 22)
	evoLbl.BackgroundTransparency = 1
	evoLbl.Font = Enum.Font.GothamBlack
	evoLbl.TextSize = 11
	evoLbl.TextColor3 = THEME.accent
	evoLbl.TextStrokeTransparency = 0.3
	evoLbl.Parent = bb
	local _, hpFill, hpG = bar(bb, 21, 7, Color3.fromRGB(40, 10, 20))
	hpG.Color = ColorSequence.new(Color3.fromRGB(255, 90, 110), Color3.fromRGB(255, 150, 120))
	local enBack, enFill, enG, enS = bar(bb, 31, 5, Color3.fromRGB(14, 16, 40))
	bb.Parent = player:FindFirstChildOfClass("PlayerGui")
	local p = { gui = bb, name = name, hpFill = hpFill, enBack = enBack, enFill = enFill, enG = enG, enS = enS, evoLbl = evoLbl, plr = plr, hum = hum, root = root, char = char }
	plates[char] = p
	char.AncestryChanged:Connect(function(_, parent)
		if not parent then
			plates[char] = nil
			bb:Destroy()
		end
	end)
	return p
end

player:WaitForChild("PlayerGui")

local function styleEnergy(p, evo)
	local a, b = evoColors(evo)
	-- a barra evolui com a forma: cores da evolucao, contorno mais forte e mais espessa nas formas altas
	p.enG.Color = ColorSequence.new(a, b)
	local tier = math.clamp(evo or 0, 0, 8)
	p.enS.Color = if tier >= 7 then Color3.fromRGB(255, 236, 170) elseif tier >= 5 then Color3.fromRGB(120, 20, 40) elseif tier >= 3 then Color3.fromRGB(255, 120, 40) else Color3.new(0, 0, 0)
	p.enS.Thickness = if tier >= 7 then 2 elseif tier >= 3 then 1.5 else 1
	p.enS.Transparency = if tier >= 3 then 0.1 else 0.5
	p.enBack.Size = UDim2.new(1, 0, 0, 5 + math.floor(tier / 3))
	p.evoLbl.Text = ROMAN[tier] or ""
	p.evoLbl.TextColor3 = a
end

local function updatePlates()
	for char, p in pairs(plates) do
		local plr, hum = p.plr, p.hum
		p.name.Text = plr:GetAttribute("DisplayName") or plr.DisplayName
		local mx = math.max(1, hum.MaxHealth)
		p.hpFill.Size = UDim2.fromScale(math.clamp(hum.Health / mx, 0, 1), 1)
		local en, emx = plr:GetAttribute("Energy"), plr:GetAttribute("EnergyMax")
		p.enBack.Visible = en ~= nil
		if en and emx and emx > 0 then
			p.enFill.Size = UDim2.fromScale(math.clamp(en / emx, 0, 1), 1)
		end
		local evo = plr:GetAttribute("Evo") or 0
		if p.styled ~= evo then
			p.styled = evo
			styleEnergy(p, evo)
		end
		-- altura: topo da cabeca do visual da evolucao (SkinH) ou do Tung Tung padrao
		local h = tonumber(char:GetAttribute("SkinH")) or 7
		local feet = p.root.Size.Y * 0.5 + hum.HipHeight
		p.gui.StudsOffsetWorldSpace = Vector3.new(0, h - feet + 1.6, 0)
		p.gui.Enabled = hum.Health > 0
	end
end

local function watchPlayer(plr)
	plr.CharacterAdded:Connect(function(c)
		task.spawn(plateFor, plr, c)
	end)
	if plr.Character then
		task.spawn(plateFor, plr, plr.Character)
	end
end
for _, plr in ipairs(Players:GetPlayers()) do
	watchPlayer(plr)
end
Players.PlayerAdded:Connect(watchPlayer)
local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc >= 0.1 then
		acc = 0
		updatePlates()
	end
end)

if not EvoRequest then
	return
end

---------------------------------------------------------------------------
-- perfil (mobile primeiro: painel escalavel, botoes grandes)
---------------------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "EvoProfile"
gui.ResetOnSpawn = false
gui.DisplayOrder = 20 -- acima dos botoes de combate (o painel cobre a tela no celular)
gui.IgnoreGuiInset = false
gui.Parent = player:WaitForChild("PlayerGui")

local function corner(o, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 10)
	c.Parent = o
end
local function label(parent, text, size, pos, ts, col, font)
	local l = Instance.new("TextLabel")
	l.Size = size
	l.Position = pos or UDim2.new()
	l.BackgroundTransparency = 1
	l.Font = font or Enum.Font.Gotham
	l.TextSize = ts or 13
	l.TextColor3 = col or THEME.text
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextWrapped = true
	l.Text = text
	l.Parent = parent
	return l
end
local function button(parent, text, size, pos, col)
	local b = Instance.new("TextButton")
	b.Size = size
	b.Position = pos or UDim2.new()
	b.BackgroundColor3 = col or Color3.fromRGB(90, 60, 130)
	b.BackgroundTransparency = 0.1
	b.Font = Enum.Font.GothamBold
	b.TextSize = 13
	b.TextColor3 = THEME.text
	b.Text = text
	b.AutoButtonColor = true
	b.Parent = parent
	corner(b, 8)
	return b
end

local openBtn = button(gui, "Perfil", UDim2.fromOffset(104, 34), UDim2.new(1, -128, 0, 94), Color3.fromRGB(70, 44, 96))
openBtn.AnchorPoint = Vector2.new(1, 0)

local W, H = 560, 400
local panel = Instance.new("Frame")
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromOffset(W, H)
panel.BackgroundColor3 = THEME.panel
panel.BackgroundTransparency = 0.06
panel.Visible = false
panel.Parent = gui
corner(panel, 14)
local pst = Instance.new("UIStroke")
pst.Color = Color3.fromRGB(255, 190, 230)
pst.Transparency = 0.5
pst.Parent = panel
local scale = Instance.new("UIScale")
scale.Parent = panel
local function fit()
	local cam = Workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	scale.Scale = math.min(1, (vp.X - 20) / W, (vp.Y - 20) / H)
end
fit()
if Workspace.CurrentCamera then
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
end

local title = label(panel, "", UDim2.new(1, -70, 0, 26), UDim2.fromOffset(16, 10), 20, THEME.accent, Enum.Font.Fondamento)
local sub = label(panel, "", UDim2.new(1, -32, 0, 18), UDim2.fromOffset(16, 36), 13, THEME.dim)
local xpBack = Instance.new("Frame")
xpBack.Size = UDim2.new(1, -32, 0, 6)
xpBack.Position = UDim2.fromOffset(16, 58)
xpBack.BackgroundColor3 = Color3.fromRGB(50, 36, 70)
xpBack.BorderSizePixel = 0
xpBack.Parent = panel
corner(xpBack, 3)
local xpFill = Instance.new("Frame")
xpFill.Size = UDim2.fromScale(0, 1)
xpFill.BackgroundColor3 = THEME.accent
xpFill.BorderSizePixel = 0
xpFill.Parent = xpBack
corner(xpFill, 3)
local closeBtn = button(panel, "X", UDim2.fromOffset(36, 36), UDim2.new(1, -46, 0, 8), Color3.fromRGB(132, 46, 78))
closeBtn.Activated:Connect(function()
	panel.Visible = false
end)

-- abas
local tabs = {}
local pages = {}
local function tab(name, x)
	local b = button(panel, name, UDim2.fromOffset(120, 32), UDim2.fromOffset(x, 72), Color3.fromRGB(56, 38, 80))
	local page = Instance.new("ScrollingFrame")
	page.Size = UDim2.new(1, -32, 1, -150)
	page.Position = UDim2.fromOffset(16, 112)
	page.BackgroundTransparency = 1
	page.BorderSizePixel = 0
	page.ScrollBarThickness = 6
	page.AutomaticCanvasSize = Enum.AutomaticSize.Y
	page.CanvasSize = UDim2.new()
	page.Visible = false
	page.Parent = panel
	local ll = Instance.new("UIListLayout")
	ll.Padding = UDim.new(0, 6)
	ll.SortOrder = Enum.SortOrder.LayoutOrder
	ll.Parent = page
	tabs[name] = b
	pages[name] = page
	b.Activated:Connect(function()
		for n, p in pairs(pages) do
			p.Visible = n == name
			tabs[n].BackgroundColor3 = if n == name then Color3.fromRGB(150, 80, 150) else Color3.fromRGB(56, 38, 80)
		end
	end)
	return page
end
local evoPage = tab("Evolucoes", 16)
local echoPage = tab("Ecos", 142)
local namePage = tab("Nome", 268)

local msg = label(panel, "", UDim2.new(1, -32, 0, 22), UDim2.new(0, 16, 1, -32), 13, THEME.ok, Enum.Font.GothamBold)
local function say(ok, text)
	msg.TextColor3 = if ok then THEME.ok else THEME.bad
	msg.Text = text or ""
	local t = text
	task.delay(3, function()
		if msg.Text == t then
			msg.Text = ""
		end
	end)
end

local busy = false
local function ask(action, arg, okText)
	if busy then
		return
	end
	busy = true
	local ok, res, err = pcall(function()
		return EvoRequest:InvokeServer(action, arg)
	end)
	busy = false
	if not ok then
		say(false, "Falha de conexao")
	elseif res then
		say(true, okText or "Feito")
	else
		say(false, err or "Nao foi possivel")
	end
end

local function card(parent, order, h)
	local f = Instance.new("Frame")
	f.Size = UDim2.new(1, -8, 0, h)
	f.BackgroundColor3 = THEME.card
	f.BackgroundTransparency = 0.15
	f.LayoutOrder = order
	f.Parent = parent
	corner(f, 10)
	return f
end

-- evolucoes
local evoCards = {}
do
	local base = card(evoPage, 0, 52)
	label(base, "Tung Tung (forma base)", UDim2.new(1, -140, 0, 20), UDim2.fromOffset(12, 6), 15, THEME.text, Enum.Font.GothamBold)
	label(base, "O guardiao original com o bastao de madeira.", UDim2.new(1, -140, 0, 18), UDim2.fromOffset(12, 27), 12, THEME.dim)
	local b = button(base, "Usar", UDim2.fromOffset(110, 36), UDim2.new(1, -120, 0, 8))
	b.Activated:Connect(function()
		ask("SetEvo", 0, "Forma base")
	end)
	evoCards[0] = { btn = b, frame = base }
	for i, ev in ipairs(Evolutions.LIST) do
		local f = card(evoPage, i, 72)
		local a = evoColors(i)
		local strip = Instance.new("Frame")
		strip.Size = UDim2.new(0, 5, 1, -12)
		strip.Position = UDim2.fromOffset(4, 6)
		strip.BackgroundColor3 = a
		strip.BorderSizePixel = 0
		strip.Parent = f
		corner(strip, 3)
		label(f, ("%s  %s"):format(ROMAN[i], ev.name), UDim2.new(1, -140, 0, 20), UDim2.fromOffset(14, 5), 15, a, Enum.Font.GothamBold)
		label(f, ("%s · Nivel %d%s"):format(REGION_NAME[ev.region] or tostring(ev.region), ev.unlockLevel, if ev.fly then " · voa" else ""), UDim2.new(1, -140, 0, 16), UDim2.fromOffset(14, 25), 12, THEME.dim)
		label(f, ev.desc or "", UDim2.new(1, -140, 0, 28), UDim2.fromOffset(14, 41), 11, THEME.text)
		local b = button(f, "Usar", UDim2.fromOffset(110, 40), UDim2.new(1, -120, 0, 16))
		b.Activated:Connect(function()
			ask("SetEvo", i, ev.name)
		end)
		evoCards[i] = { btn = b, frame = f }
	end
end

-- ecos
local echoCards = {}
for i, ec in ipairs(Evolutions.ECHOES) do
	local f = card(echoPage, i, 66)
	local a = evoColors(ec.evo)
	label(f, ec.name, UDim2.new(1, -140, 0, 20), UDim2.fromOffset(12, 5), 15, a, Enum.Font.GothamBold)
	label(f, ("Evolucao %s · %d Essencia"):format(ROMAN[ec.evo], ec.price), UDim2.new(1, -140, 0, 16), UDim2.fromOffset(12, 25), 12, THEME.dim)
	label(f, ec.desc, UDim2.new(1, -140, 0, 24), UDim2.fromOffset(12, 41), 11, THEME.text)
	local b = button(f, "", UDim2.fromOffset(110, 40), UDim2.new(1, -120, 0, 13))
	b.Activated:Connect(function()
		local st = b:GetAttribute("State")
		if st == "buy" then
			ask("BuyEcho", ec.id, "Eco comprado")
		elseif st == "equip" then
			ask("EquipEcho", ec.id, "Eco equipado")
		elseif st == "equipped" then
			ask("EquipEcho", "", "Eco removido")
		end
	end)
	echoCards[i] = { btn = b, ec = ec }
end

-- nome
do
	local f = card(namePage, 1, 150)
	label(f, ("Nome exibido acima do personagem (%d a %d caracteres, filtrado pelo Roblox)."):format(Evolutions.NAME.min, Evolutions.NAME.max), UDim2.new(1, -24, 0, 34), UDim2.fromOffset(12, 6), 12, THEME.dim)
	local box = Instance.new("TextBox")
	box.Size = UDim2.new(1, -24, 0, 38)
	box.Position = UDim2.fromOffset(12, 44)
	box.BackgroundColor3 = Color3.fromRGB(20, 14, 30)
	box.TextColor3 = THEME.text
	box.PlaceholderText = "Seu nome"
	box.PlaceholderColor3 = THEME.dim
	box.Font = Enum.Font.GothamBold
	box.TextSize = 15
	box.ClearTextOnFocus = false
	box.Text = ""
	box.Parent = f
	corner(box, 8)
	box:GetPropertyChangedSignal("Text"):Connect(function()
		if utf8.len(box.Text) and utf8.len(box.Text) > Evolutions.NAME.max then
			box.Text = box.Text:sub(1, utf8.offset(box.Text, Evolutions.NAME.max + 1) - 1)
		end
	end)
	local save = button(f, "Salvar", UDim2.fromOffset(130, 40), UDim2.fromOffset(12, 96), Color3.fromRGB(70, 130, 90))
	save.Activated:Connect(function()
		ask("SetName", box.Text, "Nome atualizado")
	end)
	local reset = button(f, "Nome padrao", UDim2.fromOffset(130, 40), UDim2.fromOffset(152, 96))
	reset.Activated:Connect(function()
		ask("ResetName", nil, "Nome padrao")
	end)
end

-- admin: nivel de teste (permissao conferida no servidor)
local adminRow = card(namePage, 2, 56)
adminRow.Visible = false
do
	label(adminRow, "Admin: nivel", UDim2.fromOffset(110, 20), UDim2.fromOffset(12, 18), 13, THEME.accent, Enum.Font.GothamBold)
	local x = 120
	for _, lv in ipairs({ 1, 10, 20, 30, 40 }) do
		local b = button(adminRow, tostring(lv), UDim2.fromOffset(52, 36), UDim2.fromOffset(x, 10))
		b.Activated:Connect(function()
			ask("AdminSetLevel", lv, "Nivel " .. lv)
		end)
		x += 58
	end
end

local function refresh()
	local lvl = player:GetAttribute("Level") or 1
	local xp, nx = player:GetAttribute("XP") or 0, player:GetAttribute("XPNext") or 0
	local evo = player:GetAttribute("Evo") or 0
	local unlocked = player:GetAttribute("EvoUnlocked") or 0
	local admin = player:GetAttribute("IsAdmin") == true
	local ev = Evolutions.LIST[evo]
	title.Text = player:GetAttribute("DisplayName") or player.DisplayName
	sub.Text = ("Nivel %d · %s · Essencia %d%s"):format(lvl, if ev then ev.name else "Tung Tung", player:GetAttribute("Essence") or 0, if admin then " · ADMIN" else "")
	xpFill.Size = UDim2.fromScale(if nx > 0 then math.clamp(xp / nx, 0, 1) else 1, 1)
	for i, c in pairs(evoCards) do
		local open = i <= unlocked
		local cur = i == evo
		c.btn.Text = if cur then "Em uso" elseif open then "Usar" else ("Nivel %d"):format(Evolutions.LIST[i] and Evolutions.LIST[i].unlockLevel or 0)
		c.btn.Active = open and not cur
		c.btn.AutoButtonColor = open and not cur
		c.btn.BackgroundColor3 = if cur then Color3.fromRGB(70, 130, 90) elseif open then Color3.fromRGB(90, 60, 130) else Color3.fromRGB(60, 54, 66)
		c.frame.BackgroundTransparency = if open then 0.15 else 0.45
	end
	local owned = {}
	for id in string.gmatch(player:GetAttribute("EchoesOwned") or "", "[^,]+") do
		owned[id] = true
	end
	local eq = player:GetAttribute("EchoEquipped") or ""
	for _, c in ipairs(echoCards) do
		local ec = c.ec
		local st, txt, col
		if ec.id == eq then
			st, txt, col = "equipped", "Equipado", Color3.fromRGB(70, 130, 90)
		elseif owned[ec.id] then
			st, txt, col = "equip", "Equipar", Color3.fromRGB(90, 60, 130)
		elseif ec.evo <= unlocked then
			st, txt, col = "buy", ("Comprar %d"):format(ec.price), Color3.fromRGB(150, 110, 50)
		else
			st, txt, col = "locked", "Bloqueado", Color3.fromRGB(60, 54, 66)
		end
		c.btn:SetAttribute("State", st)
		c.btn.Text = txt
		c.btn.BackgroundColor3 = col
	end
	adminRow.Visible = admin
end

for _, a in ipairs({ "Level", "XP", "XPNext", "Evo", "EvoUnlocked", "IsAdmin", "DisplayName", "Essence", "EchoesOwned", "EchoEquipped" }) do
	player:GetAttributeChangedSignal(a):Connect(function()
		if panel.Visible then
			refresh()
		end
	end)
end
openBtn.Visible=false
local rootUI=player:WaitForChild("PlayerGui")
rootUI:GetAttributeChangedSignal("Janela"):Connect(function()
 panel.Visible=rootUI:GetAttribute("Janela")=="Perfil" and player:GetAttribute("IsAdmin")==true
 if panel.Visible then refresh() end
end)
panel:GetPropertyChangedSignal("Visible"):Connect(function()
 if not panel.Visible and rootUI:GetAttribute("Janela")=="Perfil" then rootUI:SetAttribute("Janela",nil) end
end)
pages.Evolucoes.Visible = true
tabs.Evolucoes.BackgroundColor3 = Color3.fromRGB(150, 80, 150)

-- aviso de nivel e de evolucao desbloqueada
local toast = label(gui, "", UDim2.fromOffset(420, 40), UDim2.new(0.5, -210, 0, 120), 22, THEME.accent, Enum.Font.Fondamento)
toast.TextXAlignment = Enum.TextXAlignment.Center
toast.TextStrokeTransparency = 0.3
local function showToast(t)
	toast.Text = t
	task.delay(3.2, function()
		if toast.Text == t then
			toast.Text = ""
		end
	end)
end
local lastUnlocked = player:GetAttribute("EvoUnlocked") or 0
player:GetAttributeChangedSignal("LevelUpNonce"):Connect(function()
	showToast(("Nivel %d!"):format(player:GetAttribute("Level") or 1))
end)
player:GetAttributeChangedSignal("EvoUnlocked"):Connect(function()
	local n = player:GetAttribute("EvoUnlocked") or 0
	if n > lastUnlocked and Evolutions.LIST[n] and player:GetAttribute("IsAdmin") ~= true then
		task.delay(1.2, showToast, ("Nova evolucao: %s (abra o Perfil)"):format(Evolutions.LIST[n].name))
	end
	lastUnlocked = n
end)
