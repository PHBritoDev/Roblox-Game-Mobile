# ORDEM MESTRA DE PRODUÇÃO --- MUNDO 1: FLORESTA SAKURA

## Para Antigravity \| Projeto Roblox-Game-Mobile / Dreamcore-Brainrot

> **Objetivo:** transformar o mapa atual em uma primeira região de RPG
> coesa, bonita, profunda, legível e jogável, preservando os sistemas
> existentes. Este documento é uma ordem de trabalho: primeiro
> inspecionar, planejar e validar; depois implementar em etapas pequenas
> e testáveis.

------------------------------------------------------------------------

## 1. CONTEXTO OBRIGATÓRIO DO PROJETO

Antes de editar qualquer coisa:

1.  Abra o repositório correto `PHBritoDev/Roblox-Game-Mobile`.
2.  Leia integralmente `PROMPT_MESTRE_DO_JOGO.md` (se existir no
    repositório), `AGENTS.md`, `default.project.json` e a documentação
    relevante do mundo 1.
3.  Inspecione a implementação atual, os modelos, scripts, hierarquia
    Rojo, configurações, sistemas de combate, NPCs, spawn, efeitos e
    áudio.
4.  Compare o estado real do projeto com todas as imagens e vídeos de
    referência que o usuário anexar. Os números escritos nas imagens são
    identificadores de papéis, não decoração.
5.  Faça backup/commit ou checkpoint antes de mudanças estruturais. Não
    sobrescreva trabalho válido sem entender sua função.

**Não presuma que o mapa, os modelos ou os sistemas estão como em
versões anteriores. Inspecione o estado atual.**

### Regras inegociáveis

-   Não recriar o jogo do zero.
-   Não apagar, desativar ou simplificar sistemas existentes apenas para
    facilitar a implementação.
-   Não reintroduzir árvores, bibliotecas ou modelos premium que
    dependam de carregamento externo em tempo de execução.
-   Não inserir IDs de áudio/modelos aleatórios, quebrados, sem
    permissão ou sem verificar licença e disponibilidade.
-   Não publicar uma versão incompleta nem pular validações. A autorização
    de publicação final já foi concedida e o procedimento está definido
    na seção 14 deste documento.
-   Preservar compatibilidade com Android e PCs modestos.
-   Usar Rojo conforme a configuração já existente. Não criar uma
    segunda estrutura concorrente.
-   Se uma referência estiver ambígua, registrar a dúvida e escolher a
    opção reversível mais conservadora.

------------------------------------------------------------------------

## 2. LEITURA DAS REFERÊNCIAS VISUAIS

O usuário enviará: - Uma imagem do mapa atual e das árvores Sakura. -
Uma imagem com muitas pétalas de Sakura. - Uma imagem com os personagens
numerados de 1 a 5. - Uma imagem dos NPCs e do personagem encapuzado. -
Referências de construções japonesas e da arena do Boss Final. - Dois
vídeos de referência para movimentação e ritmo do combate.

Use as referências como direção visual e de leitura. Não copie modelos
protegidos nem reproduza literalmente conteúdo de outros jogos. Extraia
princípios: clareza, ritmo, silhueta, sensação de impacto, transições e
qualidade de animação.

### Identificação dos personagens na imagem numerada

-   **Nº 1 --- Jogador:** personagem controlado pelo usuário. Esta é a
    identidade visual/skin do jogador neste mundo.
-   **Nº 2 --- Inimigo comum fraco:** fica na região mais próxima do
    spawn, mas sem bloquear a praça nem cercar o jogador.
-   **Nº 3 --- Inimigo comum mais forte:** fica mais adiante na
    floresta, em uma região claramente separada da área do Nº 2.
-   **Nº 4 --- Mini Boss:** fica ainda mais distante, em território
    próprio, com espaço suficiente para a luta.
-   **Nº 5 --- Boss Final:** fica em uma arena exclusiva e muito
    distante das áreas dos inimigos comuns e do Mini Boss. Existem
    **três pontos/territórios de encontro** distribuídos em direções
    diferentes do mapa, conforme a referência e a estrutura existente.
    Não espalhar o Boss Final perto dos inimigos comuns.

O NPC encapuzado de preto, sem número, é o **NPC misterioso de
missões**. Deve ficar visível e fácil de encontrar, mas sem ocupar o
centro do spawn nem parecer um inimigo.

------------------------------------------------------------------------

## 3. FLORESTA: ORGANIZAÇÃO, PROFUNDIDADE E DENSIDADE

O problema atual é a distribuição aleatória e bagunçada das árvores.
Reorganize a floresta com intenção artística e leitura espacial.

### Direção visual

-   Criar profundidade real com primeiro plano, plano médio e fundo.
-   Árvores não podem ficar coladas umas às outras, formando uma parede
    visual.
-   Árvores também não podem ficar tão afastadas que o mapa pareça
    vazio.
-   Usar agrupamentos naturais, clareiras, corredores de visão e trilhas
    sinuosas.
-   Variar escala, inclinação, copa e densidade de forma controlada.
-   Preservar rotas legíveis para o jogador e espaços de combate.
-   Evitar repetição óbvia, alinhamentos artificiais e distribuição
    aleatória sem composição.
-   Manter a identidade Sakura: troncos, copas, flores, cores e
    atmosfera coerentes com as referências.
-   Criar pontos de interesse visuais ao longo da floresta, sem competir
    com o spawn e a arena final.

### Pétalas

Espalhar pétalas Sakura pela floresta de forma elegante e contínua, mas
econômica: - Priorizar poucos emissores bem posicionados e efeitos
reutilizáveis. - Variar direção, velocidade, tamanho, transparência e
tempo de vida. - Evitar excesso de partículas sobrepostas, especialmente
na câmera. - Reduzir densidade e efeitos distantes conforme qualidade
gráfica/dispositivo. - Não usar partículas como substituto de composição
ambiental. - Implementar limites, distância de ativação e limpeza de
efeitos temporários.

