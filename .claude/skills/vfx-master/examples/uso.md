# Exemplos de uso da Skill

## Criar
> Use a vfx-master. Quero refazer o contato da Investida Vulcânica. Mantenha dano, animação e preparação. Mostre a ficha antes de programar.

Esperado: lê mapa, auditoria e a habilidade; pesquisa; entrega ficha; espera aprovação; só então edita.

## Diagnosticar sem alterar
> Use a vfx-master e avalie a Esfera de Lava. Não mude nada.

Esperado: roda a auditoria, preenche a avaliação e marca como **NV** o que exige ver o jogo. Veja `avaliacao-lavaorb.md`.

## Otimizar
> Use a vfx-master: a Chuva de Magma trava no celular com quatro jogadores.

Esperado: mede primeiro, aponta a causa, propõe poucas mudanças, mede de novo. Sem aparelho, diz que não mediu nele.

## Não deve ativar
> Aumente o dano da Esfera de Lava em 10%.

É balanceamento. A Skill não é necessária.

## Teste de conhecimento
Pergunte e confira:

| Pergunta | Resposta correta |
| --- | --- |
| Posso usar 300 partículas/s num emissor no celular? | Não: o guia informa 100/s no celular |
| Uso `SavedQualityLevel` para a versão leve? | Não em código novo; a documentação desaconselha |
| `Glass` distorce o fundo no celular? | Não há refração em celular |
| Desligar Highlight libera a vaga? | Não; é preciso destruir |
| Quem decide o dano? | O servidor |
| Forma esférica em Attachment? | Não funciona corretamente; usar peça |
