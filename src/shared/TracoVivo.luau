-- Uma curva, dois passes. A orla conserva a silhueta contra o céu claro.
local seq,pt=NumberSequence.new,NumberSequenceKeypoint.new
local center=seq({pt(0,.72),pt(.19,.06),pt(.7,.04),pt(1,.88)})
local edge=seq({pt(0,.92),pt(.18,.46),pt(.64,.61),pt(1,1)})
local ink=seq({pt(0,.72),pt(.22,.03),pt(.68,.09),pt(1,.92)})
return function(host,shade,light,shadeOnly)
 local a,b=Instance.new("Attachment",host),Instance.new("Attachment",host)
 local function strip(col,alpha,emit,bright)
  local beam=Instance.new("Beam")
  beam.Attachment0=a beam.Attachment1=b
  beam.Name="Pincel" beam.FaceCamera=true beam.Segments=14
  beam.LightInfluence=0 beam.LightEmission=emit beam.Brightness=bright
  beam.Color=col beam.Transparency=alpha beam.Parent=host
  return beam
 end
 local band=strip(ColorSequence.new(shade),if shadeOnly then ink else edge,.03,1)
 local core=if shadeOnly then nil else strip(ColorSequence.new(light,shade:Lerp(light,.24)),center,.27,1.62)
 return function(o,p,q,r,w,last)
  local u,v=p-o,r-q
  a.Position=o b.Position=r
  if u.Magnitude>.0001 then a.Axis=u.Unit end
  if v.Magnitude>.0001 then b.Axis=v.Unit end
  band.CurveSize0=u.Magnitude band.CurveSize1=v.Magnitude
  local tail=last or .09
  band.Width0=w*(if core then 2.65 else 1) band.Width1=band.Width0*tail
  if core then
   core.CurveSize0=u.Magnitude core.CurveSize1=v.Magnitude
   core.Width0=w core.Width1=w*tail
  end
 end
end