**Importante:** não tente alcançar qualidade usando milhares de
partículas. O resultado precisa parecer rico sem sobrecarregar celulares
ou PCs fracos.

------------------------------------------------------------------------

## 4. SPAWN CENTRAL --- PRIMEIRA ENTREGA VISUAL

Definir um ponto de spawn único, claro e organizado **no meio do mapa**.

O usuário enviará uma referência com: - Uma Sakura gigantesca. - Um
piso/plataforma bonito ao redor da árvore. - Casas japonesas ao redor.

Nesta primeira etapa, construir somente:

1.  A árvore Sakura gigante como elemento central.
2.  A plataforma/piso de spawn, seguindo de perto a referência enviada.
3.  **Apenas uma casa**, escolhida entre as referências, adaptada para
    funcionar como casa de melhorias.
4.  O NPC misterioso de missões, em um local visível e fácil de
    identificar a partir da praça.

Não construir ainda uma vila inteira nem adicionar várias casas. A
prioridade é acertar a composição central antes de expandir.

### Requisitos do spawn

-   O jogador nasce exatamente no ponto central planejado, sem aparecer
    dentro de objetos, no ar ou fora do piso.
-   Usar um ponto de spawn estável, testado em execução real.
-   A árvore gigante deve ser o marco visual dominante.
-   O piso deve ter acabamento, desenho e materiais coerentes com a
    referência.
-   Manter espaço livre para vários jogadores, pets e circulação.
-   Não colocar inimigos hostis dentro da praça nem imediatamente ao
    lado do ponto de nascimento.
-   Verificar colisões, altura do terreno, inclinação e segurança de
    aterrissagem.
-   Não deixar a casa de melhorias bloquear a visão da árvore ou a saída
    da praça.

------------------------------------------------------------------------

## 5. CASA DE MELHORIAS E NPC DE MISSÕES

### Casa de melhorias

Usar uma das casas da referência como base visual. Adaptá-la para
parecer uma construção japonesa artesanal dentro da floresta, não uma
loja moderna.

-   A casa deve ter uma identidade clara de melhorias.
-   Criar entrada acessível, área de interação e espaço interno
    suficiente.
-   Não inventar sistemas de melhoria que ainda não existem: primeiro
    identificar os sistemas atuais.
-   Se a interface de melhorias já existir, conectar a casa a ela sem
    duplicar a lógica.
-   Se não existir, preparar a estrutura visual e documentar a
    integração pendente.

### NPC misterioso

O NPC encapuzado de preto é o responsável por oferecer missões de
derrotar inimigos e orientar a progressão.

-   Deve ser visível na região central, sem ficar exatamente sobre o
    spawn.
-   Usar o modelo de referência fornecido.
-   Criar interação clara e legível no celular e no PC.
-   Conectar às missões e recompensas existentes, se já implementadas.
-   Não criar recompensas, moedas ou progressão paralelas sem verificar
    o sistema atual.
-   Preservar o mistério da identidade e das intenções do personagem.

------------------------------------------------------------------------

## 6. TERRITÓRIOS DOS INIMIGOS E DO BOSS

O mapa deve comunicar visualmente a progressão. O jogador precisa
perceber que está entrando em regiões mais perigosas.

### Distribuição obrigatória

**Zona A --- Próxima ao spawn** - Apenas inimigos Nº 2. - Quantidade
moderada e grupos separados. - Não colocar inimigos encostados na
praça. - Cada grupo precisa de espaço para patrulhar e lutar. - Não
formar uma multidão nem bloquear trilhas.

**Zona B --- Mais profunda na floresta** - Inimigos Nº 3. - Mais
distantes do spawn e dos grupos Nº 2. - Criar clareiras e territórios
próprios. - Não misturar os dois níveis de inimigos na mesma área.

**Zona C --- Territórios de Mini Boss** - Mini Boss Nº 4 em áreas
próprias, mais profundas. - Separar cada arena de Mini Boss dos grupos
comuns. - Reservar espaço suficiente para movimentação, esquivas, saltos
e efeitos. - Garantir que o jogador não atraia inimigos de outras zonas
por acidente.

**Zona D --- Arena do Boss Final** - Usar a referência da casa japonesa
com iluminação rosa, lanternas e atmosfera especial. - A batalha
acontece **na área aberta em frente à casa**, não dentro de uma sala
apertada. - A arena deve ser ampla, legível e exclusiva. - Manter
distância grande das zonas A, B e C. - Criar três territórios/pontos de
encontro em direções distintas do mapa, conforme a estrutura de mundo
existente. - Não permitir que inimigos comuns ou Mini Boss invadam a
arena durante o encontro, a menos que isso já faça parte de uma mecânica
intencional. - A casa japonesa deve ser o pano de fundo imponente; a
área de combate deve permanecer livre.

### Regras de distância e leitura

-   Não colocar inimigos comuns quase colados uns aos outros.
-   Não sobrepor territórios.
-   Usar trilhas, vegetação, relevo, portais naturais ou marcos visuais
    para comunicar a transição entre zonas.
-   Criar distâncias suficientes para que cada encontro tenha
    identidade.
-   Não usar apenas uma placa ou cor para diferenciar dificuldade:
    cenário, composição, escala e presença devem ajudar.

------------------------------------------------------------------------

## 7. MOVIMENTAÇÃO DO JOGADOR E COMBATE

Estudar os dois vídeos que o usuário enviará. O objetivo é alcançar uma
movimentação fluida, responsiva e satisfatória, sem personagens rígidos
ou animações quebradas.

### Jogador

Planejar e implementar, respeitando os controles mobile e PC: - Corrida
com transição suave entre andar e correr. - Dash responsivo, com
feedback visual e sonoro. - Dois saltos, se compatível com a arquitetura
atual. - Combinação de salto e dash com controle previsível. - Controles
mobile claros, sem cobrir a tela ou atrapalhar a câmera. - Janelas de
entrada consistentes, sem atraso perceptível. - Animações coerentes com
aceleração, frenagem, aterrissagem e mudança de direção.

