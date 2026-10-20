# Critérios — revisão e teste

Agente **sem** o chat de quem implementou. Objectivo: achar buraco, não reescrever.

## Ordem

1. Ler a issue (aceite, fora de escopo, plano de teste) e a PR (`gh pr diff` / `gh pr view`). Sem issue `belt`: modo fora da esteira (só critérios) — os critérios abaixo continuam; não `claim` / `log` / `set-status`
2. PR da esteira: um assunto, base `develop`, corpo com **`Closes #n`**. Falta → blocker (`revising`). Sem issue: não é da fila; `Closes` não se aplica
3. Três frentes, independentes (subagentes ok; o **fix** é outro agente em `revising`):
   - código vs a lista abaixo
   - testes automáticos do plano + o que o aceite exige e não correu + `test:system` (CI vermelho bloqueia o merge, também se o caso não toca o diff — `testing.md`)
   - se HTML mudou: jornada real no browser
4. Prints da jornada **na PR** (corpo ou comentário), do código que está na PR. Walk só no chat **não** conta. Desktop e estreito se a issue pediu UI. Falta → blocker (`revising`)
5. Lista abaixo. Blocker → `revising` com itens no log. Sem blocker → `human` + `would_auto` + `human_reasons`. Guardrail real no parecer → `mark-learn {n}`

## Olhar para

- **Aceite:** cada checkbox da issue é verdade no código ou no teste
- **Redundância:** regra num sítio; testes sem gémeos; sem copiar HTML para JSON ou o inverso
- **Simplicidade:** extraccão a mais, concern de uso único, código morto
- **Padrões:** rails.md, testing.md, hosts, Checker, estilo. Referência daisyUI (`.agents/references/daisyui/`) se houver ERB
- **Segurança:** authn/authz, tenant, secrets, CSRF da casca HTML, superfície `/api` se tocada
- **Contrato:** desvio de `behavior.md` sem actualizar o doc na mesma PR
- **Regressão:** testes vizinhos; se mexeu na casca, uma tela já existente ainda abre. CI `test:system` vermelho **bloqueia o merge**, mesmo em PR só de docs e mesmo se o caso não toca o diff. Reproduzir; se for helper/suite, corrigir na causa raiz (PR à parte se o assunto for outro). Não classificar como “não é desta fatia” e mergear
- **Usabilidade (UI):** controlo óbvio, erro visível, item activo na nav, teclado/label, sem `btn-primary` inventado, Outfit/raios/ícone Phosphor já no repo. Chrome vazio (rodapé/faixa sem conteúdo) não passa. Gancho desabilitado = `<button disabled>` nativo (referência daisyUI), não `span` + `btn`. O marcador “atual” segue o valor persistido, não um default só de UI
- **Visual:** coerente com `style.md` e com ecrãs irmãos do mesmo host (ficha do grupo vs ficha do usuário; extras em card). Hover/foco no controlo que mudou, não só screenshot — não “pixel perfect” de biblioteca genérica
- **Postman:** endpoint `/api` visível sem request na coleção
- **Segredo em fila:** código, token, digest ou senha como argumento de job (vai para `solid_queue_jobs.arguments` e `failed_executions`): emitir/derivar dentro do `perform`; `log_arguments = false` quando o argumento for sensível
- **Primitiva de uso único** (código, token, link, nonce): teste de concorrência (duas threads/consumos simultâneos, um só vence) e do limite de tentativas, sem depender de ordem de execução
- **OAuth/OpenID externo:** `state` verificado e fora do log (`filter_parameters`), `iss`/`aud`/`exp` do ID token, `email_verified` por tipo (ausente ou string conta como falso), ligação por `sub` e nunca por e-mail, `scope` e `redirect_uri` fixos no servidor, sem parâmetro do pedido
- **Renomear/mover classe de job:** jobs já enfileirados com o nome antigo falham ao desserializar; avisar no deploy (a fila de produção pode ter instâncias)
- **Suite com 2 workers:** CI roda poucos workers; validar também com `PARALLEL_WORKERS=2 bin/rails test`. Teste não transacional que cria estado do plano de controle limpa no teardown (vazamento só aparece em paralelo)

## Pode / não pode

Pode: correr testes; acrescentar um teste que falha e prova o buraco; pedir prints **na PR** se a jornada de UI não os tiver; classificar `would_auto`.

Não pode: mudar comportamento de produto para “já deixar mergeável”; merge; deploy; fingir que implementou e revisou na mesma sessão (excepto `solo: true`, declarado na issue e no parecer).

## Parecer no comentário da issue (`belt.rb log`)

```
## Review
- Blockers: (nenhum | lista)
- Sugestões: (não bloqueiam)
- Frentes: código / testes / UI (comandos; skip com motivo)
- Testes corridos: (comandos)
- UI: (jornada / skip com motivo; prints na PR: sim/não — do código actual)
- Cobertura: o que a lista acima cobriu; o que o playbook/critério não cobre (para acrescentar)
- would_auto: yes|no
- human_reasons: (ids de criteria/human.md)
```
