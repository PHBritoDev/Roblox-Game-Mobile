# Partículas, Beams, Trails, luz e pós-processamento

Propriedades conferidas na documentação e na engine 0.750 em 2026-12-14. Códigos `S..` apontam para `sources.md`. "Observado" = visto no nosso Studio, sem garantia oficial.

## ParticleEmitter

Limites oficiais (S01, S02):

| Item | Valor |
| --- | --- |
| Emissão por emissor | até 400 partículas/s; **100/s no celular** |
| Vida | até 20 s (valores maiores são limitados internamente) |
| Flipbook | até 30 quadros/s; grades 2×2, 4×4, 8×8 ou `Custom` com 1 a 64 colunas/linhas |
| Emissor em Attachment | formas `Sphere` e `Cylinder` não funcionam corretamente; use uma BasePart |
| `Emit(n)` | 16 se o número for omitido |

A engine aceita `Rate = 5000` sem erro, mas isso não significa que emita 5000. O guia não diz se o teto vale para `Emit()`; trate como questão aberta e meça.

### O que cada grupo controla

| Objetivo | Propriedades |
| --- | --- |
| Forma da nuvem | `Shape`, `ShapeStyle`, `ShapeInOut`, `ShapePartial`, `EmissionDirection`, `SpreadAngle` |
| Movimento | `Speed`, `Drag`, `Acceleration`, `VelocityInheritance`, `LockedToPart` |
| Leitura de velocidade | `Orientation = VelocityParallel` + `Squash` positivo (estica na vertical) |
| Anel ou poeira deitada | `Orientation = VelocityPerpendicular` |
| Brilho | `LightEmission` (0 normal, 1 aditivo), `LightInfluence = 0`, `Brightness` |
| Profundidade | `ZOffset` em studs: positivo aproxima da câmera sem mudar o tamanho na tela |
| Vida da forma | `Size`, `Transparency`, `Color`, `Squash` ao longo da vida |
| Câmera lenta | `TimeScale` de 0 a 1 |
| Animação | `FlipbookLayout`, `FlipbookMode`, `FlipbookFramerate`, `FlipbookStartRandom`, `FlipbookBlendFrames` |

`Brightness` só escala a luz quando `LightInfluence` é 0. Com `Instance.new`, `LightInfluence` nasce 0; no Studio, nasce 1.

`VelocitySpread` está obsoleta. Use `SpreadAngle`.

### Receitas de base

Ajuste ao conceito. São pontos de partida, não presets para colar em toda habilidade.

| Papel | Vida (s) | Quantidade | Observação |
| --- | --- | --- | --- |
| Núcleo do contato | 0,08–0,18 | 1–3 | Grande, quase branco, some antes do resto |
| Faísca | 0,2–0,5 | 8–20 | `VelocityParallel`, `Drag` 3–6, tamanhos variados |
| Estilhaço | 0,5–0,9 | 4–10 | Gravidade em `Acceleration`, rotação |
| Corpo de fogo/fumaça | 0,4–1,2 | 4–12 | Flipbook `OneShot`, `FlipbookStartRandom = false` |
| Brasa/pétala/poeira | 1–2,5 | 5–15 | Lenta, pouco contraste, última a sair |
| Convergência | 0,3–0,7 | baixa | `Speed` negativa ou `ShapeInOut = Inward` |

### Curvas

- Tamanho nunca linear: abre rápido e desacelera.
- Transparência: entra em até 10% da vida e sai em curva. Evita estalo ao nascer e morrer.
- Cor segue temperatura ou matéria: núcleo claro, corpo saturado, resto dessaturado.
- Varie velocidade e vida com `NumberRange`. `NumberRange` exige mínimo ≤ máximo.

### Flipbook

- `OneShot`: a duração vem da vida da partícula; `FlipbookFramerate` não se aplica.
- `Loop` com `FlipbookStartRandom` evita que todas as chamas pisquem juntas.
- `FlipbookFramerate = 0` com início aleatório vira "sorteio de variações" de uma folha.
- A textura deve ser múltiplo exato da grade. Se falhar, leia `FlipbookIncompatible`.
- Deixe espaço transparente entre quadros; mipmap mistura bordas.
- Com pouca memória, o cliente desliga flipbooks sozinho. O primeiro quadro precisa ser aceitável parado.

## Beam

