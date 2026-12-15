-- Preços em Essência Sakura. IDs estáveis independentes dos nomes de exibição.
local spells=require(script.Parent:WaitForChild("EvoAbilities"))
local C={byId={},pages={},auras={},forms={"Florescer","Coroa de Pétalas","Brasa Viva","Garra de Ignivar","Lenho Profano","Olho do Abismo","Arauto da Aurora","Juiz Celestial"}}
local prices={
 SakuraBladeCharge={160,"Atire uma flor de energia que explode ao tocar o alvo.",1},
 SakuraPetalEvolution={390,"Abra uma onda com a lâmina e faça o chão florescer no impacto.",2},
 SakuraSwords={520,"Invoque seis espadas que plantam flores onde caem.",3},
 VolcanicLeap={720,"Salte sobre o alvo e incendeie a lâmina para queimar a cada golpe.",4},
 LavaOrb={850,"Arremesse um núcleo de lava que deixa poças em chamas.",5},
 MeteorShower={1200,"Faça chover magma em espiral e incendeie o terreno.",6},
 MagmaColossalSword={1450,"Derrube uma espada de magma sobre o alvo numa explosão de fogo.",7},
 ShadowTailSpikes={1750,"Dispare cinco espinhos da cauda e rompa o solo no impacto.",8},
 DemonWeaponEmpower={2050,"Alimente o machado com sombras para ampliar e acelerar os golpes.",9},
 DimensionalAbyss={2450,"Abra uma fenda e esmague o alvo com uma mão colossal.",10},
 PhantomHundredCuts={2800,"Atravesse o espaço em uma sequência de cortes fantasma.",11},
 CelestialSpear={3400,"Salte e lance sua própria arma em uma explosão de luz.",12},
 DivineRelease={3900,"Concentre a aurora na lâmina e libere um arco luminoso.",13},
 WhiteHoleMoon={6500,"Abra um buraco branco e desencadeie o julgamento final.",14},
 ColossalCelestialSword={5100,"Conduza uma espada celeste que se rompe em uma segunda explosão.",15},
 CelestialMirrors={5600,"Cerque o alvo com doze portais que disparam espadas de luz.",16},
}
local styles={
 {"Pomar de Seda",120,"Pétalas de cerejeira flutuam junto aos primeiros brotos."},
 {"Grinalda da Lua Rosa",310,"Uma coroa floral entrelaça fitas de luz e pétalas."},
 {"Sangue da Montanha",620,"Gotas de lava escorrem por veios de brasa viva."},
 {"Asas da Caldeira",950,"Chamas de Ignivar percorrem as garras e as asas."},
 {"Raízes do Exílio",1400,"Sombras violetas despertam no lenho amaldiçoado."},
 {"Vigília do Abismo",2100,"Um olhar rubro espreita entre as asas escuras."},
 {"Véu da Primeira Luz",2900,"Plumas de aurora cintilam entre fios de ouro."},
 {"Coroa dos Seis Céus",4400,"Estrelas de ouro e azul coroam as seis asas do juiz."},
}
for i,a in styles do
 local entry={id="AuraTT"..i,name=a[1],price=a[2],desc=a[3],evo=i,art=i+16,slot=0}
 C.byId[entry.id]=entry
 C.auras[i]=entry
 C.pages[i]={}
end
for _,ab in spells.LIST do
 local row=prices[ab.id]
 local entry={id=ab.id,name=ab.name,price=row[1],desc=row[2],evo=ab.evo,art=row[3],slot=ab.slot,cd=ab.cd,energy=ab.energy}
 C.byId[entry.id]=entry
 C.pages[ab.evo][ab.slot]=entry
end
return C