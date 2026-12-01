<p align="center">
  <img src="public/brand/readme-banner.png" alt="conectar: modelagem de dados, registros e API REST para cada organização, num ambiente isolado" width="100%">
</p>

<p align="center">
  <a href="https://github.com/uexle/conectar/actions/workflows/ci.yml"><img alt="CI" src="https://img.shields.io/github/actions/workflow/status/uexle/conectar/ci.yml?branch=develop&style=flat-square&label=CI&labelColor=1C1D1B"></a>
  <a href="https://github.com/uexle/conectar/releases/tag/v1.0.0"><img alt="Versão" src="https://img.shields.io/github/v/release/uexle/conectar?style=flat-square&label=vers%C3%A3o&labelColor=1C1D1B&color=5030DE"></a>
  <img alt="Rails 8.1" src="https://img.shields.io/badge/Rails-8.1-5030DE?style=flat-square&labelColor=1C1D1B">
  <img alt="SQLite por organização" src="https://img.shields.io/badge/SQLite-por%20organiza%C3%A7%C3%A3o-5030DE?style=flat-square&labelColor=1C1D1B">
  <a href="./LICENSE"><img alt="Licença MIT" src="https://img.shields.io/badge/licen%C3%A7a-MIT-5030DE?style=flat-square&labelColor=1C1D1B"></a>
</p>

<p align="center">
  <a href="#rodar-localmente">Rodar localmente</a> ·
  <a href="./docs/README.md">Documentação</a> ·
  <a href="./docs/architecture/overview.md">Arquitetura</a> ·
  <a href="./postman/">Coleção da API</a> ·
  <a href="#citar">Citar</a>
</p>

<!-- Demo: arraste o MP4 para o editor do GitHub e cole aqui o link user-attachments gerado. -->

## Sobre

O **conectar** é um SaaS multi-tenant em Rails 8. Cada organização ganha um ambiente próprio, em `{slug}.app.com`, com o seu banco SQLite. Nele, a equipe desenha tabelas no navegador, publica quando estão prontas e passa a trabalhar com os registros pela interface web ou pela API REST gerada a partir do mesmo modelo.

<table>
  <tr>
    <td width="50%" valign="top">
      <strong>Modelagem</strong><br>
      Tabelas, atributos e relações N:1, 1:1 e N:N, organizados por projeto e publicados como tabelas reais.
    </td>
    <td width="50%" valign="top">
      <strong>Registros</strong><br>
      Grade com edição na célula, filtros, anexos e formulários derivados do modelo.
    </td>
  </tr>
  <tr>
    <td valign="top">
      <strong>API REST</strong><br>
      Endpoints gerados por tabela, com JWT ou Basic, paginação e guia público em <code>/docs</code>.
    </td>
    <td valign="top">
      <strong>Acesso e auditoria</strong><br>
      Papéis aditivos por recurso, registros com dono e trilha de alterações com autor e valores anteriores.
    </td>
  </tr>
</table>

## Arquitetura

Um único processo Rails atende três hosts. O plano de controle e cada organização vivem em bancos SQLite separados, e as identidades do portal nunca se confundem com as do ambiente.

```mermaid
flowchart LR
  subgraph quem["Quem acessa"]
    direction TB
    U["Cliente"]
    S["Staff"]
    E["Equipe da organização"]
    I["Integrações"]
  end

  subgraph rails["Um processo Rails 8.1"]
    direction TB
    P["Portal<br/><code>app.com</code>"]
    A["Admin<br/><code>admin.app.com</code>"]
    T["Ambiente<br/><code>{slug}.app.com</code>"]
  end

  subgraph dados["SQLite"]
    direction TB
    C[("Plano de controle<br/>contas e organizações")]
    O1[("acme<br/>projetos, tabelas e registros")]
    O2[("loja<br/>projetos, tabelas e registros")]
  end

  U --> P
  S --> A
  E -- "sessão" --> T
  I -- "API REST · JWT ou Basic" --> T

  P --> C
  A --> C
  T --> O1
  T -.-> O2
  P -. "provisiona" .-> O1

  classDef tenant stroke:#5030DE,stroke-width:2px
  classDef control stroke:#E0AB51,stroke-width:2px
  class T,O1,O2 tenant
  class C control
```

| Camada | Escolha |
| --- | --- |
| Aplicação | Rails 8.1, Ruby 4.0, Hotwire (Turbo e Stimulus), importmap |
| Interface | ViewComponent (`Ui::`), Tailwind e daisyUI sem Node, Geist |
| Dados | SQLite por organização, Active Storage em disco, Solid Cache, Queue e Cable |
| Operação | Kamal, Thruster, GitHub Actions, Brakeman e bundler-audit |

As decisões e o que ficou de fora estão em [overview.md](./docs/architecture/overview.md) e nos [ADRs](./docs/architecture/decisions/).

## Rodar localmente

Com Ruby (versão em [`.ruby-version`](./.ruby-version)) instalado:

```bash
git clone https://github.com/uexle/conectar.git conectar
cd conectar
bin/setup --skip-server
bin/dev
```

`config/master.key` não está no git. Sem a chave de produção, `bin/rails credentials:edit` gera outra; não use essa em produção.

| Superfície | Endereço |
| --- | --- |
| Portal | http://conectar.localhost:3000 |
| Admin | http://admin.conectar.localhost:3000 |
| Ambiente de exemplo | http://acme.conectar.localhost:3000 |
| Health check | http://localhost:3000/up |

Testes: `bin/rails test` e `bin/rails test:system`. A API pode ser explorada com a [coleção Postman](./postman/) e o environment local. Produção e primeira configuração: [setup.md](./docs/guides/setup.md).

## Documentação

| Para | Leia |
| --- | --- |
| Visão, stack e glossário | [docs/architecture/overview.md](./docs/architecture/overview.md) |
| Comportamento, URLs e API | [docs/product/behavior.md](./docs/product/behavior.md) |
| Roadmap e estado | [docs/product/roadmap.md](./docs/product/roadmap.md) |
| Marca e componentes | [docs/reference/style.md](./docs/reference/style.md) |
| Git, CI e deploy | [docs/guides/infra.md](./docs/guides/infra.md) |
| Agentes de código | [AGENTS.md](./AGENTS.md) |

## Citar

O conectar foi desenvolvido como Trabalho de Conclusão de Curso. Para citar a versão 1.0.0, use [CITATION.cff](./CITATION.cff) ou o botão "Cite this repository" do GitHub.

## Licença

[MIT](./LICENSE). Componentes de terceiros em [NOTICE](./NOTICE). Vulnerabilidades: [SECURITY.md](./SECURITY.md).
