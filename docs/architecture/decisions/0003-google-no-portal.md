# 0003 — Entrar com Google no portal

Programa #137, fatia #152. A extensão ao tenant está no [ADR 0011](./0011-google-no-tenant.md): login entregue na #448; conectar e desconectar em Conta pendentes em [#450](https://github.com/uexle/projeto-api/issues/450). Modelo de credenciais: [0002](./0002-credenciais-e-metodos-de-login.md). Contrato observável: [behavior.md § Google](../../product/behavior.md).

## Contexto

Reduzir a barreira de entrada sem baixar a segurança. O risco clássico do login social é o account takeover por vínculo via e-mail: o e-mail que o provedor devolve pode mudar ou não estar verificado.

## Decisão

- **Escopo do portal (apex).** O Google do portal autentica contas da plataforma nesse host. O staff não usa Google e as contas do tenant pertencem à própria persistência.
- **A identidade é o `sub`** do provedor (estável), nunca o e-mail. Uma tabela de identidades por persistência dona da conta (hoje só `platform_identities`), única por (provedor, `sub`).
- **Vínculo automático por e-mail só com as duas pontas verificadas** (e-mail local verificado **e** `email_verified` verdadeiro no Google). `email_verified` falso ou ausente conta como não verificado. Conta local não verificada nunca se vincula sozinha: entra-se por outro método e conecta-se em Account. Conta nova por Google nasce verificada, sem senha, e o Google é a prova (dispensa o código).
- **Conectar e desconectar exigem autenticação recente** e revogam as outras Sessions; não se desconecta o último método de entrada.
- **Não é método de reautenticação** (decisão do dono, 2026-10-19; o desenho original listava "senha, código ou Google"): o Google prova a identidade no login, não a presença agora na ação sensível.
- **Gem `omniauth-google-oauth2` + `omniauth-rails_csrf_protection`** em vez de fluxo manual: o fluxo de código, a verificação do ID token (`iss`/`aud`/`exp`/`sub`) e o `state` são exatamente a parte que não se escreve à mão; o CSRF do início do fluxo (POST com token do Rails) vem da segunda gem. `scope` e `redirect_uri` ficam fixos no servidor e nunca vêm do pedido. O middleware só atende o apex e só existe com credentials (sem elas o recurso inteiro some).
- **Falha do provedor** responde com uma mensagem genérica; o motivo fica no log (sem enumerar o que falhou).

## Consequências

- Um agente não deve vincular por e-mail sem as duas verificações, usar o e-mail como chave de identidade, tratar o Google como reautenticação, nem usar a identidade do portal para abrir sessão no tenant ou no admin.
- Passo humano por ambiente: criar o OAuth client e cadastrar credentials e a URI de redirecionamento ([infra.md](../../guides/infra.md)).

## Alternativas rejeitadas

- Fluxo OAuth manual: reimplementa validação de token e `state` com risco de erro.
- Um OAuth client por tenant: URIs exatas por slug.
- Vínculo por e-mail verificado só no Google: um e-mail local não verificado poderia ser reivindicado por quem o digitou primeiro.
- Google como método de reautenticação: ver Decisão.
