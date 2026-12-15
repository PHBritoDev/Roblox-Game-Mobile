# Auditoria e diagnóstico dos efeitos atuais (2026-12-14)

Método: leitura do código e `scripts/audit-vfx.mjs` (contagem estática). **Não houve medição de FPS, memória ou GPU nesta auditoria.** Contagens são ocorrências no código; laços criam mais objetos em execução.

Legenda: **[F]** fato observado · **[H]** hipótese · **[R]** recomendação.

## Inventário

16 habilidades, 78 etapas visuais. No projeto inteiro: 155 pontos que criam emissores, 21 Beams, 24 Trails, 55 luzes, 12 Highlights, 170 laços por quadro, 80 chamadas de `shockRing`, 42 de `impact`, 47 de `shake`.

| Evo | Habilidade | Construção e assinatura atual |
| --- | --- | --- |
| 1 | Energia das Pétalas | Flor em camadas desabrocha sobre a lâmina, pétalas em cartão orbitam, cometa, flor gigante e tornado |
| 2 | Evolução da Energia | Selo-flor, três anéis no corpo, katana curva de Beams Bezier, onda de pétalas |
| 2 | Espadas de Sakura | Pétalas constroem seis espadas; onde cravam nasce árvore ou flor |
| 3 | Investida Vulcânica | Cratera com placas do próprio chão, gêiseres em sequência, marca de pouso |
| 3 | Esfera de Lava | Núcleo quente com placas de basalto que "respiram", respingos, poças vivas que esfriam |
| 4 | Chuva de Magma | Esfera alimentada pelas garras, racha no alto, pedaços em espiral com marca prévia |
| 4 | Espada Colossal de Magma | Fluxos do chão constroem a lâmina da ponta para o cabo |
| 5 | Espinhos Negros | Malha procedural de espinho curvo, gavinhas, imagens residuais, moita |
| 5 | Amplificação Sombria | Machado cresce, aura sustentada, rastro só quando se move rápido |
| 6 | Fenda do Abismo | Rasgo com profundidade, mão com ossos, contorno por casca invertida, manipulação do espaço |
| 6 | Corte Dimensional | Mundo sem cor, cortes 2D na tela e 3D em profundidade, tela estilhaça |
| 7 | Lança Celestial | Arma real gigante voa e crava; explosão em escala de bomba com onda atrasada |
| 7 | Explosão da Aurora | Redemoinho de fitas, lâmina de luz de 30 m, nebulosa, cortinas de aurora |
| 8 | Buraco Branco | Cinemática com sistema solar, Lua deformada por malha, impostores |
| 8 | Espada Celestial | Portal, espada se solidifica, crava, absorve tudo e explode de novo |
| 8 | Portais Cósmicos | Vórtices com textura autoral, espadas de cristal nascem do vazio |

Outros efeitos: golpes básicos desenhados pelo trajeto real da lâmina (SkinnedEnemies), acertos e finalizadores (CombatVFXV41), marcadores de ataque dos chefes, dash de tinta, ondas do Tung Tung, aurora, vórtice do vulcão, portões e partículas de ambiente.

## Pontos fortes a preservar

- **[F]** Servidor é autoridade; efeito nunca decide dano.
- **[F]** Registro por conjuração com limpeza no fim, no cancelamento e por varredura.
- **[F]** Golpes básicos calculam o plano do corte pelo movimento real da arma.
- **[F]** Cratera lê material e cor do chão atingido.
- **[F]** Há versão aérea em impactos como Esfera de Lava e Lança Celestial.
- **[F]** Texturas próprias em `VFXKit.TEX` e formas construídas com conceito (pétala constrói espada, magma constrói lâmina).
- **[F]** Luzes de habilidade nascem sem sombra.

## Problemas e oportunidades

### 1. Fórmula de impacto repetida — prioridade alta
- **[F]** 10 das 16 habilidades usam pelo menos 5 das 6 primitivas genéricas (`impact`, `shockRing`, `groundCrack`, `screenFlash`, `shake`, `hitStop`). `shockRing` aparece nas 16.
- **[F]** As habilidades de Vulcão têm os conjuntos de componentes mais parecidos: Salto × Espada de Magma, índice 0,82; Salto × Esfera, 0,76; Esfera × Espada, 0,74. `crater` está nas quatro.
- **[H]** Parte da sensação de "genérico" vem daí: conceito forte na preparação, contato com o mesmo anel, clarão e tremor.
- **[R]** Trocar o anel por uma onda própria de cada elemento. Reservar `impact` e `shockRing` para golpes comuns. Índice alto não prova semelhança visual; confirme por captura.

