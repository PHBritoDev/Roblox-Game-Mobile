# Direção artística

## Conceito antes da técnica

Complete antes de abrir o código:

> **[Personagem]** faz **[verbo físico]** com **[objeto/matéria]**, e o mundo responde **[consequência]**.

Bom: "O abismo estende a mão e fecha os dedos no espaço em volta do alvo."
Ruim: "Uma explosão roxa poderosa com partículas."

Depois escolha **uma assinatura**: a imagem que alguém desenharia de memória.

## Teste de identidade

A habilidade reprova se qualquer resposta for "sim":

1. Trocar a cor a faz passar por outra habilidade?
2. Sem partículas, sobra só esfera, cone, cilindro ou anel?
3. Outro personagem poderia usá-la sem mudança?
4. O momento de contato é a combinação padrão de clarão, anel, rachadura e tremor?
5. A descrição depende de "energia", "aura" ou "mágico" sem dizer a matéria?

Antes de aprovar, compare com o índice de semelhança do `audit-vfx.mjs` e com capturas lado a lado. O índice é alerta, não juiz.

## Princípios

**Composição.** Um foco. Elementos secundários apontam para ele ou o emolduram. Evite massa igual dos dois lados.

**Silhueta.** Teste em preto, do tamanho de um celular. Combine uma forma grande, poucas médias, várias pequenas.

**Hierarquia.** O foco tem maior contraste e borda mais nítida. O secundário tem menos valor, opacidade e movimento. O perigo para o jogador sempre vence o enfeite.

**Valor antes de cor.** Guarde o branco para o instante do contato. Se tudo brilha, nada brilha.

**Cor.** Uma dominante, uma de apoio, um acento pequeno. Complementares nunca dividem a tela meio a meio. A cor acompanha matéria e temperatura.

**Ritmo.** Alterne lento, rápido, parado. Um combo ou sequência precisa de acentos diferentes.

**Antecipação.** Mostra o que vem, de onde e onde cai. Cresce em intensidade sem esconder o alvo.

**Impacto.** O pico ocupa pouco tempo. Forma e contraste chegam juntos com o dano.

**Dissipação.** Sai em ordem: clarão, corpo, pedaços, resíduo. Limpe a área de combate logo.

**Peso.** Vem de recuo, parada, reação do alvo e do chão, não de tamanho. Coisa pesada demora a começar e a parar.

**Profundidade.** Frente, meio e fundo com velocidades diferentes.

**Integração.** O efeito toca algo: pé, mão, arma, chão, inimigo. O que flutua sem causa parece colado.

**Contenção.** Se parece longo, corte. Remover costuma melhorar mais do que somar.

## Intensidade por importância

| Golpe | Área de tela | Pico | Dissipação | Câmera |
| --- | --- | --- | --- | --- |
| Básico | até 15% | 0,05 s | 0,2–0,4 s | quase nada |
| Pesado/finalizador | até 30% | 0,08 s | 0,4–0,8 s | tremor curto |
| Habilidade | até 45% | 0,1 s | 0,8–1,5 s | tremor + FOV |
| Ultimate | livre por instantes | 0,15 s | conforme cena | dirigida |

Metas internas deste projeto (recomendação, não regra oficial). Cena dirigida para ultimate: cada plano precisa ser entendido; mínimo prático de 1,5 s por ideia nova.

## Identidade dos mundos

| Mundo | Matéria | Verbo | Forma | Nunca |
| --- | --- | --- | --- | --- |
| Sakura | Pétala, madeira, vento | Florescer, desfazer, montar | Curva com entalhe | Confete, rosa chapado |
| Vulcão | Basalto, lava, brasa | Rachar, escorrer, esmagar | Bloco e fresta | Fogo leve sem massa |
| Inferno | Tinta, espinho, vazio | Invadir, cortar, aprisionar | Gancho, rasgo | Fumaça roxa |
| Céu | Mármore, ouro, pena, aurora | Descer, abrir, julgar | Vertical, simetria quebrada | Cone de luz |
| Supremo | Espaço, gravidade, silêncio | Conter, colapsar, criar | Escala extrema | Cortes rápidos |

## Estudos de referência

Aprenda o princípio, não o desenho. Nível de confiança: **A** fonte do desenvolvedor, **B** análise de profissional externo, **C** observação ou opinião a confirmar.

| Referência | Princípio útil | Conf. | Aplicação aqui |
| --- | --- | --- | --- |
| **Genshin Impact** | Bordas nítidas, malhas de corte assimétricas, pico de 1–2 quadros, linhas radiais gráficas (R02) | B | Malha de crescente, textura autoral em vez de fumaça realista |
| **Honkai: Star Rail** | Sem breakdown oficial encontrado. Em combate por turnos, a câmera pode servir inteiramente à cena | C | Só em ultimate; nosso combate é em tempo real |
| **Black Myth: Wukong** | Sem fonte oficial sobre efeitos de combate. Tema a estudar em vídeo: matéria natural ligada ao movimento da arma | C | Poeira, água e neve como reação, não enfeite |
| **Devil May Cry 5** | Sem palestra técnica encontrada. Tema a estudar: cada arma com linguagem e ritmo próprios | C | Golpe básico legível; acento no finalizador |
| **Final Fantasy XIV** | A equipe separa efeitos de batalha, cenário e cinemática (R04) | A | Separar metas: luta, mundo, ultimate |
| **Final Fantasy XVI** | Crítica aponta perda de leitura quando a tela satura (R05); arte busca fantasia não fotorrealista (R06) | C / A | Limite de área e de tempo de pico |
| **League of Legends** | Primário/secundário, valor, saturação, três fases e duração curta (R01) | B | Base da nossa tabela de intensidade |

Antes de cada habilidade, assista a 3–5 vídeos do tema, quadro a quadro quando possível. Registre na ficha: link, o que funciona e o que não vamos usar. Se a fonte não foi vista, não diga que foi.
