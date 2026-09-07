# 0002. Stack Rails 8 e omissão consciente de peças

- Status: aceita
- Data: 2026-09-05
- Atualizado: 2026-09-07 (Ruby 4.0; locales en e pt-BR)

## Contexto

SaaS web com UI e API, um só monolito, sem inflar o `rails new`. Rails 8 já entrega SQLite em produção, Hotwire, Solid, Propshaft, importmaps e Kamal.

## Decisão

**Rails 8.1** e **Ruby 4.0** (`.ruby-version`). Nome interno da aplicação: **`projeto-api`** (`--name=projeto-api`, módulo `ProjetoApi`). Gerar com os padrões do framework. Omitir só o que não entra agora e pode voltar depois.

Incluir desde o `rails new`:

- SQLite3
- Hotwire e importmap
- Tailwind via `tailwindcss-rails`
- **Active Storage** (disco local em `storage/`) — atributos de arquivo e anexos futuros
- I18n Rails; locales `en` e `pt-BR` (`en` default; ver ADR 0007)
- Solid Cache, Queue e Cable
- Kamal, Docker, Thruster
- Minitest (incluindo system tests)
- RuboCop omakase, Brakeman, bundler-audit
- CI gerado pelo Rails (depois customizado)
- Action Mailer (reset de senha, convites)

Omitir:

- jbuilder
- Action Mailbox
- Action Text
- Devcontainer

Não usar Devise no v1. Gerador `bin/rails generate authentication`: o código da sessão fica na app, o que facilita 2FA ou OmniAuth depois sem lutar com uma DSL. SSO/2FA **não** entram no v1, mas o login não deve assumir para sempre “só senha no mesmo request”.

Não adicionar RSpec, FactoryBot, Webpack, esbuild, Redis ou Sidekiq no bootstrap.

## Consequências

- Volume de produção precisa persistir SQLite **e** blobs do Active Storage.
- daisyUI: ADR 0007.
- Gateway de pagamento não entra em gem agora; quando entrar, é domínio novo, não recorte do auth generator.

## Fontes

- [Rails Doctrine](https://rubyonrails.org/doctrine)
- [Getting Started with Rails](https://guides.rubyonrails.org/getting_started.html)
- [Rails 8 release notes](https://guides.rubyonrails.org/8_0_release_notes.html)
- [Active Storage Overview](https://guides.rubyonrails.org/active_storage_overview.html)
- [Rails Internationalization](https://guides.rubyonrails.org/i18n.html)
