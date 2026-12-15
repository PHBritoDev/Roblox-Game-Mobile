local Run=game:GetService("RunService")
local Input=game:GetService("UserInputService")
local forms=require(game.ReplicatedStorage:WaitForChild("Evolutions")).LIST
local function rig()
 return script.Parent.Parent:FindFirstChild("SkinnedEnemies"):FindFirstChild("MostrarForma")
end
local V,cf=Vector3.new,CFrame.new
local origin=V(0,2600,0)
local M={}
local stage,doll,slot,index,drag,last,shade,base
local lamps={}
local target,yaw=.22,.22
local function prop(name,pos,size,color)
 local p=Instance.new("Part")
 p.Name=name p.Size=size p.Color=color p.Material=Enum.Material.SmoothPlastic
 p.Anchored=true p.CanCollide=false p.CanTouch=false p.CanQuery=false p.CastShadow=false
 p.CFrame=cf(origin+pos) p.Parent=stage
 return p
end
local function restore()
 if base then
  local c=base.camera
  if c.Parent and c.CFrame==base.view then
   c.CFrame=base.cf c.Focus=base.focus
  end
  base=nil
 end
end
local function clear()
 if doll then
  local fn=rig()
  if fn then fn:Invoke(doll,false) end
  doll:Destroy() doll=nil
 end
end
function M.close()
 if not stage then return end
 Run:UnbindFromRenderStep("ProvadorAntes")
 Run:UnbindFromRenderStep("ProvadorDepois")
 restore() clear()
 stage:Destroy() stage=nil slot=nil index=nil drag=nil
end
local function render(dt)
 if not slot or not slot.Parent or not doll then return end
 local cam=workspace.CurrentCamera
 local size=cam.ViewportSize
 if slot.AbsoluteSize.Y<2 then return end
 local center=slot.AbsolutePosition+slot.AbsoluteSize*.5+game:GetService("GuiService"):GetGuiInset()
 local h=forms[index].height/(forms[index].bodyFrac or 1)
 local fit=math.min(slot.AbsoluteSize.Y,slot.AbsoluteSize.X/(if index>=6 then 1.40 elseif index>=3 then 1.31 else 1.20))
 local unit=h*1.19/fit
 local dist=size.Y*unit*.5/math.tan(math.rad(cam.FieldOfView*.5))
 local aim=origin+V(0,h*.50,0)
 local view=cf(aim)*CFrame.Angles(0,math.pi,0)*CFrame.Angles(-.065,0,0)
 local offset=view*cf((size.X*.5-center.X)*unit,(center.Y-size.Y*.5)*unit,dist)
 base={camera=cam,cf=cam.CFrame,focus=cam.Focus,view=offset}
 cam.CFrame=offset cam.Focus=cf(aim)
 yaw+=(target-yaw)*(1-math.exp(-dt*22))
 doll.PrimaryPart.CFrame=cf(origin+V(0,1,0))*CFrame.Angles(0,yaw,0)
end
local function start()
 stage=Instance.new("Folder") stage.Name="GaleriaLocal" stage.Parent=workspace
 prop("Fundo",V(0,20,19),V(420,120,1),Color3.fromRGB(21,31,45))
 prop("Piso",V(0,-.65,0),V(420,1,300),Color3.fromRGB(19,25,36))
 for i,r in {11.5,11.2,9.8,9.68} do
  local disk=prop("Base",V(0,-.145+i*.03,0),V(.045,r,r),if i%2==1 then Color3.fromRGB(150,122,74) else Color3.fromRGB(38,49,60))
  disk.Shape=Enum.PartType.Cylinder disk.CFrame*=CFrame.Angles(0,0,math.pi*.5)
 end
 for i,pos in {V(4,9,-7),V(-6,6,-4),V(0,6,12)} do
  local anchor=prop("Luz",pos,V(.1,.1,.1),Color3.new())
  anchor.Transparency=1
  local lamp=Instance.new("PointLight",anchor)
  lamp.Range=18
  lamps[i]=lamp
  lamp.Brightness=0
  if i==3 then shade=lamp end
 end
 Run:BindToRenderStep("ProvadorAntes",0,restore)
 Run:BindToRenderStep("ProvadorDepois",Enum.RenderPriority.Last.Value+1,render)
end
function M.show(area,i,tone)
 if not stage then start() end
 slot=area
 drag=nil
 area.InputBegan:Connect(function(input)
  if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
   drag=input last=input.Position.X
  end
 end)
 if index==i and doll then return end
 clear()
 index=i target=-.42 yaw=target
 shade.Color=tone
 local function relight()
  if not stage or index~=i then return end
  local intensity=({1.4,1.25,1,.95,1.38,1.5,.58,.59})[i]
  for n,lamp in lamps do
   lamp.Brightness=({2.4,1.4,1.25})[n]*intensity
   lamp.Range=if n==3 then 21 else 18
  end
 end
 task.delay(.12,relight)
 local e=forms[i]
 doll=Instance.new("Model") doll.Name="ProvaTT"..i
 local root=prop("HumanoidRootPart",V(0,1,0),V(2,2,1),tone)
 root.Transparency=1 root.Parent=doll doll.PrimaryPart=root
 local hum=Instance.new("Humanoid")
 hum.RequiresNeck=false hum.HipHeight=0 hum.DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None
 hum.EvaluateStateMachine=false hum.Parent=doll
 doll:SetAttribute("Skin",e.skin) doll:SetAttribute("SkinH",e.height/(e.bodyFrac or 1))
 doll:SetAttribute("Evo",i) doll.Parent=stage
 local fn=script.Parent.Parent:WaitForChild("SkinnedEnemies"):WaitForChild("MostrarForma",10)
 if fn and doll and index==i then fn:Invoke(doll,true) end
end
function M.turn(d) target+=d*math.pi/4 end
Input.InputChanged:Connect(function(input)
 if not drag or not slot then return end
 if drag==input or (drag.UserInputType==Enum.UserInputType.MouseButton1 and input.UserInputType==Enum.UserInputType.MouseMovement) then
  target-=(input.Position.X-last)*5/math.max(1,slot.AbsoluteSize.X)
  last=input.Position.X
 end
end)
Input.InputEnded:Connect(function(input) if drag==input or input.UserInputType==Enum.UserInputType.MouseButton1 then drag=nil end end)
Input.WindowFocusReleased:Connect(function() drag=nil end)
script.Destroying:Connect(M.close)
return M