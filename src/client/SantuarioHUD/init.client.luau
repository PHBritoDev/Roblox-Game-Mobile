-- Interface local. A seleção é local; posse, preços e forma ativa vêm do servidor.
local rs=game:GetService("ReplicatedStorage")
local p=game:GetService("Players").LocalPlayer
local pg=p:WaitForChild("PlayerGui")
local book=require(rs:WaitForChild("Santuario"))
local ev=require(rs:WaitForChild("Evolutions"))
local config=require(rs:WaitForChild("CombatConfig"))
local paint=require(script:WaitForChild("Insignias"))
local request=rs:WaitForChild("EvoRemotes"):WaitForChild("EvoRequest")
local C,U,V=Color3.fromRGB,UDim2.fromOffset,Vector2.new
local ui=Instance.new("ScreenGui")
ui.Name="SantuarioHUD" ui.ResetOnSpawn=false ui.DisplayOrder=31
ui.ScreenInsets=Enum.ScreenInsets.CoreUISafeInsets
ui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
ui.Parent=pg
local ink,card,mute,white,gold,green=C(18,27,31),C(41,55,60),C(181,194,192),C(243,240,225),C(224,193,137),C(143,211,187)
local colors={
 {C(255,129,174),C(255,222,207)},{C(247,89,165),C(255,193,222)},
 {C(255,107,56),C(255,207,99)},{C(251,70,37),C(255,177,63)},
 {C(165,91,255),C(232,179,255)},{C(245,50,85),C(255,137,133)},
 {C(50,211,224),C(181,255,248)},{C(255,186,61),C(151,218,255)}
}
local function round(o,r)
 local c=Instance.new("UICorner",o) c.CornerRadius=UDim.new(0,r)
end
local function edge(o,col,a)
 local s=Instance.new("UIStroke",o) s.Color=col s.Transparency=a or .5
 s.Thickness=1.25 s.ApplyStrokeMode=Enum.ApplyStrokeMode.Border
 return s
end
local function fade(o,a,b,rot)
 o.BackgroundColor3=Color3.new(1,1,1)
 local g=Instance.new("UIGradient",o) g.Color=ColorSequence.new(a,b) g.Rotation=rot or 0
end
local function make(cls,parent,name,x,y,w,h,bg,r)
 local o=Instance.new(cls)
 o.Name=name o.Position=U(x,y) o.Size=U(w,h) o.BorderSizePixel=0
 if bg then o.BackgroundColor3=bg else o.BackgroundTransparency=1 end
 if r then round(o,r) end
 o.Parent=parent
 return o
end
local function box(...) return make("Frame",...) end
local function label(parent,str,x,y,w,h,size,col,center,bold)
 local t=make("TextLabel",parent,"Texto",x,y,w,h)
 t.Font=if bold==false then Enum.Font.GothamMedium else Enum.Font.GothamBold
 t.Text=str t.TextSize=size t.TextColor3=col or white
 t.TextXAlignment=if center then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
 t.TextWrapped=true
 return t
end
local function button(parent,name,str,x,y,w,h,col,fg,fn)
 local b=make("TextButton",parent,name,x,y,w,h,col,math.floor(h*.49))
 if name=="Acao" or name=="Usar" or name=="Fechar" or name=="Treino" or name=="Inicial" then
  local g=Instance.new("UIGradient",b)
  g.Color=ColorSequence.new(Color3.new(1,1,1),C(218,213,200)) g.Rotation=90
  if col==gold then edge(b,C(255,227,166),.31) end
 end
 local zoom=Instance.new("UIScale",b)
 local function animate(value)
  game:GetService("TweenService"):Create(zoom,TweenInfo.new(.13,Enum.EasingStyle.Quad),{Scale=value}):Play()
 end
 b.MouseEnter:Connect(function() animate(1.018) end)
 b.MouseLeave:Connect(function() animate(1) end)
 b.MouseButton1Down:Connect(function() animate(.965) end)
 b.MouseButton1Up:Connect(function() animate(1) end)
 b.Font=Enum.Font.GothamBold b.TextColor3=fg or white b.TextSize=14 b.Text=str
 b.TextWrapped=true b.AutoButtonColor=true b.Selectable=true
 b.Activated:Connect(fn)
 return b
