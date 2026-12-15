# Fontes, verificação e evolução

Acesso em **2026-12-14**, salvo indicação. As páginas da Creator Hub foram lidas em formato `.md`.

## Roblox (oficiais)

| Código | Assunto | Link |
| --- | --- | --- |
| S01 | Guia de ParticleEmitter: taxa, vida, flipbook, formas | https://create.roblox.com/docs/effects/particle-emitters |
| S02 | Referência de ParticleEmitter | https://create.roblox.com/docs/reference/engine/classes/ParticleEmitter |
| S03 | Melhorar desempenho: desenho, transparência, scripts, rede | https://create.roblox.com/docs/performance-optimization/improve |
| S04 | Projetar para desempenho: qualidade, aparelhos fracos | https://create.roblox.com/docs/performance-optimization/design |
| S05 | Highlight | https://create.roblox.com/docs/reference/engine/classes/Highlight |
| S06 | Pós-processamento e ColorGradingEffect | https://create.roblox.com/docs/environment/post-processing-effects · https://create.roblox.com/docs/reference/engine/classes/ColorGradingEffect |
| S07 | SurfaceAppearance: transparência e emissivo | https://create.roblox.com/docs/reference/engine/classes/SurfaceAppearance |
| S08 | RunService: PreRender substitui RenderStepped | https://create.roblox.com/docs/reference/engine/classes/RunService |
| S09 | EditableMesh: memória, permissões | https://create.roblox.com/docs/reference/engine/classes/EditableMesh |
| S10 | Explosion | https://create.roblox.com/docs/reference/engine/classes/Explosion |
| S11 | Eventos de animação | https://create.roblox.com/docs/animation/events |
| S12 | Debris: 1.000 itens | https://create.roblox.com/docs/reference/engine/classes/Debris |
| S13 | Eventos remotos e UnreliableRemoteEvent | https://create.roblox.com/docs/scripting/events/remote · https://create.roblox.com/docs/reference/engine/classes/UnreliableRemoteEvent |
| S14 | Beam | https://create.roblox.com/docs/effects/beams · https://create.roblox.com/docs/reference/engine/classes/Beam |
| S15 | Trail | https://create.roblox.com/docs/effects/trails · https://create.roblox.com/docs/reference/engine/classes/Trail |
| S16 | Identificar problemas de desempenho | https://create.roblox.com/docs/performance-optimization/identify |
| S17 | Streaming | https://create.roblox.com/docs/workspace/streaming |
| S18 | SurfaceGui | https://create.roblox.com/docs/reference/engine/classes/SurfaceGui |
| S19 | Anúncio de grades personalizadas de flipbook (2025-10-13) | https://devforum.roblox.com/t/client-beta-optimize-your-particle-animations-with-custom-flipbook-layouts/4005128 |
| S20 | Materiais: Glass sem refração em celular | https://create.roblox.com/docs/parts/materials |

## Arte e jogos

| Código | Fonte | Confiança |
| --- | --- | --- |
| R01 | VFX Apprentice, resumo do guia de League of Legends (texto integral lido; guia original não): https://www.vfxapprentice.com/blog/10-league-of-legends-vfx-design-tips | B |
| R02 | VFX Apprentice, análise de Genshin Impact (terceiros, não é da HoYoverse): https://www.vfxapprentice.com/blog/genshin-impact-stylized-vfx-breakdown | B |
| R03 | Coletânea de artigos de VFX, para pesquisa futura (não analisada): https://zenn.dev/kurie/articles/1ac2f1abdd1988 | — |
| R04 | Entrevista com o líder de VFX de batalha de FFXIV (trecho inicial lido): https://na.finalfantasyxiv.com/blog/003308.html | A |
| R05 | GamesRadar, crítica aos efeitos de FFXVI (só título e resumo de busca lidos): https://gamesradar.com/final-fantasy-16-needs-to-calm-the-hell-down-down-with-its-visual-effects | C |
| R06 | Game Informer, diretor de arte de FFXVI (parcialmente lido): https://gameinformer.com/exclusive-feature/2023/06/06/creating-the-look-of-final-fantasy-16 | A |

## Agentes

| Código | Fonte |
| --- | --- |
| A01 | Skills no Claude Code: https://code.claude.com/docs/en/skills |
| A02 | Skills no Codex: https://developers.openai.com/codex/skills |
| A03 | Especificação Agent Skills: https://agentskills.io/specification |
| A04 | AGENTS.md no Codex: https://developers.openai.com/codex/guides/agents-md |

## Verificado na engine

Em 2026-12-14, no cliente do Studio, versão 0.750.0.7502041, com instâncias soltas e nunca colocadas no mundo:

- 114 propriedades de 15 classes responderam: nenhuma ausente.
- `PointLight.Range = 500` voltou 120.
- `ParticleEmitter.Rate = 5000` foi aceito; `Lifetime = 50` aparece como 50, embora o guia diga que o efeito é limitado a 20.
- `Instance.new("SurfaceGui").MaxDistance` voltou 0; a documentação cita padrão 1000.

## Questões abertas

1. O teto de 100/s no celular afeta `Emit()`? Testar em aparelho.
2. Quanto custam os laços por quadro atuais com quatro conjuradores? Medir.
3. Orçamento real de malha editável em celular fraco.
4. `Glass` com partículas e objetos transparentes atrás, em qualidade mínima.
5. Vídeos de Wukong, Star Rail e DMC5 ainda não foram analisados quadro a quadro.

Ao responder uma questão, mova o resultado para o arquivo certo, com data e aparelho.

## Obsoletos ou a evitar

| Item | Situação | Use |
| --- | --- | --- |
| `ParticleEmitter.VelocitySpread` | Obsoleto | `SpreadAngle` |
| `Debris.MaxItems` | Obsoleto e travado em 1.000 | Limpeza própria |
| `RunService.RenderStepped` | Substituído | `PreRender` em código novo isolado; siga o padrão local dentro de módulo existente |
| `SavedQualityLevel` para trocar efeito | Desaconselhado | Distância, carga, tempo de quadro |
| `Sound`/`SoundGroup` | As boas práticas do Studio indicam a Audio API | Só migrar em missão própria |

## Como evoluir a base

1. Rode `check-apis.mjs` e leia as novidades da Creator Hub e do DevForum.
2. Compare a técnica nova com a atual em exemplo isolado.
3. Classifique: oficial, observado, análise externa, hipótese.
4. Atualize **um** lugar e aponte dos outros. Não duplique.
5. Registre versão, motivo, fonte e data no `CHANGELOG.md`.
6. Rode `validate-skill.mjs`.

Versões: correção = 1.0.x; técnica nova = 1.x.0; mudança de processo = x.0.0. Nunca apague descoberta antiga sem registrar o motivo.
