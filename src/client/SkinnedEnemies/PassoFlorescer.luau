-- Florescer | apoio macio, passagem em arco e guarda assimétrica.
-- O contato usa deslocamento medido. O voo do pé tem trajetória própria.
local M={}
local sin,cos,pi=math.sin,math.cos,math.pi
local clamp=math.clamp
local function ease(x)
 x=clamp(x,0,1)
 return x*x*(3-2*x)
end
function M.step(st,dt,pose,speed,l1,l2,solve)
 local L=l1+l2
 local walk=23
 local sprint=ease((speed-walk-.25)/8.5)
 st.runK+=(sprint-st.runK)*(1-math.exp(-11*dt))
 local r=st.runK
 local active=st.moveK
 local g=st.groundK
 local stride=clamp(.66+.32*speed/walk,.66,1.015)+.155*r
 local duty=.565-.145*ease(speed/walk)-.119*r
 local f=math.min(3.35,speed*duty/(stride*L))
 st.gaitF=f
 local dist=st.stepDistance or speed*dt
 local advance=math.min(dist*duty/(stride*L),dt*3.55)*ease(active*1.7)
 st.phase01=((st.phase01 or 0)+advance*g)%1
 local u=st.phase01
 local p=u*2*pi
 local contact=cos(p)
 local shift=sin(p-.06)
 local roll=-(2.1-1.15*r)*shift*active
 local yaw=(5.6+1.5*r)*contact*active
 st.hipYawNow,st.hipRollNow=yaw,roll
 local rest=st.legLen and st.legLen/1.08 or .99*L
 local height=rest
 for i,side in {"Right","Left"} do
  local phase=(u+(i-1)*.5)%1
  local sign=if i==1 then 1 else -1
  local x,y,toe,open
  local front=.49-.085*r
  local back=1-front
  local y0=math.sqrt(1-(stride*front)^2)-.011
  local y1=math.sqrt(1-(stride*back)^2)-.018
  if phase<duty then
   local a=phase/duty
   x=(front-a)*stride
   local drop=(.079+.054*r)*sin(pi*a)^2
   y=math.sqrt(1-x*x)-.011-.007*a-drop
   toe=6*(1-ease(a*4))-(15+14*r)*ease((a-.65)/.35)
   open=0
  else
   local a=(phase-duty)/(1-duty)
   local arc=sin(pi*a)
   x=(ease(a)-back)*stride-.052*sin(2*pi*a)
   y=y1+(y0-y1)*ease(a)-(.075+.121*r)*arc^2*(1+.38*cos(pi*a))
   y=math.min(y,math.sqrt(math.max(.12,.992-x*x)))
   toe=-(15+14*r)*(1-ease(a/.55))+6*ease((a-.43)/.41)
   open=arc^2
  end
  local th,kn=solve(x*L,y*L,l1,l2)
  th*=active
  kn=kn*active+4*(1-active)
  local vertical=l1*cos(math.rad(th))+l2*cos(math.rad(th-kn))
  height=if i==1 then vertical else math.max(height,vertical)
  local width=.75+(1.3+1.7*r)*open*active
  pose[side.."UpperLeg"]={th,-yaw+sign*open*3*active,sign*width-roll}
  pose[side.."LowerLeg"]={-kn,0,0}
  pose[side.."Foot"]={kn-th+toe*active,sign*2,-sign*width}
 end
 local lean=(1.2+2.9*active+11*r)*g
 local breath=sin(1.65*st.t)
 local turn=active*cos(p-.29)
 local sway=active*sin(p-.35)
 pose.Hips={0,yaw,roll}
 pose.Spine={-.54*lean+.6*breath,-4*turn,1.4*sway}
 pose.Chest={1-.46*lean+.58*breath,-3.4-(5+3*r)*turn,-.65*sway}
 pose.Neck={.5*lean,2+3*turn,-roll*.42}
 pose.Head={.34*lean-.45*breath,1.4+1.25*turn,-roll*.28}
 local reach=active*cos(p-.49)
 -- A mão esquerda conduz o balanço. A direita estabiliza a katana.
 pose.RightUpperArm={9-7*turn+6*r,-6+2*sway,8+2*active+3*r}
 pose.RightLowerArm={23+8*r-3*reach+1.1*breath,0,0}
 pose.LeftUpperArm={2+(19+18*r)*turn-8*r,3+5*reach,-6-3*sway-4*r}
 pose.LeftLowerArm={13+active*(9+7*reach)+r*(31+11*reach),-3*r,0}
 pose.LeftHand={-3-6*sway,0,-2*reach}
 local lift=(.009+.035*r)*sin(pi*clamp(((u%.5)-duty)/math.max(.001,.5-duty),0,1))^2*L
 return height+lift*active
end
return M