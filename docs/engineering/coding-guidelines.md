# Diretrizes de código (alto nível)

Aplicar depois que a app existir. Não é um styleguide completo: RuboCop omakase já formata.

## Rails, não teatro

- CRUD e form objects só quando o controller ficar opaco. Não criar camada de “service” para cada ação.
- `ActiveRecord` no domínio dono da tabela. Sem repositórios genéricos.
- JSON na API: `render json:` + objeto de erro comum. Sem jbuilder.
- Jobs para trabalho lento (provisionar SQLite do tenant, publicar schema). Não para o request de login. Provisionamento não loga `password_digest`.
- Strings de UI via I18n (`en`).

## Bordas

Respeitar [../product/domains.md](../product/domains.md). Se um namespace precisa de dado de outro, passar por um método com nome de caso de uso, não por `OtherDomain::Model.find` espalhado.

## Segurança

- Autorização no servidor, sempre.
- Strong parameters / lista explícita de atributos do schema publicado.
- Scopes de tenant: nunca `Model.unscoped` em request web/API sem justificativa e teste.
- Segredos só em credentials ou env; nunca em ADR ou README.

## Front

- ERB + componentes daisyUI. Stimulus para o mínimo.
- Turbo Frame para listas e formulários que substituem um pedaço da página.
- Acessibilidade básica dos componentes daisyUI (labels, botões reais).

## Testes

- Feliz e infeliz: permissão negada, tenant errado, JSON 422, cookie do portal no host do tenant, slug reservado, JWT expirado, Basic inválido, esquema de API desligado no projeto.
- Fixtures pequenas por domínio.
- System test só nos fluxos da banca, não em cada flash.

## Commits e PRs

- Commits: [Conventional Commits](https://www.conventionalcommits.org/) — `feat:`, `fix:`, `chore:`, `docs:`, `ci:`, `test:`, `refactor:`. Inglês, imperativo.
- PRs: título começando com verbo (`Add`, `Fix`, `Update`, `Remove`). Um assunto por PR.

## Fontes

Quando houver dúvida de “como o Rails faria”, abrir o guia oficial antes de copiar um artigo. Lista no [ADR 0011](../decisions/0011-tooling-and-sources.md).
