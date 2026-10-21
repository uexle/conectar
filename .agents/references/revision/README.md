# Revisão da plataforma — material de origem

Os três relatórios e o protótipo que deram origem à [revisão da plataforma](../../../docs/product/roadmap.md#revisão-da-plataforma), trazidos do claude.ai em 2026-10-21 para que qualquer sessão (local ou na nuvem) os leia.

**Não é canônico.** Esta pasta registra a análise do momento: números, arquivos e o porquê de cada etapa. Não se atualiza. Em conflito valem, nesta ordem, o [roadmap](../../../docs/product/roadmap.md) (ondas, etapas, decisões com data), os [ADRs](../../../docs/architecture/decisions/), [behavior.md](../../../docs/product/behavior.md) e [style.md](../../../docs/reference/style.md). As "decisões pendentes" dos relatórios já foram respondidas ou continuam abertas na tabela "Decisões do dono por onda" do roadmap. Cores, tipo e componentes do protótipo só entram nas views quando a F0 os transformar em tokens.

## Como usar

- **Ao abrir uma onda** ([belt-intake](../../playbooks/belt-intake.md)): leia as seções das etapas da onda e copie para o Contexto de cada fatia o trecho que a justifica (achado, medição, arquivos), com o link da seção. Confira contra o código atual: a análise é de `develop` em 2026-10-21.
- **Ao especificar ou construir** uma fatia de interface: a tela correspondente da visão alvo é a referência de aprovação.

| Relatório | Cobre |
| --- | --- |
| [backend.md](./backend.md) | Mapa do backend, 17 achados (A1–A17) com medição, preparação para as features, backlog do #158, etapas R0–R5 e a ordem em seis ondas |
| [interface.md](./interface.md) | Diagnóstico da casca atual, direção de estilo, fundamentos, interações, biblioteca `Ui::`, catálogo de componentes, composições de tela, visão alvo, fases F0–F8 |
| [posicionamento.md](./posicionamento.md) | Onde o conectar está, mercado e concorrentes, perfis, casos de uso, jornadas, funcionalidades, usabilidade, infraestrutura, riscos |

Originais no claude.ai (só para quem tem acesso à conta): [backend](https://claude.ai/artifact/JZf2n6mkG4YhzZipg4vKF9), [interface](https://claude.ai/artifact/MXx8pgwni5CaBJJES5pMT5), [posicionamento](https://claude.ai/artifact/8n2G9cBGKSZVYJGWk7wL1P), [visão alvo](https://claude.ai/artifact/HRPCVSu2nyqiCKmRxvS2Qn).

## Visão alvo

Seis telas com as logos de `public/brand/` e os tokens propostos. Dados fictícios (uma loja de exemplo).

| Tela | Captura |
| --- | --- |
| Grade de registros · claro (interativa: troca de registro e de tema) | [Main.png](./target/screenshots/Main.png) |
| Grade de registros · escuro | [Dark.png](./target/screenshots/Dark.png) |
| Editor de estrutura + canvas (interativo: troca de campo) | [Builder.png](./target/screenshots/Builder.png) |
| Importação de planilha | [Import.png](./target/screenshots/Import.png) |
| Paleta de comandos ⌘K | [Command.png](./target/screenshots/Command.png) |
| Fundamentos e componentes | [Foundations.png](./target/screenshots/Foundations.png) |

![Grade de registros, tema claro](./target/screenshots/Main.png)

Para abrir as telas interativas, sirva a raiz do repo por HTTP (o [`support.js`](./target/support.js) lê o fonte de cada tela, e o navegador bloqueia isso em `file://`):

```bash
python3 -m http.server 8000
```

Depois abra `http://localhost:8000/.agents/references/revision/target/Main.dc.html` (ou `Dark`, `Builder`, `Import`, `Command`, `Foundations`). As fontes Geist vêm do Google Fonts.

Os arquivos `*.dc.html` e `canvas.json` são o export do protótipo: estilo inline com os valores exatos dos tokens. O `support.js` é um runtime mínimo escrito para abri-los fora do claude.ai. As capturas saem do Chrome headless em 1440 px:

```bash
google-chrome --headless=new --hide-scrollbars --window-size=1440,900 --screenshot=Main.png http://localhost:8000/.agents/references/revision/target/Main.dc.html
```
