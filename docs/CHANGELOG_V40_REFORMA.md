# V40 — Reforma Sakura (rodada 1)

Checkpoint anterior: `backups/pre-v40/` (place `build-v39d-pre-v40.rbxlx` + `src-pre-v40.zip`).

## Corrigido
- **Andar de lado/torto**: causa real era o Shift servir para Correr e também ser o atalho padrão do Shift-Lock do Roblox (o corpo travava na direção da câmera). `EnableMouseLockOption=false` + `DevEnableMouseLock=false`. Inclinação em curva reduzida (máx. ~6°) e torção do tronco na caminhada reduzida.
- Câmera: o foco não trava mais a câmera; assistência suave de enquadramento (jogador + alvo/chefe) só atua quando o jogador não está girando a câmera. Zoom 8–40 studs.
- Mira automática não vira o personagem para alvos atrás da câmera.
- Dash: recarga 0,5 s (piso 0,38 s com melhorias).

## Novo
- **Ressonância Tung** (tecla R / botão ONDAS): 3 ondas de energia âmbar, recarga 8 s, dano validado no servidor, para todos os jogadores.
- **Finalização acrobática**: 3 golpes que acertam dentro de 1,35 s disparam mortal + impacto em área.
- **N.2 Ciclone de Galhos**: antecipação com marcador no chão → giro ~4 s → tontura (janela de punição). Só um Broto gira por clareira.
- **N.3 Esfera de Pétalas**: projétil → explosão → zona de 2,5 m (≈9 studs) com limite e timer visíveis, dano contínuo, sem hitbox residual. Esquiva lateral reativa.
- **N.4 Caudas**: ações independentes por lado (chicote/agarrão), preparação interrompível (dano reduzido a 45% + atordoamento), agarra e arremessa; dano extra só se o servidor confirmar impacto em tronco/obstáculo real.
- **N.5**: agarrão com aviso (dash escapa), acompanhamento aéreo limitado, **Fase de Fúria** em 25% (uma vez por vida): transformação, asas carmesim, aura e olhos.
- **Evento global Aurora Sakura** (`server/AuroraEvent.server.luau`): avisos 10/5/1 min e 10 s, transição suave para a noite, aurora intensificada tingindo o cenário, auras por hierarquia, inimigos +60% vida/+25% dano/mais agressivos, Essência x2, restauração exata do estado. Teste rápido no Studio: atributo `ForceStartIn` no script.
- **Pássaros mejiro-sakura** modelados no Blender (`assets/blender/AmbientBird_v40.blend`), asas articuladas, pousam/voam/fogem. Removidos coelhos, pássaros e borboletas feitos de blocos.
- **Corredores de pétalas densos** nas trilhas (tapete procedural com o algoritmo validado no Blender, 2 variantes, culling por distância para mobile).

## Pendente (próximas rodadas)
Remodelagem completa de personagens/NPC/árvores no Blender com upload (requer Open Cloud), piscadas/expressões faciais, expansão do mapa e nova arena, áudio de batalha com guitarra licenciado, publicação (place local sem PlaceId; usar o workflow protegido).

## Rodada 2

- **Personagens remodelados no Blender:** player Tung Tung, N2, N3, mini-boss N4 (duas caudas), boss N5 (asas) e NPC encapuzado.
  - Rig de 6 partes mantido.
  - Peles carregadas por `CharacterSkinsV40` (um módulo `SkinsV40_<Rig>` por personagem).
  - Pálpebras e sobrancelhas animadas: piscadas aleatórias, inclusive duplas.
  - Expressões: neutra, raiva, fúria, surpresa, tonto, derrotado e alegria.
- **Sakuras autorais V40:**
  - Duas variantes de floresta mais a Sakura Colossal do lobby.
  - Tronco e copa separados, com aglomerados facetados, flores de 5 pétalas e cachos pendentes.
  - Sem nuvens lisas genéricas.
  - Fonte: `assets/blender/SakuraTrees_v40.blend`.
- **Lobby:**
  - A Sakura Colossal tem 165 studs e raízes gigantes.
  - Deck circular de madeira laqueada abraça o tronco, com guarda-corpo, lanternas de papel e torii.
  - Uma escada desce até a praça.
  - Colisão do tronco ajustada ao novo modelo.
- **Arenas dos chefes:**
  - Piso de mármore reflexivo e borda de pedra.
  - Lanternas de pedra 3D com luz quente.
  - Postes laqueados com cordões de lanternas de papel.
  - Sakuras emolduram a arena, com a entrada livre.
  - Chuva de pétalas e névoa rasteira.
- **Música:** trilhas de batalha originais com guitarra (`assets/audio`).
  - Combate e mini-boss: `battle_guitar`.
  - Boss final: `boss_guitar`.
- **Orçamento de EditableMesh:** as árvores foram reduzidas a ícosaedros facetados.
  - Se o orçamento acabar em aparelhos fracos, o renderizador cai automaticamente para as malhas antigas.

## Rodada 3 — Combate (V41)

- **Personagens:** as peles 3D feitas no Blender foram removidas e os personagens voltaram aos modelos originais do jogo.
- **Rig completo:**
  - Pelve, cintura (o tronco torce sem girar as pernas), pescoço, ombros, pulsos (mãos ocultas) e quadris.
- **Armas presas na mão pelo cabo:**
  - Cada arma tem um ponto de empunhadura e um eixo da lâmina no catálogo (`StudioAssets` → `grip`).
  - Pontos BladeBase/BladeTip alimentam o rastro.
- **Animações por keyframes (`shared/CombatClips.luau`):**
  - Interpolação Catmull-Rom, com antecipação, impacto e follow-through.
  - Jogador:
    - combo de 5 golpes: horizontal, diagonal ascendente, vertical com salto, giro duplo e salto-esmagamento;
    - golpe aéreo (mergulho), corte em investida (após o dash) e Florada.
  - Inimigos: N.2 (corte e estocada), N.3 (golpe acima da cabeça), N.4 (X e giro duplo) e N.5 (varredura e golpe descendente).
- **Marcadores de animação:** disparam os VFX e sons no quadro exato do golpe.
  - O dano no servidor também espera o quadro de impacto (`ComboImpactDelay`).
- **VFX novos com texturas próprias** (`assets/vfx`, geradas por script):
  - meia-lua de corte com núcleo HDR;
  - flash e estrela de impacto, linhas radiais, faíscas, estilhaços;
  - anel de choque, rachadura incandescente;
  - linhas de velocidade e flash de tela;
  - números de dano com pop.
- **Peso dos golpes:** hit-stop e tremor de câmera.
- **Ritmo do combo:** buffer de entrada com cancelamento após o impacto, e magnetismo de alvo no avanço.
- **Auras por hierarquia** (chama + partículas + luz), com contorno elemental no jogador em combate e nos chefes.
  - Aviso de ataque na arma dos inimigos.
