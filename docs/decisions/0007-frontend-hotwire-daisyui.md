# 0007. Frontend: Hotwire, daisyUI e I18n

- Status: aceita
- Data: 2026-09-05
- Atualizado: 2026-09-10 (marca conectar; um cromático por tema: Accent no claro, Mustard no escuro; Cal Sans só na logo; hover = escurecimento padrão)
- Atualizado: 2026-09-07 (tokens Graphite/Mustard, accent violeta, Outfit, tema do sistema, locales pt-BR e en)

## Contexto

A UI é HTML no monolito, não um SPA. daisyUI foi pedido. Este WSL não tem Node nativo; o `npm` do Windows não deve ser usado. As telas saem em **português (pt-BR)** e **inglês (en)** desde o primeiro layout.

## Decisão

- Turbo / Stimulus só onde HTML não chega.
- Tailwind v4 (`tailwindcss-rails`) + daisyUI 5 como plugin.
- daisyUI **sem Node** no repo (ESM standalone). Plano B: `package.json` mínimo e nvm no WSL.
- Sem webpack, esbuild, React ou Vue.
- **I18n desde o primeiro layout:** locales `en` e `pt-BR`. `config.i18n.default_locale = :en`, `available_locales` os dois, YAML em `config/locales` (`en.yml` e `pt-BR.yml`). Toda string de tela via `t(...)`. Identifiers, rotas, código e chaves JSON da API em inglês.
- Marca (identidade só) em [../design/foundations.md](../design/foundations.md). Casca, tokens e componentes em [../design/ui.md](../design/ui.md). Espécime [../design/preview.html](../design/preview.html). Sem Figma.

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
