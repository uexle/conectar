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

Depois abra `http://localhost:8000/.agents/references/homes/target/Ambiente.dc.html` (ou `Mapa`, `Projeto`, `Admin`, `Pecas`). Capturas em `target/screenshots/` ainda não foram geradas.

## Referências

Copiar o **detalhe**, nunca a tela. Lista e o que observar em cada uma: [spec § Referências](./spec.md#referências) (Linear, Attio, Airtable, Supabase, Vercel, Stripe, GitHub).
