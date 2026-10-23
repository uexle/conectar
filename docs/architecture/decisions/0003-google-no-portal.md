# 0003 — Entrar com Google (só no portal)

Programa #137, fatia #152 (a extensão ao tenant: ver [0008](./0008-passagem-assinada-entre-hosts.md)). Modelo de credenciais: [0002](./0002-credenciais-e-metodos-de-login.md). Contrato observável: [behavior.md § Google](../../product/behavior.md).

## Contexto

Reduzir a barreira de entrada sem baixar a segurança. O risco clássico do login social é o account takeover por vínculo via e-mail: o e-mail que o provedor devolve pode mudar ou não estar verificado.

## Decisão

- **Só o portal (apex).** `admin.*` e `{slug}` não têm Google: a identidade do tenant é separada da do portal e o owner do tenant, criado sem senha, entra por código.
- **A identidade é o `sub`** do provedor (estável), nunca o e-mail. Uma tabela de identidades por persistência dona da conta (hoje só `platform_identities`), única por (provedor, `sub`).
- **Vínculo automático por e-mail só com as duas pontas verificadas** (e-mail local verificado **e** `email_verified` verdadeiro no Google). `email_verified` falso ou ausente conta como não verificado. Conta local não verificada nunca se vincula sozinha: entra-se por outro método e conecta-se em Account. Conta nova por Google nasce verificada, sem senha, e o Google é a prova (dispensa o código).
- **Conectar e desconectar exigem autenticação recente** e revogam as outras Sessions; não se desconecta o último método de entrada.
- **Não é método de reautenticação** (decisão do dono, 2026-10-19; o desenho original listava "senha, código ou Google"): o Google prova a identidade no login, não a presença agora na ação sensível.
- **Gem `omniauth-google-oauth2` + `omniauth-rails_csrf_protection`** em vez de fluxo manual: o fluxo de código, a verificação do ID token (`iss`/`aud`/`exp`/`sub`) e o `state` são exatamente a parte que não se escreve à mão; o CSRF do início do fluxo (POST com token do Rails) vem da segunda gem. `scope` e `redirect_uri` ficam fixos no servidor e nunca vêm do pedido. O middleware só atende o apex e só existe com credentials (sem elas o recurso inteiro some).
- **Falha do provedor** responde com uma mensagem genérica; o motivo fica no log (sem enumerar o que falhou).

## Consequências

- Um agente não deve vincular por e-mail sem as duas verificações, usar o e-mail como chave de identidade, tratar o Google como reautenticação, nem expor o botão no tenant/admin.
- Passo humano por ambiente: criar o OAuth client e cadastrar credentials e a URI de redirecionamento ([infra.md](../../guides/infra.md)).

## Extensão futura: Google no tenant (onda 3 da revisão da plataforma)

O Google exige redirect URIs exatas, sem curinga por slug, então um client por tenant não escala. Desenho para quando entrar:

1. **Um único OAuth client** com callback fixo no apex.
2. Ao concluir, o apex devolve ao `{slug}` uma **passagem assinada de uso único**, curta e presa ao tenant e ao navegador que pediu: a peça é a do [ADR 0008](./0008-passagem-assinada-entre-hosts.md), que também serve o login automático do dashboard.
3. O tenant a consome e abre a própria Session (cookie host-only) por `start_new_session_for`.
4. A identidade é a do tenant: **tabela de identidades por tenant**, `sub` único, nunca `platform_identities`.

Deixou de ser "fora do v1": a decisão do SSO portal ↔ tenant foi tomada no 0008. A fatia do Google no tenant ainda precisa do próprio ADR (vínculo por `sub`, e-mail sem conta no tenant, tabela de identidades); este texto só fixa o formato.

## Alternativas rejeitadas

- Fluxo OAuth manual: reimplementa validação de token e `state` com risco de erro.
- Um OAuth client por tenant: URIs exatas por slug.
- Vínculo por e-mail verificado só no Google: um e-mail local não verificado poderia ser reivindicado por quem o digitou primeiro.
- Google como método de reautenticação: ver Decisão.
