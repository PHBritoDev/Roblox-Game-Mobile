# PROMPT MESTRE DO JOGO — RECONSTRUÇÃO DA FLORESTA SAKURA (MUNDO 1)

**Status:** direção atual aprovada pelo criador em 28/11/2026.  
**Escopo desta fase:** reconstruir do zero o mapa do primeiro mundo como uma floresta Sakura extensa, profunda, explorável e visualmente memorável. Outros biomas, inimigos e sistemas de combate ficam para fases posteriores.

> Este arquivo é a especificação criativa e técnica prioritária desta fase. Leia-o por inteiro antes de editar qualquer arquivo, gerar código, criar modelos, abrir PR ou executar ferramentas. Não comece implementando antes de concluir a leitura e a auditoria do projeto.

---

## 1. Leitura obrigatória e hierarquia das instruções

Antes de qualquer trabalho:

1. Leia integralmente este arquivo: `PROMPT_MESTRE_DO_JOGO.md`.
2. Leia `AGENTS.md`, especialmente o estado temporário de árvores premium desativadas, o ciclo de QA e as regras de publicação.
3. Leia `docs/VISAO_HISTORIA_E_MUNDOS.md` para entender a história e a estrutura dos sete mundos.
4. Leia `docs/MUNDO1_FLORESTA_CINEMATOGRAFICA_V2.md`, `docs/REFERENCIAS_VISUAIS_MUNDO1_2026-11-16.md`, `docs/ART_DIRECTION_USER_REFERENCES_20261116.md`, `docs/PLANO_TECNICO_MAPAS_DREAMCORE.md` e `docs/AGENTE_VISUAL_ROBLOX.md`.
5. Inspecione o repositório inteiro, os scripts atuais, os projetos Rojo, testes, workflows, PRs abertas e histórico recente antes de decidir o que reaproveitar.
6. Localize a pasta local `roblox/referencia` criada pelo criador e examine a imagem que está nela. Essa imagem é a referência visual principal para a identidade da floresta Sakura. Se o caminho não estiver disponível no workspace do agente, não finja tê-la visto: procure no workspace correto e registre o bloqueio.
7. Compare a referência com o estado atual do mapa e identifique por que o resultado existente ficou genérico, pequeno ou visualmente fraco.

**Hierarquia:** este documento define a nova direção criativa desta fase; `AGENTS.md` define segurança, processo, QA e publicação. Documentos antigos que descrevem uma fase anterior devem ser tratados como histórico quando contradisserem esta decisão atual. Preserve informações históricas úteis, mas não deixe instruções antigas impedirem a reconstrução autorizada.

## 2. Visão do jogo

O projeto é uma experiência 3D Roblox com sete mundos distintos, ambientação Dreamcore/fantasia, exploração e identidade própria. A história proposta envolve um meteoro que divide um planeta em sete mundos, a evolução de espécies e a jornada de Tung Tung Sahur. Consulte a visão narrativa completa no documento de história; não reescreva nem descarte a história por conta própria.

**Prioridade absoluta agora:** entregar um primeiro mundo visualmente impressionante e realmente explorável. Nesta etapa, o mapa será uma grande floresta Sakura. Não adicionar ainda outros biomas ou uma população de inimigos como se o escopo já estivesse aprovado. Deixar a arquitetura preparada para futuras expansões sem misturar essas fases.

## 3. Autorização de reconstrução do mapa

O criador autorizou expressamente apagar e reconstruir o mapa atual, pois considera o resultado anterior insatisfatório.

- É permitido remover, substituir ou reescrever o conteúdo do mapa/gerador atual, incluindo terreno, árvores, vegetação, distribuição de objetos, decoração, iluminação e composição, quando isso for necessário para alcançar a nova direção.
- Reaproveite somente o que realmente tiver qualidade, utilidade e compatibilidade. Não preserve elementos ruins por apego ao trabalho anterior.
- **Essa autorização é para reconstruir o mapa, não para apagar o projeto inteiro.** Preserve história, scripts de jogo que não pertençam ao mapa, sistemas de entrada, interface, configurações de rede, ferramentas de build, testes, documentação útil, workflows, configurações de publicação e dados necessários.
- Antes de remover arquivos ou sistemas compartilhados, identifique dependências e faça backup/versionamento por Git. Prefira substituição reversível em branch/commit a exclusões irreversíveis.
- Não apague bibliotecas antigas arquivadas só porque estão fora do build; elas podem servir como referência técnica, mas não devem voltar ao runtime sem nova autorização.
- O resultado precisa existir tanto no repositório Git quanto na pasta local de projeto do criador. Determine o fluxo confiável de sincronização (Git como fonte de verdade, com cópia de trabalho local atualizada) e verifique que ambos contêm o mesmo commit/arquivos ao concluir.