end
local function scaled(parent,name,x,y,w,h)
 local b=box(parent,name,x,y,w,h)
 local s=Instance.new("UIScale",b)
 return b,s
end
local function attr(n) return p:GetAttribute(n) end
local function num(n) return tonumber(attr(n)) or 0 end
local function admin() return attr("IsAdmin")==true end
local function has(n,id) return string.find(","..(attr(n) or "")..",",","..id..",",1,true)~=nil end
local function page() return pg:GetAttribute("Janela") end
local function go(n) pg:SetAttribute("Janela",n) end
local selected,mode=1,"Poderes"
local busy,notice=false,""
local refresh
local function send(cmd,arg,fn)
 if busy then return end
 busy=true
 local ok,done,msg=pcall(request.InvokeServer,request,cmd,arg)
 if ok and done then
  notice=msg or ""
  if fn then fn() end
 else notice=if ok and msg then msg else "Sem resposta do servidor." end
 busy=false
 refresh()
end
local main=box(ui,"Navegacao",0,0,0,0)
main.Size=UDim2.fromScale(1,1)
local left,ls=scaled(main,"Diario",10,6,218,223)
local funds=box(left,"Essencia",0,0,216,76,ink,13)
fade(funds,C(37,53,58),ink,24) edge(funds,gold,.58)
paint(box(funds,"Gema",10,10,22,22),26,gold)
local balance=label(funds,"",39,5,110,32,19,white)
local level=label(funds,"",141,8,66,25,13,gold,true)
local bar=box(funds,"Trilha",12,38,192,4,C(69,58,86),2)
local fill=box(bar,"XP",0,0,0,4,green,2)
local goal=label(funds,"",12,44,192,29,11,mute,false,false)
local function nav(name,title,y,art,col,fn)
 local b=button(left,name,"",0,y,174,42,ink,white,fn)
 fade(b,ink:Lerp(col,.20),ink,9)
 b.BackgroundTransparency=.04 edge(b,col,.44)
 paint(box(b,"Icone",10,9,24,24),art,col)
 label(b,title,43,0,128,42,14,white)
end
nav("Loja","Loja de poderes",84,25,gold,function()
 selected=math.max(1,num("Evo"))
 send("VisitShop",nil,function() go("Poderes") end)
 if notice~="" and not page() then go("Poderes") end
end)
nav("Aura","Aura",132,26,green,function() go("Aura") end)
local right,rscl=scaled(main,"Utilidades",0,6,116,174)
right.AnchorPoint=V(1,0) right.Position=UDim2.new(1,-10,0,6)
local function util(name,title,y,fn)
 local b=button(right,name,title,0,y,114,36,ink,white,fn)
 b.Visible=false
 return b
end
util("Mapa","Teleporte",42,function() go("Viagem") end)
util("Config","Ajustes",84,function() go("Ajustes") end)
local audio=util("Som","Som ligado",126,function()
 pg:SetAttribute("TrocarAudio",not pg:GetAttribute("TrocarAudio"))
end)
local adm=util("ADM","ADM",168,function() if admin() then go("ADM") end end)
adm.TextColor3=gold adm.Visible=false
local expanded=false
local function drawer()
 right.Mapa.Visible=expanded right.Config.Visible=expanded audio.Visible=expanded adm.Visible=expanded and admin()