### Inimigo Nº 2

-   Comportamento mais simples.
-   Dash limitado e pouco frequente.
-   Usar dash principalmente para aproximar-se ou recuar.
-   Não perseguir o jogador infinitamente nem abandonar seu território.

### Inimigo Nº 3

-   Mais agressivo e móvel que o Nº 2.
-   Dash mais frequente, mas com pausas e padrões legíveis.
-   Alternar aproximação e recuo sem repetir sempre a mesma sequência.

### Mini Boss Nº 4

-   IA com leitura de distância e oportunidade.
-   Usar avanços, recuos, saltos e dash com mais frequência.
-   Poder combinar salto e dash quando fizer sentido.
-   A cauda presente na referência precisa ser funcional na animação e
    no conjunto de movimentos do personagem; não pode parecer um
    acessório imóvel.
-   Criar ataques com antecipação visual, janela de reação e
    recuperação.
-   Não deixar ataques inevitáveis ou sem leitura.

### Boss Final Nº 5

-   IA mais avançada, mas justa e legível.
-   Combinar deslocamentos, saltos, dash e reposicionamento com
    intenção.
-   As asas da referência precisam ter função visual e de movimentação:
    animações de abertura, impulso, voo/elevação ou deslocamento aéreo,
    conforme viabilidade técnica e equilíbrio.
-   Pode criar sequências aéreas com o jogador, mas deve haver leitura
    visual e oportunidade de resposta.
-   Evitar spam sem limite: mesmo um chefe muito forte precisa de ritmo,
    janelas de reação e padrões que o jogador possa aprender.
-   Variar padrões conforme fases do encontro, sem mudar regras de forma
    injusta.
-   Garantir que câmera, colisão e controles permaneçam funcionais
    durante ações aéreas.

### Regras gerais de combate

-   Priorizar sensação de controle e leitura, não apenas velocidade.
-   Antecipação → ação → impacto → recuperação.
-   Evitar animações que travam o personagem ou interrompem o controle
    sem motivo.
-   Testar latência, replicação e autoridade do servidor.
-   Não permitir que o cliente decida sozinho resultados importantes do
    combate.
-   Separar parâmetros de IA por categoria para balanceamento posterior.
-   Não implementar comportamento complexo antes de validar a
    movimentação básica do jogador.

------------------------------------------------------------------------

## 8. VFX --- QUALIDADE E IDENTIDADE, NÃO EFEITOS GENÉRICOS

O usuário rejeita efeitos genéricos de fumaça sem núcleo visual. Cada
habilidade precisa ter uma ideia visual reconhecível, começo,
desenvolvimento e encerramento.

### Direção geral

-   Construir efeitos em camadas: núcleo visual, forma principal,
    partículas secundárias e dissipação.
-   Usar cor, forma, direção, velocidade e timing para comunicar a ação.
-   Efeitos devem combinar com madeira, energia Sakura, pétalas e
    identidade de cada personagem.
-   Evitar fumaça genérica usada em todas as habilidades.
-   Não cobrir o personagem, os inimigos ou a leitura da arena.
-   Efeitos importantes precisam continuar legíveis em telas pequenas.

### Boss Final

-   Identidade visual Sakura rosa, com pétalas e energia orgânica.
-   Núcleo visual definido em cada habilidade.
-   Efeitos de asas e deslocamento devem ter linguagem visual própria.
-   Golpes importantes precisam de antecipação, impacto e dissipação
    distintos.
-   O efeito mais forte deve ser reservado aos momentos realmente
    importantes, não ficar ativo o tempo todo.

### Demais personagens e jogador

Propor uma linguagem visual própria para cada um, respeitando a
identidade e o nível de ameaça. Não copiar o efeito do Boss Final para
todos.

### Performance

-   Reutilizar emissores e objetos quando apropriado.
-   Limitar partículas simultâneas e tempo de vida.
-   Ativar efeitos detalhados apenas quando relevantes e próximos da
    câmera.
-   Reduzir qualidade por distância e capacidade do dispositivo.
-   Limpar efeitos temporários e conexões após o uso.
-   Medir FPS e uso de memória em Android e PC modesto.
-   Não resolver performance simplesmente removendo todos os efeitos:
    criar níveis de qualidade.

------------------------------------------------------------------------

## 9. SOM E MÚSICA --- PARTE OBRIGATÓRIA DA EXPERIÊNCIA

Não usar sons aleatórios de biblioteca só para preencher espaço. O áudio
precisa ser pensado junto com animação, VFX e ritmo do combate.

### Direção sonora

Estudar a sensação de ritmo e impacto dos combates de **Shadow Fight 2**
como referência de experiência, sem copiar músicas, gravações, efeitos
ou composições protegidas.

Buscar: - Impactos com corpo e definição, sem volume excessivo. - Sons
de movimento e deslocamento sincronizados com a animação. - Sons
distintos para antecipação, impacto, defesa, aterrissagem e
recuperação. - Camadas musicais que aumentem a tensão conforme o combate
progride. - Transições suaves entre exploração, alerta, combate comum,
Mini Boss e Boss Final. - Ambiência da floresta com vento, folhas,
pássaros e água, sem competir com os sons importantes. - Mixagem que
preserve clareza em alto-falantes de celular e fones.

### Música dinâmica

Planejar estados musicais: 1. Exploração tranquila da floresta. 2.
Perigo próximo ou início de combate. 3. Combate intenso. 4. Entrada do
Mini Boss. 5. Entrada do Boss Final. 6. Fase decisiva do Boss Final. 7.
Vitória ou encerramento.

As transições devem ser musicais e controladas, não cortes bruscos ou
aumento exagerado de volume. Intensidade deve crescer por arranjo,
ritmo, camadas e instrumentação, não apenas por volume.

### Organização técnica

-   Separar música, efeitos de personagem, efeitos de ambiente e
    interface.
