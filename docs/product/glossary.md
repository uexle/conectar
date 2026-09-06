# Glossário

Termos estáveis. Código e URLs seguem esta tabela, não o vocabulário do texto acadêmico.

| Termo | Significado |
| --- | --- |
| Plataforma | O SaaS como um todo (um processo Rails, três hosts). |
| Portal | Superfície em `app.com`: landing, cadastro (compra depois), “minhas organizações”, metadados, billing futuro. |
| Admin da plataforma | Superfície em `admin.app.com` (slug **reservado**). Staff: orgs, metadados, planos, pagamentos. |
| PlatformUser | Identidade do portal (e do staff). Vive no plano de controle. **Não** é o usuário de `{slug}.app.com`. |
| TenantUser | Identidade do produto. Vive no SQLite daquele tenant. Sessão, grupos e papéis só existem ali. |
| Organização / tenant | Cliente comercial. Slug no host. **Um arquivo SQLite.** Tem N projetos. |
| Slug | Identifier do host: único na plataforma, só `[a-z0-9]`, 3–32 caracteres. Não pode ser reservado (`admin`, `www`, `pages`, `raspberry`, …). |
| Plano de controle | SQLite **untenanted**, schema **diferente** do tenant: PlatformUsers, registro/metadados das orgs, staff, lugar futuro de planos e pagamentos. Não guarda projetos, catálogo, registros nem TenantUsers. |
| Catálogo de modelos | Metadados no SQLite do tenant, por projeto. |
| Projeto | Espaço de modelagem dentro do tenant. Identificado por `identifier` (string). Não tem banco próprio. Configura se a API aceita JWT, Basic, ou os dois. |
| Identifier | String pública na URL (projeto, modelo). Não é o id numérico. |
| Modelo | Entidade definida pelo usuário. Depois de publicado, vira tabela (namespaced pelo projeto). |
| Atributo | Campo do modelo. Arquivo é tipo de plataforma (storage), não coluna BLOB. |
| Relação | Vínculo entre modelos do mesmo projeto. v1: N:1 e 1:N. |
| Registro | Linha da tabela de um modelo publicado. |
| Publicar | Materializa/atualiza a tabela e passa a expor UI e API. Só mudanças não destrutivas no v1. |
| Recurso | Um modelo, para permissão e URL. |
| Grupo `owners` / papel `owner` | Seed do tenant: acesso total naquele ambiente (`manage` em `*`). O comprador entra nesse grupo. |
| Papel / grupo (demais) | RBAC aditivo no SQLite do tenant; colaboradores convidados **dentro** do tenant. |
| Tenant (gem) | Identificador do arquivo SQLite = **organização** (o slug). |
| API gerada | `{slug}.app.com/api/projects/:project_identifier/:model_identifier`. TenantUser via JWT e/ou Basic (por projeto). |
| Storage | Disco (Active Storage) para blobs; o banco só guarda a referência. |
| Clone de credencial | Na criação do tenant, copia e-mail + `password_digest` do PlatformUser para um TenantUser novo. Depois as senhas **divergem**. |

No produto, “tenant” e “organização” são o mesmo cliente. No código da gem, `current_tenant` é a organização. PlatformUser e TenantUser **nunca** compartilham tabela nem sessão.
