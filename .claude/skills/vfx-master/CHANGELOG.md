# Histórico

Formato: versão, data, o que mudou, por quê, fonte.

## 1.0.0 — 2026-12-14

- Primeira versão: processo, mapa do projeto, auditoria, partículas, técnicas, direção artística, animação, desempenho, fontes.
- Motivo: criar base única para Claude Code e Codex antes de novas implementações.
- Estado do jogo auditado: commit `ee7282f`, ramo `v44-ondas-r`. Nenhum arquivo do jogo foi alterado.
- Engine conferida: 0.750.0.7502041.
- Descobertas que mudam a prática atual: teto móvel de 100 partículas/s por emissor (S01); desaconselhado usar `SavedQualityLevel` (S04); `Glass` sem refração em celular (S20); Highlight com 255 vagas, ocupadas mesmo desligado (S05).
- Não verificado: custo em celular real, orçamento de malha editável por aparelho, qualidade das respostas em uso real.
- Carregamento confirmado: Claude Code 2.1.346 e Codex CLI 0.177.4.
