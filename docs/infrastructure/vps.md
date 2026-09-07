# Primeiro deploy e VPS nova

Procedimento reproduzível de servidor. Sem produto, sem YAML do CI.

IDs, tokens e o IP **desta** conta: `local/README.md` (fora do git). Contrato Kamal: [deploy.md](./deploy.md). CD: [../engineering/cicd.md](../engineering/cicd.md).

Destino do v1: **uma** VM Ampere (arm64), Ubuntu, Docker. Sem segundo host web, sem load balancer Oracle, sem Redis/Postgres.

## Primeiro servidor

1. VM com IP público e SSH (`ubuntu` na imagem Ubuntu da Oracle).
2. Rede da nuvem: 22, 80, 443. **No SO:** iptables 80/443 persistente (na Ubuntu Oracle a Security List sozinha não basta). Não ligar UFW por cima do iptables.
3. Origin Certificate Cloudflare para o apex e `*.dominio`. SSL **Full**, depois **Full (strict)**. Nunca Flexible.
4. DNS: A no apex (proxied) + A `*` (proxied) + `www` CNAME. Não apagar MX/SPF nem registros mais específicos (`pages`, túneis).
5. Preencher `config/deploy.yml`: IP, `builder.arch: arm64`, volume `/rails/storage`, proxy com origin cert e `forward_headers`, **sem** `host:` único.
6. Secrets no GitHub (tabela em [cicd.md](../engineering/cicd.md)).
7. Primeiro `kamal deploy` (ou `workflow_dispatch`). Conferir `https://<apex>/up` 200.
8. Só então deixar o CD automático no push em `main`.

Rails produção: `config.hosts` no apex e nos subdomínios; `assume_ssl` + `force_ssl`; `/up` fora do host authorization.

## VPS nova (migração)

1. Provisionar a VM (mesmo shape/arch se possível).
2. SSH + firewall 80/443 no SO.
3. Apontar DNS para o IP novo (TTL baixo ajuda).
4. Trocar `servers.web` no `deploy.yml`.
5. Deploy. Volume Docker **começa vazio** — restaurar backup do `storage/` se for a mesma produção.
6. Conferir `/up` e um host tenant antes de desligar a VM antiga.

## Não fazer

- Deploy contra IP de exemplo no `deploy.yml`
- Let's Encrypt wildcard no kamal-proxy
- Dois Pumas compartilhando SQLite
- Cortar DNS HTTPS no apex sem 443 na origem