-   Usar áudio posicional para fontes do mundo quando fizer sentido.
-   Implementar controles de volume e mixagem.
-   Verificar permissões, disponibilidade e direitos de uso de cada
    áudio.
-   Se não houver um áudio adequado, criar uma especificação para
    composição/produção original; não preencher com um som genérico.
-   Não copiar trilhas ou efeitos de Shadow Fight 2.

------------------------------------------------------------------------

## 10. FERRAMENTAS 3D: FORGEGUI, BLENDER LOCAL E ALTERNATIVAS

O usuário recomenda ForgeGUI como uma possibilidade para criação de
modelos 3D, mas **não exige que seja a única ferramenta**. Avalie se
realmente atende à necessidade, qualidade, exportação e licença.

### Blender instalado no computador do usuário

Quando este documento diz **BLENDER LOCAL**, significa especificamente o
Blender 5.3 instalado no PC físico do usuário, não um serviço online,
não uma instância remota e não uma ferramenta diferente com o mesmo
nome.

Antes de afirmar que está usando: 1. Verifique o executável instalado no
PC. 2. Abra a aplicação local ou confirme o processo local em execução.
3. Salve arquivos de trabalho `.blend` em uma pasta organizada do
projeto. 4. Exporte os modelos em formatos compatíveis com o pipeline
Roblox. 5. Inspecione o resultado no Roblox Studio.

Use o Blender local para corrigir falhas visuais, materiais, proporções,
malha, UVs e acabamento quando necessário. ForgeGUI pode ser combinado
com Blender ou substituído por outra ferramenta que entregue resultado
melhor. Não fique preso a uma ferramenta se ela não produzir qualidade
suficiente.

### Regras de qualidade de modelos

-   Nada de modelos genéricos feitos às pressas.
-   Verificar escala, pivô, orientação, colisões e materiais.
-   Preservar silhueta e identidade dos personagens das referências.
-   Conferir deformações, encaixes e falhas visuais.
-   Otimizar malhas, texturas e materiais para Roblox e Android.
-   Não importar modelos sem verificar origem, licença e segurança.
-   Não afirmar que um modelo foi criado ou refinado no Blender local
    sem comprovação.

------------------------------------------------------------------------

## 11. PLANO DE EXECUÇÃO EM FASES

Não tentar fazer tudo em uma única alteração enorme. Trabalhar em fases,
validar cada uma e preservar o que já funciona.

### Fase 0 --- Auditoria e plano

-   Ler os documentos obrigatórios.
-   Inspecionar o projeto e as referências.
-   Mapear scripts e sistemas que serão afetados.
-   Identificar riscos e dependências.
-   Entregar um plano curto com arquivos e sistemas envolvidos antes de
    alterações destrutivas.

### Fase 1 --- Composição do mapa

-   Reorganizar árvores e profundidade.
-   Definir o centro do mapa.
-   Construir a Sakura gigante e o piso do spawn.
-   Construir somente uma casa de melhorias.
-   Posicionar o NPC misterioso.
-   Distribuir pétalas com controle de performance.

### Fase 2 --- Territórios

-   Criar zonas distintas para Nº 2, Nº 3 e Nº 4.
-   Criar a arena exclusiva do Nº 5, distante das demais zonas.
-   Configurar os três pontos/territórios de encontro do Boss Final
    conforme a estrutura existente.
-   Validar caminhos, distâncias, colisões e leitura visual.

### Fase 3 --- Movimentação e IA

-   Validar corrida, dash e salto duplo do jogador.
-   Implementar e testar comportamento de cada categoria de inimigo.
-   Trabalhar Mini Boss e Boss Final por último.
-   Validar combate aéreo, cauda e asas com animações e colisões
    coerentes.

### Fase 4 --- VFX e áudio

-   Criar linguagem visual distinta por personagem.
-   Sincronizar efeitos com animações.
-   Implementar música dinâmica e mixagem.
-   Testar clareza, volume e desempenho.

### Fase 5 --- Polimento e testes

-   Testar em Roblox Studio.
-   Testar em Android real, não apenas no editor.
-   Testar em PC modesto.
-   Corrigir FPS, memória, carregamento, colisões, câmera, UI e bugs.
-   Verificar que o jogo ainda inicia e que os sistemas anteriores
    continuam funcionando.

------------------------------------------------------------------------

## 12. CRITÉRIOS DE ACEITAÇÃO

Uma fase só está concluída quando:

-   O resultado foi implementado no projeto, não apenas descrito.
-   O projeto compila/abre pelo pipeline atual.
-   O mapa pode ser percorrido sem ficar preso em colisões.
-   O spawn está no centro planejado e funciona em execução.
-   As zonas de inimigos estão separadas e legíveis.
-   A arena do Boss Final está distante e isolada.
-   Efeitos não causam queda grave de desempenho.
-   Os sons têm mixagem controlada e não ficam repetitivos ou
    excessivos.
-   Os controles funcionam em Android e PC.
-   Nenhum sistema existente foi removido sem autorização.
-   As alterações foram verificadas por testes e evidências reais.

### Relatório de cada fase

Ao terminar cada fase, informar somente: 1. O que foi realmente
alterado. 2. Quais arquivos foram modificados. 3. O que foi testado e o
resultado. 4. O que ainda falta ou está bloqueado. 5. Como o usuário
pode visualizar a mudança no Studio.

**Não afirmar que foi testado em Android se não houve teste em aparelho
Android. Não afirmar que foi publicado se apenas houve commit ou build.
A publicação final está autorizada conforme a seção 14, mas só depois da
conclusão e validação integral do escopo.**

------------------------------------------------------------------------

## 13. REFERÊNCIAS TÉCNICAS PARA CONSULTA

Consultar a documentação oficial atual do Roblox antes de implementar
detalhes de engine:

-   Particle Emitters:
    https://create.roblox.com/docs/effects/particle-emitters
