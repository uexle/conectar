# VPS

Primeiro servidor ou migração. Contrato: [deploy.md](./deploy.md). Scripts: [script/README.md](../../script/README.md). CD: [../engineering/cicd.md](../engineering/cicd.md).

Uma VM Ampere (arm64), Ubuntu, Docker. Sem segundo host web, sem LB.

## Ordem (VM nova)

1. Provisionar **arm64** (mesmo arch da imagem). Security list 22/80/443. Nesta Ubuntu Oracle o iptables do SO ainda rejeita 80/443 — rode `script/vm-firewall.sh` como `ubuntu`. Não habilitar UFW.
2. Chave: `ssh-keygen -t ed25519 -C projeto-api-deploy`. Pública no `ubuntu` da VM. `~/.ssh/config`: `User deploy`, `HostName` = `KAMAL_HOST`.
3. Origin CA no painel Cloudflare (apex + `*.dominio`) → `config/certs/origin.pem` e `origin-key.pem` (modelos `*.pem.example`). SSL **Full** até `/up` 200; depois **Full (strict)**. Nunca Flexible. Token de DNS não emite Origin CA.
4. Atualizar `vars.KAMAL_HOST` (environment `production`) e o `.env` local. Sem copiar `.env.example`.
5. `bin/kamal setup` (Docker na VM) e `script/create-deploy-user.sh` se `deploy` ainda não existir.
6. DNS no painel: A `@` e A `*` proxied para `KAMAL_HOST`; CNAME `www` → apex. **Depois** do kamal-proxy em 443. Não mexer em MX, SPF, `pages` nem túneis já existentes.
7. `https://$APP_HOST/up` → 200. Volume Docker **começa vazio** — restaurar backup de `storage/` se for a mesma produção. Só então desligar a VM antiga.

`ubuntu` = bootstrap (sudo). `deploy` = Kamal e CD (sem sudo).

## Máquina nova do operador

Ruby (`.ruby-version`), Docker, `.env` / `config/master.key` / PEMs com os valores da environment `production`, chave SSH que o user `deploy` aceita. O CD no GitHub não precisa desta máquina se Variables e Secrets estiverem certos.