## 4. Conceito artístico: uma floresta Sakura extensa e profunda

Crie uma floresta Sakura de fantasia com qualidade de jogo premium, direção de arte coesa e assinatura visual própria. A imagem em `roblox/referencia` é o ponto de partida, não um limite. **Não copie a imagem literalmente e não se limite aos objetos que aparecem nela.** Interprete sua atmosfera, paleta, escala, silhuetas, composição e sensação de lugar; acrescente elementos originais que enriqueçam o mundo.

A floresta não pode parecer um pequeno jardim, uma praça decorada ou um cenário de demonstração. Deve transmitir a sensação de que continua muito além do campo de visão inicial e recompensar a exploração.

### Escala e profundidade

- Não impor um tamanho pequeno ou um limite arbitrário de área. Projetar um mundo amplo, com profundidade visual e rotas exploráveis reais.
- Não criar uma extensão gigantesca vazia. A escala deve vir acompanhada de composição, marcos, caminhos, vegetação e descobertas distribuídas de maneira intencional.
- Organizar o mundo em setores conectados e expansíveis, com transições naturais e pontos de orientação. Usar streaming/LOD e carregamento progressivo quando adequado, sem fazer o jogador esperar por uma geração global desnecessária.
- Criar profundidade em primeiro, segundo e terceiro planos: árvores próximas com silhuetas marcantes; massas de vegetação intermediárias; copas e formações distantes; variação de elevação, neblina atmosférica sutil e vistas enquadradas.
- A floresta deve ter áreas densas, clareiras, passagens estreitas, trilhas largas, caminhos secundários, pequenos desvios, pontos altos e lugares escondidos. Não repetir o mesmo arranjo em toda parte.
- A progressão espacial deve ter ritmo: chegada acolhedora, descoberta gradual, trechos mais fechados e misteriosos, áreas abertas de contemplação, landmarks memoráveis e caminhos opcionais.

### Elementos que podem compor a floresta

Escolha, modele e distribua com intenção artística — não é uma checklist para espalhar tudo sem critério:

- Sakura de diferentes idades, tamanhos, alturas, formatos de copa, densidades e silhuetas; algumas árvores monumentais e outras menores, com variação natural.
- Copas com volume e camadas de galhos, troncos convincentes, raízes expostas em alguns locais, casca com detalhe e folhas/pétalas com materiais bem trabalhados.
- Árvores caídas, troncos cobertos de musgo, raízes, arbustos, samambaias, capins, flores sazonais, plantas de margem e vegetação rasteira.
- Tapetes de pétalas em quantidades variadas, folhas e pétalas sendo levadas pelo vento, pequenas acumulações junto a raízes, pedras e margens.
- Riachos, lagoas, pequenas cascatas, pedras molhadas, margens naturais e reflexos coerentes, se a composição e a performance justificarem.
- Pontes de madeira ou pedra, escadarias naturais, caminhos de terra e pedra, lanternas discretas, portais/torii originais, ruínas, santuários, pequenos abrigos e construções integradas à floresta.
- Clareiras secretas, jardins escondidos, árvores ocas, cavernas rasas, mirantes, áreas com bioluminescência contida e pequenos pontos de interesse narrativo.
- Detalhes ambientais: partículas leves, insetos luminosos em áreas específicas, folhas em movimento, vento audível/visível, aves distantes e fauna pequena em uma etapa posterior, quando a base do mapa estiver estável.

Não transformar a floresta em uma coleção de objetos aleatórios. Cada elemento precisa pertencer ao ecossistema, reforçar a narrativa ambiental e ajudar escala, navegação ou descoberta. Evitar poluição visual, repetição procedural óbvia, árvores clonadas em fileiras e objetos decorativos sem contexto.

## 5. Qualidade de modelos e ferramentas

O agente tem liberdade técnica e criativa para buscar a melhor qualidade viável:

