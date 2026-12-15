-- Miniaturas isoladas. As malhas vêm do acervo do jogo.
local rs=game:GetService("ReplicatedStorage")
local run=game:GetService("RunService")
local library=rs:WaitForChild("EnemySkins"):WaitForChild("Weapons")
local art={ [1]=1,[2]=2,[5]=3,[6]=4,[8]=5,[13]=6,[14]=7,[16]=8 }
for i=17,24 do art[i]=i-8 end
local models={[3]="W_Sahur2",[4]="W_Magma",[7]="W_Magma",[9]="W_DemonAxe",[10]="AbyssHand",[11]="W_VoidBlade",[12]="W_DawnLance",[15]="W_Judgment"}
local cf,angle=CFrame.new,CFrame.Angles
local function render(host,index)
 local id=art[index]
 if id then
  local o=Instance.new("ImageLabel")
  o.Name="Recorte" o.BackgroundTransparency=1 o.Size=UDim2.fromScale(1,1)
  o.Image="rbxassetid://92888974271053"
  o.ImageRectOffset=Vector2.new((id-1)%4*256+3,math.floor((id-1)/4)*256+3)
  o.ImageRectSize=Vector2.new(250,250) o.ScaleType=Enum.ScaleType.Fit
  o.Parent=host
  return
 end
 local src=if index==10 then rs.FXModels.AbyssHand:FindFirstChild("AbyssHand") else library:FindFirstChild(models[index])
 if not src or not src:IsA("MeshPart") then return end
 local vp=Instance.new("ViewportFrame")
 vp.Size=UDim2.fromScale(1,1) vp.BackgroundTransparency=1
 vp.LightDirection=Vector3.new(.6,-1,-.6)
 vp.Ambient=Color3.fromRGB(193,195,208)
 vp.LightColor=Color3.fromRGB(255,236,208)
 vp.Parent=host
 local cam=Instance.new("Camera",vp)
 cam.FieldOfView=26 vp.CurrentCamera=cam
 local count=if index==3 then 3 elseif index==11 then 2 else 1
 for j=1,count do
  local piece=src:Clone()
  for _,v in piece:GetChildren() do if not v:IsA("SurfaceAppearance") then v:Destroy() end end
  piece.Anchored=true
  local sz=src.Size
  local side=j-(count+1)*.5
  piece.Size=sz*(if count>1 then .86 else 1)/math.max(sz.X,sz.Y,sz.Z)
  local rot=if index==7 then 148 elseif count>1 then side*48 else -38
  piece.CFrame=cf(-side*.135,0,j*.035)*angle(0,0,math.rad(rot))
  if index==10 then piece.CFrame=piece.CFrame*angle(math.pi/2,0,0) piece.Color=Color3.fromRGB(165,108,141) end
  piece.Parent=vp
 end
 local function move(t)
  cam.CFrame=angle(.06,.10+.34*math.sin(t*1.3+index),0)*cf(0,0,2.19)
 end
 move(0)
 local conn
 conn=run.RenderStepped:Connect(function()
  if not vp.Parent then conn:Disconnect() return end
  move(os.clock())
 end)
end
local paths={
 [25]="2,10 5,4 19,4 22,10 17,12 12,10 7,12 2,10;5,12 5,20 19,20 19,12;10,20 10,15 14,15 14,20",
 [26]="12,2 15,9 21,12 15,15 12,22 9,15 3,12 9,9 12,2"
}
return function(parent,index,color)
 if index<=24 then render(parent,index) return end
 for path in paths[index]:gmatch("[^;]+") do
  local prev
  for x,y in path:gmatch("(%d+),(%d+)") do
   local p=Vector2.new(tonumber(x),tonumber(y))/24
   if prev then
    local d=p-prev local m=(p+prev)*.5
    local f=Instance.new("Frame")
    f.BorderSizePixel=0 f.BackgroundColor3=color f.AnchorPoint=Vector2.new(.5,.5)
    f.Position=UDim2.fromScale(m.X,m.Y) f.Size=UDim2.new(d.Magnitude,1,0,2)
    f.Rotation=math.deg(math.atan2(d.Y,d.X)) f.Parent=parent
   end
   prev=p
  end
 end
end