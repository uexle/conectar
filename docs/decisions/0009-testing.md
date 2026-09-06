# 0009. Testes com Minitest

- Status: aceita
- Data: 2026-09-05

## Contexto

O pedido é o padrão Rails. Introduzir RSpec agora seria bloat e um segundo estilo para a banca.

## Decisão

- Minitest para unit, integração (`ActionDispatch::IntegrationTest`) e system tests (Capybara + Selenium/headless Chrome já gerados pelo Rails).
- Fixtures Rails no início; factories só se as fixtures se tornarem um problema.
- Toda regra de autorização e de isolamento de projeto precisa de teste de integração que prove o caso negativo (outro projeto, papel só-leitura, request sem tenant).
- System tests cobrem os fluxos da UI que o TCC vai demonstrar: criar projeto, publicar modelo, CRUD de registro.
- A API genérica tem testes de integração por verbo HTTP e código de status.

Não exigir cobertura percentual no bootstrap. Exigir que CI execute `bin/rails test` e, quando estável, `bin/rails test:system`.

## Consequências

- CI sem serviço Postgres/Redis.
- System tests precisam de Chrome no runner (o workflow gerado pelo Rails 8 já contempla isso nas versões recentes; a primeira task de CI confirma).

## Fontes

- [A Guide to Testing Rails Applications](https://guides.rubyonrails.org/testing.html)
- Rails omakase CI