- Pode criar modelos por código Luau, gerar geometria procedural, modelar no Blender, usar ferramentas 3D compatíveis, criar malhas próprias, combinar técnicas ou importar assets externos.
- Não escolher código procedural só por conveniência se uma malha bem modelada resolver melhor. Também não usar modelos pesados quando uma solução procedural bem feita entregar o mesmo resultado com mais estabilidade.
- Usar Blender para árvores, rochas, raízes, estruturas e assets quando isso elevar a qualidade. Preparar UVs, materiais, normais, pivôs, escala e colisões adequadas para Roblox.
- Procurar referências de direção de arte em jogos de fantasia e ambientes naturais de alto nível, analisando composição, escala, luz, paleta, leitura de silhueta e densidade. Referências como Genshin Impact podem orientar o nível de acabamento e a sensação de exploração, mas não copiar mapas, modelos, texturas, efeitos, personagens, nomes ou outros conteúdos protegidos.
- Para assets externos, verificar origem, licença, permissões de uso comercial/Roblox, dependências e segurança. Não importar scripts desconhecidos nem executar código de modelos de terceiros. Preferir malhas e materiais inspecionados, sem scripts embutidos.
- Não voltar a depender de bibliotecas premium problemáticas, `InsertService:LoadAsset` ou carregamento remoto em runtime. O histórico recente mostrou que dependências externas de modelos contribuíram para falha de carregamento. A nova floresta deve ser empacotada e carregada por um pipeline controlado, sem downloads obrigatórios durante a entrada do jogador.
- Não sacrificar qualidade artística por simplicidade automática. Se uma abordagem for tecnicamente cara, investigar alternativas de modelagem, LOD, instancing, streaming, colisões simplificadas e distribuição por setores.

## 6. Iluminação e ciclo de tempo

A iluminação é uma das características centrais do mapa. Não usar um único filtro de cor aplicado ao mundo inteiro. Criar uma evolução temporal convincente, com transições suaves entre perfis.

### Manhã — fresca, nostálgica e acolhedora

- Luz suave e fresca, sensação de ar limpo e começo de dia.
- Tons delicados, naturais e levemente pastel; sol atravessando copas e criando manchas de luz no chão.
- Sombras frias e suaves, névoa atmosférica muito discreta, profundidade entre árvores e horizonte legível.
- A cena deve ser bonita sem parecer lavada, superexposta ou excessivamente azul.

### Meio do dia e tarde — luz viva que amadurece

- A temperatura da luz muda gradualmente, sem saltos visíveis.
- Na tarde, a luz fica mais quente, dourada e brilhante, mas sem exagero de saturação, bloom ou exposição.
- Valorizar folhas, troncos, pétalas, água e partículas com iluminação coerente.
- Preservar detalhe nas áreas iluminadas e nas sombras; evitar branco estourado e laranja artificial.

### Pôr do sol — momento cinematográfico

- Horizonte em tons dourados, âmbar, coral, rosa e lavanda, com variação natural nas nuvens e na atmosfera.
- Contraste entre luz quente distante e sombras mais frias na floresta.
- Raios solares filtrados pelas copas quando a posição do sol permitir.
- Criar enquadramentos naturais para contemplar o céu, sem obrigar o jogador a olhar para uma tela de efeitos.

### Noite — escura, estrelada e confortável de explorar

- Noite realmente noturna, com céu azul-marinho/violeta escuro, estrelas visíveis e atmosfera silenciosa.
- Não deixar o mapa claro como se fosse dia; também não torná-lo tão escuro que o jogador não consiga ler o caminho, obstáculos e landmarks.
- A iluminação ambiente deve vir de fontes plausíveis no mundo: luar, céu, reflexos suaves na água e luzes locais discretas onde fizer sentido.
- Manter contraste suficiente entre trilha, vegetação e objetos interativos.

### Aurora boreal

- Criar auroras elegantes, lentas e fluidas, principalmente roxas/violetas, com transições sutis para magenta, azul e toques de outras cores naturais.
- A aurora deve parecer um fenômeno atmosférico distante, não uma faixa neon estática, um laser ou uma parede de partículas.
- Variar forma, intensidade e movimento lentamente, com ondulações e cortinas suaves.
- A luz colorida deve influenciar visualmente o ambiente: reflexos coloridos em água, pedras úmidas e superfícies apropriadas; algumas áreas do solo, troncos e folhas podem receber tonalidades roxas/azuladas sutis conforme a orientação e exposição.
- Buscar coerência física e artística: superfícies voltadas para o céu podem receber mais contribuição; áreas escondidas sob copas recebem menos; água pode refletir formas e cores; materiais foscos recebem iluminação difusa e menos reflexo especular.
- **Limitação técnica a respeitar:** não prometer iluminação global indireta ou reflexos fisicamente perfeitos se a engine Roblox não os fornecer nessa configuração. Construir uma aproximação convincente e estável usando recursos nativos, materiais, iluminação local seletiva, água e efeitos controlados. Não preencher o cenário com dezenas de luzes piscantes nem empilhar transparências.
- Testar aurora em qualidade gráfica baixa e alta no Android; não depender de efeitos que desapareçam completamente em configurações móveis.

