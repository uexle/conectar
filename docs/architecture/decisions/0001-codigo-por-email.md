# 0001 — Código de uso único por e-mail

Contexto do programa: [0002](./0002-credenciais-e-metodos-de-login.md). Contrato observável: [behavior.md § Código por e-mail](../../product/behavior.md).

## Contexto

O e-mail da conta nunca fora provado, e o programa de autenticação (#137) queria reduzir a barreira de login sem baixar a segurança. Restrições: duas persistências (plano de controle e SQLite de cada tenant), sem Redis nem job runner novo.

## Decisão

- **Factor único, não MFA.** Quem controla a caixa de e-mail já controla a conta pelo reset de senha; o código tem o mesmo peso e não se combina com a senha para "subir de nível". Não se vende como segundo fator. (Relatos secundários indicam que o NIST SP 800-63B-4 não aceita e-mail como canal *out-of-band*; confirmar no texto antes de citar conformidade.)
- **TOTP, recovery codes e MFA ficaram fora** por decisão do dono (2026-10-18): o programa passou a ser "menos atrito sem baixar a segurança", não "segundo fator forte". Se voltar, é programa próprio (inclui MFA na emissão de JWT).
- **Formato.** 6 dígitos por CSPRNG, TTL de 10 min, uso único, no máximo 5 tentativas; o mais recente do par (usuário, purpose) invalida os anteriores. Guarda-se só um HMAC e compara-se em tempo constante; tentativa e consumo são atómicos no SQL (concorrência: um só vence). Práticas de passwordless (Auth0): código curto, poucas tentativas, só o último vale.
- **Sem link.** O e-mail leva o código no corpo, nunca um link nem o assunto: scanners de e-mail pré-abrem links e consomem o token; o assunto vaza em notificação de ecrã bloqueado.
- **Vínculo ao navegador.** O pedido grava um cookie assinado, host-only, curto, com um nonce que entra no HMAC: só o navegador que pediu valida o código. Limite assumido: não impede o relay em que o atacante pede no site real e a vítima digita o código numa página falsa.
- **Resposta neutra.** Pedir código para e-mail inexistente responde e demora igual (sem enumeração de contas). O job recebe o e-mail, não o usuário, para o trabalho ser o mesmo exista ou não a conta.
- **O código nunca é segredo em repouso fora do HMAC:** não é argumento de job (`solid_queue_jobs.arguments` e `failed_executions` guardam argumentos; o código nasce dentro do `perform`), não vai para log, `filter_parameters` nem para o registro de e-mails ([0004](./0004-registro-de-emails-enviados.md)).
- **Cadastro.** Sem usuário ainda, a linha do código é chaveada pelo e-mail e leva a conta pendente; a conta só nasce ao acertar o código. A senha nunca é guardada: só o digest bcrypt, tão sensível quanto `password_digest`.
- **Duas tabelas** (plano de controle e tenant) com um concern partilhado. Não existe tabela polimórfica entre bancos SQLite.
- **Limites** (mail bombing; mesmo padrão `rate_limiting` + `Rails.cache` dos logins): 60 s e 5 por hora por e-mail; 10 pedidos e 20 verificações a cada 3 min por IP. O limite por e-mail normaliza só caixa e espaços, então `a+1@x.com` o contorna e quem o contorna ainda esbarra no limite por IP. O contador de IP é por tenant (cache com namespace), não global.
- **Endereços só ASCII:** IDN em Unicode é rejeitado; informa-se a forma punycode (`xn--…`).

## Consequências

- A segurança do código é a da caixa de e-mail e da entregabilidade (SPF/DKIM/DMARC). Sem e-mail configurado em produção, a tela do código diz "indisponível no momento" (ver emenda em [0002](./0002-credenciais-e-metodos-de-login.md)) e a senha segue valendo.
- O digest bcrypt de um cadastro pendente também viaja nos argumentos do job de cadastro até o código ser confirmado ou expirar (risco aceito; cifrar esse argumento fica como endurecimento se a política de segurança exigir).
- Um HMAC de 6 dígitos é força-bruta trivial **offline** para quem lê o banco; a defesa é TTL curto, 5 tentativas e apagar o anterior ao emitir. Um agente não deve aumentar o código "para compensar", nem o trocar por link, nem o mover para o assunto, nem criar tabela polimórfica, nem tratar este factor como MFA.

## Alternativas rejeitadas

- Link mágico: scanners abrem o link sozinhos.
- Código em claro ou com hash simples: em claro vaza com o banco; o HMAC basta para um segredo de 10 min.
- Tabela única com `user_type`: não atravessa bancos SQLite distintos.
- Código como segundo fator: contradiz a primeira decisão (a caixa de e-mail já vale a conta).
