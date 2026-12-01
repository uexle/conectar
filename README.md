<p align="center">
  <img src="public/brand/readme-banner.png" alt="conectar: modelagem de dados, registros e API REST para cada organização, num ambiente isolado" width="100%">
</p>

<p align="center">
  <a href="https://github.com/uexle/conectar/actions/workflows/ci.yml"><img alt="CI" src="https://img.shields.io/github/actions/workflow/status/uexle/conectar/ci.yml?branch=develop&style=flat-square&label=CI&labelColor=1C1D1B"></a>
  <a href="https://github.com/uexle/conectar/releases/tag/v1.0.0"><img alt="Versão" src="https://img.shields.io/github/v/release/uexle/conectar?style=flat-square&label=vers%C3%A3o&labelColor=1C1D1B&color=5030DE"></a>
  <a href="./LICENSE"><img alt="Licença MIT" src="https://img.shields.io/badge/licen%C3%A7a-MIT-5030DE?style=flat-square&labelColor=1C1D1B"></a>
</p>

<p align="center">
  <a href="https://www.youtube.com/watch?v=oz745WHyguk"><b>Demonstração</b></a> ·
  <a href="#rodar-localmente"><b>Rodar localmente</b></a> ·
  <a href="./docs/README.md"><b>Documentação</b></a> ·
  <a href="./postman/"><b>Coleção da API</b></a>
</p>

<br>

<a href="https://www.youtube.com/watch?v=oz745WHyguk">
  <img src="public/brand/readme-demo.png" alt="Assistir à demonstração no YouTube: uma agenda de barbearia modelada no conectar e um app que usa a API gerada" width="100%">
</a>

<br><br>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="public/brand/readme-features-dark.png">
  <img src="public/brand/readme-features-light.png" alt="Modelar tabelas e relações no navegador; trabalhar com os registros numa grade; conectar pela API REST gerada; controlar papéis e histórico" width="100%">
</picture>

## Arquitetura

Um processo Rails atende três endereços. Contas e organizações ficam no plano de controle; os dados de cada organização, num SQLite só dela.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="public/brand/readme-architecture-dark.png">
  <img src="public/brand/readme-architecture-light.png" alt="Cliente acessa o portal, staff o admin, equipe e integrações o ambiente da organização. Portal e admin usam o plano de controle; cada ambiente usa o próprio SQLite." width="100%">
</picture>

<p>
  <img alt="Ruby 4.0" src="https://img.shields.io/badge/Ruby-4.0-1C1D1B?style=flat-square&logo=ruby&logoColor=white">
  <img alt="Rails 8.1" src="https://img.shields.io/badge/Rails-8.1-1C1D1B?style=flat-square&logo=rubyonrails&logoColor=white">
  <img alt="Hotwire" src="https://img.shields.io/badge/Hotwire-Turbo%20%2B%20Stimulus-1C1D1B?style=flat-square">
  <img alt="SQLite" src="https://img.shields.io/badge/SQLite-por%20organiza%C3%A7%C3%A3o-1C1D1B?style=flat-square&logo=sqlite&logoColor=white">
  <img alt="Tailwind" src="https://img.shields.io/badge/Tailwind-sem%20Node-1C1D1B?style=flat-square&logo=tailwindcss&logoColor=white">
  <img alt="Kamal" src="https://img.shields.io/badge/deploy-Kamal-1C1D1B?style=flat-square">
</p>

Decisões e o que ficou de fora: [overview.md](./docs/architecture/overview.md) e [ADRs](./docs/architecture/decisions/).

## Rodar localmente

```bash
git clone https://github.com/uexle/conectar.git && cd conectar
bin/setup --skip-server
bin/dev
```

Abra http://conectar.localhost:3000. Testes: `bin/rails test`.

<details>
<summary>Endereços, chaves e produção</summary>
<br>

| Superfície | Endereço |
| --- | --- |
| Portal | http://conectar.localhost:3000 |
| Admin | http://admin.conectar.localhost:3000 |
| Ambiente de exemplo | http://acme.conectar.localhost:3000 |
| Health check | http://localhost:3000/up |

- Ruby na versão de [`.ruby-version`](./.ruby-version).
- `config/master.key` não está no git. Sem a chave de produção, `bin/rails credentials:edit` gera outra; não use essa em produção.
- A [coleção Postman](./postman/) e o environment local exploram a API.
- Produção e primeira configuração: [setup.md](./docs/guides/setup.md).

</details>

<br>

<p align="center">
  <a href="./docs/architecture/overview.md">Visão</a> ·
  <a href="./docs/product/behavior.md">Comportamento e API</a> ·
  <a href="./docs/product/roadmap.md">Roadmap</a> ·
  <a href="./docs/reference/style.md">Marca</a> ·
  <a href="./docs/guides/infra.md">Infra</a> ·
  <a href="./AGENTS.md">Agentes</a>
</p>

<p align="center">
  <sub>Trabalho de Conclusão de Curso · <a href="./CITATION.cff">Citar</a> · <a href="./LICENSE">MIT</a> · <a href="./NOTICE">NOTICE</a> · <a href="./SECURITY.md">Segurança</a></sub>
</p>
