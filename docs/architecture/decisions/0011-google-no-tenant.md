# 0011 — Entrar com Google no tenant

Decisão aprovada em 2026-11-12 para a fatia B da [onda 5](../../product/roadmap.md#abertura-da-onda-5). Entregue na [#448](https://github.com/uexle/projeto-api/issues/448) (identidade e vínculo, login e a opção em `/settings`) e na [#450](https://github.com/uexle/projeto-api/issues/450) (conectar e desconectar em Conta → Segurança). O comportamento vigente está em [behavior.md § Google (tenant)](../../product/behavior.md#google-tenant) e [§ Google (portal)](../../product/behavior.md#google-portal).

## Contexto

O Google exige uma URI de callback exata. Um callback por slug exigiria cadastrar cada ambiente. O [ADR 0003](./0003-google-no-portal.md) já define o login do portal e o [ADR 0008](./0008-passagem-assinada-entre-hosts.md) já permite ao criador abrir o tenant a partir do dashboard. O Google no tenant precisa de uma prova própria, pois colegas também entram e suas identidades pertencem ao ambiente.

## Decisão

### Identidade e vínculo

- A identidade é o par provedor e `sub` no SQLite do tenant. A associação aponta para um usuário desse banco, com unicidade de provedor e `sub` e de usuário e provedor garantida no banco. O mesmo `sub` pode ter vínculo independente em outro tenant e no portal. A autenticação usa as condições e permissões locais da conta.
- No login, vínculo existente por `sub` tem precedência. Alterações ou ausência de e-mail do Google não transferem o vínculo. No primeiro vínculo automático, o e-mail normalizado deve corresponder ao de uma conta local verificada, e o ID token validado deve trazer `email_verified` como booleano `true`. E-mail ausente ou `email_verified` ausente, falso ou de tipo inválido impede o vínculo automático. Uma conta local não verificada exige entrada por outro método e conexão explícita em Conta.
- Um `sub` já ligado a outra pessoa ou um segundo `sub` para a mesma conta não substitui vínculo. A unicidade e a transação local impedem vínculos concorrentes incorretos ou parciais. A vinculação automática só se efetiva se a sessão puder ser aberta. Sem conta correspondente, volta-se ao login com erro genérico. A B não cria usuário, identidade órfã ou associação a `members`. Cadastro por método fica na C.

### Fluxo e sessões

1. **Tenant.** Login e conexão começam com POST protegido pelo CSRF do Rails. O servidor valida o tenant de origem e cria uma intenção assinada e curta com slug, finalidade (entrar ou conectar) e challenge de um verificador aleatório guardado no navegador em cookie host-only do tenant, com as proteções do [ADR 0008](./0008-passagem-assinada-entre-hosts.md). Para conectar, a intenção também é presa à sessão e ao usuário local que passaram pela autenticação recente.
2. **Apex.** Um único client web por ambiente usa o callback fixo `/auth/google_oauth2/callback` do apex. O início no apex só aceita a intenção assinada e mantém o POST com CSRF. O fluxo de código OIDC usa `state` de uso único preso à intenção e à sessão do navegador no apex, independente da sessão autenticada do portal. Usa PKCE com `S256`, e o servidor fixa `scope` e `redirect_uri`. O callback valida o `state` e o ID token (assinatura, emissor, audiência, expiração e `sub`) pela biblioteca OAuth/OIDC antes de validar a intenção. O contexto validado determina qual fluxo pode prosseguir. Uma intenção de tenant inválida ou vencida não pode cair no fluxo do portal. [Google OpenID Connect](https://developers.google.com/identity/openid-connect/openid-connect) · [RFC 9700](https://www.rfc-editor.org/rfc/rfc9700.html#section-2.1)
3. **Passagem de volta.** O apex deriva o host da configuração e do slug validado. A passagem cifrada e autenticada reutiliza a validade e a proteção contra replay do ADR 0008, com finalidade criptográfica que inclui o tenant e origem Google explícita. Carrega o mínimo necessário para resolver o `sub` e, no login, avaliar o primeiro vínculo, além do contexto da intenção. O tenant valida origem, finalidade, slug, prazo e verificador, consome o identificador atomicamente no seu banco e descarta o verificador. Uma passagem válida é gasta mesmo se a resolução falhar. Provas do dashboard e do Google são aceitas somente nos respectivos fluxos.
4. **Sessão.** Só o tenant resolve a conta e abre a sessão pelo caminho comum do [ADR 0002](./0002-credenciais-e-metodos-de-login.md), com auditoria do método Google e sem crédito de autenticação recente. Senha ou código por e-mail continuam sendo os métodos de reautenticação. A sessão do portal não escolhe o usuário nem muda a finalidade do fluxo. As sessões continuam independentes por host.

### Conta e ativação

- **Conectar em Conta → Segurança.** Exige autenticação recente no início e, no consumo, a mesma sessão viva e recente do mesmo usuário. O `sub` validado pode ser conectado mesmo que o e-mail do Google seja diferente, ausente ou não verificado. A prova da conta local vem da reautenticação. O vínculo não altera nem verifica o e-mail local.
- **Desconectar em Conta → Segurança.** Exige autenticação recente e busca a identidade pela conta atual. A remoção exige senha definida ou e-mail local verificado com código disponível. A remoção local pode ser feita com o Google desabilitado ou indisponível. Conectar ou desconectar com sucesso revoga as outras sessões desse usuário no tenant e preserva a sessão atual.
- **Ativar por tenant.** Declarar `authentication.google_enabled` no registro de `Organizations::Setting` com padrão `false` para qualquer tenant sem valor salvo. A seção de autenticação de `/settings` usa `settings:read` para leitura e `settings:update` para escrita (403 sem permissão), com auditoria por chave do [ADR 0007](./0007-configuracoes.md). Com credenciais ausentes, a opção fica indisponível com uma explicação. Exibir e iniciar login ou conexão exige credenciais e opção ligada. O consumo revalida ambas antes de vincular ou abrir sessão. A C amplia a seção com os controles de entrada e cadastro e preserva a escolha salva.

## Consequências

- Falhas de login retornam ao login do tenant com mensagem genérica, sem indicar se existe conta ou vínculo. Falhas de conexão retornam a Conta quando a sessão ainda é válida. Se o apex não tiver intenção válida para determinar o destino, mostra a falha genérica local. Os dois hosts registram apenas motivos internos controlados. Filtrar provas, códigos OAuth, `state`, verificadores e tokens dos logs, inclusive de acesso. Respostas do fluxo usam `no-store` e `no-referrer`. O fluxo não guarda tokens do Google nem concede acesso a APIs do provedor.
- A implementação deve testar a resolução por `sub`, colisões e concorrência de vínculo, as duas verificações, ausência de cadastro, conexão explícita e proteção do último método. Em requests, cobrir CSRF, `state`, prova adulterada, destino, isolamento de slug e navegador, troca de finalidade/origem, expiração, consumo concorrente, limites e ausência de recência. Cobrir também a troca ou expiração da sessão que iniciou a conexão e o fluxo de tenant com sessão ativa no portal. Settings cobre padrão sem linha, escolha salva, auditoria, isolamento, permissões, credenciais ausentes e desativação durante o fluxo. Jornadas com OAuth simulado exercitam ativação, login, falha, conexão e desconexão. Incluem-se regressões do Google no portal e da passagem do dashboard.

## Alternativas rejeitadas

- Client por tenant ou cookie de sessão compartilhado entre hosts. O primeiro multiplica callbacks registrados. O segundo quebra o isolamento de sessões.
- Usar o e-mail como identificador do Google ou reutilizar a regra do criador do dashboard. O e-mail do provedor pode mudar e a prova do criador pressupõe uma conta autenticada no portal.
- Registro da intenção no plano de controle: escrita anônima no banco da plataforma e job de limpeza, sem ganho sobre verificador + `state` + `jti`.

## Emenda de 2026-11-12: intenção assinada

A intenção do passo 1 passa a ser cifrada e assinada, sem registro no plano de controle (`Authentication::Handoff.issue_intent` e `verify_intent`): slug, finalidade, challenge e prazo do verificador, com finalidade criptográfica própria, distinta das provas do dashboard e do Google. O apex a recebe como parâmetro `intent`, a repassa ao POST do OmniAuth e a guarda na sessão do OmniAuth, e o callback a valida em vez de "reivindicá-la". A unicidade de uso vem do `state` do OAuth e do `jti` da prova de volta; o vínculo ao navegador, do verificador. A presença de `intent` ainda decide o fluxo: intenção adulterada, vencida, de outra finalidade ou ilegível recusa e nunca cai no fluxo do portal.


## Emenda de 2026-11-13: cadastro pelo Google

A fatia C abre o cadastro no tenant quando o owner liga “Permitir criar conta” em Settings → Autenticação. O login pelo Google continua sem criar nada. O cadastro usa uma intenção e uma prova de finalidade `sign_up`, com origem `google_sign_up` e verificador próprio, e por isso não abre login nem conexão, e as provas dessas finalidades não cadastram. A conta nasce verificada, sem senha, em `members`, com o `sub` ligado na mesma transação que abre a sessão. Exige `email_verified` booleano `true`. `sub` já ligado e e-mail já em uso recebem a mesma recusa genérica, sem vincular a conta existente; quem já tem conta entra e conecta o Google em Conta. Desconectar passa a considerar só os métodos ligados.