-   Sound: https://create.roblox.com/docs/sound
-   Audio Objects: https://create.roblox.com/docs/audio/objects
-   Audio Assets: https://create.roblox.com/docs/audio/assets
-   Network Ownership:
    https://create.roblox.com/docs/physics/network-ownership

Notas técnicas importantes: - Partículas têm custo de renderização,
especialmente quando muitas camadas transparentes se sobrepõem. Ajustar
taxa, duração, distância e densidade; testar em mobile. - Áudio
posicional deve respeitar distância e contexto. Música e efeitos
precisam de mixagem organizada. - Movimento e combate devem ser testados
com atenção à latência, replicação e autoridade do servidor.

------------------------------------------------------------------------

## ORDEM FINAL

A prioridade é entregar uma floresta Sakura organizada, profunda e
bonita, com um spawn central memorável, uma casa de melhorias, NPC de
missões visível e territórios de inimigos muito bem separados.

Depois, entregar movimentação fluida, IA justa e desafiadora, VFX com
identidade própria e áudio épico, satisfatório e bem mixado.

**Qualidade acima de velocidade. Não usar soluções genéricas. Não
destruir sistemas existentes. A publicação final já está autorizada
conforme a seção 14 e deve ocorrer quando o escopo estiver concluído e
validado.**


---

## 14. LIBERDADE CRIATIVA E MELHORIAS PROPOSTAS PELO AGENTE

Este documento define a visão, os requisitos e as prioridades do usuário. **Não é uma lista fechada de soluções técnicas ou artísticas.**

O Antigravity tem liberdade para pesquisar, experimentar e propor soluções melhores, desde que preserve a identidade do mundo Sakura e não descaracterize os requisitos centrais.

- Pode sugerir e implementar melhorias de composição, iluminação, arquitetura, vegetação, terreno, animações, combate, IA, VFX e áudio.
- Pode usar ForgeGUI, Blender 5.3 local, ferramentas adicionais ou uma combinação delas. ForgeGUI é apenas uma sugestão, nunca uma obrigação.
- Pode propor modelos, rigs, técnicas de animação, sistemas de partículas, shaders e pipelines alternativos quando entregarem melhor qualidade ou desempenho.
- Pode sugerir habilidades novas para jogador, inimigos, Mini Boss e Boss Final, desde que sejam coerentes, equilibráveis e aprovadas quando alterarem significativamente o escopo.
- Pode propor melhorias para além das referências enviadas. As referências indicam a direção desejada, não limitam a criatividade.
- Pode propor uma solução melhor para qualquer requisito, mas deve explicar brevemente a vantagem e não substituir silenciosamente algo solicitado pelo usuário.
- Se encontrar uma limitação técnica do Roblox, do dispositivo ou do pipeline atual, deve explicar o limite real e oferecer a melhor alternativa possível, em vez de reduzir a qualidade sem tentar outras soluções.

### Escopo inicial não significa limite definitivo

A instrução de construir inicialmente somente uma árvore central, o spawn e uma casa de melhorias define a **primeira entrega visual**, para garantir que essa área fique bem feita antes de expandir. Não proíbe futuras construções, lojas, áreas de pets, novos serviços ou expansão da vila.

Da mesma forma, implementar por fases é uma estratégia de validação, não uma ordem para parar depois de pequenas mudanças. Continue o trabalho planejado até concluir a fase combinada, informando bloqueios reais.

### Personagem principal e elenco: identidade visual e rig

- O personagem controlável obrigatório é o **Tung Tung Sahur** da referência. Ele é a identidade-base do jogo; não deve ser substituído por um avatar genérico.
- O Tung Tung Sahur deve aparecer **sozinho, sem acessórios do avatar padrão**. Não combinar a skin customizada com chapéus, acessórios, itens cosméticos ou partes herdadas do avatar da conta.
- A expressão facial deve ser neutra, natural e vazia, conforme a referência: sem sorriso bobo exagerado e sem dentes expostos.
- Ajustar proporções com cuidado: pernas um pouco mais longas e mãos maiores, mantendo a silhueta reconhecível do personagem. A nova referência que o usuário enviará é a fonte principal para proporções e rosto.
- Não transformar o personagem em humano comum nem descaracterizar sua identidade de criatura de madeira.
- Cada inimigo e chefe deve manter identidade visual e personalidade de movimento próprias, sem copiar a mesma pose ou ciclo de animação para todo o elenco.
- A referência visual recém-enviada pelo usuário prevalece sobre decisões antigas incompatíveis, inclusive a instrução temporária anterior de não alterar a skin. Registrar essa atualização no plano de trabalho.

### Regra de decisão

Se uma escolha envolver apenas implementação técnica, o agente pode escolher a melhor solução e documentá-la. Se mudar a identidade visual, o papel de um personagem, a progressão, o escopo ou uma referência expressamente solicitada, deve apresentar a proposta ao usuário antes de substituir a decisão.


### Autorização de entrega e publicação final

O usuário autoriza expressamente o Antigravity a publicar o resultado completo na experiência Roblox existente **assim que todo o escopo solicitado estiver concluído e validado**.

Procedimento:
1. Executar verificações e testes disponíveis; corrigir erros críticos.
2. Confirmar que a experiência e o destino de publicação são os corretos, sem criar uma experiência substituta.
3. Fazer commit e push das alterações concluídas.
4. Publicar na experiência Roblox existente usando o fluxo autorizado e disponível no projeto.
5. Confirmar o resultado da publicação com evidência real (status, versão ou registro da operação).
6. Se a publicação falhar por autenticação, permissão, ferramenta ou indisponibilidade, não alegar sucesso: registrar o erro exato e deixar a build pronta para concluir quando o bloqueio for resolvido.

Essa autorização é para a **entrega final completa**, não para publicar continuamente versões incompletas durante o desenvolvimento. O agente pode fazer commits e pushes intermediários para preservar o trabalho, mas deve reservar a publicação ao vivo para a conclusão validada.

---

## 15. NOVA RODADA PRIORITÁRIA — RIGS, ANIMAÇÕES DE MOVIMENTO, CÂMERA, IA E POLIMENTO