### Transições

- Implementar ciclo de tempo completo e suave, com curvas de interpolação para cor, intensidade, atmosfera, nuvens, estrelas, lua e efeitos.
- Evitar mudanças instantâneas de ClockTime, brilho ou correção de cor que causem piscadas.
- O ciclo deve ser consistente com o estado do mundo e não pode reiniciar de forma abrupta ou deixar o céu em um perfil incorreto.
- Se o ciclo automático prejudicar narrativa ou leitura, estruturar perfis e pontos de controle para permitir ajustes futuros, sem eliminar a transição natural.

## 7. Física, colisões e navegação

O mundo deve parecer sólido e confiável.

- O jogador não pode atravessar terreno, árvores, troncos, rochas, construções, pontes, muros ou obstáculos que visualmente deveriam bloquear a passagem.
- Trilhas, pontes, degraus, margens e plataformas devem ter superfícies caminháveis contínuas, sem buracos, colisões invisíveis absurdas ou degraus impossíveis.
- Raízes e pequenos detalhes podem usar colisão simplificada para não prender o personagem. Vegetação decorativa pequena, pétalas e partículas não precisam bloquear movimento.
- Usar colisores simplificados invisíveis quando a malha visual for complexa; ajustar CollisionFidelity por tipo de objeto. Não aplicar colisão precisa a toda folha e pétala.
- Ancorar elementos estáticos. Reservar simulação física para objetos que realmente precisam se mover.
- Evitar peças sobrepostas que prendam o personagem, colisões duplicadas, objetos flutuantes sem intenção e interseções visuais.
- Validar spawn seguro, trajetos contínuos, largura suficiente de caminhos, acessibilidade a landmarks e ausência de pontos onde o jogador caia para fora do mapa.
- Fazer testes de navegação automatizados quando possível e inspeção real no Roblox Studio/cliente quando disponível.

## 8. Performance e estabilidade no Android

A ambição visual é alta, mas o jogo precisa funcionar bem em celulares. Otimização deve ser inteligente, não uma desculpa para entregar um mapa vazio ou feio.

- Priorizar instancing de malhas idênticas, reutilização de materiais, agrupamento inteligente, LOD, streaming e carregamento por setores.
- Reduzir draw calls, transparências sobrepostas, partículas em excesso, luzes com sombras desnecessárias, malhas invisivelmente complexas e assemblies físicos desnecessários.
- Configurar MeshPart RenderFidelity e CollisionFidelity de forma apropriada ao uso e distância.
- Usar sombras seletivas: árvores principais e landmarks podem receber sombras importantes; cada folha, pétala e detalhe pequeno não precisa gerar sombra.
- Controlar densidade de vegetação por setor, distância e relevância visual. Preservar riqueza perto do jogador e silhuetas convincentes à distância.
- Evitar geração pesada no momento de entrada. Preparar a cena, dividir tarefas e carregar o essencial primeiro; o jogador deve conseguir entrar e começar a jogar enquanto o restante carrega de forma controlada.
- Não executar downloads de modelos, bibliotecas ou dependências obrigatórias durante o spawn.
- Medir contagem de instâncias, memória, tempo de geração, draw calls quando disponíveis e comportamento em qualidade gráfica baixa.
- Estabelecer metas de desempenho realistas por dispositivo e registrar medições; não inventar FPS ou afirmar validação Android sem teste real.
- Usar o Roblox MicroProfiler/Performance Stats e documentação oficial para encontrar gargalos. Não otimizar às cegas removendo o que torna a floresta especial.

## 9. Arquitetura e qualidade do código

- Manter uma fonte de verdade clara para a geração do mundo; não criar cópias conflitantes do mesmo mapa para previews.
- Separar módulos por responsabilidade: terreno, vegetação, árvores, estruturas, iluminação, clima, áudio/ambiente e validação, quando isso simplificar manutenção.
- Configurações devem ser explícitas e centralizadas; evitar números mágicos espalhados.
- Geração determinística por seed para que QA e comparações sejam reproduzíveis.
- Scripts idempotentes quando possível: reiniciar a geração não deve duplicar milhares de objetos.
- Limpar apenas a pasta/área gerada pelo sistema do mapa, nunca todo o Workspace ou sistemas alheios sem análise.
- Proteger o tempo de entrada, spawn e serviços críticos.
- Não colocar segredos, tokens, cookies, chaves API ou credenciais em código, commits, logs ou arquivos públicos.

