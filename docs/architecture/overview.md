# Arquitetura — visão geral

Monolito Rails, um processo, **três hosts**, plano de controle + um SQLite por organização:

```
 app.com          admin.app.com           acme.app.com
 (portal)         (staff; slug reservado) (tenant)
      │                  │                      │
      └──── plano de ────┘                      │
            controle                            │
            PlatformUser                        │
            orgs / metadados                    │
            Billing (futuro)                    ▼
                                         SQLite do tenant
                                         TenantUser, projetos,
                                         catálogo, registros
```

```
                    ┌─────────────────────────────────────┐
   host → superfície│  Puma + Thruster                    │
                    │  Hotwire + I18n  │  REST /api       │
                    └──────────┬──────────────┬───────────┘
                               │              │
                 cookie host-only          token API
                 (portal ≠ tenant)         (TenantUser)
                               │              │
                    ┌──────────▼──────────────▼───────────┐
                    │  Apex / admin: sem tenanted         │
                    │  {slug}: host → tenant (org)        │
                    │          path → projeto             │
                    │  Access: só no tenant               │
                    └──────────┬──────────────┬───────────┘
                               │              │
              plano de controle│              │ SQLite do tenant
              schema próprio   │              │ schema próprio
                               │              │ + Active Storage
                    PlatformUser,            TenantUser, projetos,
                    registry, metadados,     catálogo, registros,
                    staff, Billing futuro    RBAC, blobs no disco
```

A UI não é SPA cliente da API. A API só existe no host do tenant.

Criar organização no portal provisiona o SQLite e clona e-mail/senha para um TenantUser owner. Criar projeto não cria banco.

Detalhes: [identity-and-hosts.md](./identity-and-hosts.md), [data-isolation.md](./data-isolation.md), [access-control.md](./access-control.md), [generated-api.md](./generated-api.md), [url-map.md](./url-map.md), [files-and-storage.md](./files-and-storage.md).
