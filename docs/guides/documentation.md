# Documentação — o que, como e quando

Guia para agentes (e humanos) que alteram docs neste repositório. Índice: [docs/README.md](../README.md). Entrada: [AGENTS.md](../../AGENTS.md).

## Princípio

Código + testes = comportamento já shipado. Docs = **intenção**, **contratos estáveis**, **restrições** e o **que ainda falta**. Um facto, um ficheiro canónico.

Se a informação se deduz só a ler o código, **não** pertence a `docs/` nem a `AGENTS.md`.

## WHAT — o que documentar

Documentar quando a mudança for:

| Tipo | Exemplos |
| --- | --- |
| Intenção / produto | Nova superfície, regra de negócio, “fora de escopo” |
| Contrato estável | URL, status HTTP, envelope `/api`, identificador, cookie/sessão |
| Restrição | Stack proibida, host, authz, “nunca fazer X” |
| Roadmap | Checkpoint concluído ou próximo passo |
| Convenção reutilizável | Padrão Rails/teste/estilo que o próximo agente deve repetir |
| Processo | Git/CI/Kamal, esteira (contrato), setup |

**Não** documentar em `docs/`: nome de classe, concern, helper ou chave de cache que o código já mostra; caminho de arquivo; assinatura de método; valor interno; passo a passo de implementação; microcomportamento coberto por teste; changelog de PR, tutoriais genéricos de Rails, o que RuboCop/CI já garantem, catálogo de classes (os primitivos `Ui::` e o Lookbook já o mostram), spec de issue da esteira (fica na issue GitHub).

### Checklist de delta (doc PR ou fatia com contrato)

- [ ] URLs / paths afectados
- [ ] Códigos HTTP ou envelope JSON
- [ ] Permissões / isolamento de tenant
- [ ] Bullets de teste exigidos (ou link a `behavior.md` § Testes)
- [ ] MUST / MUST NOT explícitos
- [ ] Identificadores estáveis em ``code`` (sem deixar o nome antigo no mesmo ficheiro)

## HOW — como escrever

1. **Um facto → um canónico** (ver tabela em [docs/README.md](../README.md)). Linkar; não copiar tabelas.
2. Preferir **tabelas e listas** a prosa longa; frases que mudam comportamento do agente.
3. **MUST / MUST NOT** para restrições; evitar “talvez” / “em geral”.
4. Diagramas Mermaid em `architecture/diagrams/`; a prosa aponta para eles.
5. **Compact-on-add:** ao acrescentar uma regra ou parágrafo, remover ou fundir o stale na mesma PR.
6. Precedência: [docs/README.md](../README.md) § Precedência.
7. **Decisão ≠ comportamento.** O *porquê* e o que foi recusado vão num ADR curto (contexto, decisão, consequências = o que um agente não deve “corrigir”, alternativas); a spec e os pareceres da issue da esteira ficam fora do git e se perdem, então o ADR é a trilha. Valores só ficam em docs se forem contrato ou invariante de segurança, **num** lugar (o ADR ou `behavior.md`), com o porquê. O que o ADR afirma do código que cita (helper, callback, coluna, permissão) se confere em `origin/develop`; regra ou migração de permissão por ação cobre `manage` e `*`.
8. Ficheiros grandes (`behavior.md`, `rails.md`): actualizar o **mapa de leitura** no topo se a estrutura mudar.

## WHEN — quando actualizar

| Mudança | Arquivo |
| --- | --- |
| Checkpoint / próximo passo | [product/roadmap.md](../product/roadmap.md) |
| Invariante de host, identidade ou stack | [architecture/](../architecture/) |
| Decisão grande e estável (modelo de credencial, fronteira de domínio, escolha de provedor) | ADR em [architecture/decisions/](../architecture/decisions/), na PR que decide |
| Comportamento / URL / API do v1 | [product/behavior.md](../product/behavior.md) |
| Convenção de código reutilizável | [reference/rails.md](../reference/rails.md) |
| Convenção de testes | [reference/testing.md](../reference/testing.md) |
| Token, chrome ou marca | [reference/style.md](../reference/style.md) (+ preview se visual) |
| Processo git, CI, Kamal ou setup | [guides/infra.md](./infra.md) / [guides/setup.md](./setup.md) |
| Contrato da esteira | [guides/agents.md](./agents.md) + [`.agents/`](../../.agents/) (critérios, playbooks) |
| Endpoint `/api` novo ou alterado | `behavior.md` **e** [postman/](../../postman/) na mesma fatia |
| Regra de domínio / gatilho de agente | [rules/](../../rules/) (não duplicar em AGENTS além de uma linha) |
| Playbook de etapa (esteira, deploy) | [`.agents/playbooks/`](../../.agents/playbooks/) |
| Critério fino de etapa | [`.agents/criteria/`](../../.agents/criteria/) |
| Implementação alinhada à spec já escrita | **Nada** em `docs/` |
| Agente errou o mesmo erro duas vezes | Uma linha em `AGENTS.md` ou `rules/` (esteira: `learn:pending` + playbook `belt-learn`) |

## Verify — antes de fechar a fatia

- [ ] Links relativos resolvem; sem path `.cursor/skills`
- [ ] Sem tabela duplicada do canónico (git → só `infra.md`; journey → diagrams + bullets)
- [ ] Precedência respeitada (behavior vs architecture vs roadmap)
- [ ] `bin/rails test:system` se a PR tocar código (PR só de docs não precisa; o CI pula a suíte)
- [ ] Se acrescentaste regra em `AGENTS.md`/`rules/`: removeste ou fundiste stale

## Fora de `docs/` (por desenho)

| Superfície | Papel |
| --- | --- |
| `AGENTS.md` | Entrada L0 — curto, operacional |
| `rules/` | Gatilhos de domínio |
| `.agents/playbooks/` | Passos de etapa |
| `.agents/criteria/` | Checklists de aceite da esteira |
| `.agents/references/` | Origem não canónica (relatórios e specs); a UI vigente está em `style.md` |
| `postman/` | Exemplos de API (sincronizar com contrato) |