## 10. Processo de execução — autonomia com responsabilidade

O agente pode decidir se desenvolve primeiro na pasta local ou diretamente no Git, desde que mantenha sincronização e rastreabilidade.

1. Auditar e registrar o estado inicial e o que será substituído.
2. Produzir uma proposta de composição do mapa baseada na imagem de referência e nos documentos obrigatórios.
3. Implementar uma primeira reconstrução substancial, não apenas um pequeno ajuste cosmético.
4. Criar ou melhorar modelos e materiais necessários.
5. Implementar iluminação temporal e aurora em etapas testáveis.
6. Adicionar colisões e navegação corretas.
7. Rodar build Rojo, validação Luau, testes estruturais, QA de geometria e laboratório visual disponível.
8. Inspecionar os artefatos de QA, corrigir os problemas e repetir o ciclo.
9. Revisar a PR e o mesmo SHA em todos os checks; integrar somente quando as verificações necessárias estiverem concluídas e aprovadas.
10. Sincronizar o projeto local com o Git e confirmar que ambos refletem o mesmo estado final.
11. Relatar com clareza o que foi implementado, o que foi testado, o que ainda depende de Roblox Studio/Android e o que não foi possível validar.

**Não encerrar a rodada após um único ajuste pequeno se ainda houver trabalho seguro e concreto.** Entregar progresso perceptível, mas não fazer mudanças gigantes sem QA ou apagar sistemas essenciais.

## 11. Critérios de aceitação da floresta

A reconstrução só deve ser considerada pronta quando:

- [ ] A referência em `roblox/referencia` foi realmente inspecionada.
- [ ] O resultado tem identidade Sakura forte e acabamento não genérico.
- [ ] A floresta é extensa, profunda, variada e explorável, não um jardim pequeno nem uma área enorme vazia.
- [ ] Existem múltiplos setores com composição, relevo, vegetação e pontos de interesse diferentes.
- [ ] Árvores têm silhuetas, troncos, galhos, copas e materiais convincentes; não são cópias repetidas de modelos básicos.
- [ ] A iluminação da manhã é fresca e nostálgica.
- [ ] A tarde e o pôr do sol ficam gradualmente quentes e luminosos sem exagero.
- [ ] A noite é escura, estrelada e navegável.
- [ ] A aurora se move suavemente e sua influência visual/reflexos são convincentes e controlados.
- [ ] O jogador não atravessa objetos sólidos nem fica preso em colisões ruins.
- [ ] O spawn e os caminhos são seguros e legíveis.
- [ ] A entrada no servidor não depende de bibliotecas externas ou downloads de assets em runtime.
- [ ] Build, testes e QA passam no mesmo commit.
- [ ] O desempenho foi medido no que o ambiente permite; qualquer ausência de teste real no Android está declarada.
- [ ] O projeto está atualizado tanto no Git quanto na pasta local.

## 12. Fontes técnicas oficiais para consulta contínua

Consultar a documentação atual, não depender apenas de memória ou tutoriais antigos:

- Ambiente, iluminação e efeitos: https://create.roblox.com/docs/environment
- Atmosfera: https://create.roblox.com/docs/environment/atmosphere
- Pós-processamento: https://create.roblox.com/docs/environment/post-processing-effects
- Otimização de performance: https://create.roblox.com/docs/performance-optimization/improve
- Colisões: https://create.roblox.com/docs/workspace/collisions
- Instance Streaming: https://create.roblox.com/docs/workspace/streaming
- Rojo e workflows por arquivos: https://rojo.space/docs/
- Blender Manual: https://docs.blender.org/manual/

As referências de jogos devem ser usadas para análise de linguagem visual, não para copiar conteúdo. Sempre registrar decisões técnicas relevantes e a origem/licença de assets externos.

---

**Instrução final:** pense como diretor de arte, artista de ambientes 3D, level designer e engenheiro Roblox ao mesmo tempo. A meta não é simplesmente colocar muitas árvores; é construir uma floresta Sakura com escala, atmosfera, beleza, profundidade, navegação, física e personalidade. Tenha iniciativa para propor soluções melhores, explore ferramentas adequadas e não reduza a ambição artística por conveniência — mas prove a estabilidade e a qualidade com testes e evidências reais.
