# Testes

Como escrever e organizar testes neste repositório. **O quê** deve existir (negativos obrigatórios, jornada da banca, API): [../product/behavior.md](../product/behavior.md) § Testes.

Stack: **Minitest** + **fixtures**. Sem RSpec, sem FactoryBot no v1. Sem cobertura percentual. Sem VCR até existir HTTP de saída. `parallelize` já está no `test_helper`. CI: `bin/retry-tests test` e `bin/retry-tests test:system`. System tests rodam com a proteção contra forgery ligada (token e origem, em `ApplicationSystemTestCase`); controller e integração rodam com ela desligada e ligam à mão quando o caso pede. Flag global de classe (`ActionController::Base.*`) ligada num teste volta ao valor salvo no `teardown`/`ensure`, nunca a um literal: o servidor do Capybara e os outros testes do worker dividem o processo.

## Espelho 1:1

Cada unit de produção tem **um** arquivo de teste:

| Produção | Teste |
| --- | --- |
| `app/models/foo/bar.rb` | `test/models/foo/bar_test.rb` |
| `app/controllers/foo_controller.rb` | `test/controllers/foo_controller_test.rb` |
| `app/jobs/foo/bar_job.rb` | `test/jobs/foo/bar_job_test.rb` |
| `app/helpers/foo_helper.rb` | `test/helpers/foo_helper_test.rb` |
| `app/mailers/foo_mailer.rb` | `test/mailers/foo_mailer_test.rb` |
| `app/components/ui/foo.rb` | `test/components/ui/foo_test.rb` |

Não criar arquivo novo para “outro comportamento” do mesmo tipo — acrescente cases no arquivo do unit. Negativos da lista em behavior.md vivem no arquivo do unit que guarda a regra (não em `*_access_test` solto).

### Exceções

| Pasta | Uso |
| --- | --- |
| `test/integration/` | Host, locale, health e outros cortes transversais (não um controller só) |
| `test/views/` | Contrato de views e layouts: o lint de classes (`ui_class_lint_test.rb`, com baseline que só desce) e o layout com e sem a flag |
| `test/components/previews/` | Previews do Lookbook (não são testes) |
| `test/system/` | Só a jornada da banca (cadastrar → dashboard → ambiente → projeto → modelagem → CRUD), quando o checkpoint existir |
| `test/config/` | Contrato de configuração (ex. Solid Cache) |
| `test/agents/` | Scripts da esteira em `.agents/scripts/` que medem ou decidem (ex. `session_cost.rb`) |
| `test/test_helper_test.rb` | Helpers compartilhados do `test_helper` (ex. limpeza do plano de controle) |
| Override de engine | Path do controller efetivo (ex. `test/controllers/active_storage/direct_uploads_controller_test.rb`) |

Bases (`ApplicationController`, `PortalController`, `StaffController`, `TenantController`), concerns e pedaços internos do Formable **não** exigem arquivo próprio se a regra já estiver coberta no unit que a expõe.

## Camadas

| Camada | Testa |
| --- | --- |
| Model / job | Regras de domínio, enfileiramento, isolamento de tenant no job |
| Controller / integration | HTTP: authz, redirect, status, isolamento de host, envelope JSON |
| System | Jornada ponta a ponta mínima (banca) |

## Enxuto

- Um outcome por teste; caminho feliz e infeliz da **regra**.
- Rota só de leitura: o negativo de escrita é o verbo que não existe (em geral `POST`) → 404, não um GET que “não grava”.
- Sem `assert_select` de chrome (classes daisyUI, contagem de cards, Stimulus, breadcrumbs) salvo se for o contrato da feature.
- Sem gêmeos HTML/turbo idênticos — um path basta quando o comportamento é o mesmo.
- Sem flash cosmético. Sem testar o Rails (rota existe, validação “roda”), getter trivial, private, SQL interno.
- Componente com ícone tem teste que o renderiza: `Icons::IconNotFound` só aparece na renderização.
- Comportamento de JS sem teste automatizado possível exige o aceite manual escrito passo a passo na issue, para o revisor repetir.

### Assertions úteis

- `assert_difference` / `assert_no_difference`
- `assert_changes` / `assert_no_changes`
- `assert_enqueued_with` para jobs

