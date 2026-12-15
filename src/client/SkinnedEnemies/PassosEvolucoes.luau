-- Florescer | apoio macio, passagem em arco e guarda assimétrica.
-- O contato usa deslocamento medido. O voo do pé tem trajetória própria.
local M={}
-- Pareamento de marcha e corrida. Apoio, alcance, flexão, recuperação e atraso
-- são independentes para cada esqueleto. Comprimentos em frações da perna.
local sets={
 TT1={.98,1.11,.420,.31,.079,.106,.075,.144,0,.75,5.6,2.1},
 TT2={.948,1.10,.415,.317,.069,.107,.103,.177,.10,.38,7.1,2.8},
 TT3={1.08,1.19,.499,.36,.126,.148,.065,.133,-.19,3.6,4.6,3.1},
 TT4={1.02,1.16,.452,.312,.12,.157,.103,.158,.09,2.8,7.5,3.3},
 TT5={1.07,1.18,.495,.346,.091,.126,.092,.163,-.12,2.1,6.6,3.6},
 TT6={1.015,1.17,.436,.309,.109,.141,.082,.146,.14,2.4,7.4,2.7},
 TT7={.945,1.095,.43,.30,.067,.096,.094,.148,.07,1,5,1.9},
 TT8={.974,1.11,.475,.34,.081,.112,.06,.132,-.06,1.3,3.8,1.45}
}
M.supported=sets
-- Inclinação adicional da bacia e correção da abertura original dos pés.
local alignment={
 TT1={0,8,0,19}, TT2={1,8,13,22}, TT3={2,8,0,0}, TT4={4,11,0,1},
 TT5={3,8,8,14}, TT6={1,4,8,14}, TT7={1,6,9,17}, TT8={2,9,0,0}
}
local function mix(a,b,k) return a+(b-a)*k end
local sin,cos,pi=math.sin,math.cos,math.pi
local clamp=math.clamp
local function ease(x)
 x=clamp(x,0,1)
 return x*x*(3-2*x)
end
-- Recuperação do pé: caminhada em arco; corrida recolhe o calcanhar
-- mais cedo e avança o joelho antes de estender a canela.
local function caminhada(a,arc,q)
 return a+q[9]*arc^2*.49,q[7]*arc^2*(1+(.38+q[9])*cos(pi*a)), -15*(1-ease(a/.55))+6*ease((a-.43)/.41)
end
local function corrida(a,arc,q)
 local pass=a+(q[9]*.38+.035)*arc^2
 local heel=q[8]*arc^2*(1+(.65+q[9])*cos(pi*a))
 return pass,heel,-23*(1-ease(a/.64))+6*ease((a-.52)/.39)
