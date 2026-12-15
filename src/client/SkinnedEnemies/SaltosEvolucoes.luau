-- Salto independente da fase da passada. Cada linha define a silhueta no ápice.
-- coxa, joelho (direita/esquerda), inclinação, giro, inclinação lateral,
-- ombro, cotovelo e abertura de cada braço, alinhamento dos pés, peso no pouso
local profiles={
 TT1={64,81,5,63,9,-6,3,12,34,12,27,60,20,17,.86},
 TT2={10,64,69,84,7,12,-5,22,41,15,-16,32,44,19,.82},
 TT3={48,77,28,70,15,6,-3,15,34,15,32,49,20,0,1.06},
 TT4={62,93,49,87,19,-10,4,-18,51,30,28,38,39,1,1},
 TT5={18,66,57,82,13,13,-6,20,40,14,7,39,45,12,1.08},
 TT6={71,91,11,77,14,-13,5,4,35,26,18,46,21,12,.95},
 TT7={6,49,44,67,5,7,-3,8,25,12,14,22,43,14,.78},
 TT8={37,58,9,42,3,4,1,15,32,12,-4,21,34,0,.74}
}
local function smooth(x)
 x=math.clamp(x,0,1)
 return x*x*(3-2*x)
end
local function mix(a,b,t) return a+(b-a)*t end
local M={}
function M.weight(id) return profiles[id][15] end
function M.apply(st,pose,vy,air)
 local q=profiles[st.skin]
 local rise=smooth((st.airT or 0)/.19)
 local fall=smooth((-vy-3)/46)
 local tuck=rise*(1-fall)
 local drive=(st.moveK or 0)*(.5+.5*(st.runK or 0))
 local lean=q[5]*(.62+.38*tuck)+3*drive-3*fall
 local twist=q[6]*(.45+.55*tuck)
 local bank=q[7]*tuck
 local function set(n,x,y,z)
  local v=pose[n]
  if v then
   v[1]=mix(v[1],x,air)
   v[2]=mix(v[2],y,air)
   v[3]=mix(v[3],z,air)
  else pose[n]={x*air,y*air,z*air} end
 end
 set("Hips",-.35*lean,-twist*.36,bank)
 set("Spine",-.36*lean,.52*twist,-.3*bank)
 set("Chest",-.29*lean,.84*twist,-.32*bank)
 set("Neck",.42*lean-4*fall,-.49*twist,-.21*bank)
 set("Head",.34*lean-2*fall,-.35*twist,-.12*bank)
 for i,s in {"Right","Left"} do
  local d=if i==1 then 1 else -1
  local j=2*i-1
  local lead=q[j]>q[4-j]
  local thigh=mix(if lead then 26+8*drive else -5,q[j],rise)
  local knee=mix(if lead then 38 else 23,q[j+1],rise)
  thigh=mix(thigh,if lead then 16 else 6,fall)
  knee=mix(knee,if lead then 22 else 24,fall)
  set(s.."UpperLeg",thigh+.35*lean,.36*twist,d*(3+4*tuck)-bank)
  set(s.."LowerLeg",-knee,0,0)
  set(s.."Foot",(knee-thigh)*.5-16*(1-fall),d*(2+q[14]),-3*d)
  local a=8+(i-1)*3
  local free=(i==2 and st.skin~="TT6") or st.skin=="TT4"
  local swing=if free then (if lead then -17 else 16)*drive else 0
  set(s.."UpperArm",q[a]+swing*(1-rise)-(if free then 15 else 4)*fall,-d*6,d*(q[a+2]+(if free then 10 else 2)*fall))
  set(s.."LowerArm",q[a+1]*(1-(if free then .44 else .12)*fall),0,0)
  set(s.."Hand",if free then -6*tuck else 0,0,0)
 end
end
return M