end
local toggle=button(right,"Menu","Menu",0,0,114,36,ink,white,function()
 expanded=not expanded drawer()
end)
edge(toggle,mute,.7)
local veil=box(ui,"Fundo",0,0,0,0,C(4,5,17))
veil.Size=UDim2.fromScale(1,1) veil.BackgroundTransparency=.28 veil.Active=true veil.Visible=false
local mount,scale=scaled(veil,"Centro",0,0,960,544)
mount.AnchorPoint=V(.5,.5) mount.Position=UDim2.fromScale(.5,.5)
local function close() go(nil) end
local function shell(w,h)
 mount.Size=U(w,h)
 scale.Scale=math.min(1.24,(ui.AbsoluteSize.X-18)/w,(ui.AbsoluteSize.Y-16)/h)
 local bg=box(mount,"Painel",0,0,w,h,ink,22)
 fade(bg,C(33,48,53),C(13,22,30),70)
 
 edge(bg,gold,.56)
 local x=button(bg,"Fechar","×",w-52,10,40,38,card,white,close) x.TextSize=24
 return bg
end
local function adminView()
 local bg=shell(412,351)
 label(bg,"ADM",23,8,310,42,23,gold)
 label(bg,"Acesso do proprietário",24,48,340,24,14,mute)
 local state=rs:GetAttribute("AuroraEventState")
 for i,t in {{"Evento de auroras","Toggle",state and state~="Idle" and state~="Fading"},{"Regeneração infinita","ToggleRegen",attr("AdminInfiniteRegen")},{"Poderes sem recarga","ToggleNoCooldown",attr("AdminNoCooldown")},{"Perfil","Perfil"}} do
  local b=button(bg,t[2],"",20,82+(i-1)*57,372,49,card,white,function()
   if i==4 then go("Perfil") return end
   if busy then return end
   busy=true
   local ok,res=pcall(function() return rs.GameRemotes.AdminAurora:InvokeServer(t[2]) end)
   notice=if ok and res and res.ok then "" else "Aguarde e tente novamente."
   busy=false refresh()
  end)
  label(b,t[1],14,0,245,49,16)
  label(b,if i==4 then "Abrir  ›" elseif t[3] then "Ligado" else "Desligado",252,0,110,49,14,if t[3] then green else mute,true)
 end
 label(bg,notice,14,310,384,30,13,gold,true)
end
local function header(bg,w,title)
 local t=label(bg,title,20,6,230,45,26,white)
 t.Font=Enum.Font.Garamond
 label(bg,num("Essence").."  Essência",w-224,11,156,36,15,gold,true)
 box(bg,"Linha",18,56,w-36,1,card)
 local seal=box(bg,"Selo",202,52,9,9,gold,2) seal.Rotation=45
end
local function action(parent,it,x,y,w,h)
 local own=has("ShopOwned",it.id)
 local on=has("ShopActive",it.id)
 local locked=it.evo>num("EvoUnlocked")
 local cmd,txt,col
 if locked then txt="Nível "..ev.LIST[it.evo].unlockLevel
 elseif not own then cmd="BuyItem" txt="Comprar  ·  "..it.price col=gold
 elseif it.evo~=num("Evo") then txt="Adquirido"
 elseif on then cmd="RemoveItem" txt="Desequipar" col=card
 else cmd="EquipItem" txt="Equipar" col=green end
 local b=button(parent,"Acao",txt,x,y,w,h,col or card,if col and col~=card then ink else mute,function()
  if cmd then send(cmd,it.id)
  else notice=if locked then "Desbloqueie esta forma primeiro." else "Use a forma correspondente para equipar." refresh() end
 end)
 if on then edge(b,green,.35) end
end
local function formButton(bg,x,y,w)
 if selected>num("EvoUnlocked") then
  label(bg,"Bloqueado  ·  Nível "..ev.LIST[selected].unlockLevel,x,y,w,34,13,mute,true)
 elseif selected==num("Evo") then
  label(bg,"Forma ativa",x,y,w,34,14,green,true)
 else
  button(bg,"Usar","Usar esta forma",x,y,w,34,card,green,function() send("SetEvo",selected) end)
 end
end
local function foot(bg,w,h,default)
 local msg=if attr("ShopPersistent")==false then "Perfil offline. As alterações não serão salvas." elseif notice~="" then notice else default
 label(bg,msg,15,h-32,w-30,29,13,if notice=="" then mute else gold,true,false)
