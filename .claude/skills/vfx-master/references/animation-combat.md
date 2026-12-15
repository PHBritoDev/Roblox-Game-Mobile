# Sincronização com animação e combate

## Três relógios

| Relógio | Dono | Use para |
| --- | --- | --- |
| Servidor (`ctx:at`) | `EvoAbilityServer` | Dano, controle do alvo, início de etapa |
| Clipe (`EnemyMoves`, `ClipMarker`) | Animador local | Ponta da arma, pé no chão, abertura da mão |
| Visual (`every`, `VFXKit.animate`) | Efeito | Curvas internas da camada |

Regra: o servidor diz **quando acertou**; a animação diz **onde está a lâmina**; o efeito liga os dois. Atraso fixo em número solto quebra quando velocidade, distância ou rede mudam.

## Como sincronizar neste projeto

1. Leia `dur`, `hits`, `reach`, `arc` do clipe em `EnemyMoves.luau`.
2. Encaixe o `ctx:at(t)` do dano dentro da janela `hits`.
3. Passe no evento o que o cliente precisa para prever: origem, destino, `travel`, duração, semente.
4. Para impacto atrasado (projétil), use evento separado no tempo do servidor. Não o chame junto com o acerto direto.
5. Consulte a arma por `bladeEnds(char)` e a mão por `handPos`/`boneCF` a cada quadro em que o efeito estiver preso ao corpo.
6. O conjurador começa a animação localmente; os outros recebem pela rede. O efeito do conjurador não deve tocar duas vezes.

Para animações comuns do Roblox, `AnimationTrack:GetMarkerReachedSignal("Nome")` recebe o parâmetro do marcador (S11). As nossas evoluções usam clipes próprios e o evento `ClipMarker` (`Slash`, `Thrust`, `GroundSlam`, `Ring`).

## Anatomia de um golpe

| Fase | Duração comum | Corpo | Efeito |
| --- | --- | --- | --- |
| Preparação | 0,15–0,5 s | Recua, carrega peso | Convergência discreta, aviso |
| Aceleração | 0,05–0,12 s | Arma avança | Trail nasce, linha de direção |
| Contato | 1–3 quadros | Congela | Pico de contraste, reação do alvo |
| Continuação | 0,1–0,3 s | Passa do ponto | Arco se desfaz, pedaços seguem a direção |
| Recuperação | 0,2–0,6 s | Volta à guarda | Resíduo leve |

Habilidade grande alonga a preparação e o resíduo, não o pico. Valores são metas internas para testar.

## Pausa de impacto

`VFXKit.hitStop(d)` grava `HitStopUntil`; o animador e o controle do jogador local leem. É local: não para o servidor nem os outros jogadores.

| Golpe | Duração sugerida |
| --- | --- |
| Básico | 0,03–0,05 s |
| Pesado | 0,06–0,09 s |
| Habilidade | 0,08–0,13 s |

Não some pausas em golpe de muitos acertos; deixe no primeiro e no último. A reação do alvo continua vindo do servidor.

## Câmera

- Tremor proporcional à distância e curto. Use o auxiliar `shake(pos, amp)` do módulo: ele já atenua por distância.
- FOV: fecha levemente na antecipação, abre no contato, volta devagar.
- `screenFlash`: só conjurador ou muito perto, com opacidade moderada. Evite clarões repetidos; ofereça versão reduzida para sensibilidade à luz.
- Câmera dirigida: só conjurador, com restauração em fim, morte, cancelamento e reaparecimento. Corte precisa manter direção e foco.

## Som

Três partes: aviso agudo ou médio, golpe grave, cauda do elemento. Som começa no mesmo quadro do contato. Para impactos distantes, atraso curto aumenta a escala. Só use IDs já verificados no projeto.

## Alvo

- **Segue o alvo:** leia `data.target` e trate `nil`, morte e saída por streaming.
- **No ar:** sem cratera, sem marca no chão; matéria cai. Mova o centro para o corpo.
- **Grande:** escale pelo volume do alvo, não com número fixo.
- **Preso ou escondido:** quem controla é o servidor (`ctx:control`, `ctx:hide`). O cliente apenas desenha.

## Verificação

1. Grave em velocidade normal e quadro a quadro.
2. O primeiro quadro do impacto coincide com o número de dano? Tolerância prática: 1 a 2 quadros a 60 FPS, fora a rede.
3. Repita com atraso de rede simulado no Studio.
4. Cancele em cada fase.
5. Teste alvo parado, correndo, voando e morrendo antes do contato.
