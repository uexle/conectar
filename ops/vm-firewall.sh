#!/usr/bin/env bash
# Rodar NA VM Ubuntu (Oracle). Abre 80/443 no iptables *antes* do REJECT final e persiste.
# A Security List da VCN não basta nesta imagem. Não ligar UFW por cima.
set -euo pipefail

insert_before_reject() {
  local port="$1"
  while sudo iptables -C INPUT -m state --state NEW -p tcp --dport "$port" -j ACCEPT 2>/dev/null; do
    sudo iptables -D INPUT -m state --state NEW -p tcp --dport "$port" -j ACCEPT
  done

  local line
  line="$(sudo iptables -L INPUT -n --line-numbers | awk '/reject-with/{print $1; exit}')"
  if [[ -z "$line" ]]; then
    sudo iptables -A INPUT -m state --state NEW -p tcp --dport "$port" -j ACCEPT
  else
    sudo iptables -I INPUT "$line" -m state --state NEW -p tcp --dport "$port" -j ACCEPT
  fi
}

insert_before_reject 80
insert_before_reject 443

sudo apt-get update -y
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y iptables-persistent
sudo netfilter-persistent save
echo "iptables 80/443 persistidos. Não ligue UFW por cima."
sudo iptables -L INPUT -n --line-numbers