end
local preview=require(script:WaitForChild("Provador"))
local function showAuras()
 local w,h=972,if ui.AbsoluteSize.Y<470 then 432 else 548
 local bg=shell(w,h)
 bg.BackgroundTransparency=1
 local border=bg:FindFirstChildOfClass("UIStroke")
 if border then border.Enabled=false end
 bg.Fechar.ZIndex=5
 local it=book.auras[selected]
 local hue=colors[selected][1]:Lerp(white,.34)
 local side=box(bg,"Colecao",0,0,238,h,ink,22)
 fade(side,C(32,47,53),ink,78) edge(side,gold,.55)
 local title=label(side,"Auras",21,10,152,42,33,white)
 title.Font=Enum.Font.Garamond
 label(side,"0"..selected.." / 08",157,16,70,30,13,gold,true)
 local step=(h-70)/8
 for i,item in book.auras do
  local row=button(side,"Aura"..i,"",10,57+(i-1)*step,218,step-4,if i==selected then ink:Lerp(hue,.19) else ink,white,function() selected=i notice="" refresh() end)
  if i~=selected then row.BackgroundTransparency=.72 end
  local color=colors[i][1]:Lerp(white,.37)
  paint(box(row,"Selo",5,(step-44)*.5,40,40),item.art,color)
  label(row,book.forms[i],53,1,161,(step-4)*.53,15,white)
  local txt=if i>num("EvoUnlocked") then "Nível "..ev.LIST[i].unlockLevel elseif has("ShopActive",item.id) then "Equipada" elseif has("ShopOwned",item.id) then "Adquirida" else item.price.." ess."
  label(row,txt,53,(step-4)*.5,152,(step-4)*.46,13,if i==selected then hue else mute,false,false)
  if i==selected then edge(row,hue,.28) end
 end
 local info=box(bg,"Detalhes",w-252,0,252,h,ink,22)
 fade(info,ink:Lerp(hue,.13),ink,90) edge(info,hue,.54)
 label(info,num("Essence").."  Essência",17,10,177,36,15,gold)
 local s=h/548
 paint(box(info,"Simbolo",126-58*s,65*s,116*s,116*s),it.art,hue)
 label(info,book.forms[selected]:upper(),9,188*s,234,22,12,hue,true)
 local name=label(info,it.name,10,214*s,232,65*s,if s<1 then 23 else 26,white,true)
 name.Font=Enum.Font.Garamond
 label(info,it.desc,17,282*s,218,79*s,15,mute,true,false)
 formButton(info,29,h-162*s,194)
 action(info,it,16,h-110*s,220,if s<1 then 40 else 48)
 label(info,if notice~="" then notice else "Somente nesta forma",8,h-53*s,236,49*s,13,if notice~="" then gold else mute,true)
 local area=box(bg,"Girar",247,0,w-508,h-56)
 area.Active=true
 local nav=box(bg,"Rotacao",w*.5-142,h-47,270,44,ink,22)
 label(nav,"Arraste para girar",43,0,184,44,14,white,true)
 for _,d in {-1,1} do
  local turn=button(nav,if d<0 then "Esquerda" else "Direita",if d<0 then "‹" else "›",if d<0 then 2 else 228,2,40,40,card,gold,function() preview.turn(d) end)
  turn.TextSize=25
 end
 preview.show(area,selected,hue)
