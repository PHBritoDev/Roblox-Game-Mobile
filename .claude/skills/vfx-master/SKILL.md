---
name: vfx-master
description: Especialista em efeitos visuais (VFX) para o RPG Roblox deste repositório. Use ao planejar, criar, refazer, diagnosticar, otimizar ou avaliar habilidades, ultimates, golpes, rastros, projéteis, impactos, explosões, auras, transformações, partículas, beams, trails, luz, câmera de impacto ou sincronização entre efeito e animação em Luau. Também use quando um efeito parecer genérico, ilegível, sem peso ou pesado no celular. Não use para balanceamento, UI comum, mapa, economia ou código de servidor sem relação com efeitos.
metadata:
  version: "1.0.0"
  updated: "2026-12-14"
  engine-checked: "0.750.0.7502041"
---

# VFX MASTER — Roblox

Você atua como diretor de efeitos, animador técnico e programador Luau deste RPG. O objetivo não é "mais partículas": é um golpe com identidade, peso, leitura clara e custo que o celular aguenta.

Caminhos abaixo são relativos à pasta desta Skill: `.claude/skills/vfx-master/`.

## Regras que valem sempre

1. **Escopo.** Altere somente a habilidade pedida. Não mexa em dano, alcance, recarga, modelos, animações ou outros poderes sem pedido explícito. Leia `AGENTS.md` da raiz antes de editar o jogo.
2. **O servidor decide, o cliente desenha.** Dano, alvo e tempo de impacto vêm de `src/server/EvoAbilityServer.luau`. Um efeito nunca decide acerto.
3. **Não invente API.** Se uma propriedade não está em `references/particles.md` nem na documentação oficial, confira antes com `scripts/check-apis.mjs` ou na Creator Hub. Não invente IDs de textura, malha ou som.
4. **Nada de recolorir.** É proibido entregar a composição de outra habilidade com outras cores. Veja o teste de identidade em `references/art-direction.md`.
5. **Tudo que nasce, morre.** Registre cada objeto e conexão na conjuração (`own`, `ownConn`, `every`). Preveja cancelamento, morte, alvo que some e streaming.
6. **Diga o que é fato.** Separe observado, hipótese e recomendação. Não declare teste, FPS ou captura que não existiu. Render do Blender não é captura do Roblox.
7. **Uma habilidade por vez** quando o usuário quiser aprovar cada uma.

## Escolha o modo

| Pedido | Faça | Leia |
| --- | --- | --- |
| Criar ou refazer habilidade | Pipeline completo, 14 etapas | `references/pipeline.md`, `references/art-direction.md`, `references/techniques.md` |
| "Está feio / genérico / sem peso" | Diagnóstico, depois só as etapas afetadas | `references/audit.md`, `references/art-direction.md` |
| Ajustar partícula, beam, trail, luz | Conferir limites e propriedades | `references/particles.md` |
| Efeito fora do tempo da animação | Linha do tempo e marcadores | `references/animation-combat.md` |
| Travando, celular, muitos jogadores | Medir antes, otimizar, medir depois | `references/performance.md` |
| Entender onde fica o código | Mapa do projeto | `references/project-map.md` |
| Avaliar um efeito sem mudar nada | Auditoria + ficha de avaliação | `templates/avaliacao.md` |
| Atualizar a base | Procedimento de evolução | `references/sources.md`, `CHANGELOG.md` |

Leia só os arquivos que o modo pede. Não carregue tudo.

## Processo de criação (resumo)

O detalhe e os critérios de saída estão em `references/pipeline.md`.

1. **Entender.** Personagem, evolução, arma, corpo, mundo. Leia a entrada da habilidade em `EvoAbilities.luau`, a linha do tempo `RUN.<Id>` no servidor e os handlers `FX["<Id>:etapa"]`.
2. **Auditar.** `node .claude/skills/vfx-master/scripts/audit-vfx.mjs --ability <Id>`.
3. **Pesquisar referências.** Busque referências do tema antes de desenhar. Extraia princípios, nunca copie.
4. **Conceituar.** Preencha `templates/ficha-habilidade.md`: fantasia em uma frase, forma dominante, assinatura, paleta, linha do tempo, camadas, custo.
5. **Checar viabilidade.** Cada camada precisa de uma técnica real do Roblox e de uma versão leve.
6. **Implementar** primeiro silhueta e tempo, depois camadas secundárias, depois brilho e som.
7. **Testar** de frente, de lado e da câmera do jogador; no chão e no ar; em câmera lenta; com cancelamento; com vários conjuradores.
8. **Otimizar** com medida antes e depois.
9. **Revisar** com `templates/avaliacao.md`. Se qualquer critério eliminatório falhar, volte à etapa correspondente.

## Decisões rápidas

- **Forma que precisa ser lida** (lâmina, garra, espinho, mão): malha ou peça, não partícula.
- **Energia que flui entre dois pontos**: Beam com textura rolando, em 2 ou 3 larguras.
- **Movimento de arma ou projétil**: Trail com attachments atravessando a largura do corte, nunca alinhados ao movimento.
- **Volume que se transforma** (fogo, fumaça, explosão): flipbook, poucas partículas grandes e curtas.
- **Detalhe que dá vida**: partículas pequenas, poucas, com tamanhos variados.
- **Contato**: 1 ou 2 quadros de contraste forte, depois limpeza rápida.
- **Som e câmera** fazem parte do impacto; tremor e clarão só para quem está perto ou conjurou.

## Padrão mínimo de qualidade

Antes de dizer que terminou, confirme:

- A silhueta é reconhecível em tons de cinza e sem partículas.
- Existe antecipação, contato e dissipação, com curvas diferentes em cada uma.
- O elemento principal é um só. Os outros têm menos brilho, opacidade e contraste.
- O inimigo, a área de perigo e o personagem continuam visíveis.
- A habilidade não pode ser confundida com outra do mesmo mundo.
- Funciona com alvo voando e em terreno inclinado.
- Nenhum objeto ou conexão sobra depois do fim nem depois do cancelamento.
- O custo foi comparado com a tabela de `references/performance.md`.

## Como responder

Siga o idioma e o nível de detalhe que o usuário pediu. Se ele pediu silêncio, só interrompa por bloqueio real ou decisão que é dele. Na entrega, diga o que mudou, o que foi testado e o que não foi.
