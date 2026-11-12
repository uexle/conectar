# Architecture Decision Records (ADR)

Decisões **grandes e estáveis** (stack, host, identidade, persistência, auth). A spec e os pareceres de uma issue da esteira ficam **fora do git**; o ADR é o que sobrevive: o porquê, o que um agente não deve “corrigir” e o que foi recusado. Escrever o ADR na mesma PR que decide. Não inventar ADRs preventivos nem para microdecisão (nome, helper, valor interno: isso é código).

## Formato

`NNNN-titulo-curto.md` (próximo número livre):

- **Contexto** — problema e restrições
- **Decisão** — o que ficou (números só se forem invariante de segurança)
- **Consequências** — trade-offs; o que um agente não deve “corrigir”
- **Alternativas rejeitadas** — só se um agente as achar razoáveis

Invariantes do dia a dia continuam em [overview.md](../overview.md) e [hosts-and-modules.md](../hosts-and-modules.md), não em ADR. Contrato observável (URL, status) é [behavior.md](../../product/behavior.md); o ADR linka e não o repete.

## Índice

Programas de autenticação e e-mail (#137, #165), de auditoria (#145), de evolução de modelos publicados (#158), de revisão da plataforma (#205), da onda 3 de dados e estrutura (#297) e da onda 5 de acesso e identidade (#435), na ordem em que as decisões se encadeiam:

| ADR | Decisão |
| --- | --- |
| [0001](./0001-codigo-por-email.md) | Código por e-mail: factor único (≠ MFA), sem link, vínculo ao navegador; TOTP/MFA fora |
| [0002](./0002-credenciais-e-metodos-de-login.md) | Conta sem senha válida; e-mail verificado e imutável; toda criação prova o e-mail; métodos por superfície |
| [0003](./0003-google-no-portal.md) | Google no portal por `sub`, com vínculo automático mediante verificação nas duas pontas |
| [0004](./0004-registro-de-emails-enviados.md) | Registro de e-mails só com metadados, por persistência; o admin não lê o tenant; “enviado” ≠ “entregue” |
| [0005](./0005-trilha-de-auditoria.md) | Auditoria: registro próprio por persistência, destino explícito, mudança na mesma transação, só acréscimo, segredos filtrados (programa #145). [Revisão para a onda 6](./0005-trilha-de-auditoria.md#revisão-para-a-onda-6--registros-customizados): histórico de registros e associações (#444) |
| [0006](./0006-publicacao-por-operacoes.md) | Publicação por operações tipadas com pré-checagem dupla e uma transação; estado aplicado por atributo; nulidade nativa no SQLite ≥ 3.53 (programa #158) |
| [0007](./0007-configuracoes.md) | Configurações: um mecanismo central (`Settings::Store`), uma classe por persistência (tenant e plataforma) que só declara secções e parâmetros; linhas tipadas por chave, padrão no código, recurso `settings`, auditoria por chave; sem `/api/access`; preferência de pessoa fica fora (programa #205) |
| [0008](./0008-passagem-assinada-entre-hosts.md) | Passagem entre hosts: com verificador no navegador do tenant, token cifrado de 30 s, uso único no tenant, Session só por `start_new_session_for`, falha opaca e auditada nos dois lados (programa #205) |
| [0009](./0009-biblioteca-de-componentes.md) | Biblioteca de componentes: ViewComponent + Lookbook (só development), tokens `--ui-*` com `light-dark()`, Geist, daisyUI só dentro de `app/components/`, flag por ambiente (removida na F8), lint com baseline que só desce (programa #205) |
| [0010](./0010-lixeira-de-registros.md) | Lixeira de registros: `discarded_at` na tabela por operação de publicação; apagado some de toda leitura; unicidade conta a lixeira e restaurar nunca colide; referenciado segue recusado; Desfazer com a autorização do delete; `DELETE` da API vai à lixeira (204), sem restauração; purga em 30 dias por job por tenant; sem auditoria (programa #297) |
| [0011](./0011-google-no-tenant.md) | Google no tenant por `sub`, com callback no apex, identidade e sessão locais e ativação por ambiente (login na #448; conexão em Conta pendente, #450) |

Convenção de módulos e nomes do programa (`Authentication`, concern por capacidade): [hosts-and-modules.md § Módulos](../hosts-and-modules.md) e [rails.md § Onde colocar um concern novo](../../reference/rails.md).