end
local brief={"Flor explosiva lançada sobre o alvo.","Onda de pétalas cortantes.","Seis espadas fazem brotar flores.","Salto com lâmina em chamas.","Núcleo que espalha poças de lava.","Chuva de magma em espiral.","Queda de uma espada de magma.","Cinco espinhos rompem o chão.","Machado ampliado e golpes mais rápidos.","Mão abissal que esmaga o alvo.","Sequência de cortes no vazio.","Arremesso de lança com explosão.","Um arco de luz varre o campo.","O sol branco desencadeia o juízo.","A espada explode duas vezes ao cair.","Doze portais lançam espadas de luz."}
local function showStore()
 local w=858
 local h=if ui.AbsoluteSize.Y<470 then 400 else 498
 local bg=shell(w,h)
 header(bg,w,"Loja de poderes")
 local base,content=221,w-239
 local line=(h-102)/8
 local hue=colors[selected][1]:Lerp(white,.44)
 for i,name in book.forms do
  local row=button(bg,"Forma"..i,"",15,67+(i-1)*line,184,line-3,if i==selected then C(51,71,68) else ink,white,function() selected=i notice="" mode="Poderes" refresh() end)
  local locked=i>num("EvoUnlocked")
  label(row,"0"..i,4,0,30,line-3,12,if locked then mute else gold,true)
  label(row,name,39,0,142,line-3,14,if locked then mute else white)
  if selected==i then edge(row,hue,.4) else row.BackgroundTransparency=.68 end
 end
 box(bg,"Divisor",208,70,1,h-110,card)
 local training=mode=="Treino"
 button(bg,"Treino",if training then "Voltar aos poderes" else "Treino",248,11,155,35,card,mute,function() mode=if training then "Poderes" else "Treino" notice="" refresh() end)
 button(bg,"Inicial","Usar forma inicial",415,11,161,35,card,mute,function() send("SetEvo",0,close) end)
 label(bg,if training then "Treino" else book.forms[selected],base+5,63,322,40,21,hue)
 if not training then formButton(bg,w-202,67,175) end
 local y=108 local height=h-y-33
 if mode=="Treino" then
  local rh=height/4
  for i,key in {"Damage","Health","Speed","Dash"} do
   local spec=config.UPGRADES[key]
   local count=num("Upgrade_"..key)
   local cost=spec.baseCost+count*spec.costStep
   local row=box(bg,key,base,y+(i-1)*rh,content,rh-6,card,9)
   label(row,spec.name.."   "..count.."/"..spec.maxLevel,16,2,content-178,(rh-6)*.55,16)
   label(row,spec.desc,16,(rh-6)*.5,content-178,(rh-6)*.46,13,mute)
   button(row,"Treinar",if count>=spec.maxLevel then "Máximo" else "◆  "..cost,content-148,7,140,rh-20,gold,ink,function()
    if num("Essence")<cost then notice="Essência insuficiente." refresh() return end
    rs.RPGRemotes.UpgradeAction:FireServer(key)
   end)
  end
 else
  local list=book.pages[selected]
  local rh=height/#list
  for j,it in list do
   local row=box(bg,it.id,base,y+(j-1)*rh,content,rh-7,C(29,40,44),18)
   local accent=colors[selected][1]:Lerp(white,.37)
   fade(row,ink:Lerp(hue,.15),C(23,33,39),15)
   edge(row,hue,.77)
   if #list==1 then
    local dia=math.min(212,rh*.68)
    local cy=(rh-7)*.5
    local cx=137
    for n=1,2 do
     local size=dia+n*11
     local rim=box(row,"Ornamento",cx-size/2,cy-size/2,size,size,nil,160)
     edge(rim,accent,if n==1 then .38 else .78)
    end
    paint(box(row,"Miniatura",cx-dia/2,cy-dia/2,dia,dia),it.art,accent)
    label(row,"PODER   /   E",276,cy-102,294,24,13,hue)
    local name=label(row,it.name,276,cy-78,330,39,28,white)
    name.Font=Enum.Font.Garamond
    label(row,it.desc,276,cy-35,303,49,16,mute,false,false)
    label(row,it.energy.." energia    ·    "..it.cd.." s",276,cy+18,296,27,14,accent)
    action(row,it,276,cy+60,235,44)
   else
    local side=math.min(106,rh-9)
    local cy=(rh-7)/2
    local cx=side*.5+6
    local medal=box(row,"Medalhao",cx-side*.42,cy-side*.42,side*.84,side*.84,ink,65)
    edge(medal,accent,.50)
    paint(box(row,"Miniatura",6,cy-side/2,side,side),it.art,accent)
    local x=math.max(96,side+17)
    local pad=math.max(0,(rh-119)*.34)
    label(row,it.name,x,5+pad,content-x-180,23,17,white)
    label(row,if rh<102 then brief[it.art] else it.desc,x,28+pad,content-x-180,rh-59-2*pad,14,mute,false,false)
    label(row,({"E","R","T"})[j].."   /   "..it.energy.." energia    ·    "..it.cd.." s",x,rh-32-pad,310,21,13,accent)
    action(row,it,content-170,cy-20,156,40)
   end
  end
 end
 foot(bg,w,h,if training then "O treino vale para esta sessão." else "Os poderes ficam salvos na forma correspondente.")
