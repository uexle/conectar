# Scripts de VPS

Rodam **na VM**, como `ubuntu` (sudo). Copiar com `scp` e executar por SSH. Não leem `.env`.

| Script | Quando |
| --- | --- |
| `vm-firewall.sh` | VM nova. iptables desta Ubuntu Oracle rejeita 80/443 depois do SSH; este script insere ACCEPT **antes** do REJECT e persiste. Não habilitar UFW. |
| `create-deploy-user.sh` | VM nova, **depois** do Docker (ou depois do primeiro `bin/kamal setup`, que instala Docker). Cria `deploy` no grupo `docker`, chave igual à de `ubuntu`, sem sudo. Kamal e o CD entram só como `deploy`. |

```bash
# na máquina do operador, com .env carregado
set -a && source .env && set +a
scp script/vm-firewall.sh script/create-deploy-user.sh ubuntu@"$KAMAL_HOST":
ssh ubuntu@"$KAMAL_HOST" 'bash ~/vm-firewall.sh && bash ~/create-deploy-user.sh'
```

Chave SSH da VM: `ssh-keygen -t ed25519 -C projeto-api-deploy`. Pública em `ubuntu` (cloud-init) e, se girar a chave, também em `/home/deploy/.ssh/authorized_keys`.
