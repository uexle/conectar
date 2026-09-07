# Especificação funcional (alto nível)

Atores: **visitante**, **PlatformUser** (portal), **staff** (`admin.app.com`), **TenantUser** (produto; em especial o grupo `owners`).

Locale das telas: **pt-BR** e **en** ([ADR 0007](../decisions/0007-frontend-hotwire-daisyui.md)). Identifiers e rotas em inglês.

Normativo de hosts e identidade: [ADR 0013](../decisions/0013-portal-admin-tenant-identity.md), [../architecture/identity-and-hosts.md](../architecture/identity-and-hosts.md).

## 1. Portal (`app.com`)

- Landing / home. Páginas estáticas de pricing **depois**; v1 só a home.
- Cadastro público (v1 grátis; compra depois no mesmo fluxo): e-mail, senha, slug da organização (`[a-z0-9]`, 3–32, único, não reservado).
- Login/logout e reset de senha **só deste host** (cookie host-only).
- Área autenticada: “minhas organizações”, metadados do tenant (nome de exibição, slug imutável depois de criado, status). Billing/planos quando existirem.
- Um PlatformUser pode possuir várias organizações. Cada criação dispara um provisionamento novo.
- E-mail já existente no portal: o cadastro público falha; o usuário entra e cria outra org autenticado.
- Staff **não** se cadastra aqui. PlatformUser comum **não** entra em `admin.app.com`.
- O portal **não** lista projetos, **não** faz CRUD de registros, **não** emite token da API gerada.

## 2. Provisionamento (cadastro / compra futura)

Uma unidade de trabalho. Se falhar no meio, não deixar org “meia” sem SQLite ou sem owner.

1. Cria ou reutiliza o PlatformUser no plano de controle.
2. Cria o registro da organização (slug, `created_by_platform_user_id`, metadados).
3. `create_tenant`: arquivo SQLite + schema interno do tenant (diferente do schema do plano de controle).
4. Semeia grupo `owners`, papel `owner` com `manage` em `*` (acesso total naquele tenant).
5. Cria TenantUser com o mesmo e-mail e **cópia do `password_digest` naquele instante**; coloca-o em `owners`.

Depois disso as senhas divergem. Não há FK TenantUser → PlatformUser. Não há membership de produto no plano de controle.

## 3. Tenant (`{slug}.app.com`)

- Login/logout e reset de senha **deste host**, contra TenantUser. Cookie host-only; sessão do portal é inválida aqui.
- Quem já tem tenant entra **direto** nesta URL (owner e demais TenantUsers).
- Convite de colegas: só aqui. O convidado **não** ganha PlatformUser. Se quiser uma org própria, cadastra-se no portal à parte.
- Home do tenant: lista de projetos.
- API gerada neste host, autenticando TenantUser.

## 4. Admin da plataforma (`admin.app.com`)

- Slug reservado: o resolvedor **não** trata como tenant e **não** cria SQLite para `admin`.
- Só staff (PlatformUser com papel de staff, criado por seed/ops, não pelo cadastro público).
- Gerencia organizações, metadados, e o futuro de planos/pagamentos.
- Não é o backoffice do produto do cliente (isso é o tenant owner em `{slug}.app.com`).

## 5. Projeto

- TenantUser autorizado cria projeto: nome + **`identifier` string** único na organização (não o id numérico).
- Não cria banco novo. Grava no SQLite do tenant.
- Criador que ainda não é tenant owner recebe papel `owner` **do projeto** (`manage` em `*`). Quem já está em `owners` do tenant já tem acesso total.
- Listar, abrir, arquivar/excluir (quem tiver permissão).
- URLs: `/projects/:identifier/...` neste host.
- API daquele projeto: flags JWT e/ou Basic (padrão: os dois).

## 6. Modelagem

Quem tem permissão de schema no projeto (tenant owners têm):

- Cria modelo (nome de exibição + identifier).
- Atributos: texto, inteiro, decimal, booleano, data, data/hora, enumeração, referência N:1, arquivo.
- Relações N:1; o 1:N aparece na leitura. Catálogo guarda o tipo da relação (N:N depois).
- Salva rascunho e **publica**. Só então existem tabela, UI e API.

Regras v1:

- Identifier do modelo imutável após a primeira publicação.
- Identifier único por projeto.
- Publicar só aceita mudanças **não destrutivas** (modelo novo, atributo opcional novo, relação N:1 nova).
- Formulário de registro: seletor para N:1; input de arquivo quando couber.

## 7. CRUD web

`/projects/:project_identifier/:model_identifier` em `{slug}.app.com`

- Lista paginada, new/edit/show, delete com confirmação.
- Arquivo: upload na UI → Active Storage; a página mostra o anexo.
- Papéis escondem ações na UI; o servidor ainda autoriza o POST.

Hotwire; a UI não consome a API gerada.

## 8. CRUD API

`/api/projects/:project_identifier/:model_identifier` em `{slug}.app.com`

- Auth: TenantUser via **JWT** e/ou **HTTP Basic**, configurável **por projeto** (padrão: os dois). Nunca PlatformUser. Sem cookie. Detalhe: [ADR 0014](../decisions/0014-generated-api-authentication.md).
- Mesma autorização da UI. JSON.
- Sem webhooks de saída ([ADR 0015](../decisions/0015-no-outbound-webhooks.md)).
- Arquivo na escrita: objeto com filename, content type e **base64**. Na leitura: metadados + URL, não o blob no banco.
- Contrato: [../architecture/generated-api.md](../architecture/generated-api.md).

## 9. Acesso (dentro do tenant)

Dados no SQLite do tenant:

- Grupo `owners` / papel `owner`: `manage` em `*` em **todo** o tenant (projetos, schema, convites, CRUD).
- Demais: vincular TenantUsers, grupos, papéis, permissões `(recurso, ação)` por projeto.
- União aditiva. Ausência = negado.
- Recursos: cada modelo publicado e `schema`.

Não existe “membro da organização” no plano de controle para usar o produto.

## 10. Documentação OpenAPI

Desejável se for barato gerar do catálogo. Não é prioridade. Pode ficar fora do TCC.

## 11. Transversal

- Query de negócio de um tenant nunca lê o SQLite de outro.
- Sem contexto de tenant, não há query tenantada. Apex e `admin` nunca entram no middleware tenanted.
- Projetos no mesmo tenant isolam-se por identifier / prefixo de tabela / RBAC.
- Toda ação em recurso de projeto é autorizada no servidor.
- Logs sem senha, token JWT nem header `Authorization`.
- Cookie de sessão sem `Domain=.app.com`.

## Fatias depois do esqueleto Rails + CI

1. I18n + layouts (portal, admin, tenant).
2. PlatformUser: sessão no apex; staff só no host admin (UI admin pode ser mínima no início).
3. Organização + slug + `create_tenant` + seed owners + clone de credencial + login TenantUser no subdomínio. Testes de cookie e de slug reservado.
4. Projeto (`identifier`) no banco do tenant.
5. Modelagem + publicação aditiva + arquivo.
6. CRUD web.
7. API gerada (TenantUser, JWT e Basic).
8. Grupos e papéis além do owner (pode começar owner-only).
9. OpenAPI só se ainda fizer sentido e for barato.
