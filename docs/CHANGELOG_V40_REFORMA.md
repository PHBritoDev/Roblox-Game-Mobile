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
