# Avaliação — Esfera de Lava (`LavaOrb`)

2026-12-14 · commit `ee7282f` · evidência: **somente código**. Nada foi alterado e a habilidade não foi vista em jogo. Serve de modelo do modo "avaliar sem mudar".

## Leitura

Servidor: forma por 1,5 s, arremessa a 85 studs/s (voo de 0,15 a 0,9 s), explode com raio 13, deixa três poças por 4,5 s. Trava total: 2,0 s.

Cliente: correntes sobem de três buracos até a mão; esfera de núcleo quente com 26 placas de basalto (12 na versão leve); curva com rastro; crosta estoura, cratera, respingos, poças irregulares que esfriam.

## Eliminatórios

| Item | Resultado |
| --- | --- |
| Sobra objeto ou conexão | Não pelo código: limpeza em `life + 1`; queimadura se remove sozinha |
| Cliente decide dano | Não |
| Esconde perigo ou alvo | NV |
| Recolorida | Não pelo conceito; contato reaproveita componentes das outras de magma |
| Erro no console | NV |
| Fora do tempo do dano | Não no servidor: dano e evento de impacto saem na mesma sequência |
| Fora do pedido | Não se aplica |

## Arte

| Critério | Nota | Evidência |
| --- | --- | --- |
| Todos os nove critérios | NV | Exigem captura |

Observação de conceito, sem nota: a crosta que "respira" e a poça que esfria são assinatura clara de matéria. O contato usa `impact`, `shockRing`, clarão, tremor e pausa, a fórmula comum.

## Técnica

| Critério | Nota | Evidência |
| --- | --- | --- |
| Sincronização | 2 | `travel` do servidor guia o voo |
| Limpeza e cancelamento | 1 | Ver achado 1 |
| Alvo no ar | 2 | Sem cratera quando está mais de 8 studs acima do chão |
| Detalhe por distância e carga | 1 | Usa `SavedQualityLevel` |
| Orçamento | 1 | Ver achados 2 e 3 |
| Medição | NV | Nenhuma |

## Achados

1. **[F, pelo código] Esfera pode sumir no meio do voo.** O arremesso sai em 1,5 s e a trava acaba em 2,0 s. Nesse momento o evento `end` limpa tudo, pois `c.keep` só vira verdadeiro na explosão. Com voo maior que 0,5 s, ou seja, alvo a mais de cerca de 42 studs (alcance: 70), a esfera é removida antes de chegar e a crosta não se estilhaça. **Confirmar em jogo com alvo distante.** Correção provável: marcar `c.keep` em `throw`, com limpeza própria caso a explosão não chegue.
2. **[F] Muitos laços no pico.** Na versão completa: 14 respingos + 10 detritos + cratera + 3 poças, cada um com sua conexão: 28, além de bolhas e manchas. Meta interna: 6.
3. **[F] Raycast por quadro.** Cada respingo e cada detrito em voo consulta o chão todo quadro: até 24 consultas por quadro no começo.
4. **[F] Cerca de 120 peças no pico.** Placas da cratera (60 com brilho), crosta da esfera (26), respingos (14), detritos (10), poças (9) e suporte. Meta interna: 90.
5. **[F]** `heat.Rate` da poça é escrito todo quadro, mesmo quando pouco muda.
6. **[R]** Três maiores ganhos: corrigir o achado 1; prever o ponto de queda com um raycast por respingo e atualizar todos num laço; trocar o anel comum por uma frente de placas aquecidas.

## Conclusão

Aprovação não concluída: faltam captura, console e medição. O achado 1 deve ser testado primeiro.
