# 0002 — Credenciais e métodos de login

Programa #137. Código por e-mail: [0001](./0001-codigo-por-email.md). Google: [portal (0003)](./0003-google-no-portal.md) e [decisão para o tenant (0011)](./0011-google-no-tenant.md).

## Contexto

A conta só tinha e-mail e senha obrigatória, e o e-mail nunca era provado: quem se cadastrava podia ocupar o e-mail de outra pessoa (pré-sequestro), e quem entrava por outro meio não tinha como "não ter senha". Queríamos entrar por código ou Google sem abrir brechas de takeover, e sem inflar o programa com troca de e-mail.

## Decisão

- **Conta sem senha é estado válido** (`password_digest` nulo). Quem não tem senha *define* uma; quem tem, *troca* (com a senha actual).
- **O e-mail é verificado e imutável.** `email_verified_at` nas duas persistências; o e-mail só se grava na criação da conta, em lugar nenhum se troca (Account, `/users`, API). Foi decisão do dono (2026-10-18): elimina uma superfície de takeover e o fluxo de confirmar endereço novo.
- **Toda criação de conta prova a posse do e-mail** antes de existir conta: código no cadastro público, código no login, `email_verified` do Google. Não verificadas só existem as legadas e as criadas por owner/staff em tenant/admin; o clone do provisionamento herda o estado do portal.
- **Métodos vigentes por superfície:** portal senha, código ou Google; tenant senha ou código; staff (`admin.*`) só senha; API (Basic/JWT) só senha, e conta sem senha dá 401 igual a credencial inválida. Sem novo esquema de API neste programa.
- **Um único caminho de sessão:** todo login HTML cria a Session por `start_new_session_for` e herda TTL, idle e revogação. Trocar o método de login (definir senha, ligar/desligar Google) revoga as outras Sessions.
- **Autenticação recente** por Session (janela curta, em behavior.md) para ação sensível sem senha a confirmar: definir a primeira senha, conectar/desconectar Google, sair de todas as outras sessões. Satisfaz-se por senha ou código; **o Google não é método de reautenticação** (decisão do dono, 2026-10-19, desvio assumido do desenho original).
- **Disponibilidade:** sem e-mail configurado em produção, o cadastro público e o código ficam indisponíveis; senha segue funcionando. Emenda de 2026-11-01 (dono): `/login` não avisa nada e mantém os links; só `/signup` e `/login/code/new` respondem 200 com "indisponível no momento" (demais endpoints do código: 404).
- **Senha no cadastro público (decisão do dono, 2026-11-01):** o cadastro público passa a exigir senha (com confirmação), guardada só como digest até o código ser confirmado. Conta sem senha segue válida para os outros caminhos (código no login, Google, owner do tenant, `/users`).

## Consequências

- Perder a caixa de e-mail (ou digitá-la errada num cadastro legado) = conta inacessível; não há troca nem recuperação de e-mail. Risco aceito pelo dono; suporte fica fora do programa.
- `authenticate_by` com digest nulo é rápido e revelaria contas sem senha pelo tempo: todo `authenticate*` iguala o custo de bcrypt. Um agente não deve "otimizar" isso.
- Um agente não deve acrescentar troca de e-mail, cadastro por senha sem confirmação, senha obrigatória fora do cadastro público, código/Google no staff, nem conta sem senha na API. Mudar isto é decisão nova.

## Alternativas rejeitadas

- Fluxo de troca de e-mail (reconfirmação do endereço novo): mais superfície de takeover que o ganho.
- Aceitar cadastro por senha sem confirmar e verificar depois: mantém o pré-sequestro e a ocupação de e-mail alheio.
- Pré-sequestro mitigado por regra de vínculo em vez de prova na criação: desnecessária quando toda criação prova a posse.
- Tornar o código um segundo fator da senha: ver [0001](./0001-codigo-por-email.md).