end
local touch=game:GetService("UserInputService").TouchEnabled
local controls=pg:WaitForChild("SakuraRPGHud"):WaitForChild("CombatControls")
local function style(b)
 if not b:IsA("TextButton") then return end
 b.BackgroundTransparency=1
 local s=b:FindFirstChildOfClass("UIStroke")
 if s then s.Enabled=false end
end
local function fit(other,k)
 local s=other:FindFirstChild("Escala") or Instance.new("UIScale",other)
 s.Name="Escala" s.Scale=k
end
local function feedback(b,hero,col)
 local rim=edge(hero,col,.49)
 fade(hero,ink:Lerp(col,.19),ink,90)
 local function press(on)
  if not hero.Parent then return end
  rim.Transparency=if on then .04 else .49
  hero.BackgroundTransparency=if on then .28 else .05
 end
 b.MouseButton1Down:Connect(function() press(true) end)
 b.MouseButton1Up:Connect(function() press(false) end)
 b.MouseLeave:Connect(function() press(false) end)
end
local function skillIcon(b)
 local slot=tonumber(b.Name:match("EvoAbility(%d)"))
 if not slot then return end
 local id=attr("Spell"..slot)
 local item=id and book.byId[id]
 local last=b:FindFirstChild("Icone")
 if not item or (last and last:GetAttribute("Art")==item.art) then return end
 if last then last:Destroy() end
 local hero=box(b,"Icone",0,0,0,0)
 hero.Size=UDim2.fromScale(1,1)
 hero:SetAttribute("Art",item.art)
round(hero,23)
 feedback(b,hero,colors[item.evo][1])
 paint(box(hero,"Marca",26,0,38,38),item.art,gold)
 local tag=box(hero,"Rodape",0,34,90,20)
 local sub=require(rs.EvoAbilities).BY_ID[id]
 label(tag,if touch then sub.short else b:GetAttribute("Key").."  "..sub.short,1,0,88,20,11,white,true)
 local cd=b:FindFirstChild("Cooldown")
 if cd then cd.ZIndex=5 end
end
local controlArt={
 AttackBtn={33,"Golpe","F"},DashBtn={34,"Dash","Q"},RunBtn={35,"Correr","Shift"},LockBtn={36,"Foco","Tab"},
 FlyBtn={37,"Voar","G"},UpBtn={38,"Subir",""},DownBtn={39,"Descer",""},WavesBtn={41,"Ondas","R"}
}
local function decorate(b)
 local spec=controlArt[b.Name]
 if not spec or b:FindFirstChild("Controle") then return end
 local hero=box(b,"Controle",2,2,0,0)
 hero.Size=UDim2.new(1,-4,1,-4)
