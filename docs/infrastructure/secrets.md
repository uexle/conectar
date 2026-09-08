# Variáveis, secrets e o que vai para o git

Três camadas. Valores desta conta só em `local/` e no GitHub. O git guarda **nomes** e o contrato.

## O que vive onde

| Onde | Conteúdo | Git |
| --- | --- | --- |
| `local/env` | IDs Oracle, zona DNS, token Cloudflare (DNS), `ORIGIN_IP`, `INSTANCE_ID`, `APP_HOST` | não |
| `local/certs/origin.pem` + `origin-key.pem` | Origin Certificate | não (`*.pem`) |
| `config/master.key` | Chave das credentials Rails | não |
| `.kamal/secrets` | Como **carregar** os secrets (ENV ou arquivo) | sim |
| `config/deploy.yml` | IP público, registry local, env claro (`APP_HOST`, Solid Queue, concurrency) | sim |
| GitHub Actions secrets | Cópia para o CD | UI do GitHub |
| GitHub Actions variables | opcional; não precisa se o YAML já tem `APP_HOST` | — |

`cp local/env.example local/env` numa máquina nova. `source`:

```bash
set -a && source local/env && set +a
```

## `local/env`

| Nome | Papel |
| --- | --- |
| `COMPARTMENT_ID` | OCI CLI (tenancy/root serve) |
| `CF_ZONE_NAME` | Zona Cloudflare |
| `GITHUB_PAGES_HOST` | `*.github.io` do Pages (`pages.` cinza) |
| `CLOUDFLARE_API_TOKEN` | Só DNS; **não** emite Origin CA |
| `ORIGIN_IP` | IPv4 público da VM |
| `INSTANCE_ID` | OCID da compute |
| `APP_HOST` | Apex (`uexle.me` nesta conta) |
| `SUBNET_ID` / `IMAGE_ID` / `AD` | Só se for lançar outra VM (`oci-launch-instance.sh`) |

Token Cloudflare: permissão de edit da zona, não “global”. Rodar se vazar.

## Kamal (`.kamal/secrets`)

O dotenv do Kamal **não** entende `${VAR:-default}`. Use só `$(cat arquivo)` (como o template do Kamal). No Actions, gravar os mesmos arquivos a partir dos secrets **antes** de `bin/kamal deploy`.

| Secret | Local | GitHub Actions |
| --- | --- | --- |
| `RAILS_MASTER_KEY` | `config/master.key` | secret → `config/master.key` no runner |
| `CERTIFICATE_PEM` | `local/certs/origin.pem` | secret → `local/certs/origin.pem` |
| `PRIVATE_KEY_PEM` | `local/certs/origin-key.pem` | secret → `local/certs/origin-key.pem` |

Env **claro** no `deploy.yml` (não é secret): `APP_HOST`, `SOLID_QUEUE_IN_PUMA`, `WEB_CONCURRENCY`.

## GitHub (repositório)

Ver tabela em [../engineering/cicd.md](../engineering/cicd.md). Colar PEMs com as linhas `BEGIN`/`END`. `SSH_PRIVATE_KEY` = conteúdo de `~/.ssh/id_ed25519_projeto_api` (a **privada**). O Kamal usa essa chave como usuário **`deploy`**.

## Máquina nova do operador

1. Clonar o repo, copiar `master.key` de um cofre.
2. `cp local/env.example local/env` e preencher.
3. `local/ssh-key.sh` se a chave SSH ainda não existe; a pública vai na VM.
4. `local/certs/` com o origin cert (ou emitir de novo no painel se for outro domínio).
5. `~/.ssh/config` com `HostName` = `ORIGIN_IP`.
6. Secrets no GitHub iguais aos da tabela — senão o CD não consegue.

Não commitar `local/`. Não colar PEM ou `master.key` em ADR, README ou issue.
