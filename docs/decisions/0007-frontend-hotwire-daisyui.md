# 0007. Frontend: Hotwire, daisyUI e I18n

- Status: aceita
- Data: 2026-09-05
- Atualizado: 2026-09-05 (locale `en` + I18n)

## Contexto

A UI é HTML no monolito, não um SPA. daisyUI foi pedido. Este WSL não tem Node nativo; o `npm` do Windows não deve ser usado. A interface preferida é inglês, com tradução possível depois.

## Decisão

- Turbo / Stimulus só onde HTML não chega.
- Tailwind v4 (`tailwindcss-rails`) + daisyUI 5 como plugin.
- daisyUI **sem Node** no repo (ESM standalone). Plano B: `package.json` mínimo e nvm no WSL.
- Sem webpack, esbuild, React ou Vue.
- **I18n desde o primeiro layout:** `config.i18n.default_locale = :en`, YAML em `config/locales`, toda string de tela via `t(...)`. Identifiers, rotas e código em inglês. Um locale extra (`pt-BR`) pode ser adicionado sem redesenhar views.

Layouts por host: portal (landing, cadastro, minhas orgs); admin da plataforma; app do tenant (lista de projetos); app de um projeto.

Arquivo: input `file_field` na UI; o controller encaminha ao Active Storage. Sem guardar o arquivo em coluna SQLite.

## Consequências

- `bin/dev` (Puma + tailwind watch) é o fluxo local.
- Copy novo = chave de locale, não string crua na view.

## Fontes

- [Hotwire](https://hotwired.dev/)
- [tailwindcss-rails](https://github.com/rails/tailwindcss-rails)
- [daisyUI](https://daisyui.com/)
- [Rails Internationalization](https://guides.rubyonrails.org/i18n.html)
- Herb — qualidade de ERB (ADR 0011)
