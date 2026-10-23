# 0004 — Registro de e-mails enviados e a fronteira do admin

Fatia #165 (extraída da auditoria #145, ainda não implementada). Contrato observável: [behavior.md § E-mails enviados](../../product/behavior.md).

## Contexto

Com reset de senha e códigos por e-mail, "o e-mail chegou?" virou a pergunta de suporte número um. Faltava visibilidade de envio para staff e para o owner do tenant, sem quebrar a regra de que o admin não abre o SQLite do tenant.

## Decisão

- **Cada persistência registra os seus envios:** os do plano de controle (sem tenant corrente) ficam lá; os de um tenant ficam no SQLite dele. O admin lê só os da plataforma; o owner lê os do próprio tenant. O admin **não** lê o SQLite do tenant: qualquer visibilidade cruzada exige decisão explícita, não um atalho de query.
- **Só metadados.** Nunca corpo, headers, link com token nem código: o link de reset e o código de login são credenciais, e o registro é lido por mais gente do que a caixa de e-mail. Erros truncados com endereços mascarados.
- **"Enviado" = o SMTP aceitou**, não "chegou". Sem bounce, abertura ou clique no v1; a UI não promete entrega.
- **Só leitura e só acréscimo:** sem rota nem método de edição ou exclusão; a retenção (90 dias) é um job por persistência, de modo que a falha de um tenant não para os outros nem o plano de controle.
- **A falha de envio não é engolida:** é registrada como `failed` e relançada; falhar ao gravar o registro é reportado e nunca esconde o erro original nem impede o envio.
- **Recurso de permissão próprio (`emails`, só `read`)** nos dois catálogos, separado do futuro registro de auditoria.

## Consequências

- Um agente não deve gravar corpo/link/código no registro, expor o registro de um tenant no admin, nem prometer entrega na UI.
- O e-mail não é um módulo de domínio: `ApplicationMailer` e o concern que grava o registro; mailers ficam planos (ver [rails.md](../../reference/rails.md)).
- A auditoria de ações sensíveis (#145) é outro programa e ainda não existe; o registro de e-mails é independente dela.

## Alternativas rejeitadas

- Espelhar no plano de controle os metadados dos tenants para o admin ver tudo: adiado como decisão futura (D1 do #145), nunca por atalho de query.
- Gravar o corpo para depurar ou reenviar: transforma o registro numa tabela de credenciais.
