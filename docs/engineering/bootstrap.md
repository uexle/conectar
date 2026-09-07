# Recriar o esqueleto Rails

O `rails new` **já rodou** nesta pasta (`ProjetoApi`). Não use este arquivo no dia a dia.

Máquina nova: [development-environment.md](./development-environment.md). Git: [git-workflow.md](./git-workflow.md).

## Comando (só se apagar a app)

Não pule Kamal, Solid, CI, Brakeman, RuboCop, Hotwire, testes, **Active Storage**. Não apague `docs/`.

```bash
cd /home/uexle/tcc
rbenv local "$(cat .ruby-version)"

rails new . \
  --name=projeto-api \
  --database=sqlite3 \
  --css=tailwind \
  --javascript=importmap \
  --skip-git \
  --skip-jbuilder \
  --skip-action-mailbox \
  --skip-action-text \
  --skip-devcontainer
```

Diretório não vazio: `--skip-collision-check`. Evite `--force` sobre `docs/`.
