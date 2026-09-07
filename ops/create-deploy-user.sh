#!/usr/bin/env bash
# Rodar NA VM como ubuntu (sudo). Cria o usuário de deploy do Kamal.
# Não é root: grupo docker, SSH por chave, sem senha, sem sudo.
set -euo pipefail

if [[ "$(id -un)" == "deploy" ]]; then
  echo "Já está como deploy." >&2
  exit 0
fi

sudo id deploy >/dev/null 2>&1 || sudo adduser --disabled-password --gecos "Kamal deploy" deploy

sudo usermod -aG docker deploy

sudo mkdir -p /home/deploy/.ssh
sudo chmod 700 /home/deploy/.ssh
sudo cp /home/ubuntu/.ssh/authorized_keys /home/deploy/.ssh/authorized_keys
sudo chown -R deploy:deploy /home/deploy/.ssh
sudo chmod 600 /home/deploy/.ssh/authorized_keys

# Sem senha, sem sudo. Host (iptables, apt) continua com ubuntu.
sudo passwd -l deploy >/dev/null
sudo rm -f /etc/sudoers.d/deploy

echo "deploy ok. grupos: $(id -nG deploy)"
echo "SSH: ssh -i ~/.ssh/id_ed25519_projeto_api deploy@ORIGIN_IP"