```ruby
test "publish enqueues schema job" do
  model = models(:draft)

  assert_enqueued_with(job: PublishSchemaJob, args: [ model ]) do
    assert_changes -> { model.reload.published_at }, from: nil do
      model.publish
    end
  end
end
```

## Fixtures e tenant

Plano de controle: YAML em `test/fixtures/platform/` (e afins). Digest com `BCrypt` `cost: 4`; senha de fixture `"password"`.

```yaml
# test/fixtures/platform/users.yml
alice:
  email: alice@example.com
  password_digest: <%= BCrypt::Password.create("password", cost: 4) %>
```

Tenant: `provision_organization(platform_user, slug)` + SQLite (`test_helper`). Em testes que tocam o arquivo do tenant, `self.use_transactional_tests = false` com `destroy_tenant` no teardown **só dos slugs que aquele teste criou**. Cada worker do `parallelize` tem os seus arquivos (`main.sqlite3_N`), mas o **pool de conexão** do slug vive no processo e `Tenancy::Record.destroy_tenant` pode deixá-lo para o teste seguinte, com a conexão aberta no arquivo apagado (o seed vê dados do teste anterior; "Email has already been taken", "database does not exist"). Por isso use sempre `destroy_tenant` do `test_helper` (apaga os arquivos **e** o pool, com o slug como string) e `provision_organization` (descarta o pool antes e falha alto, com o erro original, se o provisionamento não acabar em `success`); nunca `Tenancy::Record.destroy_tenant` direto. Slug extra de isolamento: nome que mais ninguém use. Execuções que compartilham os mesmos arquivos SQLite e slugs devem ser serializadas: não iniciar a suíte geral e a de sistema juntas no mesmo checkout. Queries de negócio sob `Tenancy::Record.with_tenant(slug)`. Teste não transacional não precisa de `delete_all` do plano de controle: o `test_helper` limpa no teardown as tabelas do primary sem fixture.

Helpers: `sign_in_as` (portal) em `test/test_helpers/session_test_helper.rb`; tenant via `post` no login do host do slug. API: `test/test_helpers/api_test_helper.rb` (`as: :json`, `provision_organization`). Rate limit usa MemoryStore no teste (o `null_store` de `test.rb` apaga o teto) — o mesmo padrão do direct upload. Integration default: `host! "conectar.localhost"`. Concorrência: `concurrently` e `repeat_until` em `test/test_helper.rb`.

## System tests

Capybara + Selenium headless. Papel e label (`click_on "Publish"`, `fill_in "Title", with: "..."`), não seletor CSS. `Capybara.enable_aria_label` está ligado. `default_max_wait_time` no system case é 5s (o 2s padrão falha POST multipart no CI). Depois de submit Turbo, esperar o path antes de outro `visit`. Em escrita por diálogo ou painel, verificar o estado devolvido pelo servidor fora do seletor que acabou de mudar e executar uma ação posterior de navegação. O clique que prova o desbloqueio após fechar um modal deve ser nativo: `execute_script` contorna a interdição do navegador e pode esconder a regressão. Cobrir também o retorno de erro de validação. Labels em inglês (locale default do teste). Não cada flash. Quem faz `resize_to` móvel restaura 1400×1400 no teardown — senão o teste seguinte vê o kebab da listagem. Depois do `resize_to` estreito, esperar **Open sidebar** antes do próximo clique (o matchMedia da casca ainda não rodou). Toggle cujo `<label>` envolve o input: `toggle_labeled` (clique JS no rótulo e espera o `checked`; `uncheck` e o clique nativo no checkbox invertem duas vezes; o clique por coordenadas depois do resize bate no overlay). Campo de texto obrigatório antes de submit de página: `fill_labeled` (valor via JS + `assert_field`) — com o input nativo perdido (abaixo) o `fill_in` deixa o campo vazio e a validação nativa bloqueia o POST. Sidebar, navbar e toast: `activate_nav` com `exact: true` — **Close** do toast não é **Close sidebar** do overlay `inset-0`. Depois do Log in, esperar a página (`assert_no_field "Email"`) antes do próximo clique. Submeter o login: clicar **Log in** — `requestSubmit()` no form acerta o logout da navbar (também é `button`). Links da home em `main` usam JS, com escopo do bloco quando Continuar e Tabelas repetem o nome (`within("#home-tables") { press "Note" }`). Opções remotas de combobox podem ser substituídas entre `find` e clique: `option.synchronize { option.execute_script("this.click()") }` mantém o clique JS e usa o reload de stale do Capybara, sem helper global nem espera fixa.

