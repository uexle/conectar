# Revisão da plataforma — material de origem

Os três relatórios e o desenho das telas pendentes que deram origem à [revisão da plataforma](../../../docs/product/roadmap.md#revisão-da-plataforma), trazidos do claude.ai em 2026-10-21.

**Não é canônico.** Esta pasta registra a análise do momento: números, arquivos e o porquê de cada etapa. A numeração de ondas não é a fila vigente. Em conflito valem, nesta ordem, o [roadmap](../../../docs/product/roadmap.md), os [ADRs](../../../docs/architecture/decisions/), [behavior.md](../../../docs/product/behavior.md) e [style.md](../../../docs/reference/style.md). As telas da V1.0 já construídas vivem no código e nesses canónicos; as pranchetas HTML e os PNG correspondentes saíram do git.

## Como usar

- **Ao abrir uma onda:** comece pelo [roadmap atual](../../../docs/product/roadmap.md#mapa-de-leitura), conferido pelo [intake](../../playbooks/belt-intake.md#base-atual-antes-de-alterar-a-fila). Só depois leia a seção histórica pertinente. Confira os achados contra o código da base atual.
- **Ao especificar interface:** [style.md](../../../docs/reference/style.md), Lookbook em development, e a captura anexada à issue. Planilha (V1.x): [Import.png](./target/screenshots/Import.png) e [Exportar.png](./target/screenshots/Exportar.png).

| Relatório | Cobre |
| --- | --- |
| [backend.md](./backend.md) | Mapa do backend, 17 achados (A1–A17) com medição, preparação para as features, backlog do #158, etapas R0–R5 e a ordem em seis ondas |
| [interface.md](./interface.md) | Diagnóstico da casca de partida (histórico), direção de estilo, fundamentos, interações, biblioteca `Ui::`, catálogo de componentes, composições de tela, visão alvo, fases F0–F8 |
| [posicionamento.md](./posicionamento.md) | Onde o conectar está, mercado e concorrentes, perfis, casos de uso, jornadas, funcionalidades, usabilidade, infraestrutura, riscos |
| [telas.md](./telas.md) | Telas pendentes (2026-10-30): padrões P1–P8, decisões D1–D14, inventário por issue, jornadas e ajustes mapeados. É o guia das fatias de interface da onda 4 |

Originais no claude.ai (só para quem tem acesso à conta): [backend](https://claude.ai/artifact/JZf2n6mkG4YhzZipg4vKF9), [interface](https://claude.ai/artifact/MXx8pgwni5CaBJJES5pMT5), [posicionamento](https://claude.ai/artifact/8n2G9cBGKSZVYJGWk7wL1P), [visão alvo](https://claude.ai/artifact/HRPCVSu2nyqiCKmRxvS2Qn).

## Visão alvo

Seis telas da primeira rodada (grade, editor, importação, paleta, fundamentos). Em conflito com o que está shipado, vale P1 de [telas.md](./telas.md) e o [style.md](../../../docs/reference/style.md).

No git restam só as capturas da **V1.x** (planilha), ainda não construída:

| Tela | Captura |
| --- | --- |
| Importação de planilha | [Import.png](./target/screenshots/Import.png) |
| Exportação | [Exportar.png](./target/screenshots/Exportar.png) |

## Telas pendentes

Segunda rodada, 2026-10-30, e mobile (#409): o inventário por tela e por issue está em [telas.md](./telas.md#inventário). O canvas original continua no link da visão alvo acima; não há export HTML neste repositório.