hero.BackgroundColor3=ink hero.BackgroundTransparency=.11 round(hero,32)
 feedback(b,hero,if b.Name=="AttackBtn" then gold elseif b.Name=="DashBtn" then green else mute)
 local key=label(hero,if touch then "" else spec[3],0,0,0,0,13,gold,true)
 key.Size=UDim2.new(1,0,.46,0)
 local lbl=label(hero,"",0,0,0,0,14,white,true)
 lbl.Position=UDim2.fromScale(0,if touch or spec[3]=="" then 0 else .38)
 lbl.Size=UDim2.fromScale(1,if touch or spec[3]=="" then 1 else .57)
 local function caption()
  local title=if b.Name=="FlyBtn" and attr("Flying") then "Pousar" else spec[2]
  lbl.Text=title
 end
 caption()
 if b.Name=="FlyBtn" then p:GetAttributeChangedSignal("Flying"):Connect(caption) end
 b.TextTransparency=1
 local cd=b:FindFirstChild("Cooldown")
 if cd then cd.ZIndex=5 end
end
local function place()
 local w,h=ui.AbsoluteSize.X,ui.AbsoluteSize.Y
 local k=math.clamp(math.min(w/935,h/508),.76,1.12)
 ls.Scale=k rscl.Scale=k
 local slim=h<421 or w<740
 if slim then
  goal.Visible=false funds.Size=U(178,52) level.Position=U(110,8) bar.Size=U(154,4)
  left.Loja.Position=U(0,59) left.Aura.Position=U(0,106)
 else
  goal.Visible=true funds.Size=U(216,76) level.Position=U(141,8) bar.Size=U(192,4)
  left.Loja.Position=U(0,84) left.Aura.Position=U(0,132)
 end
 local cushion=if touch then (if w>900 then 181 else 108) else 12
 local jump=pg:FindFirstChild("JumpButton",true)
 if touch and jump and jump.AbsolutePosition.X>w*.45 then
  cushion=math.max(cushion,w-jump.AbsolutePosition.X+10)
 end
 controls.AnchorPoint=V(1,1)
 controls.Position=UDim2.new(1,-cushion,1,-13)
 controls.Size=U(287,123)
 fit(controls,k)
 local n=0
 for _,key in {"AttackBtn","DashBtn","RunBtn","LockBtn"} do
  local b=controls:FindFirstChild(key)
  if b then
   style(b) decorate(b) b.Position=U(219-n*73,63) b.Size=U(68,60) b.TextSize=12
  end
  n+=1
 end
 local slots=0
 for _,key in {"EvoAbility1","EvoAbility2","EvoAbility3","WavesBtn"} do
  local b=controls:FindFirstChild(key)
  if b and b.Visible then
   style(b)
   b.Position=U(197-slots*98,0) b.Size=U(90,56) b.TextSize=12 skillIcon(b) decorate(b)
   slots+=1
  end
 end
 local flight=pg:FindFirstChild("FlyControls",true)
 if flight then
  fit(flight,k)
  flight.AnchorPoint=V(1,1)
  flight.Size=U(202,56)
  flight.Position=UDim2.new(1,-cushion,1,-math.floor(144*k)-12)
  if slim then flight.Position=UDim2.new(1,-cushion-295*k,1,-15) end
  for _,bt in flight:GetChildren() do
   style(bt)
   if bt:IsA("TextButton") then decorate(bt) end
  end
  local fly=flight:FindFirstChild("FlyBtn")
  if fly then fly.Position=U(if attr("Flying") then 0 else 130,4) end
 end
 local event=pg:FindFirstChild("AuroraPill",true)
 if event then
  event.AnchorPoint=V(.5,1)
  event.Size=U(346,47)
  fit(event,math.min(k,.96))
  if touch or w/2 < cushion+418*k then
   event.Position=UDim2.new(.5,0,0,math.floor(56*k)+53)
   if slim then event.Position=UDim2.new(.5,0,0,52+math.floor(k*48)) end
  else event.Position=UDim2.new(.5,0,1,-12) end
 end
 local boss=controls.Parent:FindFirstChild("BossBarCard")
 if boss then
  boss.AnchorPoint=V(.5,0) boss.Position=UDim2.new(.5,0,0,48)
  fit(boss,math.min(k,w/1000))
  if event and boss.Visible and (touch or w/2<cushion+418*k) then event.Position=UDim2.new(.5,0,0,52+102*k) end
 end
 local quest=controls.Parent:FindFirstChild("QuestModal")
 if quest then fit(quest,math.min(1,w/404,h/251)) quest.AnchorPoint=V(.5,.5) quest.Position=UDim2.fromScale(.5,.5) end