Esta seção registra a solicitação mais recente do criador e tem prioridade sobre instruções antigas que entrem em conflito com ela. O objetivo é corrigir o elenco atualmente rígido/parado e elevar o controle e a apresentação geral do jogo.

### 15.1 Auditoria obrigatória dos rigs — todos os personagens

Antes de criar animações, inspecionar individualmente o personagem do jogador e **todos os inimigos e chefes existentes**, não apenas os modelos Sakura visíveis no primeiro mapa.

- Confirmar se cada modelo possui estrutura articulada real (rig), raiz coerente, partes/bones/juntas mapeados e hierarquia íntegra. Um modelo visualmente dividido em peças, mas sem articulações animáveis, não está pronto.
- Identificar corretamente o tipo de personagem usado: Humanoid com Animator, ou AnimationController com Animator para personagens sem Humanoid. Em rigs personalizados, verificar a compatibilidade do esqueleto e o mapeamento das juntas/bones.
- Não presumir que todo rig atual usa Motor6D: verificar se o projeto usa Motor6D, AnimationConstraint, Bones ou uma combinação compatível. Não substituir a arquitetura de juntas sem entender o pipeline e a compatibilidade do Roblox atual.
- Corrigir partes ancoradas, juntas quebradas, pivôs errados, peças sem vínculo e hierarquias que impeçam a articulação. Preservar colisões úteis e a raiz de movimento.
- Garantir que os modelos consigam animar tronco, cabeça, braços, mãos, pernas, pés e elementos próprios do personagem (como cauda e asas, quando existirem).
- Confirmar que o Animator necessário existe desde a criação correta no servidor e que as animações dos NPCs replicam para os outros clientes. Não criar Animator somente no cliente para NPCs.
- Usar Animator:LoadAnimation() e reutilizar/cachear faixas já carregadas quando apropriado; evitar criar novas AnimationTracks repetidamente durante cada ação.
- Corrigir problemas de propriedade, hierarquia, escala e orientação antes de produzir dezenas de animações. Não tentar esconder rig quebrado com movimentos de peças isoladas ou tweens improvisados.

### 15.2 Conjunto obrigatório de animações de movimento

O jogador e todos os NPCs precisam deixar de parecer estátuas. Criar e integrar, com transições suaves, pelo menos os estados aplicáveis a cada personagem:

- Idle natural: respiração sutil, pequenas mudanças de postura, leve movimento de cabeça e variação orgânica para não repetir exatamente a mesma pose.
- Início e fim de caminhada; caminhada; corrida; desaceleração; parada; mudança de direção e giro.
- Salto: preparação, saída do chão, pose no ar, queda e aterrissagem.
- Dash de deslocamento: preparação breve, deslocamento, pose corporal coerente e recuperação visual, sem deixar o personagem deslizar como uma peça rígida.
- Reações não ofensivas ao ambiente: olhar para pontos de interesse, pequenos ajustes de equilíbrio e resposta a mudanças de altura/terreno quando fizer sentido.
- Para Mini Boss e Boss Final, animar também os elementos únicos do corpo: cauda e asas devem acompanhar o corpo com intenção e não permanecer imóveis.

As animações precisam ser realmente conectadas ao controlador de movimento e aos estados do personagem. Não basta criar arquivos de animação sem tocar as faixas em jogo. Não deixar o movimento básico do Humanoid e as faixas customizadas brigarem entre si.

### 15.3 Identidade de movimento por personagem

Não usar o mesmo ciclo de idle, caminhada, corrida, giro ou salto para todos os personagens quando suas proporções e identidades forem diferentes. Criar personalidade visual nos movimentos:

- Jogador Tung Tung Sahur: movimento responsivo, firme e expressivo, mas sem exageros cômicos; postura coerente com a aparência natural pedida.
- Inimigo Nº 2: movimentos mais simples, cautelosos e menos frequentes.
- Inimigo Nº 3: deslocamentos mais confiantes e variados do que o Nº 2.
- Mini Boss Nº 4: postura e deslocamento mais pesados ou ágeis conforme o modelo final; cauda deve participar das animações corporais.
- Boss Final Nº 5: presença mais imponente; asas devem ter ciclos próprios de repouso, abertura, recolhimento e deslocamento aéreo quando a mecânica implementada permitir.

A diferença entre inimigos deve ser percebida mesmo quando estão apenas parados, andando ou mudando de posição. Não reutilizar uma única animação genérica em todos.

### 15.4 Integração e qualidade técnica das animações

- Organizar as animações por personagem e por estado, com nomes claros e uma configuração centralizada de IDs.
- Definir prioridades e pesos coerentes para que Idle, Movement e ações não se sobreponham de forma errada nem congelem membros.
- Fazer blend/transições suaves entre idle, caminhada, corrida, salto, queda, aterrissagem e dash.
- Usar marcadores de animação quando forem úteis para sincronizar sons de passos, aterrissagens e efeitos ambientais; não amarrar esses eventos a temporizadores arbitrários.
- Preparar/carregar os recursos antes do momento crítico para evitar a primeira animação atrasada. Respeitar permissões, propriedade e disponibilidade dos IDs publicados.
- Não usar assets de animação sem licença/verificação, nem publicar referências temporárias ou IDs quebrados.
- Verificar os movimentos em diferentes escalas e proporções: a animação não pode fazer mãos, pés ou tronco atravessarem o chão ou se separarem do corpo.

### 15.5 Aparência final do Tung Tung Sahur

O usuário reenviará uma imagem de referência do personagem. Assim que ela chegar, comparar lado a lado com o modelo atual e ajustar:

