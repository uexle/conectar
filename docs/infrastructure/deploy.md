# Kamal (`config/deploy.yml`)

O que o arquivo de deploy precisa garantir. Servidor: [vps.md](./vps.md). Secrets: [secrets.md](./secrets.md). Workflow: [../engineering/cicd.md](../engineering/cicd.md).

## Contrato

- Um host web. `ssh.user: deploy` (grupo `docker`, sem sudo). `ubuntu` só no bootstrap da VM.
- Registry **local** `localhost:5555` (Kamal sobe `registry:3` na máquina que dispara o deploy e faz túnel SSH até a VM). Sem GHCR no v1.
- Volume `projeto_api_storage:/rails/storage` (SQLite + blobs). Sem isso cada deploy apaga dados.
- `builder.arch: arm64` e `builder.remote` na própria VM Ampere (o runner do GitHub é amd64).
- Proxy: origin cert via secrets, `forward_headers: true`, `hosts` = apex + `*.apex` (nunca um hostname só). Sem Let's Encrypt.
- Env claro: `APP_HOST`, `SOLID_QUEUE_IN_PUMA: true`, `WEB_CONCURRENCY` = OCPUs da VM.
- Env secret: `RAILS_MASTER_KEY`.

```yaml
proxy:
  ssl:
    certificate_pem: CERTIFICATE_PEM
    private_key_pem: PRIVATE_KEY_PEM
  hosts:
    - uexle.me
    - "*.uexle.me"
  forward_headers: true
```

Kamal 2 recusa SSL sem `host`/`hosts`. A lista é o apex **e** o wildcard — não um hostname único (isso quebraria `admin` e os slugs).

### Por que não GHCR no v1

Build e runtime são **o mesmo** Ampere. Mandar a imagem ao GHCR só para puxar de volta exige `docker login` **na VPS**. O Kamal 2.12 faz `docker login -u … -p …`; o Docker 29 recusa (`denied` no GHCR) e o escape da senha no SSH ainda altera o token. O registry local é o recurso oficial do Kamal para esse caso: **não há login**. GHCR volta a fazer sentido se houver um segundo builder ou promoção de imagem entre ambientes.

Antes do primeiro `bin/kamal setup`:

1. SSH + firewall 80/443 no SO.
2. PEMs em `local/certs/` (e nos secrets do GitHub, se for usar o workflow).
3. IP real em `servers.web` e em `builder.remote` (`ssh://deploy@IP`).
4. Docker na máquina que dispara o Kamal (WSL ou runner) — o registry local corre lá.
5. DNS só depois do proxy escutar 443.

Garantir: `GET /up` → 200; imagem sem SQLite de dados nem blobs.

Não no v1: vários hosts web, accessory Redis/Postgres, Kubernetes, LB Oracle, Let's Encrypt wildcard, GHCR.
