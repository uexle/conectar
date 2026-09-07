# 0011. Ferramentas de desenvolvimento e fontes de prática

- Status: aceita
- Data: 2026-09-05

## Contexto

O desenvolvimento será em Cursor/VS Code no WSL2. Ruby LSP e Herb foram pedidos. O código precisa seguir fontes reconhecidas, não receitas aleatórias de blog.

## Decisão

### Editor

- **Ruby LSP** (Shopify) para Ruby: hover, go to definition, format via RuboCop do projeto.
- **Herb** para HTML+ERB: language server + `herb analyze` no CI quando o volume de views justificar (não bloqueia o bootstrap).
- Extensões Cursor/VS Code: Ruby LSP, Herb LSP, Tailwind CSS IntelliSense (classes daisyUI/Tailwind).

`ruby-lsp` e `ruby-lsp-rails` ficam no grupo `:development` do Gemfile (o gerador Rails já puxa o essencial; completar na primeira task se faltar).

### Fontes que valem como referência

Backend e app Rails (monolito):

- [Rails Guides](https://guides.rubyonrails.org/) — especialmente Layouts & Rendering, Routing, Security, Multiple Databases, Testing, Engines
- [Rails Doctrine](https://rubyonrails.org/doctrine)
- [37signals Dev](https://dev.37signals.com/) e o guia da gem tenanted — multi-tenant SQLite
- OWASP: [ASVS](https://owasp.org/www-project-application-security-verification-standard/) e [API Security Top 10](https://owasp.org/API-Security/)

Frontend no monolito:

- [Hotwire](https://hotwired.dev/) e handbooks Turbo/Stimulus
- [daisyUI docs](https://daisyui.com/docs/intro/)
- [Tailwind CSS](https://tailwindcss.com/docs)

Monolito modular (quando as bordas existirem):

- Davidslv, *The Modular Monolith in Rails* (comparação engines vs Packwerk vs namespaces)
- Shopify Packwerk — só como leitura; não instalar ainda

API e segurança de app:

- [OpenAPI Specification](https://spec.openapis.org/oas/latest.html) — só se a geração automática entrar
- [OWASP API Security Top 10](https://owasp.org/API-Security/)
- [Rails security guide](https://guides.rubyonrails.org/security.html)

Não usar como fonte primária: tutoriais de SPA + Rails API-only, gems abandonadas de multi-tenant (Apartment), nem “service objects everywhere” como arquitetura default. Artigos da fundamentação teórica da monografia não entram nesta lista.

## Consequências

- O editor e o CI falam a mesma língua (RuboCop omakase).
- Herb no CI pode falhar em ERB gerado; introduzir o job quando as views estáveis existirem.
