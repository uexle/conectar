#!/usr/bin/env bash
# Na VM, como ubuntu (sudo). Cria o usuário do Kamal/CD: grupo docker,
# SSH por chave (cópia de ubuntu), sem senha e sem sudo.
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

sudo passwd -l deploy >/dev/null
sudo rm -f /etc/sudoers.d/deploy

echo "deploy ok. grupos: $(id -nG deploy)"
echo "SSH: ssh -i <chave-privada> deploy@<KAMAL_HOST>"
