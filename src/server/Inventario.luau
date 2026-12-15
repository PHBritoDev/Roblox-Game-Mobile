local C=require(game.ReplicatedStorage:WaitForChild("Santuario"))
local I={}
function I.read(d,raw)
 d.purchases={}
 d.equipped={}
 for id in C.byId do
  if type(raw.purchases)=="table" and raw.purchases[id]==true then
   d.purchases[id]=true
   if type(raw.equipped)=="table" and raw.equipped[id]==true then d.equipped[id]=true end
  end
 end
end
function I.active(d,id,unlocked)
 local item=C.byId[id]
 return d~=nil and item~=nil and d.evo==item.evo and unlocked>=item.evo and d.purchases[id]==true and d.equipped[id]==true
end
function I.change(d,unlocked,action,id,balance)
 local item=C.byId[id]
 if not item then return false,"Item desconhecido." end
 if item.evo>unlocked then return false,"Desbloqueie esta evolução primeiro." end
 if action=="BuyItem" then
  if d.purchases[id] then return false,"Você já tem este item." end
  if balance<item.price then return false,"Essência insuficiente." end
  d.purchases[id]=true
  return true,"Compra concluída.",balance-item.price
 end
 if d.evo~=item.evo then return false,"Use a evolução correspondente." end
 if not d.purchases[id] then return false,"Compre este item primeiro." end
 if action=="EquipItem" then d.equipped[id]=true return true,"Equipado." end
 if action=="RemoveItem" then d.equipped[id]=nil return true,"Desequipado." end
 return false,"Ação inválida."
end
function I.publish(p,d,unlocked)
 local owned,active={},{}
 for id in d.purchases do
  table.insert(owned,id)
  if I.active(d,id,unlocked) then table.insert(active,id) end
 end
 table.sort(owned) table.sort(active)
 p:SetAttribute("ShopOwned",table.concat(owned,","))
 p:SetAttribute("ShopActive",table.concat(active,","))
 local aura=C.auras[d.evo]
 p:SetAttribute("AuraId",if aura and I.active(d,aura.id,unlocked) then aura.id else "")
 for i=1,3 do
  local ab=C.pages[d.evo] and C.pages[d.evo][i]
  p:SetAttribute("Spell"..i,if ab and I.active(d,ab.id,unlocked) then ab.id else "")
 end
end
return I