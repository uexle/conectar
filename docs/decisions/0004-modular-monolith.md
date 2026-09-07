# 0004. Monolito modular por namespaces, sem Packwerk no dia 1

- Status: aceita
- Data: 2026-09-05

## Contexto

O produto tem domínios distintos (plataforma, organização, projeto, schema, registros, API gerada, acesso). Um monolito modular evita microserviços e ainda deixa as bordas visíveis. Packwerk (Shopify) e engines Rails são os mecanismos famosos de enforcement. Ambos têm custo de setup. O pedido é não introduzir ferramenta que possa ser adicionada depois sem prejuízo.

Fontes atuais (2026) coincidem nisto: em app nova e pequena, o primeiro passo correto é **módulo namespaced + API pública por convenção**. Packwerk ou engine entram quando as bordas já existem e começam a vazar.

## Decisão

Um único processo Rails. Domínios documentados em [../product/domains.md](../product/domains.md). No código, namespaces Ruby (`Platform`, `Organizations`, `Access`, `Projects`, `Schema`, `Records`, `GeneratedApi`) e pastas correspondentes quando o volume justificar — não no `rails new`.

Regras desde o início:

- Um domínio não lê tabelas do outro por atalho; passa por uma fachada (objeto de serviço ou query explícita).
- `Platform` não autentica o tenant; `Access` não lê PlatformUser.
- Schema e Records não conhecem cobrança. Um domínio `Billing` futuro pode recusar ações sem os outros importarem um gateway.
- O plano de controle não consulta o SQLite do tenant fora de um contexto de tenant (o provisionamento entra no tenant só para seed + clone).

Não instalar Packwerk, packs-rails nem engines no bootstrap. Reavaliar quando houver mais de um desenvolvedor ou um domínio claramente extraível.

## Consequências

- Início rápido, alinhado a “só o necessário”.
- A borda depende de disciplina e revisão, não de CI estático.
- A documentação de domínios precisa existir *antes* do código crescer.

## Fontes

- [Getting Started with Engines](https://guides.rubyonrails.org/engines.html)
- [The Modular Monolith in Rails (Davidslv, Rails 8 / Zeitwerk)](https://davidslv.uk/modular-monolith-rails/)
- Packwerk (Shopify) — adiar, não descartar
- Rails Doctrine (*convention over configuration*, *omakase*)
