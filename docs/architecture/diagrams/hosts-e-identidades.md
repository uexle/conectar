# Hosts e identidades

Fonte: [hosts-and-modules.md](../hosts-and-modules.md). O plano de controle **não** é um tenant da gem. Dashboard é caminho no apex, não um quarto host.

```mermaid
flowchart TB
  subgraph dns ["DNS: apex + wildcard"]
    apex["app.com<br/>landing, signup, login, /dashboard"]
    admin["admin.app.com<br/>slug reservado — staff"]
    slug["{slug}.app.com<br/>produto + API"]
  end

  subgraph untenanted ["SQLite untenanted — plano de controle"]
    pu["Platform::User"]
    org["Platform::Organization"]
    pg["Grupos users / admins"]
  end

  subgraph tenanted ["SQLite do tenant — um arquivo por org"]
    tu["Organizations::User"]
    proj["Projetos, catálogo, registros"]
    tg["Grupos owners / members"]
  end

  apex --> untenanted
  admin --> untenanted
  slug --> tenanted
  org -->|"create_tenant + clone"| tenanted
```

Cookie **host-only**: sessão do apex não vale em `admin` nem em `{slug}`. Staff entra de novo em `admin.app.com` — o mesmo `Platform::User`, grupo `admins`.
