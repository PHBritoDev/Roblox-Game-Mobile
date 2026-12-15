# Mapa do projeto (fatos observados no código, 2026-12-14, commit ee7282f)

Linhas mudam. Localize pelo nome do símbolo, não pelo número.

## Estrutura

| Pasta | Vira no jogo | Papel |
| --- | --- | --- |
| `src/shared` | ReplicatedStorage | Configuração, kit de efeitos, clipes, malhas |
| `src/server` | ServerScriptService | Autoridade: combate, IA, mundo, progressão |
| `src/client` | StarterPlayerScripts | Entrada, animação, câmera, HUD, todos os efeitos |
| `assets/vfx`, `assets/blender` | não vai para o jogo | Fontes das texturas e modelos |
| `tools` | não vai para o jogo | QA e geradores de assets |

Montagem por Rojo (`default.project.json`). Streaming ligado: raio alvo 1024, mínimo 256, saída oportunista.

## Caminho de uma habilidade

```text
tecla / botão
  -> CombatAction:FireServer("Ability", slot, dica de mira)
  -> EvoAbilityServer: valida evolução, recarga, vida, alvo
  -> RUN.<Id>(ctx)                      linha do tempo no servidor
       ctx:act(clipe)                   animação para todos (atributos Act, ActS, ActT)
       ctx:fx("etapa", dados)           evento visual para todos os clientes
       ctx:move(plano)                  deslocamento planejado do próprio jogador
       ctx:hit / ctx:hitRadius          dano: um acerto por chave e por inimigo
       ctx:at(t)                        espera até t; false = cancelada
  -> CombatVFXEvent ("EvoAb", "Id:etapa", dados)
  -> EvoAbilitiesFX/init.client.luau    roteador
  -> FX["Id:etapa"](dados, token)
```

`dados` sempre traz `token`, `caster`, `char`, `ab`, `st0` e, quando existe, `target`. Impactos que ocorrem depois do fim da trava usam `ctx:spawnLinger` e disparam o evento com o mesmo `token`.

## Onde fica cada coisa

| Arquivo | Conteúdo |
| --- | --- |
| `src/shared/EvoAbilities.luau` | Números das 16 habilidades. Única fonte de balanceamento |
| `src/server/EvoAbilityServer.luau` | `RUN.<Id>`: tempo, dano, controle do alvo |
| `src/shared/EnemyMoves.luau` | Clipes `Mv.AB_*` em keyframes (duração, janelas de acerto, pegada da arma) |
| `src/shared/VFXKit.luau` | Biblioteca comum: `TEX`, `impact`, `shockRing`, `groundCrack`, `crescent`, `emit`, `shake`, `hitStop`, `screenFlash`, `plane`, `billboard` |
| `src/client/EvoAbilitiesFX/init.client.luau` | Roteador, utilidades, limpeza, entrada/HUD e as 3 habilidades Sakura |
| `.../FXVolcano.luau` | Salto Vulcânico, Esfera de Lava, Chuva de Magma, Espada de Magma |
| `.../FXInferno.luau` | Espinhos Negros, Amplificação Sombria, Corte Dimensional |
| `.../FXAbyss.luau` | Fenda do Abismo |
| `.../FXSky.luau` | Lança Celestial, Explosão da Aurora, Espada Celestial, Portais Cósmicos |
| `.../FXUltimate.luau` | O Buraco Branco (cinemática) |
| `src/client/SkinnedEnemies.client.luau` | Personagens com ossos, auras, rastro e arco dos golpes básicos |
| `src/client/CombatVFXV41.client.luau` | Acerto, dano, choque de lâminas, finalizadores |
| `src/client/CombatVFXAndBossAttachments.client.luau` | Ataques de chefes, marcadores de área, auras de evento |
| `src/client/TungWavesFX.client.luau` | Ondas [R] do Tung Tung clássico |
| `src/shared/InkDash.luau` | Dash de tinta |
| `src/client/RegionAtmosphere.client.luau` | Dono da luz por região (grava em Lighting continuamente) |

## Ciclo de vida no cliente

| Utilidade | Uso |
| --- | --- |
| `castOf(token)` | Registro da conjuração: `objs`, `conns`, `data`, `t0` |
| `own(token, inst)` | Destrói o objeto na limpeza |
| `ownConn(token, conn)` | Desconecta na limpeza |
| `every(token, dur, fn, onDone)` | Laço por quadro; `fn(a, dt, t)` com `a` de 0 a 1 |
| `emitter(parent, props)` | Emissor com `Rate=0`, `LightEmission=1` por padrão |
| `cleanup(token, fade)` | Encerra tudo |
| `c.keep = true` | O efeito continua após o fim da trava. Nesse caso **agende sua própria limpeza** |
| `c.onEnd` | Restaurar câmera, luz ou atributo |

Rede de segurança: uma varredura a cada 5 s remove conjurações com mais de 20 s (60 s com `keep`).

Módulos de mundo recebem essas utilidades em uma tabela `env`, porque um script tem limite de 200 mil caracteres no fluxo atual do projeto. `init.client.luau` já está grande: habilidade nova vai em módulo próprio.

## Armadilhas conhecidas

- `every()` **não** passa pelo orçamento do VFXKit e **não** respeita `VFXTimeScale`. Só `VFXKit.animate` respeita a câmera lenta de QA.
- `every()` já protege erros com `pcall` por quadro e se desliga no primeiro erro; leia o aviso `[EvoAbilitiesFX]` no console.
- `task.delay` depois da limpeza ainda executa. Se ele chamar `own`/`castOf`, recria o registro da conjuração. Verifique se a conjuração ainda vive.
- Um `TweenService` ou laço que altera Lighting disputa com `RegionAtmosphere`. Para mudar o mundo, use um `ColorCorrectionEffect` próprio e temporário.
- Alvo muito distante pode sumir do cliente por streaming.
- A arma real pode ter nome, escala e attachments próprios: use `bladeEnds(char)`.
- Alvos voam: o servidor usa `strikeAt`/`isHigh` para escolher o ponto real. No cliente, compare a altura do impacto com a do chão e tenha uma versão aérea sem cratera.