### 2. Qualidade decidida por `SavedQualityLevel` — prioridade alta
- **[F]** Dez arquivos leem essa configuração (11 leituras em 10 arquivos).
- **[F]** A documentação oficial recomenda não trocar efeitos por essa propriedade, pois atrapalha o ajuste automático do motor (fonte S04).
- **[F]** A condição usada exige valor maior que zero. No modo automático, um aparelho fraco não recebe a versão leve.
- **[R]** Escolher detalhe por distância, quantidade de conjurações ativas e tempo de quadro medido. Veja `performance.md`.

### 3. Laço por quadro sem orçamento — prioridade alta
- **[F]** Cada `every()` abre uma conexão em `RenderStepped`. O limite de 90 animações e a distância de 260 studs valem só para funções do VFXKit.
- **[F]** A poça de lava altera `Rate` do emissor em todo quadro; a documentação alerta que mudar propriedades de ParticleEmitter pode pesar muito (S03).
- **[F]** Respingos e detritos de magma consultam o chão por raycast em todo quadro, cada um em sua própria conexão. Na Esfera de Lava são até 24 (veja `examples/avaliacao-lavaorb.md`).
- **[H]** Em luta com vários jogadores, conexões e trocas de propriedade podem dominar o custo de script. Precisa de medição.
- **[R]** Um agendador único com prioridade e distância; mudar `Rate` só em transições.

### 4. Emissão acima do teto móvel
- **[F]** Quatro emissores pedem mais de 100 por segundo: 120 e 120 em FXSky; 200 e 240 em FXUltimate. O guia oficial informa teto de 100 por segundo por emissor no celular e 400 nos demais (S01).
- **[R]** Desenhar para 100 ou menos. Densidade extra não aparece no celular.

### 4b. Distorção com vidro
- **[F]** A bolha de espaço da Fenda do Abismo usa `Material.Glass`. A refração desse material não funciona em celular (S20).
- **[R]** Conferir em aparelho real se a dobra ainda é lida pelas linhas, pelo contorno e pela casca `ForceField`.

### 5. Criação e destruição constantes
- **[F]** Só os cinco emissores comuns do VFXKit são reaproveitados. Cada som cria uma peça e um `Sound`.
- **[R]** Reservar peças, planos e emissores usados em todo golpe. Efeito raro não precisa de reserva.

### 6. Técnicas pouco exploradas
- **[F]** Flipbook existe, mas se concentra nas chamas e fiapos de aura (`AuraFlame`, `AuraWisp`). Não há flipbook próprio de fumaça, impacto, água, gelo ou eletricidade.
- **[F]** Nenhum uso de `UnreliableRemoteEvent`, `TimeScale` de emissor, `WindAffectsDrag`, `FlipbookLayout.Custom` ou mapa emissivo de `SurfaceAppearance`.
- **[F]** `RenderStepped` foi substituído por `PreRender` na API (S08). O código antigo continua funcionando; não é motivo para refatorar.
- **[R]** Maior retorno: flipbooks autorais de impacto por elemento e malhas de corte com UV para textura rolando.

### 7. Consistência
- **[F]** A câmera lenta de QA (`VFXTimeScale`) só afeta parte dos efeitos, então uma captura lenta fica dessincronizada nos que usam `every()`.
- **[F]** `lowQ` está repetida em cada módulo.
- **[R]** Corrigir quando houver missão de infraestrutura, não dentro de uma habilidade.

### 8. Fim da trava pode cortar o voo da Esfera de Lava
- **[F, pelo código]** `c.keep` só é marcado na explosão. Se o voo passar do fim da trava, a limpeza apaga a esfera no ar. Afeta alvos a mais de cerca de 42 studs. Não confirmado em jogo.
- **[R]** Testar com alvo distante e corrigir em missão própria. Verificar o mesmo padrão em qualquer efeito que passe da trava.

## O que o dono do jogo já rejeitou

Trate como requisito:

- Explosão pontuda, cone ou cilindro de luz fazendo papel de lâmina.
- Arma que vira um feixe genérico.
- Círculos, esferas e redemoinhos sem relação com o conceito.
- Cores aleatórias no chão.
- Corte de câmera rápido demais para entender a cena.
- Elemento grande que aparece e some sem motivo.
- Todas as espadas ao mesmo tempo, sem ritmo.
- Habilidade que só funciona com o alvo no chão.

Já foi aprovado como direção: pesquisar referências antes, conceito ligado ao personagem, objeto real como protagonista, escala grande com profundidade, tempo suficiente para ler.

## Como repetir esta auditoria

```powershell
node .claude/skills/vfx-master/scripts/audit-vfx.mjs
```

Compare com os números acima e registre mudanças no `CHANGELOG.md`.
