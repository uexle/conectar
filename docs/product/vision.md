# Visão do produto

## Em uma frase

Plataforma SaaS em que uma organização (tenant) modela dados no navegador, publica esses modelos como tabelas no SQLite do tenant — particionadas por projeto — e gerencia registros pela UI e por uma API REST gerada, com controle de acesso por papéis.

## Problema

CRUD de API ainda é trabalho repetitivo. Geradores estáticos exigem novo ciclo a cada mudança de modelo. Equipes pequenas precisam de backend utilizável, isolamento entre clientes e permissões explícitas.

## Proposta

Há dois caminhos de acesso ([ADR 0013](../decisions/0013-portal-admin-tenant-identity.md)):

1. **Novo cliente** — landing em `app.com` → cadastro (compra depois) → a plataforma cria a organização, o SQLite do tenant e um TenantUser *owner* com o mesmo e-mail/senha usados no portal, só para o comprador entrar em `{slug}.app.com`.
2. **Tenant já existente** — login direto em `{slug}.app.com` (TenantUser). Colegas convidados no tenant não passam pelo portal.

No ambiente do tenant o usuário define projetos, entidades/atributos/relações, publica o modelo e imediatamente:

- lista, cria, edita e exclui registros na interface web (inglês + I18n);
- faz o mesmo pela API REST (JWT e/ou HTTP Basic, credenciais do TenantUser);
- restringe ações via usuários, grupos e papéis (permissão aditiva, negada por padrão);
- anexa arquivos quando o modelo tiver esse atributo (blob no storage).

Não há webhooks: o cliente consome a API.

O portal (`app.com`) não é o produto: é landing, cadastro, metadados da organização e, depois, planos/pagamentos. Staff opera em `admin.app.com`. Usuários do portal **não** são os usuários do tenant.

## Não-objetivos do v1

Ver [out-of-scope.md](./out-of-scope.md). Sem GraphQL, sem HATEOAS, sem cobrança ainda (gancho no plano de controle), sem construtor de telas além do CRUD, sem sincronizar senha portal↔tenant depois do clone.

## Público inicial

- Demonstração do TCC.
- Equipes que prototipam um backend CRUD isolado por cliente.

## Resultado esperado

Aplicação no ar + código + testes que mostrem os três hosts, o cadastro que provisiona tenant + owner, modelagem dinâmica, API gerada, UI de registros, RBAC e um SQLite por organização num monolito Rails.
