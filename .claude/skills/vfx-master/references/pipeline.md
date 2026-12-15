# Pipeline em 14 etapas

Não escreva código antes da etapa 8. Em ajuste pequeno, declare quais etapas foram puladas e por quê.

| # | Etapa | Saída obrigatória | Só avance se |
| --- | --- | --- | --- |
| 1 | Personagem e identidade | Arma, corpo, mundo, habilidades vizinhas | Sabe o que a torna única |
| 2 | Referências | 3–5 fontes vistas; princípio de cada uma | Tem algo a aprender e algo a evitar |
| 3 | Conceito | Frase, assinatura, paleta, silhueta | Passa no teste de identidade |
| 4 | Composição | Camadas e hierarquia em cada fase | Existe um foco por fase |
| 5 | Animação | Linha do tempo com clipe, dano, câmera | Dano cai dentro do contato |
| 6 | Interações | Chão, alvo, ar, parede, outros jogadores | Alvo aéreo tem versão |
| 7 | Viabilidade | Técnica real por camada + versão leve | Nenhuma API duvidosa |
| 8 | Arquitetura | Eventos, dados, limpeza, recursos, orçamento | Sabe quem destrói cada coisa |
| 9 | Desenvolvimento | Bloco → contato → camadas → acabamento | Cada passo foi visto em jogo |
| 10 | Testes | Visual e funcional registrados | Sem erro no console |
| 11 | Otimização | Medida antes/depois | Dentro da meta ou desvio justificado |
| 12 | Revisão | `templates/avaliacao.md` | Sem eliminatório |
| 13 | Refinamento | Lista curta das maiores falhas | Duas rodadas no máximo sem novo olhar |
| 14 | Validação final | Regressão, limpeza, relatório honesto | Usuário avaliou, quando combinado |

## Etapa 9 em detalhe

1. **Bloco:** peças simples cinzas, tempo certo, câmera certa. Se não funciona aqui, partícula não salva.
2. **Forma final:** malha, lâmina, criatura ou objeto protagonista.
3. **Contato:** um quadro forte, reação do alvo e do chão.
4. **Fluxo e corpo:** Beam, Trail, flipbook.
5. **Saída:** resíduo e limpeza.
6. **Som e câmera.**
7. **Detalhe:** só o que o olho sente falta.

## Onde escrever

- Número de balanceamento: `EvoAbilities.luau`, apenas se o pedido incluir.
- Etapas e dano: `RUN.<Id>`, apenas se o pedido incluir.
- Visual: módulo do mundo, em `FX["<Id>:etapa"]`. Comece por `examples/handler-habilidade.luau`.
- Textura nova: fonte em `assets/vfx`, envio autorizado, ID registrado.
- Malha nova: fonte e script gerador em `tools/blender` ou `assets/blender`.

Trabalhe em uma cópia do handler antigo só durante a edição; não deixe versão morta no arquivo.

## Plano de falha

Para cada recurso externo responda: e se a textura não carregar, a malha falhar, o osso não existir, o alvo sumir, o evento final se perder? A habilidade deve continuar legível e limpa.

## Custo externo

Geradores de modelo e imagem podem consumir créditos. Não use sem autorização e limite explícitos. Prefira Blender, malhas existentes e texturas próprias.

## Testes visuais mínimos

Capturas nos tempos: preparação, pouco antes do contato, contato, +0,1 s, +0,5 s, fim. Em cada uma: câmera do jogador, lateral, qualidade mínima. Veja em tons de cinza. Compare com a habilidade vizinha.

## Entrega

Informe arquivos alterados, conceito, testes feitos, medição, limites conhecidos e o que falta validar em aparelho real. Não faça commit, merge ou publicação sem pedido.