end
local function status()
 balance.Text=tostring(num("Essence"))
 level.Text="Nv. "..num("Level")
 fill.Size=UDim2.new(if num("XPNext")>0 then math.clamp(num("XP")/num("XPNext"),0,1) else 1,0,1,0)
 local q=config.QUESTS[num("ActiveQuestId")]
 goal.Text=if q then q.title.."   "..num("QuestProgress").."/"..q.required else "Fale com o viajante na praça"
 local muteSound=pg:GetAttribute("SemAudio")
 audio.Text=if muteSound then "Sem som" else "Som ligado"
 drawer()
end
refresh=function()
 local name=page()
 if name~="Aura" then preview.close() end
 veil.BackgroundTransparency=if name=="Aura" then 1 else .28
 status()
 main.Visible=name==nil
 local open=name=="Poderes" or name=="Aura" or name=="ADM" and admin()
 pg:SetAttribute("MenuAberto",name~=nil)
 controls.Visible=name==nil
 local flight=pg:FindFirstChild("EvoFlightGui")
 if flight then flight.Enabled=name==nil end
 local event=pg:FindFirstChild("AuroraEventHUD")
 local arrival=pg:FindFirstChild("ForestArrival")
 if arrival then arrival.Enabled=name==nil end
 if event then event.Enabled=name==nil and not arrival end
 veil.Visible=open
 local prev=mount:FindFirstChild("Painel")
 if prev then prev:Destroy() end
 local reg=pg:FindFirstChild("RegionHUD")
 if reg then reg.Enabled=name==nil end
 if not open then return end
 if name=="ADM" then adminView() elseif name=="Aura" then showAuras() else showStore() end
end
pg:GetAttributeChangedSignal("Janela"):Connect(function()
 expanded=false
 mode=page() or "Poderes"
 selected=math.clamp(num("Evo"),1,8)
 notice=""
 refresh()
end)
pg:GetAttributeChangedSignal("SemAudio"):Connect(status)
local queued=false
local function schedule()
 if queued then return end queued=true
 task.defer(function() queued=false refresh() end)
end
for _,key in {"Level","XP","XPNext","Essence","Evo","IsAdmin","EvoUnlocked","ShopActive","ShopOwned","ShopPersistent","ActiveQuestId","QuestProgress","AdminInfiniteRegen","AdminNoCooldown","Upgrade_Damage","Upgrade_Health","Upgrade_Speed","Upgrade_Dash"} do
 p:GetAttributeChangedSignal(key):Connect(schedule)
end
rs:GetAttributeChangedSignal("AuroraEventState"):Connect(schedule)
local function watch(b)
 if b:IsA("TextButton") then b:GetPropertyChangedSignal("Visible"):Connect(place) end
end
for _,b in controls:GetChildren() do watch(b) end
controls.ChildAdded:Connect(function(b) watch(b) task.defer(place) end)
for i=1,3 do p:GetAttributeChangedSignal("Spell"..i):Connect(place) end
controls.Parent.BossBarCard:GetPropertyChangedSignal("Visible"):Connect(place)
p:GetAttributeChangedSignal("Flying"):Connect(place)
ui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function() place() schedule() end)
pg.DescendantAdded:Connect(function(o)
 if o.Name=="FlyControls" or o.Name=="AuroraPill" or o.Name=="JumpButton" then task.defer(place) end
 if o.Name=="ForestArrival" or o.Name=="AuroraEventHUD" then schedule() end
end)
place()
refresh()
pg.ChildRemoved:Connect(function(o)
 if o.Name=="ForestArrival" then schedule() end
end)
task.delay(2,place)