- Remover completamente acessórios herdados do avatar padrão; não deixar nenhum item cosmético da conta sobre o modelo customizado.
- Manter somente o Tung Tung Sahur solicitado, sem itens extras não presentes na referência.
- Corrigir rosto/expressão para o aspecto neutro, vazio e natural; remover o sorriso exagerado e os dentes à mostra.
- Alongar um pouco as pernas e aumentar as mãos em proporção, sem deformar articulações ou prejudicar a animação.
- Manter a anatomia estilizada e a silhueta de Tung Tung Sahur reconhecível. Não criar outro personagem.
- Corrigir peso visual, pivôs, materiais, deformações e encaixes em Blender 5.3 instalado no PC físico do usuário, se essa for a melhor ferramenta disponível. O agente também pode escolher outro pipeline adequado.

### 15.6 Câmera de terceira pessoa e legibilidade de movimento

Melhorar a câmera para uma experiência de RPG polida, usando Genshin Impact e outros RPGs de alta qualidade apenas como referências amplas de apresentação, suavidade e legibilidade — sem copiar código, assets ou cenas.

- Manter o jogador e o alvo selecionado visíveis e bem enquadrados quando houver foco em um NPC, sem a câmera virar bruscamente para o lado oposto.
- Fazer a orientação do personagem e a direção do foco visual permanecerem coerentes com o alvo atual, evitando inversões súbitas ao passar de um lado para outro.
- Permitir controle manual da câmera e saída clara do foco, sem travar o jogador em um ângulo ruim.
- Suavizar rotação, distância e altura; evitar tremores, clipping em árvores/estruturas, zoom brusco e mudanças involuntárias de lado.
- Ajustar enquadramento para terreno irregular, saltos e deslocamentos verticais. Não cortar cabeça ou corpo em movimentos comuns.
- Oferecer comportamento consistente em touch/mobile e mouse/teclado; controles e botões não podem se sobrepor à interface.
- Implementar foco opcional e recuperável, não uma câmera que sequestra o controle do usuário. Testar com mais de um NPC próximo e em áreas estreitas da floresta.

### 15.7 IA de navegação e movimentação dos NPCs

A IA atual foi descrita como pouco responsiva e sem uso inteligente do espaço. Melhorar a tomada de decisão de movimentação, respeitando a dificuldade e o território de cada NPC.

- Criar uma máquina de estados clara para patrulhar, observar, detectar o jogador, aproximar-se, manter distância, reposicionar-se, contornar obstáculos, saltar quando a rota/terreno exigir, fazer dash de deslocamento quando apropriado, recuperar e retornar ao território.
- Fazer os NPCs reconhecerem mudanças de altura e a posição vertical do jogador. As animações e decisões de movimentação devem responder a saltos e diferenças de terreno em vez de ficarem olhando para o chão ou repetindo a mesma rota.
- Inimigo Nº 2 deve ter percepção e mobilidade simples; Nº 3, maior variedade e reação; Mini Boss, melhor leitura de espaço; Boss Final, maior variedade de estados e consistência de movimento.
- A dificuldade deve crescer por percepção, velocidade de decisão, variedade e precisão de navegação, não por teletransporte, velocidade injusta ou ações sem pausa.
- Impedir que NPCs fiquem presos em árvores, casas, pedras ou outros personagens. Detectar rota bloqueada e recalcular apenas quando necessário.
- Respeitar limites territoriais e distâncias entre as zonas. Não perseguir o jogador indefinidamente para fora da área configurada.
- Evitar decisões idênticas em todos os NPCs ao mesmo tempo. Introduzir variação controlada e determinística para que testes possam ser reproduzidos.
- Centralizar parâmetros por categoria e documentar como ajustar a dificuldade sem duplicar scripts.

### 15.8 Floresta — preencher clareiras e aumentar a cobertura de pétalas

A revisão visual mais recente apontou áreas vazias na floresta e ausência da referência de pétalas no chão. Corrigir os dois problemas:

- Percorrer o mapa inteiro e identificar clareiras acidentais que parecem falhas de geração. Adicionar árvores e vegetação onde faltam, mantendo intervalos naturais e profundidade.
- Não preencher cada espaço indiscriminadamente: preservar trilhas, clareiras intencionais, áreas de combate, visibilidade do jogador e corredores para a câmera.
- Usar composição por grupos, variação de escala e silhuetas; não repetir árvores idênticas nem criar paredes de troncos ou copas coladas.
- Implementar a referência de muitas pétalas Sakura espalhadas pelo chão em **quase toda a floresta**, com variação natural de quantidade, orientação, escala e agrupamento. A cobertura deve ser claramente perceptível, não algumas pétalas isoladas.
- Dar continuidade visual às pétalas em caminhos e áreas abertas, mas reduzir onde possam prejudicar a leitura do spawn, interações, colisões ou navegação. O usuário quer chão rico em pétalas, não um piso liso e vazio.
- Priorizar cobertura estática eficiente por malhas agrupadas, conjuntos reutilizáveis e/ou materiais/texturas adequadas. Não criar milhares de Parts independentes nem simular todas as pétalas do chão com partículas móveis.
- Reservar ParticleEmitters para pétalas no ar e efeitos temporários; ajustar taxa, lifetime, distância e qualidade por dispositivo. A orientação oficial do Roblox recomenda manter a taxa de emissão tão baixa quanto possível, especialmente para mobile.
- Dividir vegetação e cobertura em setores compatíveis com StreamingEnabled, com variação de detalhe por distância. Não criar hierarquias gigantes carregadas de uma vez.
- As pétalas devem seguir o relevo sem flutuar, atravessar o chão, bloquear colisão ou causar custo excessivo. Fazer QA visual em ângulos próximos, médios e distantes.

### 15.9 Pesquisa independente e liberdade criativa ampliada

O Antigravity deve pesquisar e estudar técnicas atuais por conta própria, além das fontes já citadas neste arquivo. Não depender somente desta especificação nem de uma lista fornecida pelo usuário.

