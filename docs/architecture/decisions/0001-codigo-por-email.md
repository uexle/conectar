# 0001 — Código de uso único por e-mail

## Contexto

O e-mail da conta nunca foi provado (`email_verified_at` só era lido) e o programa de autenticação (#137) quer usar um código enviado por e-mail, primeiro para verificar o e-mail e depois para entrar. Restrições: duas persistências (`Platform::User` no banco da plataforma, `Organizations::User` no SQLite de cada tenant), sem Redis nem job runner novo, e o e-mail da conta é imutável (#154).

## Decisão

- **Formato.** 6 dígitos por CSPRNG, TTL de 10 min, uso único, no máximo 5 tentativas, o código mais recente do par (usuário, purpose) invalida os anteriores. Guarda-se só um HMAC (SHA-256, chave derivada do `secret_key_base`) sobre tabela, usuário, purpose, e-mail e código; compara-se em tempo constante. Tentativa e consumo são atualizações atómicas no SQL.
- **Factor único, não MFA.** Quem controla a caixa de e-mail já controla a conta pelo reset de senha; o código tem o mesmo peso e não se combina com a senha para "subir de nível". (Relatos secundários indicam que o NIST SP 800-63B-4 não aceita e-mail como canal *out-of-band*; confirmar no texto antes de citar conformidade.)
- **Sem link.** O e-mail leva o código no corpo, não um link e não o assunto: evita pré-busca/clique automático de scanners e vazamento em notificação de ecrã bloqueado. O código não vai para `filter_parameters`/log (parâmetro `code`, coluna `code_digest`, argumentos do job de e-mail, debug do ActionMailer) nem para o registo de e-mails.
- **Vínculo ao navegador.** Na verificação o usuário já está autenticado na Session do navegador, que é o vínculo. Para o login por código (fatia seguinte) o pedido terá um cookie assinado `httponly`, host-only, que referencia o pedido, para que o código só valha no navegador que o pediu.
- **Duas tabelas.** `platform_email_codes` (`db/migrate`) e `organizations_email_codes` (`db/tenants_migrate`) com o concern `OneTimeCode`. Não existe tabela polimórfica entre bancos; a tabela do tenant nasce em todos os tenants (`db:prepare`).
- **Limites.** 60 s entre pedidos e 5 por hora por e-mail; 10 pedidos e 20 verificações a cada 3 min por IP (`rate_limiting` + `Rails.cache`, o padrão dos limites de login). Excedido: toast `rate_limited`, nada é enviado.

## Consequências

- A segurança do código é a da caixa de e-mail e da entregabilidade; sem `ApplicationMailer.configured?` a opção fica oculta e a senha segue valendo.
- Um HMAC de 6 dígitos é força-bruta trivial **offline** para quem lê o banco; a defesa é TTL curto, 5 tentativas e a linha apagada ao emitir outro código. Não aumentar o tamanho do código para "compensar" sem rever a UX.
- O código viaja em claro nos argumentos do job de e-mail (fila do banco) até o envio; por isso o argumento não é logado.
- Um agente não deve criar uma tabela polimórfica de códigos, mover o código para o assunto/link, nem tratar este factor como MFA.

## Alternativas rejeitadas

- Link mágico: scanners de e-mail o abrem sozinhos e consomem o token.
- Guardar o código em claro ou com hash simples (bcrypt): em claro vaza com o banco; o HMAC é suficiente para um segredo de 10 min e barato de verificar.
- Tabela única com `user_type` polimórfico: não atravessa bancos SQLite distintos.
