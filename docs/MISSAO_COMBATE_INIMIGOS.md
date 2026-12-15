# Missão: combate, IA e VFX dos inimigos (estado em 15/12/2026)

Leia também: `AGENTS.md` e a Skill `.claude/skills/vfx-master/SKILL.md`.
Branch: `v45-combate-inimigos`. Base comum: `src/server/EnemyAbilities.luau`. Habilidades da Sakura: `src/server/EnemyAbilitiesSakura.luau`. Efeitos: `src/client/EnemyAbilitiesFX/` (FXSakura, FXSakuraMini). Estados (ácido etc.): `src/client/StatusEffectsFX.client.luau`. Configuração: `CombatConfig.ENEMIES`.

## Regras do criador (obrigatórias)
- Comunicação: economizar tokens ao extremo. Sem relatórios nem mensagens de progresso. Ao terminar uma etapa, escrever só `CONCLUIDO`.
- **A cada 2 habilidades concluídas: parar e perguntar exatamente "As duas habilidades ficaram boas? Posso continuar?"** Não implementar mais nada enquanto espera.
- Nada genérico. Não recolorir o mesmo efeito. Cada inimigo com identidade visual e comportamental própria. Pesquisar referências.
- Não inventar API. Não afirmar teste visual que não foi feito. O servidor decide o dano; o cliente desenha.
- Preservar o que não foi pedido. Corrigir bugs na origem. Limpar efeitos (nada acumula). Pensar em celular.
- IA: avançar/recuar, dash, saltos, combos coerentes, não repetir habilidade, não atacar o ar, acompanhar o jogador no chão e no ar sem trapacear.
- Não lançar o jogador para fora do território do chefe.
- Créditos: Meshy até 200 só se realmente necessário (ou modelo próprio no Blender). Tripo: só P1.0 Smart, nunca P2.0. Dragão do boss do Inferno: máximo 30 créditos (Meshy/Tripo).
- Publicação no Roblox é manual. "Salvar" o lugar no Studio é permitido (não publica).