- Consultar documentação oficial atual do Roblox, changelogs quando relevantes, exemplos recentes e referências técnicas confiáveis.
- Comparar alternativas de rigging, animação, movimentação, câmera, navegação, otimização, modelagem e distribuição de vegetação antes de escolher uma solução.
- Fazer pequenos protótipos para reduzir risco e validar a abordagem na versão real do Studio/engine disponível.
- Usar Blender 5.3 local, ForgeGUI ou outra ferramenta caso melhore o resultado; verificar o que está realmente instalado/conectado antes de afirmar que foi usado.
- O agente está autorizado a sugerir **e implementar melhorias adicionais** que não foram pedidas explicitamente, desde que ajudem a tornar o jogo mais bonito, fluido, divertido, acessível ou estável e não contrariem requisitos essenciais.
- Mudanças criativas de baixo risco podem ser implementadas e documentadas. Mudanças que alterem identidade central, história, progressão, monetização, dados do jogador ou sistemas já aprovados devem ser apresentadas antes de substituir a decisão existente.
- Não parar depois de uma pequena mudança cosmética. Entregar um conjunto substancial, testado e bem integrado, sem fazer uma reescrita arriscada de tudo.

### 15.10 Validação e critérios de conclusão desta rodada

- [ ] Todos os personagens e inimigos relevantes foram auditados quanto a rig, Animator e articulações.
- [ ] Jogador e NPCs possuem animações funcionais de idle e locomoção; nenhum modelo permanece completamente imóvel quando deveria se mover.
- [ ] Saltos, quedas, aterrissagens e dashes de deslocamento apresentam transições coerentes.
- [ ] Os personagens têm personalidades de movimento perceptivelmente diferentes.
- [ ] O Tung Tung Sahur não herda acessórios do avatar padrão e corresponde à nova referência de rosto e proporções.
- [ ] A câmera mantém enquadramento estável e não inverte o foco de forma brusca.
- [ ] NPCs navegam, detectam bloqueios e reagem ao relevo sem ficar presos ou abandonar o território.
- [ ] Clareiras acidentais foram preenchidas sem exagero e as pétalas estão distribuídas em quase toda a floresta.
- [ ] Pétalas e vegetação têm custo compatível com Android; nenhuma melhoria foi aprovada só por aparência em preview.
- [ ] Foram feitos testes em Studio, com vários NPCs ativos, além de verificação em Android quando o dispositivo estiver disponível.
- [ ] Falhas, limitações e testes não realizados estão descritos com honestidade.

**Importante sobre o material de referência:** o criador enviará novamente a imagem do Tung Tung Sahur, a imagem de pétalas no chão e os vídeos de referência de movimento. Assim que forem anexados, o agente deve inspecioná-los no contexto completo e atualizar as decisões visuais/de locomoção. Não alegar que viu referências ainda não recebidas.

### 15.11 Referências de combate e apresentação cinematográfica

Os vídeos que o criador reenviar também devem ser analisados como referências de **ritmo, fluidez, velocidade percebida, enquadramento, leitura visual, continuidade de movimento, sensação de impacto e progressão de combos estilizados**. Não ignorar essa parte dos vídeos.

- O combate deve transmitir energia, rapidez e precisão de videogame de ação/RPG, sem ficar travado, lento ou com movimentos repetidos.
- Em termos de animação e deslocamento de jogo, sequências de combo devem ter continuidade visual e avanço direcional convincente: o personagem acompanha o foco do confronto e progride para a frente quando a ação pede, em vez de executar toda a sequência parado no mesmo lugar.
- A orientação do personagem e a câmera devem acompanhar o alvo de forma estável, evitando que a ação visual pareça direcionada para o lado oposto.
- Preservar controle responsivo, janelas claras de entrada, recuperação, aterrissagem e transições entre solo e ar. Os vídeos definem a sensação desejada; o agente deve estudar e propor uma implementação própria compatível com o projeto.
- A apresentação deve ser estilizada e própria do universo do jogo, sem copiar animações, assets ou coreografias protegidas de outros títulos.

### 15.12 Elevação de qualidade dos VFX de todo o elenco

Revisar os efeitos atuais do jogador, de **cada tipo de inimigo, Mini Boss e Boss Final**. Não considerar os VFX concluídos só porque existem partículas básicas.

- Dar a cada personagem uma assinatura visual reconhecível, coerente com sua madeira, flores, energia, personalidade, raridade e nível de ameaça. Não reutilizar o mesmo pacote visual com apenas troca de cor.
- Criar acabamento em camadas: forma/núcleo visual legível, rastro ou movimento, partículas secundárias, resposta de impacto e dissipação limpa. Cada efeito deve ter silhueta e timing próprios.
- Melhorar especialmente a qualidade percebida dos efeitos em movimento: rastros elegantes, transições suaves, partículas bem distribuídas, boa leitura em câmera próxima e ausência de explosões visuais sem propósito.
- Sincronizar visualmente os efeitos com as animações e eventos do jogo, evitando efeitos que apareçam atrasados, continuem depois da ação ou se separem do personagem.
- O jogador deve ter VFX próprios para movimentação e habilidades; cada família de inimigos deve ter identidade distinta; Mini Boss e Boss Final devem ter presença visual progressivamente mais marcante.
- Pesquisar técnicas atuais de VFX no Roblox e testar soluções próprias. Não depender apenas de fumaça, partículas padrão ou um único efeito genérico.
- Manter a tela legível: efeitos não podem esconder o personagem, o alvo, os indicadores importantes ou o cenário. Implementar níveis de qualidade e redução inteligente por distância/dispositivo, sem destruir a identidade visual em Android.
- Medir custo de partículas, transparências, emitters, luzes e objetos temporários; reutilizar e limpar recursos. Preferir qualidade visual obtida por composição e timing, não por quantidade indiscriminada.

### 15.13 Critério de interpretação e ausência de bloqueio criativo

Esta ordem não limita o agente a corrigir apenas rigs, locomoção ou floresta. Os vídeos de combate fazem parte das referências desta rodada e devem orientar a apresentação e a sensação do sistema. O agente pode sugerir e implementar melhorias adicionais coerentes com a visão do jogo, respeitando estabilidade, desempenho, direitos de uso, identidade dos personagens e as regras de publicação já definidas.
