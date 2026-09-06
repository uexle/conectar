# 0008. Jobs em Solid Queue; Redis e Sidekiq só por necessidade

- Status: aceita
- Data: 2026-09-05

## Contexto

Provisionar o SQLite do tenant (arquivo + schema + seed `owners` + clone de credencial), aplicar DDL de modelos e processar uploads são trabalhos que não devem travar o request. Rails 8 traz Solid Queue no SQLite da aplicação. Redis + Sidekiq só se forem necessários.

## Decisão

Usar **Solid Queue** (e Solid Cache / Solid Cable) no bootstrap. Rodar o supervisor de jobs no mesmo host; em produção inicial, `SOLID_QUEUE_IN_PUMA=true` é aceitável para um único VPS.

Introduzir Redis/Sidekiq somente se aparecer requisito que o Solid não cubra (fila enorme, Pub/Sub entre múltiplos hosts, adapter que a gem tenanted não isole bem). Essa introdução será um ADR novo.

## Consequências

- Menos acessórios no Kamal (sem Redis no v1).
- Volume Docker de `storage/` precisa persistir também os SQLite do Solid.
- Job de provisionamento corre no contexto do tenant novo; não logar `password_digest`. Falha no meio não pode deixar org no registry sem SQLite (ou deve marcar status e permitir retry).
- Escala horizontal de web workers exigirá reconsiderar o adapter; isso está fora do v1.

## Fontes

- [Solid Queue](https://github.com/rails/solid_queue)
- Documentação Kamal de volume para SQLite
