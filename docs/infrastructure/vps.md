# Primeiro deploy e VPS nova

Procedimento reproduzível. Sem produto. IDs e tokens **desta** conta: `local/` (fora do git). Contrato Kamal: [deploy.md](./deploy.md). Variáveis: [secrets.md](./secrets.md). CD: [../engineering/cicd.md](../engineering/cicd.md).

Destino do v1: **uma** VM Ampere (arm64), Ubuntu, Docker. Sem segundo host web, sem load balancer Oracle, sem Redis/Postgres.

## Ordem (não pular)

1. IP público + SSH com chave (ainda sem HTTP).
2. Firewall **no SO** (80/443 antes do REJECT). Conferir que UFW está inativo.
3. Origin Certificate no painel Cloudflare (apex + `*.dominio`). SSL **Full**. Nunca Flexible.
4. `bin/kamal setup` (instala Docker, sobe kamal-proxy com o cert, volume).
5. DNS apex + `*` + `www` **proxied**, só com 443 de fato aberto na origem.
6. `https://<apex>/up` → 200. Aí SSL **Full (strict)**.
7. CD: só `workflow_dispatch` até esse `/up`. Depois, push em `main`.

## Primeiro SSH

A imagem Oracle traz `ubuntu` (sudoer, **não** é root). Serve só para bootstrap: firewall, criar o usuário de deploy. Kamal, CD e o dia a dia usam **`deploy`**.

Chave: `~/.ssh/id_ed25519_projeto_api` (`local/ssh-key.sh`).

```bash
set -a && source local/env && set +a
# bootstrap (sudo): só o necessário
ssh -i ~/.ssh/id_ed25519_projeto_api ubuntu@"$ORIGIN_IP"
# deploys:
ssh -i ~/.ssh/id_ed25519_projeto_api deploy@"$ORIGIN_IP"
```

`~/.ssh/config` (o IP não vai para o git):

```
Host projeto-api-vps
  HostName <ORIGIN_IP>
  User deploy
  IdentityFile ~/.ssh/id_ed25519_projeto_api
  IdentitiesOnly yes
```

Na VM nova, como `ubuntu`: `bash ops/create-deploy-user.sh` (cópia via scp). O script cria `deploy`, copia a chave de `ubuntu`, coloca no grupo `docker`, **sem senha e sem sudo**.

Nesta imagem: `PasswordAuthentication no`, `PubkeyAuthentication yes`. Não ligar senha. Não mudar a porta 22 (security list da VCN). Root não é o usuário de deploy.

## Firewall no SO

Na Ubuntu da Oracle a Security List **não basta**: iptables tem REJECT depois do 22. HTTP/HTTPS precisam de regra **antes** desse REJECT. Script: [`ops/vm-firewall.sh`](../../ops/vm-firewall.sh).

```bash
scp -i ~/.ssh/id_ed25519_projeto_api ops/vm-firewall.sh ubuntu@"$ORIGIN_IP":
ssh -i ~/.ssh/id_ed25519_projeto_api ubuntu@"$ORIGIN_IP" 'bash ~/vm-firewall.sh'
```

Conferir: regras 80 e 443 **acima** da linha `REJECT`. Não habilitar UFW.

Nada escuta 80/443 até o kamal-proxy. Da sua máquina, `nc` deve recusar a conexão (refused), não expirar (timeout).

## Origin cert

Painel Cloudflare → SSL/TLS → Origin Server → Create. 15 anos, RSA, hostnames: apex e `*.dominio`.

O token de DNS **não** emite Origin CA. Guardar PEM em `local/certs/origin.pem` e `local/certs/origin-key.pem` (gitignored). Nomes que o Kamal lê: [secrets.md](./secrets.md).

SSL do zone: **Full** até o proxy servir esse cert; **Full (strict)** só depois de `/up` 200 em HTTPS.

## DNS

`bash local/cloudflare-dns.sh app` com `ORIGIN_IP` definido. Cria A no apex e em `*` (proxied) e CNAME `www`. **Não** apaga MX, SPF, `pages` nem `raspberry`.

Não apontar o apex sem 443 na origem (kamal-proxy no ar). Sem isso o laranja Cloudflare devolve 521/526.

## Kamal

Preencher `config/deploy.yml`: IP, `ssh.user: deploy`, registry `localhost:5555`, `builder.arch: arm64`, `builder.remote` `ssh://deploy@IP`, volume, proxy com origin cert, `forward_headers: true`, `hosts` = apex + `*.apex` (nunca um hostname só).

Primeira vez, da WSL (Docker local não precisa — o build é remote arm64):

```bash
set -a && source local/env && set +a
bin/kamal setup
curl -sfI "https://$APP_HOST/up"
```

`setup` instala Docker na VM se faltar. Deploys seguintes: `bin/kamal deploy` ou o workflow CD.

Rails: `APP_HOST` no env do container; `assume_ssl` + `force_ssl`; `/up` fora do redirect e do host authorization.

## VPS nova (migração)

1. Provisionar (mesmo arch). Não rode `oci-bootstrap.sh` de novo se a VCN já existe — só launch.
2. SSH + [`ops/vm-firewall.sh`](../../ops/vm-firewall.sh).
3. Trocar IP em `config/deploy.yml` (`servers.web` e `builder.remote`) e `ORIGIN_IP` em `local/env`.
4. Deploy. Volume Docker **começa vazio** — restaurar backup de `storage/` se for a mesma produção.
5. DNS para o IP novo (TTL baixo ajuda).
6. `/up` e um host tenant antes de desligar a VM antiga.

Shape desta conta: Ampere A1 Flex, até 2 OCPU / 12 GB. Região: `sa-saopaulo-1` (um AD). Scripts de launch: `local/oci-launch-instance.sh` (IDs no `local/env`).

## Não fazer

- Deploy contra IP de exemplo
- Let's Encrypt wildcard no kamal-proxy
- `host:` único no proxy (precisa ser apex **e** `*.apex`)
- UFW por cima do iptables desta Ubuntu
- Dois Pumas compartilhando SQLite
- Cortar DNS HTTPS no apex sem 443 na origem
- Commit de `local/`, `master.key`, PEMs, tokens
