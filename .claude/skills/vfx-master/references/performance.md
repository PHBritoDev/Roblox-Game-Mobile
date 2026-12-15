# Desempenho

## O que custa

1. **Pixels transparentes sobrepostos.** Tamanho na tela × camadas. Uma fumaça enorme pode custar mais que 50 faíscas.
2. **Chamadas de desenho.** Decalques, texturas e partículas agrupam mal (S03).
3. **Mudar propriedades de ParticleEmitter.** A documentação cita impacto dramático (S03). Prefira sequências prontas a alterar `Size`, `Color` ou `Rate` todo quadro.
4. **Luau por quadro.** 60 FPS = 16,67 ms para tudo.
5. **Criar e destruir instâncias.**
6. **Luz e sombra.**
7. **Memória de textura.** Muitas texturas únicas; flipbooks podem ser desligados em aparelho com pouca memória (S01).
8. **Rede.** Efeito deve viajar como evento curto, nunca como peças replicadas (S03).

## Metas internas

São pontos de partida para negociar com medição. **Não são limites do Roblox nem resultados medidos.**

| Por habilidade, no pico | Celular | PC |
| --- | --- | --- |
| Partículas vivas | 120 | 350 |
| Emissores ativos | 6 | 14 |
| Beams + Trails | 8 | 20 |
| Luzes | 1 | 3 |
| Peças/malhas temporárias | 30 | 90 |
| Laços por quadro | 3 | 6 |
| Camadas transparentes grandes sobre o alvo | 3 | 5 |
| Highlight | 1 | 2 |

Estimativa de partículas vivas: `taxa × vida média + soma dos Emit ainda vivos`.

Cenário de referência: 4 conjuradores próximos. Se a soma estourar, efeitos de outros jogadores reduzem detalhe primeiro.

## Nível de detalhe

Não use `SavedQualityLevel` em código novo (S04). Combine sinais:

| Sinal | Ação |
| --- | --- |
| Distância até a câmera | Perto: tudo. Média: sem detalhe e resíduo. Longe: objeto + contato |
| Conjurador local ou não | Câmera, FOV, clarão e cacos só para quem participa |
| Conjurações ativas | Acima de 3, reduzir detalhe de terceiros |
| Média móvel do quadro | Acima de 22 ms por 2 s, baixar um nível; voltar só depois de 5 s abaixo de 18 ms |

O último item usa metas próprias e histerese para não oscilar. Nunca reduza aviso de perigo, silhueta principal ou contato.

Retire nesta ordem: poeira → brasas → segunda fumaça → luz extra → metade dos detritos. Fica: objeto, área de perigo, núcleo do impacto.

## Padrões de implementação

- **Evento, não quadro.** Curvas de partícula, `TweenService` no cliente ou sequência resolvem grande parte.
- **Um agendador.** Em sistema novo, uma conexão atualiza todas as camadas. Exemplo: `examples/agendador.luau`.
- **Reserva.** Para peças, planos e emissores usados várias vezes por minuto. Exemplo: `examples/reserva-emissores.luau`.
- **Raio e altura.** Um raycast por ponto de contato, guardado; não por quadro.
- **`os.clock` e `dt`.** Nunca assuma 60 FPS.
- **`Debris`** tem fila de 1.000 itens (S12) e remove o mais antigo ao exceder. Em efeito crítico, use limpeza própria.
- **Precarregar** texturas decisivas antes da primeira conjuração, sem travar a entrada.
- **Colisão.** Peça de efeito: `CanCollide`, `CanTouch`, `CanQuery`, `CastShadow` falsos; ancorada.
- **Colocação no mundo.** Monte a árvore fora de Workspace e coloque uma vez.

## Rede

- Eventos que definem etapa ou fim: `RemoteEvent` confiável.
- Detalhe que pode se perder (faísca extra, posição contínua): `UnreliableRemoteEvent`, carga até 1.000 bytes; acima disso é descartado (S13). O projeto ainda não usa; mudança de arquitetura exige pedido próprio.
- Envie semente e parâmetros, não lista de pontos.
- Servidor não faz tween de efeito.

## Medir antes e depois

Sem medição, diga "não medido".

1. Mesmo lugar, mesma câmera, mesma habilidade, mesmo número de conjuradores.
2. Aquecer uma vez para carregar recursos. Medir 10 conjurações.
3. No cliente: `Shift+F5` (resumo), MicroProfiler e Console `F9` (memória). O Studio distorce números; prefira o cliente.
4. Marque trechos com `debug.profilebegin("VFX:<Id>")` e `debug.profileend()`, sem esperar entre eles.
5. Anote quadro médio, percentil 95, pior quadro, instâncias antes/pico/depois, memória de textura e Luau.
6. Trinta segundos depois, instâncias e conexões devem voltar ao início.
7. Repita em qualidade gráfica mínima e num celular real. O emulador serve para proporção de tela, não para memória (S04).

Roteiro de coleta: `examples/medicao.luau`. Com Studio conectado, há também a skill oficial `rbx-perf-profiling`.

| Situação | Quadro médio | p95 | Pior | Instâncias pico | Sobra |
| --- | --- | --- | --- | --- | --- |
| Antes | | | | | |
| Depois | | | | | |

## Cenários obrigatórios

Um conjurador; quatro juntos; quatro em sequência com lixo do anterior; câmera dentro do efeito; inimigos cercando; cancelamento no pico; terreno inclinado; alvo no ar; celular ou qualidade mínima.

## Sintoma → suspeito

| Sintoma | Verifique primeiro |
| --- | --- |
| Cai só com a câmera perto | Sobreposição transparente |
| Cai em qualquer direção | Luau por quadro, memória |
| Engasga na primeira vez | Textura, malha ou som carregando; criação em massa |
| Piora a cada uso | Conexão ou objeto que sobra |
| Só no celular | Memória de textura, taxa limitada, malha editável |
| Só com muitos jogadores | Eventos para todos e falta de detalhe por distância |
