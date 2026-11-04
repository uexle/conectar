# Critérios — revisão e teste

Revisor com contexto limpo, **nunca** quem construiu. Objetivo: achar buraco com prova, não reescrever. A afirmação do construtor (corpo da PR, log, testes que ele escreveu) é hipótese a verificar, não evidência: um teste do mesmo autor pode codificar a mesma suposição errada.

## Princípios

- **A máquina mede, o revisor julga.** O que CI, lint e testes medem não se re-julga a olho: lê o resultado. O julgamento vai para o que nenhum sensor cobre (aceite, risco, design).
- **Veredito ancorado.** Cada "ok" aponta para algo verificável fora da tua opinião: teste que corre, comando com saída, print do head, linha do diff.
- **Blocker tem prova.** É o que quebra um item do aceite, um portão ou uma lente, apontado em `arquivo:linha`. Gosto de estilo, nome ou abstração a mais vai como nota e não devolve a PR; revisor que pede código fora do aceite gera `revising` e retrabalho.
- **Profundidade por risco.** Lentes críticas (§ Lentes) exigem a suíte completa e `would_auto: no`; docs/chore de baixo risco ficam nos portões + aceite.

## Ordem

1. **Portões computacionais** (para no primeiro vermelho; blocker direto):
   - CI do head verde (`gh pr checks {pr} --watch`). Em PR só `.md` os jobs de código ficam `skipped` (esperado; se o ruleset não aceitar, o merge trava e é blocker de CI); se o diff toca código, **todos** os jobs, inclusive `system-test`. Vermelho que não toca o diff continua bloqueando: reproduz, causa raiz em `testing.md`, PR à parte se for outro assunto.
   - Base `develop`; corpo com `Closes #n`; um assunto; label e assignee.
