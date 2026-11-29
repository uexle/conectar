# Autenticação — direção de design

Direção e spec **aprovadas em 2026-11-17** do redesenho das telas de autenticação dos três hosts (portal, tenant, admin). **Entregue** na V1.0 (`4db41bd5` e seguintes). **Não é canônico**: em conflito valem o [roadmap](../../../docs/product/roadmap.md), o [behavior.md](../../../docs/product/behavior.md) (§ Credencial, Código por e-mail, Google) e o [style.md](../../../docs/reference/style.md) (§ Autenticação). Nada aqui muda comportamento: só a moldura e o tratamento visual.

| Arquivo | Conteúdo |
| --- | --- |
| [spec.md](./spec.md) | O que o desenho aprovado decide: página, por host, telas e estados, peças, transições, mobile |
| Este README | Referências externas e o canvas original |

Canvas: [conectar — autenticação](https://claude.ai/artifact/6ZYWSCAnpBiK954wLkNdoe). O export HTML e as capturas saíram do git depois da entrega.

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
