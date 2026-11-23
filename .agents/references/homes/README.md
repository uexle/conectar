# Homes do tenant, do projeto e do admin — direção de design

Plano, decisões e desenho **validado em 2026-11-17** do redesenho das homes (onda 8): painel do ambiente (`/`), painel do projeto (`/{identifier}`) e início do admin. Definidos antes de qualquer código. **Não é canônico**: em conflito valem o [roadmap](../../../docs/product/roadmap.md), o [behavior.md](../../../docs/product/behavior.md) e o [style.md](../../../docs/reference/style.md). A PR da onda 8 leva a eles o que for construído.

| Arquivo | Conteúdo |
| --- | --- |
| [spec.md](./spec.md) | Decisões do dono, princípios, perfis, momentos, blocos, dados, o que o canvas acrescenta e as questões em aberto |
| [target/](./target/) | Export do canvas (`*.dc.html` e `canvas.json`) |

## Quando usar

Sem issue aberta ainda. A issue de construção da onda 8 usa o canvas e a spec como referência de aprovação e responde as [questões em aberto](./spec.md#questões-em-aberto) na spec dela. Vem antes da passada de teclado e atalhos, que cobre também estas telas.

## Canvas

Canvas: [conectar — homes](https://claude.ai/artifact/63JWkZuL89jdkXarS7ng47) (validado em 2026-11-17). Páginas Mapa, Ambiente, Projeto, Admin, Mobile (375 px), Escuro e Peças. As pranchetas `Ambiente`, `Projeto` e `Admin` são interativas (a barra Protótipo troca perfil, momento e as formas a comparar); as demais importam essas três com props fixas.

Export em [`target/`](./target/), no formato da [visão alvo](../revision/README.md#abrir-as-telas). Sirva a raiz do repo por HTTP:

```bash
python3 -m http.server 8000
```

Depois abra `http://localhost:8000/.agents/references/homes/target/Ambiente.dc.html` (ou `Mapa`, `Projeto`, `Admin`, `Pecas`). Sem servidor, veja as capturas (Chrome headless no tamanho de cada prancheta; a interativa mostra o estado padrão):

| Prancheta | Captura |
| --- | --- |
| Mapa: perfil × bloco, momento × bloco, ordem de cada home | [Mapa.png](./target/screenshots/Mapa.png) |
| Ambiente: dona em operação · primeiro acesso · retorno · perto do limite · sem acesso | [Ambiente](./target/screenshots/Ambiente.png) · [PrimeiroAcesso](./target/screenshots/AmbientePrimeiroAcesso.png) · [Retorno](./target/screenshots/AmbienteRetorno.png) · [Limite](./target/screenshots/AmbienteLimite.png) · [SemAcesso](./target/screenshots/AmbienteSemAcesso.png) |
| Ambiente: Atenção em contadores (comparação) | [AmbienteAtencaoContadores.png](./target/screenshots/AmbienteAtencaoContadores.png) |
| Projeto: construtor · operador · leitor · integrador | [Projeto](./target/screenshots/Projeto.png) · [Operador](./target/screenshots/ProjetoOperador.png) · [Leitor](./target/screenshots/ProjetoLeitor.png) · [Integrador](./target/screenshots/ProjetoIntegrador.png) |
| Projeto: Tabelas em lista (comparação) | [ProjetoTabelasLista.png](./target/screenshots/ProjetoTabelasLista.png) |
| Admin: incidente · dia calmo · suporte · Atenção em frases | [Admin](./target/screenshots/Admin.png) · [Calmo](./target/screenshots/AdminCalmo.png) · [Suporte](./target/screenshots/AdminSuporte.png) · [Frases](./target/screenshots/AdminAtencaoFrases.png) |
| Mobile 375 | [Ambiente](./target/screenshots/Mobile.png) · [Projeto](./target/screenshots/MobileProjeto.png) · [Admin](./target/screenshots/MobileAdmin.png) |
| Escuro | [Ambiente](./target/screenshots/AmbienteEscuro.png) · [Projeto](./target/screenshots/ProjetoEscuro.png) |
| Peças e sidebar por permissão | [Pecas.png](./target/screenshots/Pecas.png) · [Sidebar.png](./target/screenshots/Sidebar.png) |

No export, a logo da `Sidebar` aponta para `public/brand/`; no canvas ela é um upload.

![Home do ambiente, dona em operação](./target/screenshots/Ambiente.png)

## Referências

Copiar o **detalhe**, nunca a tela. Lista e o que observar em cada uma: [spec § Referências](./spec.md#referências) (Linear, Attio, Airtable, Supabase, Vercel, Stripe, GitHub).
