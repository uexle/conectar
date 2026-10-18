# Critérios — especificação

A spec está `ready` só se um agente que nunca viu o chat conseguir implementar só com a **issue** + docs linkados.

## Deve ter

- Intenção em uma frase (problema ou decisão), não lista de ficheiros
- Tipo (`feature`/`bug`/`chore`/`docs`) e prioridade (`p0` só se quebra produção, segurança, ou bloqueia o resto da fila)
- Links para o mínimo de `docs/` — overview/hosts/behavior/rails/testing/style/infra conforme o domínio. Não “ler tudo”
- Aceite em factos observáveis (request, ecrã, teste), não “melhorar X”
- Fora de escopo explícito (o que fica para outra issue)
- Uma fatia de PR: um assunto. Se forem dois assuntos, duas issues; a segunda nasce `blocked` com `blocked_by` na primeira (`create --blocked-by N`), e sai sozinha quando a primeira fechar
- Plano de teste alinhado a `docs/reference/testing.md`: model vs controller vs system; sem gémeos HTML/turbo; system só jornada. Se tocar HTML: o develop anexa prints da jornada **na PR** (sem isso não há handoff a review)
- Se tocar `/api`: contrato (status, envelope, omit vs `[]`) e nota Postman
- Se tocar HTML: host, papel, jornada, viewports desktop e estreito, e o ecrã irmão (mesma casca: card, `gap`, RelationList vs picker)
- Riscos: authz, isolamento de tenant, dados, deploy. Se o aceite exigir mudar contrato, a issue diz que a PR actualiza `behavior.md`

## Não fazer

- Escrever código de produto
- Copiar capítulos de `behavior.md` para a issue
- Inventar stack, host, cor, ou feature fora dos docs
- Aceite vago (“UX boa”, “escalável”) sem sinal observável
- Misturar bug de produção com refactor cosmético na mesma issue
- Gravar spec ou estado em ficheiro do repositório
