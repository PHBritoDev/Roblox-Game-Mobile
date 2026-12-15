# Relatório de entrega — VFX MASTER 1.0.0 (2026-12-14)

## 1. O que foi analisado
Arquitetura cliente/servidor, 79 arquivos Luau por varredura automática, as 16 habilidades (78 etapas visuais) e o kit comum. Leitura direta do roteador, VFXKit, CombatVFXV41 e de partes extensas do servidor e dos módulos de habilidade; nem todos os arquivos grandes foram lidos linha a linha. Detalhe em `references/audit.md`.

## 2. Técnicas pesquisadas
Partículas, flipbook, Beam, Trail, Highlight, luz, pós-processamento, materiais, malha editável, animação, rede, streaming e desempenho, em fontes oficiais. Princípios de League of Legends, Genshin e Final Fantasy em fontes externas. **Não encontrei fonte técnica oficial** sobre efeitos de combate de Black Myth: Wukong, Star Rail e Devil May Cry 5; a base diz isso.

## 3. Limitações encontradas
- 100 partículas/s por emissor no celular.
- Sem refração de `Glass` em celular e sem shader de tela personalizado.
- Orçamento rígido de malha editável no cliente.
- O jogo escolhe qualidade por uma propriedade que a Roblox desaconselha para isso.
- Contato muito parecido entre habilidades: 10 de 16 usam pelo menos 5 dos 6 componentes genéricos.
- Pela leitura do código, a Esfera de Lava pode sumir no ar com alvo a mais de ~42 studs.

## 4. Oportunidades, por ordem
1. Confirmar e corrigir o voo da Esfera de Lava.
2. Dar contato próprio às quatro habilidades de Vulcão.
3. Criar flipbooks autorais de impacto por elemento.
4. Detalhe por distância e carga, no lugar da leitura de qualidade.
5. Laço único e raycasts previstos para detritos.

## 5. Estrutura
`SKILL.md` (regras e processo) · `references/` (8 guias) · `templates/` (ficha e avaliação) · `examples/` (4 códigos isolados, 2 documentos) · `scripts/` (auditoria, APIs, validação) · `README.md` · `CHANGELOG.md`. Codex: carregador em `.agents/skills/vfx-master/`.

## 6 e 7. Uso no Claude Code e no Codex
Passos em `README.md`. Claude: `/vfx-master`. Codex: `$vfx-master`.

## 8. Como testar
Rode os três comandos de `README.md` e faça as perguntas de `examples/uso.md`. Depois peça uma avaliação sem alteração e compare com `examples/avaliacao-lavaorb.md`.

## O que foi verificado
| Verificação | Resultado |
| --- | --- |
| Estrutura, caminhos e fontes citadas (`validate-skill.mjs`) | Válida |
| 77 membros de API na documentação (`check-apis.mjs`) | Nenhum ausente ou obsoleto |
| 114 propriedades na engine 0.750 | Todas existem |
| Claude Code 2.1.346, sessão nova | `vfx-master` aparece na lista de Skills |
| Codex CLI 0.177.4 | `vfx-master` aparece na lista enviada ao modelo |
| Exemplos: agendador, reserva, handler e medição | Executados no cliente do Studio, sem erro; nada inserido no mapa |
| Avaliação de um poder existente sem alterá-lo | Feita só pelo código: `examples/avaliacao-lavaorb.md` |
| `src/`, `tools/` e `default.project.json` | Conteúdo idêntico ao do início |

**Não verificado:** qualidade das respostas em uma conversa completa no Claude ou no Codex, aparência dos poderes em jogo, desempenho no celular e o achado da Esfera de Lava em jogo. O handler de exemplo rodou com ambiente simulado, sem avaliação visual. A conversa que criou a Skill não a enxerga: abra uma nova.

## Sugestões para o prompt
1. **Um resultado por missão.** Separe pesquisa, Skill e implementação em mensagens diferentes.
2. **Defina o aparelho.** Informe modelo do celular e FPS aceitável; sem isso, metas são estimativas.
3. **Referência com tempo.** Mande link + minuto + o que gostou: "ritmo em 0:12", "cor do impacto".
4. **Diga o que é intocável.** Exemplo: "não mude dano, animação, câmera e duração".
5. **Critério visível.** Troque "nível AAA" por "reconheço a habilidade sem partículas" ou "vejo o chefe o tempo todo".
6. **Uma habilidade por pedido**, com aprovação da ficha antes do código.
7. **Remova repetição.** As seções 4 e 12, 6 e 13, 9 e 18 pediam quase a mesma coisa.

Modelo curto:

```text
Use a vfx-master.
Habilidade:
O que manter:
O que me incomoda:
Referência (link + tempo + o que gostei):
Aparelho de teste:
Quero ver primeiro: ficha / protótipo / versão final
```
