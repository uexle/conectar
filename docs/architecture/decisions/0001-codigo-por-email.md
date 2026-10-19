# 0001 — Código de uso único por e-mail

## Contexto

O e-mail da conta nunca foi provado (`email_verified_at` só era lido) e o programa de autenticação (#137) quer usar um código enviado por e-mail, primeiro para verificar o e-mail e depois para entrar. Restrições: duas persistências (`Platform::User` no banco da plataforma, `Organizations::User` no SQLite de cada tenant), sem Redis nem job runner novo, e o e-mail da conta é imutável (#154).

## Decisão

- **Formato.** 6 dígitos por CSPRNG, TTL de 10 min, uso único, no máximo 5 tentativas, o código mais recente do par (usuário, purpose) invalida os anteriores. Guarda-se só um HMAC (SHA-256, chave derivada do `secret_key_base`) sobre tabela, usuário, purpose, e-mail e código; compara-se em tempo constante. Tentativa e consumo são atualizações atómicas no SQL.
- **Factor único, não MFA.** Quem controla a caixa de e-mail já controla a conta pelo reset de senha; o código tem o mesmo peso e não se combina com a senha para "subir de nível". (Relatos secundários indicam que o NIST SP 800-63B-4 não aceita e-mail como canal *out-of-band*; confirmar no texto antes de citar conformidade.)
- **Sem link.** O e-mail leva o código no corpo, não um link e não o assunto: evita pré-busca/clique automático de scanners e vazamento em notificação de ecrã bloqueado. O código não vai para `filter_parameters`/log (parâmetro `code`, coluna `code_digest`, argumentos do job de e-mail, debug do ActionMailer) nem para o registo de e-mails.
- **Vínculo ao navegador.** Na verificação o usuário já está autenticado na Session do navegador, que é o vínculo. No login e no cadastro por código o pedido grava um cookie assinado `httponly`, host-only, curto, com o e-mail, um nonce aleatório e as tentativas erradas; o nonce entra no HMAC do código, então só o navegador que pediu o valida. Contas inexistentes recebem o mesmo cookie e a mesma tela (resposta neutra); o contador de erros do cookie existe para que a tela se comporte igual nesse caso, o limite real são as tentativas atómicas da linha.
- **Fora da fila.** O código nunca é argumento de job: `Authentication::EmailCodeJob` recebe a classe do usuário, o e-mail, o purpose, o IP e o nonce, e emite o código dentro do `perform` (`issue` + `deliver_now`), então `solid_queue_jobs.arguments` e `failed_executions` não o guardam. Receber o e-mail (não o usuário) faz o pedido enfileirar o mesmo trabalho exista ou não a conta. No cadastro o job leva o `payload` (nome e digest bcrypt, nunca a senha), o mesmo conteúdo que fica na linha do código.
- **Cadastro.** `sign_up` não tem usuário: a linha é chaveada pelo e-mail (`user_id` nulo só em `platform_email_codes`) e guarda a conta em `payload`; a conta só é criada ao acertar o código. Linhas com mais de 1 dia são apagadas ao emitir.
- **Duas tabelas.** `platform_email_codes` (`db/migrate`) e `organizations_email_codes` (`db/tenants_migrate`) com o concern `Authentication::OneTimeCode`. Não existe tabela polimórfica entre bancos; a tabela do tenant nasce em todos os tenants (`db:prepare`).
- **Limites.** 60 s entre pedidos e 5 por hora por e-mail; 10 pedidos e 20 verificações a cada 3 min por IP (`rate_limiting` + `Rails.cache`, o padrão dos limites de login). Excedido: toast `rate_limited`, nada é enviado. O limite por e-mail normaliza só caixa e espaços: um sufixo `+tag` (`a+1@x.com`) conta como outro e-mail e o contorna, e quem o contorna ainda esbarra no limite por IP. O contador de IP é por tenant (cache com namespace), não global.
- **Endereços.** Só ASCII: IDN em Unicode (`ü@exemplo.com`, domínio com acentos) é rejeitado pelo formato; quem usa IDN informa a forma punycode (`xn--…`).

## Consequências

- A segurança do código é a da caixa de e-mail e da entregabilidade; sem `ApplicationMailer.configured?` a opção fica oculta e a senha segue valendo.
- Um HMAC de 6 dígitos é força-bruta trivial **offline** para quem lê o banco; a defesa é TTL curto, 5 tentativas e a linha apagada ao emitir outro código. Não aumentar o tamanho do código para "compensar" sem rever a UX.
- O digest bcrypt de um cadastro pendente fica no `payload` e nos argumentos do job de cadastro até o código ser confirmado ou expirar: é tão sensível quanto a coluna `password_digest`, não é logado e nunca contém a senha.
- Um agente não deve criar uma tabela polimórfica de códigos, mover o código para o assunto/link, nem tratar este factor como MFA.

## Alternativas rejeitadas

- Link mágico: scanners de e-mail o abrem sozinhos e consomem o token.
- Guardar o código em claro ou com hash simples (bcrypt): em claro vaza com o banco; o HMAC é suficiente para um segredo de 10 min e barato de verificar.
- Tabela única com `user_type` polimórfico: não atravessa bancos SQLite distintos.
