-- Estado de combustão compartilhado por alvo. A área renova a duração sem multiplicar os tiques.
local RS=game:GetService("ReplicatedStorage")
local config=require(RS.EvoAbilities).Caldera
local api
local fields,burning={},{}
local fire={}
local function now() return workspace:GetServerTimeNow() end
local function valid(p,c)
 local h=c and c:FindFirstChildOfClass("Humanoid")
 return p.Parent and p.Character==c and h and h.Health>0
end
local function ignite(p,c,e,dmg)
 if not e.alive or not e.root.Parent or not valid(p,c) then return end
 local t=now()
 local b=burning[e]
 if not b then
  b={next=t+config.tick}
  burning[e]=b
 end
 b.player=p b.char=c b.damage=dmg b.ends=t+config.duration
 if not b.notified or t-b.notified>.48 then
  e.model:SetAttribute("CalderaUntil",b.ends)
  b.notified=t
 end
end
function fire.coat(ctx)
 ctx.char:SetAttribute("LavaEdgeUntil",now()+config.coat)
end
function fire.blade(p,c,e)
 if p:GetAttribute("Spell1")=="VolcanicLeap" and c:GetAttribute("Skin")=="TT3" and (c:GetAttribute("LavaEdgeUntil") or 0)>now() then
  ignite(p,c,e,math.max(1,math.floor(api.baseDamage(p)*config.power+.5)))
 end
end
function fire.impact(ctx,e)
 ignite(ctx.player,ctx.char,e,ctx:dmg(config.power))
end
function fire.field(ctx,pos,sword)
 if not valid(ctx.player,ctx.char) then return end
 local radius=if sword then config.swordR else config.rockR
 local life=if sword then config.swordLife else config.rockLife
 local ends=now()+life
 table.insert(fields,{center=pos,r=radius,ends=ends,p=ctx.player,c=ctx.char,dmg=ctx:dmg(config.power)})
 api.vfx:FireAllClients("Caldera",pos,ctx.ab.color,if sword then "Fenda" else "Braseiro",{r=radius,ends=ends,seed=ctx.token})
end
local function clear(e)
 burning[e]=nil
 if e.model.Parent then e.model:SetAttribute("CalderaUntil",nil) end
end
function fire.init(a)
 api=a
 local elapsed=0
 game:GetService("RunService").Heartbeat:Connect(function(dt)
  elapsed+=dt
  if elapsed<.1 then return end
  elapsed=0
  local t=now()
  for i=#fields,1,-1 do
   local f=fields[i]
   if t>=f.ends or not valid(f.p,f.c) then table.remove(fields,i) continue end
   for _,e in api.enemies do
    if e.alive and e.root.Parent and not e.model:GetAttribute("Flying") then
     local d=e.root.Position-f.center
     if d.X*d.X+d.Z*d.Z<=f.r*f.r and math.abs(d.Y-(e.hipOffset or 0))<3.5 then
      ignite(f.p,f.c,e,f.dmg)
     end
    end
   end
  end
  for e,b in burning do
   if not e.alive or not e.root.Parent or not valid(b.player,b.char) then clear(e)
   else
    if t>=b.next and b.next<=b.ends+.001 then
     b.next+=config.tick
     api.applyHit(b.player,e,b.damage,false,false,nil,true)
    end
    if not e.alive or t>=b.ends then clear(e)
    elseif t-b.notified>.48 and e.model:GetAttribute("CalderaUntil")~=b.ends then
     e.model:SetAttribute("CalderaUntil",b.ends) b.notified=t
    end
   end
  end
 end)
end
return fire