# VFX MASTER — instalação, uso e atualização

## Onde fica

| Caminho | Papel |
| --- | --- |
| `.claude/skills/vfx-master/` | **Base única.** Claude Code lê direto |
| `.agents/skills/vfx-master/` | Carregador do Codex. Aponta para a base; não repete conteúdo |

Não há link simbólico, pois falha com frequência em Windows e OneDrive. Não copie a base para outra pasta.

## Claude Code

1. Abra o projeto pela raiz do repositório. Skills de projeto carregam sozinhas.
2. Digite `/vfx-master` seguido do pedido, ou peça normalmente: "use a vfx-master e avalie a Esfera de Lava".
3. Se não aparecer, abra uma nova sessão. `/reload-skills` é a alternativa na mesma sessão.

## Codex

1. Abra o Codex na raiz do repositório. Ele procura `.agents/skills` da pasta atual até a raiz.
2. Digite `$vfx-master` e o pedido, ou escolha em `/skills`.
3. Se não aparecer, reinicie o Codex.

Desde a versão 0.176.0, a lista inicial do Codex CLI mostra só o nome da Skill. Cite `$vfx-master` para garantir.

## Compartilhar

Envie as duas pastas no mesmo commit. Outra pessoa recebe ambas ao atualizar o repositório. Alteração de conhecimento é feita só na base.

## Conferir

```powershell
node .claude/skills/vfx-master/scripts/validate-skill.mjs
```

```powershell
node .claude/skills/vfx-master/scripts/check-apis.mjs
```

```powershell
node .claude/skills/vfx-master/scripts/audit-vfx.mjs --ability LavaOrb
```

O primeiro confere estrutura, o segundo consulta a documentação oficial, o terceiro lê o jogo sem alterar nada. Todos usam Node 18 ou mais novo, sem instalação.

## Atualizar

Siga "Como evoluir a base" em `references/sources.md`. Exemplos de pedido em `examples/uso.md`. Resultado da primeira entrega em `ENTREGA.md`.
