# Autenticação — direção de design

Direção, referências e desenho **aprovado em 2026-11-17** do redesenho das telas de autenticação dos três hosts (portal, tenant, admin), feito em paralelo à [landing](../landing/README.md) (#518) e às homes. **Não é canônico**: em conflito valem o [roadmap](../../../docs/product/roadmap.md), o [behavior.md](../../../docs/product/behavior.md) (§ Credencial, Código por e-mail, Google) e o [style.md](../../../docs/reference/style.md) (§ Autenticação). Nada aqui muda comportamento: só a moldura e o tratamento visual.

| Arquivo | Conteúdo |
| --- | --- |
| [spec.md](./spec.md) | O que o desenho aprovado decide: página, por host, telas e estados, peças, transições, mobile |
| [target/](./target/) | Export do canvas (`*.dc.html`) e capturas em `target/screenshots/` |
| Este README | Referências externas e onde está o canvas |

## Quando usar

Sem issue aberta ainda. A issue de construção usa o canvas e a spec como referência de aprovação. Ela herda a faixa graphite e o ASCII da landing, então entra junto ou depois dela.

## Canvas

Canvas: [conectar — autenticação](https://claude.ai/artifact/6ZYWSCAnpBiK954wLkNdoe) (aprovado em 2026-11-17). Páginas Diagnóstico e hosts (`Main`, `AltA`), Fluxo e estados (`Fluxo`, `Estados`), Escuro e mobile (`Escuro`, `Mobile`) e Peças (`Pecas`, `Tela`, `Ascii`). `Tela` é o componente que todas as pranchetas usam.

Export em [`target/`](./target/), no formato da [visão alvo](../revision/README.md#abrir-as-telas). Para abrir as telas interativas (os players de transição estão em `Fluxo`), sirva a raiz do repo por HTTP:

```bash
python3 -m http.server 8000
```

Depois abra `http://localhost:8000/.agents/references/auth/target/Main.dc.html`. Sem servidor, veja as capturas:

| Prancheta | Captura |
| --- | --- |
| Diagnóstico (atual × aprovada) | [Main.png](./target/screenshots/Main.png) |
| Três hosts, claro | [AltA.png](./target/screenshots/AltA.png) |
| Fluxos com transição | [Fluxo.png](./target/screenshots/Fluxo.png) |
| Estados | [Estados.png](./target/screenshots/Estados.png) |
| Escuro | [Escuro.png](./target/screenshots/Escuro.png) |
| Mobile 375 | [Mobile.png](./target/screenshots/Mobile.png) |
| Peças e regras de transição | [Pecas.png](./target/screenshots/Pecas.png) |

As pranchetas [AuthPortal](../revision/target/AuthPortal.dc.html) e [AuthHosts](../revision/target/AuthHosts.dc.html) da visão alvo continuam valendo para o conteúdo; a moldura é a daqui.

## Referências

Copiar o **detalhe** indicado, nunca a página inteira. O DNA é o mesmo da landing: devtool sofisticado, contenção, produto real.

| Site | O que observar |
| --- | --- |
| [linear.app/login](https://linear.app/login) | Sem cartão: o formulário pousa direto no fundo; uma coluna estreita, métodos como botões iguais, hierarquia só por peso e espaço |
| [vercel.com/login](https://vercel.com/login) | Contenção extrema, hairlines, rodapé mínimo; a troca "e-mail → próximo passo" na mesma coluna |
| [supabase.com/dashboard/sign-in](https://supabase.com/dashboard/sign-in) | Split: formulário à esquerda, painel à direita. **Não** copiar o depoimento: no conectar o painel mostra produto ou fato do domínio |
| [resend.com/login](https://resend.com/login) | Fundo escuro com textura discreta; foco total no campo |
| [clerk.com](https://clerk.com) (componentes de sign-in) | Estados bem resolvidos: erro inline, código de 6 dígitos, reenvio com contagem, "editar e-mail" |
| [stripe.com](https://dashboard.stripe.com/login) | Topo com marca à esquerda, fundo com grade sutil; card discreto |
| [ghostty.org](https://ghostty.org) · [The Monospace Web](https://owickstrom.github.io/the-monospace-web/) | ASCII e mono como textura, já aprovados na landing |

**Evitar:** ilustrações, foto, gradiente difuso, glow, glassmorphism, depoimentos, logos de cliente, carrossel no painel lateral.