end
-- Média vertical do ciclo de apoio amostrado em 100 fases por evolução.
local baseHeight={
 TT1={0.8978,0.8629},
 TT2={0.9056,0.8649},
 TT3={0.8824,0.8529},
 TT4={0.8793,0.8394},
 TT5={0.8933,0.8533},
 TT6={0.8854,0.8441},
 TT7={0.9079,0.8669},
 TT8={0.9033,0.8666}
}
function M.step(st,dt,pose,speed,l1,l2,solve)
 local id=st.skin
 local q=sets[id]
 local L=l1+l2
 local walk=23
 local sprint=ease((speed-walk-.25)/8.5)
 st.runK+=(sprint-st.runK)*(1-math.exp(-11*dt))
 local r=st.runK
 local active=st.moveK
 local g=st.groundK
 local stride=mix(clamp(.66+(q[1]-.66)*speed/walk,.66,q[1]+.035),q[2],r)
 local duty=mix(mix(.565,q[3],ease(speed/walk)),q[4],r)
 local f=math.min(3.35,speed*duty/(stride*L))
 st.gaitF=f
 local dist=st.stepDistance or speed*dt
 local advance=math.min(dist*duty/(stride*L),dt*3.55)*ease(active*1.7)
 st.phase01=((st.phase01 or 0)+advance*g)%1
 local u=st.phase01
 local p=u*2*pi
 local contact=cos(p)
 local shift=sin(p-.06)
 local roll=-.44*(q[12]*(1-.52*r))*shift*active
 local yaw=.64*(q[11]+1.1*r)*contact*active
 st.hipYawNow,st.hipRollNow=yaw,roll
 local rest=st.legLen and st.legLen/1.08 or .99*L
 local height=rest
 for i,side in {"Right","Left"} do
  local phase=(u+(i-1)*.5)%1
  local sign=if i==1 then 1 else -1
  local x,y,toe,open
  local front=.49-.052*r+q[9]*.11
  local back=1-front
  local y0=math.sqrt(1-(stride*front)^2)-.011
  local y1=math.sqrt(1-(stride*back)^2)-.018
  if phase<duty then
   local a=phase/duty
   x=(front-a)*stride
   local drop=mix(q[5],q[6],r)*sin(pi*(a-q[9]*sin(pi*a)))^2
   y=math.sqrt(1-x*x)-.011-.007*a-drop
   toe=6*(1-ease(a*4))-(15+8*r)*ease((a-.65)/.35)
   open=0
  else
   local a=(phase-duty)/(1-duty)
   local arc=sin(pi*a)
   local wp,wh,wt=caminhada(a,arc,q)
   local rp,rh,rt=corrida(a,arc,q)
   x=(ease(mix(wp,rp,r))-back)*stride-(.052+.027*r)*sin(2*pi*a)
   y=y1+(y0-y1)*ease(a)-mix(wh,rh,r)
   y=math.min(y,math.sqrt(math.max(.12,.992-x*x)))
   toe=mix(wt,rt,r)
   open=arc^2
  end
  local th,kn=solve(x*L,y*L,l1,l2)
  th*=active
  kn=kn*active+4*(1-active)
  local vertical=l1*cos(math.rad(th))+l2*cos(math.rad(th-kn))
  height=if i==1 then vertical else math.max(height,vertical)
  local width=q[10]+(1.3+1.7*r)*open*active
  pose[side.."UpperLeg"]={th,-yaw+sign*open*3*active,sign*width-roll}
  pose[side.."LowerLeg"]={-kn,0,0}
  pose[side.."Foot"]={kn-th+toe*active,sign*2,-sign*width}
 end
 local lean=(1.2+2.9*active+7*r)*g
 local breath=sin(1.65*st.t)
 local turn=active*cos(p-.29)
 local sway=.56*active*sin(p-.35)
 pose.Hips={0,yaw,roll}
 pose.Spine={-.54*lean+.6*breath,-4*turn,1.4*sway}
 pose.Chest={1-.46*lean+.58*breath,-3.4-(5+3*r)*turn,-.65*sway}
 pose.Neck={.5*lean,2+3*turn,-roll*.42}
 pose.Head={.34*lean-.45*breath,1.4+1.25*turn,-roll*.28}
 local reach=active*cos(p-.49)
 -- A mão esquerda conduz o balanço. A direita estabiliza a katana.
 pose.RightUpperArm={9-7*turn+r*(7-4*turn),-6+2*sway+3*r,8+2*active-4*r}
 pose.RightLowerArm={23+11*r-3*reach+1.1*breath,0,0}
 pose.LeftUpperArm={2+(19+9*r)*turn-13*r,3+5*reach-6*r,-6-3*sway+3*r}
 pose.LeftLowerArm={13+active*(9+7*reach)+r*(37+2*reach),-3*r,0}
 pose.LeftHand={-3-6*sway,0,-2*reach}
 -- O braço livre responde ao apoio oposto. A guarda conserva a leitura
 -- da arma na caminhada, antes de entrar no golpe.
 local load=.42*active*sin(2*p-.54)
 local trail=active*cos(p-.83)
 local function trunk(pitch,twist,bank,nod)
  twist*=.74
  local f=pitch*g
  pose.Spine={-.56*f+.52*breath,-.42*twist,bank}
  pose.Chest={-.44*f+.62*breath,-.58*twist,-.41*bank}
  pose.Neck={.49*f+.45*nod,.57*(twist-yaw),-.4*roll}
  pose.Head={.31*f+.55*nod,.31*(twist-yaw),-.3*roll}
 end
 if id=="TT2" then
  -- Coroa: guarda diagonal, o pulso livre desenha uma curva atrasada.
  trunk(2+2*active+7*r,7+11*trail,2.3*sway,-1)
  pose.RightUpperArm={12-6*trail+4*r,-9,8+2*sway}
  pose.RightLowerArm={29+5*sway+12*r,-5,0}
  pose.LeftUpperArm={-1+17*turn+r*(12*turn-11),6*trail,-10-5*sway+4*r}
  pose.LeftLowerArm={21+7*reach+28*r,3*sway,0}
  pose.LeftHand={-6-9*trail,4,7*sway}
 elseif id=="TT3" then
  -- Brasa: a lâmina permanece baixa e o peso assenta depois do contato.
  trunk(4+5*active+6*r+2.4*load,6+7*turn+2*trail,2.8*shift*active,-2)
  pose.RightUpperArm={14+4*r-5*turn,-8,10+2*load}
  pose.RightLowerArm={23-3*load+6*r,0,0}
  pose.LeftUpperArm={5+15*turn+r*(10*turn-7),-4,-10-2*sway}
  pose.LeftLowerArm={18+5*trail+21*r,2,0}
  pose.LeftHand={-5,0,3*load}
 elseif id=="TT4" then
  -- Garra: braços abertos para liberar as pontas. Na corrida os
  -- cotovelos recuam e as garras alternam a extensão.
  trunk(6+5*active+8*r,12*turn+3*sway,3.1*sway,-3+load)
  for i,side in {"Right","Left"} do
   local d=if i==1 then 1 else -1
   pose[side.."UpperArm"]={-3-10*r-d*(18+14*r)*turn,-d*6,d*(11+3*r)+3*trail}
   pose[side.."LowerArm"]={20+24*r-d*10*trail,0,0}
   pose[side.."Hand"]={-10-4*load,d*4,d*6}
  end
 elseif id=="TT5" then
  -- Lenho: inclinação contrária ao machado e mão livre adiantada.
  trunk(6+4*active+6*r+1.8*load,9+9*trail,-2.5+2.2*sway,-5)
  pose.RightUpperArm={16-4*turn+4*r,-8,9+2*sway}
  pose.RightLowerArm={28+3*load+8*r,0,0}
  pose.LeftUpperArm={8+16*reach+r*(12*turn-14),-4,-9+3*sway}
  pose.LeftLowerArm={22+7*trail+22*r,-3,0}
  pose.LeftHand={-13+5*reach,0,3*sway}
 elseif id=="TT6" then
  -- Abismo: duas guardas defasadas, sem cruzar as lâminas.
  trunk(5+5*active+8*r,2+12*turn,2.8*sway,-3)
  pose.RightUpperArm={10-11*turn+3*r,-9,11+2*trail}
  pose.LeftUpperArm={16+10*reach-3*r,9,-11+2*turn}
  pose.RightLowerArm={24+6*sway+11*r,0,0}
  pose.LeftLowerArm={31-5*sway+5*r,0,0}
 elseif id=="TT7" then
  -- Arauto: peito aberto e lança mais inclinada ao acelerar.
  trunk(1+1.1*active+8*r,3+6*turn,1.4*sway,1)
  pose.RightUpperArm={12-4*turn-6*r,0,9+2*sway}
  pose.RightLowerArm={27+2*trail-6*r,0,0}
  pose.LeftUpperArm={2+17*reach+r*(10*turn-11),4,-8-4*sway}
  pose.LeftLowerArm={15+7*trail+34*r,0,0}
  pose.LeftHand={-7+4*sway,0,-4}
 elseif id=="TT8" then
  -- Juiz: passos cerimoniais, cabeça estável e guarda independente
  -- dos leques inferiores que são controlados em JuizFX.
  trunk(1.5+1.7*active+6*r,3+5*trail,1.1*sway,1)
  pose.RightUpperArm={12-3*turn+3*r,0,8}
  pose.RightLowerArm={26+2*load+4*r,0,0}
  pose.LeftUpperArm={2+11*turn+r*(8*turn-6),2,-8-1.5*sway}
  pose.LeftLowerArm={16+4*reach+19*r,0,0}
  pose.LeftHand=nil
 end
 local angle=alignment[id]
 local pitch=mix(angle[1],angle[2],r)*active*g
 local toeIn=mix(angle[3],angle[4],r)*active*g
 pose.Hips[1]-=pitch
 pose.RightUpperLeg[1]+=pitch
 pose.LeftUpperLeg[1]+=pitch
 pose.RightFoot[2]+=toeIn
 pose.LeftFoot[2]-=toeIn
 pose.Neck[1]+=.42*pitch
 pose.Head[1]+=.31*pitch
 if id=="TT1" then
  pose.LeftLowerArm[1]+=(13+4*trail)*r
  pose.LeftUpperArm[3]-=r*(3+1.5*reach)
  pose.LeftUpperArm[1]-=4*r
 end
 -- Uma onda contínua por passo, sem troca abrupta da perna dominante.
 local base=baseHeight[id]
 local normal=mix(.966,base[1],ease(speed/walk))
 local level=mix(normal,base[2],r)
 local intensity=active*active
 local desired=L*mix(.999,level,intensity)
 st.supportY=mix(st.supportY or desired,desired,1-math.exp(-dt*19))
 local oscillation=-cos(2*p-2*pi*duty)*L*(.0045+.0025*r)*intensity
 local stable=mix(height,st.supportY+oscillation,g)
 -- Compensa a diferença nos joelhos durante o apoio; mantém o pé livre no ar.
 local dy=stable-height
 if math.abs(dy)>.0001 then
  for i,side in {"Right","Left"} do
   local phase=(u+(i-1)*.5)%1
   local w=if phase<duty then 1 else 1-ease(math.min(phase-duty,1-phase)/.15)
   if w>0 then
    local thigh=pose[side.."UpperLeg"]
    local shin=pose[side.."LowerLeg"]
    local foot=pose[side.."Foot"]
    local t=thigh[1]-pitch
    local a,b=math.rad(t),math.rad(t+shin[1])
    local x=l1*sin(a)+l2*sin(b)
    local y=l1*cos(a)+l2*cos(b)
    local rise=math.max(0,math.sqrt(math.max(0,(L*.987)^2-x*x))-y)
    local nt,nk=solve(x,y+math.min(dy*w,rise),l1,l2)
    foot[1]+=t+shin[1]-nt+nk
    thigh[1]=nt+pitch
    shin[1]=-nk
   end
  end
 end
 return stable
end
-- Virada e contrapeso do tronco com atraso nas extremidades.
function M.balance(st,pose,actK)
 local k=(st.moveK or 0)*(1-actK)*(1-(st.flyK or 0))*(st.groundK or 1)
 if k<.01 then return end
 local p=(st.phase01 or 0)*2*pi
 local r=st.runK or 0
 local id=st.skin
 local sweep=if id=="TT7" then 6 elseif id=="TT8" then 3 elseif id=="TT6" then 8 else 10
 for _,side in {"Left","Right"} do
  local d=if side=="Right" then 1 else -1
  for j,prefix in {"Wing","WingB"} do
   for n=1,3 do
    local v=pose[side..prefix..n]
    if v then
     local lag=p-.49*n-j*.65
     v[2]-=d*k*(sweep*r+1.6*cos(lag))/n
     v[3]=v[3]*(1-k*(.39+.17*r))+k*(2.4*sin(lag)+d*(if j==1 then 3 else -2)*r)/n
    end
   end
  end
 end
 for n=1,5 do
  local v=pose["Tail"..n]
  if v then
   v[2]+=k*(if id=="TT5" then 5 else 3)*sin(p-.62*n)
   v[1]-=k*r*(if n==1 then 4 else 1)
  end
 end
end
return M