O CI corre `bin/rails test:system` em toda PR que toque código e em push para `develop`; PR só de `.md` tem os jobs de código `skipped` (ver [infra.md](../guides/infra.md)). O hook de push só faz lint. Se a PR tocar código, correr a suite localmente **antes de abrir a PR**: o pre-push verde não substitui. Um flake da jornada da banca já vermelho em `develop` não é bug da PR nova — é da suite, e bloqueia o merge na mesma.

No CI, `bin/retry-tests` corre a suíte e, num processo novo, só os testes que falharam, até 3 execuções por teste: um teste falha quando falha as 3. Execução que morre sem lista (boot, crash) falha na hora, sem retry. Quem recuperou vira aviso no job e no resumo do run: o retry não corrige o teste, então o aviso é trabalho a fazer. Local não tem retry.

Novo na listagem pode ser página cheia (`new_path`, records) ou `<dialog>` (`create_path`, models). Editar/Excluir da linha são diálogo + turbo frame. Para clicar, usar os helpers com `execute_script` de `ApplicationSystemTestCase` (`sign_in_tenant`, `activate`), porque o input nativo pode se perder (abaixo). **Submit de página cheia** (Create/Save do record): `submit_main` — `requestSubmit` e espera o controlo sair. Não `activate "Create"` + `assert_text`: o valor do `<input>` não entra em `page.text`, e um POST com ficheiro no CI ainda mostra o formulário quando o assert dispara. **Submit de diálogo**: `submit_open_dialog` (não `click_on` nativo no overlay). Submit que **não** tira o botão (settings): `submit_form` (`requestSubmit`, o Save fica) e esperar o efeito (`assert_text "Settings updated"`), não `click_on "Save"` nem `submit_main`. Preencher **dentro** do diálogo; no Editar esperar o valor actual (`assert_field "Title", with: "Alpha"`) antes de mudar. Sem `click_on "New"` / `click_on "Add attribute"` sozinho: ou o link `turbo: false` não navega, ou o botão não abre o modal. Abrir ficha de modelo: `visit tenant_model_url(project, model)`; registro da grade: o link da célula `td[data-editor=open] a`. **Publish** na ficha: `activate "Publish"` (não `click_on`).

Padrões que tornam um system test intermitente:

