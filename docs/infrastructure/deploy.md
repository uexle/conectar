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

### Registry (v1)

Um VPS, um operador. O Kamal (desde 2.8) e o `deploy.yml` gerado pelo Rails usam `localhost:5555`: registry **só em loopback**, túnel SSH para a VM, **sem senha**. Não é improvisação.

GHCR é o hábito de times com vários servidores ou vários deploys a partir do mesmo digest. Aqui o build já é na origem; publicar no GitHub só para puxar de volta:

- exige `docker login` na VPS;
- o Kamal 2.12 faz `docker login -u … -p …` (token visível em `ps` — pior, não melhor);
- o Docker 29 recusa esse `-p` no GHCR.

Não usar shim de `docker` na VPS. Não rebaixar o Docker. GHCR volta com segundo host ou quando o Kamal autenticar por stdin.

A máquina que dispara o deploy (WSL ou runner do Actions) precisa de Docker. O CD no GitHub é o procedimento repetível; o laptop é o primeiro `setup`.

Antes do primeiro `bin/kamal setup`:

1. SSH + firewall 80/443 no SO.
2. PEMs em `local/certs/` (e nos secrets do GitHub, se for usar o workflow).
3. IP real em `servers.web` e em `builder.remote` (`ssh://deploy@IP`).
4. Docker na máquina que dispara o Kamal (WSL ou runner) — o registry local corre lá.
5. DNS só depois do proxy escutar 443.

Garantir: `GET /up` → 200; imagem sem SQLite de dados nem blobs.

Não no v1: vários hosts web, accessory Redis/Postgres, Kubernetes, LB Oracle, Let's Encrypt wildcard, GHCR.
