# Técnicas e elementos

**Nativo** = recurso direto do Roblox. **Combinado** = resultado de várias peças. **Simulado** = ilusão; não existe o recurso real.

## As sete camadas

Nem toda habilidade usa todas. A ordem é de importância, não de código.

1. **Objeto** — lâmina, garra, rocha, mão, portal. Conta a história sozinho.
2. **Núcleo** — ponto mais claro; mostra onde está a força.
3. **Corpo** — massa de energia ou matéria; traz a cor do elemento.
4. **Fluxo** — direção: Beam, Trail, textura rolando, partículas esticadas.
5. **Interação** — chão, inimigo, vento, detritos, luz no cenário.
6. **Detalhe** — brasas, pétalas, poeira, raios finos.
7. **Corpo do jogador** — câmera, tremor, pausa de impacto, som.

Retire uma camada por vez no teste. Se ninguém nota a falta, remova.

## Corte de espada

| Nível | Construção |
| --- | --- |
| Básico | Trail na janela do golpe |
| Bom | Trail curto + arco no plano real do corte (SkinnedEnemies já calcula) |
| Alto | Malha de crescente assimétrica: gume nítido, cauda larga; textura rolando; núcleo claro no gume; some por erosão |

O arco nasce **do** movimento: mesmo plano, raio e sentido. Dura 0,12–0,25 s. Corte pesado: menos arcos, mais espessos, pausa maior. Combo: mude plano e forma em cada golpe, não só o ângulo.

## Onda de choque (combinado)

Anel uniforme é o clichê. Alternativas com identidade:

- **Chão:** placas do próprio piso se levantam em onda, com atraso proporcional à distância.
- **Poeira:** emissor em disco, `VelocityPerpendicular`, arrasto alto.
- **Ar:** casca `ForceField` breve, só para impactos enormes.
- **Elemento:** ondulação de pétalas, trincas de gelo, frente de lava, dobra de linhas.
- **Objetos:** galhos, capa e folhas reagem depois da frente.

Para parecer grande, a frente precisa **demorar** a chegar longe. Câmera e som reagem quando ela chega.

## Explosão (combinado)

```text
-0,15 s  convergência: luz e matéria correm para dentro
 0,00 s  contato: forma mínima, contraste máximo
+0,03 s  abertura: 70% do tamanho final em 0,1 s
+0,15 s  matéria: pedaços com peso, direção dominante
+0,50 s  volume: fumaça, vapor ou resíduo do elemento
+1,00 s  marca: o que ficou no mundo
```

Dê direção. Explosão igual para todos os lados parece genérica; o golpe veio de algum lugar. Não use `Explosion` do motor para efeito: ele quebra juntas e mata Humanoids por padrão (S10).

## Projétil

Forma assimétrica com cabeça clara e cauda escura. A cabeça anuncia a direção. O rastro deve mostrar matéria (gota, pena, cinza), não só brilho. Curve pouco. O impacto herda a direção.

## Distorção (simulado)

O Roblox não expõe shader de refração de tela para criadores. Aproximações:

- `Material.Glass` em casca fina: refrata o fundo, mas **a refração não existe em celular** (S20). No celular vira só uma casca translúcida; o conceito precisa funcionar sem ela.
- `Material.ForceField`: borda luminosa com textura; não refrata.
- Dobrar linhas e peças próximas rumo a um ponto, como na Fenda do Abismo.
- Pulso de FOV pequeno e anel com brilho invertido.

Nunca prometa refração real.

## Dissolução / erosão (simulado)

Não há recorte por limiar em material padrão. Opções: flipbook com a borda se desfazendo; peças por segmentos que somem em ordem; `WidthScale`/`Transparency` em Trail e Beam; trocar textura em poucos passos.

## Aura e transformação

- Aura sustentada precisa de repouso. Intensifique ao atacar ou mover rápido.
- Use silhueta: fitas, chamas na arma, partículas saindo de ossos específicos. Evite nuvem em volta de todo o corpo.
- Transformação em quatro tempos: contenção → ruptura da forma antiga → silhueta nova parada por um instante → poder aparece.
- Não mude a escala do modelo em todo quadro. Mudanças de tamanho reconstruem grupos de renderização (S03).

## Elementos

| Elemento | Forma | Movimento | Contato | Resíduo | Erro comum |
| --- | --- | --- | --- | --- | --- |
| **Fogo** | Línguas com ponta | Sobe, quebra, acelera no topo | Abre em chama, não em bola | Brasa, fuligem | Só laranja; partículas redondas |
| **Magma** | Massa pesada, crosta + fresta | Lento, gruda, pinga | Respingo em arco | Crosta que esfria | Brilho uniforme, leveza de fogo |
| **Eletricidade** | Quebra angular, galhos | Instantânea, para, repete | Ramifica no alvo | Faísca no metal/chão | Curva suave; linha permanente |
| **Gelo** | Cristal facetado | Cresce em estalos e trava | Racha e congela o formato | Névoa baixa, lascas | Neve sem estrutura |
| **Água** | Lâmina curva, coroa | Inércia, peso, gotas | Coroa + spray | Molhado, gotas | Fumaça azul |
| **Vento** | Espaço vazio e linhas | Entra, gira, solta | Empurra objetos | Folhas, poeira | Redemoinho branco opaco |
| **Luz sagrada** | Geometria limpa, vertical | Para antes de cair | Silêncio e abertura | Pena, pó dourado | Branco estourado na tela |
| **Sombra/abismo** | Silhueta, recorte, vazio | Invade, puxa, atrasa | Luz some antes | Borda fina clara | Fumaça roxa |
| **Sakura** | Pétala com entalhe, flor | Plana, gira, corta junto | Florescimento | Pétalas no chão | Confete rosa |
| **Cosmos** | Profundidade, estrelas em camadas | Escala lenta | Colapso antes da onda | Poeira estelar | Galáxia colada num disco |
| **Magia arcana** | Regra geométrica própria | Monta em sequência | Símbolo se completa | Traços que apagam | Círculo mágico comum |

## Preto luminoso

Aditivo não escurece. Para sombra: `LightEmission = 0`, textura com alfa, peça preta como silhueta e borda fina clara para separar do fundo.

## Profundidade

- Três planos: algo à frente, o evento, algo atrás.
- Portal: moldura irregular, parede interna, fundo com movimento mais lento, objeto atravessando a borda.
- Distância: menos contraste, mais lento, cor do ambiente.
- Escala: coloque um objeto conhecido perto. Pequenos detalhes e velocidade aparente menor aumentam o tamanho percebido.
- **Observado:** peças muito distantes podem sumir em qualidade baixa; billboard com imagem pronta é uma reserva confiável.

## Procedural

Use quando o efeito responde ao mundo: chão, distância, direção do golpe, ponto do corpo. Dê semente por conjuração. Aleatório sem regra vira ruído: escolha um padrão (espiral, leque, ângulo áureo) e varie 10–25%.

## Superfícies

`SurfaceAppearance` aceita `EmissiveMaskContent`, `EmissiveStrength` e `EmissiveTint`: útil para veios que acendem em lâmina ou armadura. Conferido na engine; ainda não usado no projeto.