## Fluxo de teste que funciona
1. `rojo build default.project.json -o <scratchpad>/vNN.rbxlx`, abrir o arquivo no Studio (open_place), testar em Play.
2. Sincronizar no lugar do criador (place 111584789200638): gerar um .rbxm só com os scripts alterados, copiar para `%LOCALAPPDATA%\Roblox\Versions\<versão>\content\`, abrir o lugar e usar `game:GetObjects("rbxasset://arquivo.rbxm")` para atualizar os Source. Conferir com loadstring e salvar (save_place).
3. O lugar do Studio tinha código fora do Git, já incorporado no commit `8427f82`. Antes de sincronizar, conferir se ninguém mudou o Studio de novo.
4. Diagnóstico: o atributo `Workspace.EnemyAbilityDiag` (JSON) guarda usos, acertos, erros e cancelamentos de cada habilidade.
5. Teleportar o jogador para outras regiões falha: um portão o devolve à Sakura. Nesse caso, mover o CFrame a cada 0,1 s.

## Feito
- Esfera de Lava/Chuva de Magma: projétil não some mais no fim da trava.
- Voo dos chefes rigados: o golpe acompanha o alvo, o chefe se move enquanto golpeia e não ataca o ar.
- Sakura N.2 "Broto Rodopiante": Giro de Pétalas e placa com nível.
- Sakura N.3 "Guardião de Casca": Flor Predatória. Ácido refeito em 15/12: gota viscosa, contaminação no chão e placas no corpo.
- Mini boss N.4: chicote da cauda removido. Agarrão com cauda contra árvore (derruba e a árvore renasce) e Corte Duplo em X.
- **Aguardando avaliação do criador**: ácido refeito + as 2 habilidades do mini boss.

## Próximas etapas (na ordem; parar a cada 2 habilidades)
### Sakura — Boss final (Rei Sakura, FinalBoss_N5, rig clássico)
1. **Tornado de Pétalas:** volume, puxa e carrega o jogador com força e rotação reais e explode em pétalas.
2. **Execução aérea:** teleporta atrás e lança o jogador para cima. A 12–15 studs, teleporta acima e o arremessa ao chão: chão quebra, fragmentos, árvores podem cair. Sem sair do território. IA muito melhor.

### Vulcão (rigados E01–E04, `SkinnedEnemyAI` + `EnemyMoves`)
3. **Fraco (E01):** investigar a animação lenta. **Espinhos de Magma**, com aviso justo antes de surgirem (inclusive debaixo do jogador).
4. **Segundo (E02):** corrigir a espada que sai da mão.
   - **Combustão Azul:** fogo azul próprio no corpo e na espada; queima ao acertar; passa ao jogador se ele chegar perto; deixa rastro no chão.
   - **Parede de Fogo:** acumula fogo na lâmina e lança uma onda alta, com volume.
5. **Mini boss (E03):** sincronizar ataques e VFX.
   - **Meteoro** médio que intercepta o jogador no ar.
   - **Execução aérea:** só contra jogador voando.
   - **Fênix de Fogo:** troca a espada por um arco; a fênix persegue por 6 s. Se acertar, explosão. Se não, esfera da boca. Se a esfera errar, 10 flechas sobem a 20 studs e caem.
   - Controle de arena e fúria abaixo de 50% (cabeça e espada em chamas, erros deixam fogo, acertos queimam).
6. **Boss (E04):**
   - **Sol Cruel** (inspirado em Escanor).
   - **Dragão Serpentino:** agarra com a cauda e lança para cima; 50%: dragão engole, ou 50%: esfera de fogo da boca.
   - Não implementar a "terceira habilidade" duplicada sem confirmar.

### Inferno (E05–E10)
7. **1º inimigo:** Espada Lançada + Corte Sombrio em X; Espada Abissal Gigante (uma ou duas espadas 5x, fogo negro).
8. **2º inimigo:** Combo de Execução Aérea (quique e 10 cortes na tela); Compressão Gravitacional (roxa).
9. **3º inimigo:** corrigir ataques e voo.
   - **Fenda Dimensional:** mãos (usar `FXModels/AbyssHand`) puxam o jogador, que sai por um portal com MALDIÇÃO.
   - **Corrente Sombria + Corte Colossal:** o inimigo fica 4x maior.
   - **Maldição Abissal:** chama sombria, menos velocidade e defesa.
10. **Mini boss:**
    - **Domínio Gravitacional**.
    - **Espadas Gravitacionais:** espadas do chão com esgrima própria; o jogador pode rebatê-las.
    - **Voo gravitacional**.
    - **Estrela Colossal:** 4 golpes formam uma estrela e depois uma supernova.
11. **Boss:** corrigir estátuas flutuando e o boss afundando no chão.
    - **Ilusão do Trono:** maldição de -26% de voo, -30% de defesa e -25% de ataque, visível na interface.
    - **Ultimate Estrela Negra:** Marte, câmera cinematográfica.
    - **Dragão do Abismo aos 60%:** modelo do criador em `Downloads/dragon creature 3d model.glb`. Avaliar e rigar; rugido; bafo de fogo negro; barra de vida própria; morte própria; montaria ou voo separado.
    - **Corte Negro em X**, diferente dos outros.

### Controles do jogador
12. **Remover o botão Foco** e implementar Shift Lock (Shift no PC; bolinha branca no celular; mira se ajudar). O botão está em `SantuarioHUD` (`LockBtn`) e nos controles.
13. **Impulso de voo:** 3x a velocidade por alguns segundos, com vento e sensação real de velocidade. Os inimigos voadores também ganham impulso.
14. **Remover os botões Subir/Descer** (UpBtn/DownBtn).
15. Testes de integração e revisão geral.

## Exigências técnicas
Arquitetura compartilhada (já iniciada em EnemyAbilities), diagnóstico, testes, chefes que mudam de estratégia (não só de números), validação técnica, visual e de gameplay, limpeza de efeitos, limites de arena e cliente/servidor corretos.