- Precisa de dois Attachments. `CurveSize0/1` seguem o eixo X de cada Attachment.
- `Segments` padrão 10. Cor e transparência precisam de segmentos suficientes: pelo menos o número de pontos menos 1.
- `TextureSpeed` em ciclos por segundo; negativo inverte. `TextureMode.Stretch` repete `TextureLength` vezes no total; `Wrap`/`Static` repetem por studs.
- `SetTextureOffset()` reinicia ou controla a fase da textura.
- `ZOffset` evita briga entre Beams sobrepostos.
- O motor mantém os segmentos em todos os níveis de qualidade (S04): segmentos demais custam em qualquer aparelho.

**Energia com volume:** três Beams no mesmo eixo. Halo largo e fraco; corpo colorido com textura rolando; núcleo fino quase branco. Larguras 100% / 45% / 12%, velocidades diferentes. Afine as pontas pela transparência.

## Trail

- A fita nasce entre os dois Attachments. A distância entre eles é a largura.
- **Observado:** se os Attachments ficarem na direção do movimento, a fita some de perfil. Atravesse a largura do corte.
- `WidthScale` (0 a 1) afina a cauda. `MaxLength = 0` significa sem limite. `Lifetime` de 0,01 a 20; padrão 2.
- `MinLength` controla quantos segmentos nascem em movimento lento.
- Ative somente na janela do golpe. `Enabled = false` deixa a cauda terminar; `Clear()` apaga na hora.
- Corte curto: 0,08–0,2 s. Projétil: 0,2–0,5 s.

## Luz

- **Observado na engine 0.750:** `PointLight.Range = 500` volta 120. Material antigo pode citar 60.
- Nossas habilidades usam no máximo 60 e sem sombra. Mantenha `Shadows = false`.
- Uma luz por impacto basta. Ela deve cair mais rápido que o efeito.
- `light` não substitui o brilho da textura; ela liga o efeito ao cenário.

## Highlight

- Limite de 255 simultâneos por cliente (S05). **Um Highlight desligado ainda ocupa vaga:** destrua.
- `DepthMode = Occluded` evita atravessar paredes.
- **Observado:** preenchimento forte lava as cores do modelo. Prefira contorno e preenchimento quase transparente.

## Pós-processamento

Disponíveis: Bloom, Blur, ColorCorrection, DepthOfField, SunRays, ColorGrading (S06).

- Em `Lighting` afeta quem recebe aquele objeto; criado no cliente, só ele vê. Em `Camera`, só o jogador local.
- `ColorGradingEffect` só vale em `Lighting`, e vários não se combinam. Não use como efeito de golpe.
- `ColorCorrection` é a ferramenta de impacto: até 0,15 s para choque, depois curva de saída.
- Não existe shader de tela personalizado. Inversão real de cores não é um recurso direto; aproxime com contraste, saturação e silhueta.
- Nunca altere propriedades globais de Lighting em golpe comum: a região grava nelas o tempo todo.

## Planos e texturas

| Precisa de | Use | Atenção |
| --- | --- | --- |
| Textura sempre de frente | BillboardGui | `LightInfluence = 0`, `Brightness` > 1 |
| Textura orientada no espaço | Peça fina + SurfaceGui (`VFXKit.plane`) | `MaxDistance`: a documentação cita padrão 1000; `Instance.new` devolveu 0 (sem limite). Defina explicitamente |
| Forma 3D com fluxo | MeshPart + textura, ou Beam curvo | `AlphaMode.Transparency` com `Transparency ≥ 0,02` dá borda suave (S07) |
| Chão | Plano com raycast e normal | Deslocar pela normal para não brigar com o piso |

Textura em escala de cinza sem alfa fica boa com `LightEmission = 1`, pois o preto desaparece.

## Malha editável

- Orçamento de memória rígido no cliente e ilimitado no servidor e no Studio (S09). **Testar só no Studio não prova que funciona no celular.**
- Em jogo publicado, é preciso ligar "Allow Mesh / Image APIs".
- Uma malha, vários `MeshPart` com o mesmo `Content`. **Observado:** cerca de dez malhas próprias esgotaram o orçamento no nosso teste.
- Se a malha não vai mais mudar, converta com `AssetService:CreateDataModelContentAsync()` e destrua a editável.
- Sempre tenha alternativa sem malha editável: as chamadas podem falhar.