- **Input nativo perdido.** O `history.pushState` de uma visita Turbo dá `blur` na janela headless (`document.hasFocus()` falso) e a próxima tecla ou clique nativos só devolvem o foco, sem chegar à página (sem erro do Selenium, sem `pointerdown` nem `keydown`); vem em ondas e atinge vários Chromes ao mesmo tempo. Reenviar, `bringToFront` e emulação de foco não resolvem. Logo depois de uma visita, tecla e clique vão por JS: `press`/`click_js`/`activate`/`activate_nav`/`submit_form` para clicar, `shortcut "k", ctrlKey: true` (de `on:` ou do elemento em foco) para atalho, `type_js` para digitar num campo, `fill_labeled` para preencher. Um keydown sintético não ativa link nem fecha `dialog`: clicar com `click_js`. O que só o input nativo mostra (Tab movendo o foco, gesto de toque, digitar numa célula) passa por `native_keys` ou `await_window_focus`, que espera o foco da janela antes de enviar.
- **Nó lido a meio da troca.** Um matcher que lê a página enquanto o Turbo a troca às vezes recebe do chromedriver `unknown error: ... Node with given id does not belong to the document` em vez de stale element, e o Capybara não repete. O `ApplicationSystemTestCase` trata esse erro como stale (`RetryDetachedNode`); não contornar no teste.
- **Chrome 158 e o reset.** Capybara 3.40.0 chama `Storage.clearDataForOrigin` com origin `*`; o Chrome 158 recusa (`* is not a valid URL`) e o teardown parte a suíte. `ChromeResetWithoutWildcardOrigin` no system case; tirar quando o Capybara lançar a correção ([capybara#2865](https://github.com/teamcapybara/capybara/issues/2865)).
- **A visita do painel cancela a seguinte.** Uma linha abre o painel com `data-turbo-action=advance`: depois de o frame mostrar o registro, o Turbo ainda começa uma visita própria para o endereço, e ela cancela a visita começada antes (Open, Close panel, uma migalha clicados logo que o título aparece). O passo que carrega o painel vai dentro de `loading_panel { ... }`, que espera o `turbo:load` dessa visita.
- **Gesto de toque solto em movimento.** O Chrome mede a velocidade de um toque solto pelos timestamps dos eventos: um `Input.dispatchTouchEvent` que solta os dedos logo depois do último `touchMove` inicia um fling, e o toque seguinte só para o fling, sem `click` (a página vê `pointerdown`/`pointerup` no link). Mandar os `touchMove` com `timestamp:` no passado, o último bem antes do `touchEnd` (ver o pinch de `schema_modeling_test.rb`).
- **`count:` ao lado de `text:` não espera.** Conta só as linhas com o texto, então passa antes da lista filtrar. Para esperar o filtro: `assert_selector "tbody tr", count: 1` e depois o texto.
- **Leitura única não espera.** `assert page.evaluate_script(...)`, `find(...).value` e `focused.text` leem uma vez, logo depois da ação. Para o que nenhum matcher lê (estilo, foco, resposta de script): `assert_eventually`, ou `assert_selector "input:focus"`. O foco de um frame assenta depois do DOM aparecer.
- **Valor derivado do relógio.** Se a resposta traz segundos contados de `Time.current` (a contagem do reenvio), `freeze_time` no início do teste: entre o POST e o GET a virada de um segundo muda o HTML. Sem bloco, para o `travel 20.seconds do` caber dentro.
- **Arquivo por teste.** Workers correm em paralelo: caminho fixo em `tmp/` é apagado no teardown de outro worker. `Dir.mktmpdir`.
- **Sem `sleep` nem contagem fixa de frames.** Esperar o sinal que o teste controla (um stub que avisa que foi chamado); dois `requestAnimationFrame` só para provar que algo não aconteceu.
- **Cancelar `turbo:click` não basta.** Devolve o link ao navegador, que carrega a página inteira por cima da visita. Parar também `event.detail.originalEvent`.
- **Comparar correções sob carga simultânea.** As falhas vêm em grupos no tempo e entre clones: rodadas sequenciais não comparam nada. Rodar os dois braços ao mesmo tempo.

Só adicionar system test quando o fluxo da banca mudar. Chrome de sidebar/conta/tema não é jornada da banca — fica no controller se for contrato HTTP.

Teste manual de UI: percorrer o fluxo e pôr os prints **do head validado no PR** (corpo ou comentário), nas larguras pedidas, depois de estabilizar a resposta e terminar as transições. Atualizar capturas quando o layout mudar. Um screenshot no chat não conta; um screenshot também não substitui a jornada. **Teste de sistema não salva imagem** (`save_screenshot`, nem para o PR): roda no CI e não prova nada; o print é manual, tirado ao validar a tela (`gh pr edit --attach`), com um script descartável fora do repositório se precisar de automação. A imagem de falha que o Capybara grava sozinha em `tmp/screenshots` não é código nosso.

```ruby
class ProjectsTest < ApplicationSystemTestCase
  test "creating a project" do
    sign_in tenant_users(:alice)
    visit root_url(host: "acme.conectar.localhost")
    activate "New project"
    fill_in "Identifier", with: "shop"
    submit_main "Create"
    assert_text "shop"
  end
end
```

## Checklist ao mudar código

- Testes da área no arquivo espelho
- `bin/rails test:system` antes de abrir a PR se tocou código (PR só `.md`: não precisa; o CI pula; o pre-push não)
- System test novo só se o fluxo da banca mudou
- Negativos relevantes da lista em [behavior.md](../product/behavior.md) no arquivo do unit que guarda a regra

Negativos de JWT/Basic, envelope e host da API vivem em `test/controllers/api/` e `test/models/access/`. Publicação destrutiva: no unit de schema. Sem arquivo placeholder para o que ainda não existe.
