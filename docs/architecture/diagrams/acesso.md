# Acesso

Fonte: [hosts-and-modules.md](../hosts-and-modules.md). Núcleo `Authorization` (código). Duas persistências, dois catálogos.

```mermaid
flowchart LR
  U["User"] --> M["memberships"]
  M --> G["Group"]
  G --> GR["group_roles"]
  GR --> R["Role"]
  R --> P["Permission — só allow"]
```

```mermaid
flowchart TB
  Authz["Authorization::Checker"]
  subgraph platform ["Plano de controle — Platform"]
    PU["Platform::User"]
    G1["users — grupo padrão"]
    G2["admins — restrito"]
    PU --> G1
    PU --> G2
  end
  subgraph tenant ["Tenant — Organizations"]
    TU["Organizations::User"]
    O["owners: manage * all + api"]
    N["members: entrar"]
    Perm["projeto × recurso × ação × own|all"]
    TU --> O
    TU --> N
    O --> Perm
    N --> Perm
  end
  platform --> Authz
  tenant --> Authz
```

Membership é usuário ↔ grupo. Grupos e papéis são N:N. Sem tabela polimórfica entre os SQLite. O `Checker` não carrega catálogo: compara a string do recurso. Catálogo do portal = `Platform::Permission::RESOURCES`; na org, identifiers publicados. `read` = listar + ver. `all` = ver tudo em modelo com dono. Grupo restrito: só quem já é admin (ou seed). Host `admin.*` = membership em grupo restrito, não uma permissão de catálogo.
