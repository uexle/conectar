# Critérios — desenvolvimento

Implementar o aceite da issue. Simplicidade primeiro; escala sem infra nova.

## Práticas

- Código mais simples que cumpre o aceite (`docs/reference/rails.md`): sem classe/concern de uso único; extração na segunda responsabilidade; três linhas parecidas > framework interno
- Não inventar Postgres, Redis, Sidekiq, Devise, Node/`package.json`, SPA, GraphQL, webhooks de saída, host `dashboard.`
- Authz pelo `Checker` existente. Sem matriz paralela. Tenant: `current_tenant`, sem `unscoped`
- UI: `docs/reference/style.md` + `.agents/references/daisyui/`. Botão padrão `bg-base-content`. Sem `btn-primary` se a issue/layout não pedir. Logos só em `public/brand/`. Extra na ficha Formable (membros, papéis, grupos): `Formable::RelationList` / `card card-border bg-base-200`; picker N:N de edição no mesmo card de gestão, não field solto; `main` com extras em `gap-4` (show do grupo). Utilitário Tailwind novo só se o CSS compilado o incluir (o watcher pode não ver overlay)
- Testes: espelho 1:1 com `app/`; negativos no unit da regra; system só jornada da banca, papel/label não CSS daisyUI. Sem FactoryBot/RSpec
- Endpoint `/api` novo: coleção Postman na mesma fatia (`api.mdc`)
- Docs só se mudar intenção, contrato, restrição ou roadmap (`docs/README.md`). Leftover no ficheiro que esta fatia já reescreveu (identificador antigo no mesmo parágrafo/tabela) conta
- Git: branch a partir de `develop`; Conventional Commits; PR para `develop`; template Why/What/Check/Notes; **`Closes #n` no corpo** (fecha a issue no merge; só `#n` não chega); label + assignee na criação. Não push em `main`. Não merge
- Causa raiz + cenários correlatos da mesma regra (o mesmo helper/partial noutra acção ou recurso), sem gémeo de teste nem segundo assunto. Guardrail real → `mark-learn {n}` (lote `/belt-learn` depois); não o relato do incidente

## Arquitectura e escala (v1)

- Respeitar os três hosts e as duas identidades
- Custo de runtime baixo: preload em listas; sem cache “por precaução”; sem Redis
- Teto e isolamento já no model, não só no controller JSON
- Não antecipar o próximo checkpoint. Não deixar gancho morto

## Self-check (não substitui review)

- [ ] Aceite da issue coberto por teste ou jornada
- [ ] `bin/rails test` nos paths tocados (suite se auth/Checker)
- [ ] `bin/rails test:system` (sempre, inclusive PR só de docs/processo; o CI corre; o pre-push não. Não skip porque o lint passou)
- [ ] `bin/rubocop` no tocado; `bin/herb analyze` se ERB
- [ ] Nenhuma secret em log, commit ou PR
- [ ] Um assunto. Nada de “já que estamos aqui”
- [ ] Se a fatia tem tela: teste manual da jornada e **prints no PR** (corpo ou comentário; `gh pr edit --attach` — a API de imagens da issue costuma 400/422). O chat da sessão não conta. Viewport 320: sem `captureBeyondViewport` se a navbar for sticky. Sem prints na PR → **não** `set-status review`. Os prints não vêm de `save_screenshot` dentro de um teste (teste de sistema não grava imagem): tira-se à parte, com um script descartável fora do repositório

Em `revising`: se o meta já tem `branch`/`pr`, continua nessa PR. Briefing = log da review do agente; se o bounce veio da revisão humana, briefing = Request changes, threads e comentários `revise` depois de `human` — não o parecer do agente.

Ao terminar: PR aberta, issue → `review` (GitHub), comentário de log, parar. Nada de spec no git.
