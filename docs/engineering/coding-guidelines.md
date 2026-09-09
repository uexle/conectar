# Diretrizes de código (alto nível)

Aplicar depois que a app existir. Não é um styleguide completo: RuboCop omakase já formata.

## Rails, não teatro

- CRUD e form objects só quando o controller ficar opaco. Não criar camada de “service” para cada ação.
- `ActiveRecord` no domínio dono da tabela. Sem repositórios genéricos.
- JSON na API: `render json:` + objeto de erro comum. Sem jbuilder.
- Jobs para trabalho lento (provisionar SQLite do tenant, publicar schema). Não para o request de login. Provisionamento não loga `password_digest`.
- Strings de UI via I18n (`en` e `pt-BR`).

## Bordas

Respeitar [../product/domains.md](../product/domains.md). Se um namespace precisa de dado de outro, passar por um método com nome de caso de uso, não por `OtherDomain::Model.find` espalhado.

## Segurança

- Autorização no servidor, sempre.
- Strong parameters / lista explícita de atributos do schema publicado.
- Scopes de tenant: nunca `Model.unscoped` em request web/API sem justificativa e teste.
- Segredos só em credentials ou env; nunca em ADR ou README.

## Front

- ERB + daisyUI a partir de [../design/foundations.md](../design/foundations.md) (marca) e [../design/ui.md](../design/ui.md) (casca). Stimulus para o mínimo. Sem Figma. HTML+ERB: Herb (LSP no editor; `bin/herb analyze` no CI).
- Turbo Frame para listas e formulários que substituem um pedaço da página.
- Acessibilidade básica dos componentes daisyUI (labels, botões reais).

## Testes

- Feliz e infeliz: permissão negada, tenant errado, JSON 422, cookie do portal no host do tenant, slug reservado, JWT expirado, Basic inválido, esquema de API desligado no projeto.
- Fixtures pequenas por domínio.
- System test só nos fluxos da banca, não em cada flash.

## Fontes

Quando houver dúvida de “como o Rails faria”, abrir o guia oficial antes de copiar um artigo. Lista no [ADR 0011](../decisions/0011-tooling-and-sources.md).