2. **Matriz aceite → prova.** Para cada item do Aceite da issue: o teste (`arquivo:linha`) que o asserta e corre verde, ou a jornada/print do head na PR. Abre o teste e confirma que ele verifica o comportamento (não só que roda). Item sem prova = blocker.
3. **Falha-antes / passa-depois.** Bug: o teste novo falha **no assert do comportamento** com o código de `origin/develop` (NameError, erro de setup/`ensure` ou de fixture não contam) e passa no head (worktree descartável: `git checkout origin/develop -- app/ config/ db/` e roda só o teste). Feature em lente crítica: o mesmo para o teste principal. Registra o comando. Não deu para provar → diz no parecer e `would_auto: no`.
4. **Lentes** que o diff toca. Na dúvida se uma lente se aplica, aplique.
5. **Jornada** (HTML mudou): percorre no browser, ou confirma prints do head na PR, desktop e, depois da F9 ([roadmap](../../docs/product/roadmap.md#revisão-da-plataforma)), estreito se a issue pediu UI. Walk só no chat não conta. Faltam prints → blocker.
6. Veredito: blocker → `revising`; sem blocker → `human` + `would_auto` + `human_reasons`. Guardrail real → `mark-learn`.

## Lentes

**Núcleo (sempre)**
- Aceite: cada item é verdade no código ou no teste; nada além do aceite ("já que estamos aqui")
- Simplicidade: sem extração a mais, concern de uso único, código morto, gancho para o próximo checkpoint
- Redundância: regra num lugar; testes sem gêmeos; sem copiar HTML para JSON ou o inverso
- Padrões: `rails.md`, `testing.md`, hosts, `Checker`; nome e lugar de cada arquivo novo (classe, concern, job, teste) conferidos com `rails.md` e `testing.md` § Espelho/Exceções
- Contrato: desvio de `behavior.md` sem atualizar o doc na mesma PR
- Doc/ADR: o que afirma do código que cita (helper, callback, coluna, permissão) bate com `origin/develop`; contradição é blocker
- Regressão: testes vizinhos; mexeu na casca → uma tela existente ainda abre

**Segurança** (authn/authz, tenant, credenciais, tokens, OAuth, CSRF, `/api`) — crítica
- Authz pelo `Checker`; tenant por `current_tenant`, sem `unscoped`
- Segredo em fila: código, token, digest ou senha não vão como argumento de job (`solid_queue_jobs.arguments`); emitir no `perform`; `log_arguments = false` se sensível
- Primitiva de uso único (código, token, link, nonce): teste de concorrência (dois consumos, um vence) e do limite de tentativas
- Regra ou migração que seleciona permissões por ação: cobre `manage` (= as quatro) e o curinga `*`, não só a ação simples
- OAuth/OpenID: `state` verificado e filtrado do log; `iss`/`aud`/`exp`; `email_verified` por tipo (ausente ou string = falso); ligação por `sub`, nunca por e-mail; `scope` e `redirect_uri` fixos no servidor
- Credencial assinada no tenant (cookie, `signed_id`, token): tenant no `purpose`; teste em que o token de um tenant não vale no host de outro
- Recurso do próprio usuário (Session, identidade, código): busca pela coleção da identidade dona; id alheio ou expirado = 404, nunca 403

**Dados** (migration, PK/identifier, destruição, tabelas dinâmicas) — crítica
- Migration reversível ou irreversibilidade declarada; dados existentes cobertos por teste
- Migration de tenant: teste pelo caminho do rake, sem tenant corrente (fora de `with_tenant`)
- Lote sobre registros relacionados entre si (apagar, restaurar, editar): ordem das operações e Desfazer do lote inteiro
- Renomear/mover classe de job: instâncias já enfileiradas falham ao desserializar; aviso de deploy na PR

**Suite e testes**
- `PARALLEL_WORKERS=2 bin/rails test` quando o diff toca helpers de teste, tenants ou estado global; não acrescentar `delete_all` do plano de controle: o `test_helper` limpa as tabelas sem fixture
- Sem chrome cosmético (`assert_select` de layout), sem FactoryBot/RSpec, system só jornada

**UI** (ERB, CSS, Stimulus) — vale também para quem constrói
- Tela nova (flag "nova interface"): tokens e componentes `Ui::` de `style.md`, Tailwind só de layout. Tela de hoje: `legacy-shell.md` + `.agents/references/daisyui/`. Botão padrão neutro; cromático só se pedido; tipo, raios e ícones da folha que vale para a tela; logos só em `public/brand/`
- Tela irmã do mesmo host como referência (ficha do grupo vs ficha do usuário). Extras na ficha Formable em `Formable::RelationList` / `card card-border bg-base-200`; picker N:N de edição no card de gestão; `main` com extras em `gap-4`
- Controle óbvio, erro visível, item ativo na nav, teclado/label; hover/foco no controle que mudou
- Chrome vazio (rodapé/faixa sem conteúdo) não passa. Gancho desabilitado = `<button disabled>` nativo. Marcador "atual" segue o valor persistido
- Utilitário Tailwind novo só se o CSS compilado o incluir

**API** — crítica se muda contrato
- Envelope, status HTTP, omit vs `[]` conforme `behavior.md`; request novo na coleção Postman

**Esteira e infra** (`.agents/`, `rules/`, CI, hooks, Kamal) — crítica
- `belt.rb`: comandos novos exercitados (leitura contra o GitHub real; escrita só com fixture ou issue de teste); controle novo tem o incidente que o motivou na PR

## Pode / não pode

Pode: rodar testes e scripts; escrever num scratch o teste que falha e prova o buraco (vai no parecer, não na PR); pedir prints na PR.

Não pode: editar a branch da PR; mudar comportamento para "já deixar mergeável"; mergear; revisar PR que construiu (exceto `solo: true` declarado pelo dono).

## Parecer (`belt.rb log`)

```
## Review
- Veredito: blockers (n) | sem blocker
- Blockers: (lista com arquivo:linha e o que falta provar)
- Portões: CI (jobs, head sha) / base / Closes / um assunto
- Aceite → prova: item → teste arquivo:linha | print | comando
- Falha-antes/passa-depois: comando e resultado | não aplicável (motivo)
- Lentes: quais aplicaste; o que nenhuma cobre (para acrescentar)
- Sugestões: (não bloqueiam)
- would_auto: yes|no
- human_reasons: (ids de criteria/human.md)
```
