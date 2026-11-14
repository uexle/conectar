# Telas pendentes — segunda rodada da visão alvo

> Referência histórica: a ordem de ondas e versões abaixo foi substituída pelo [roadmap vigente](../../../docs/product/roadmap.md#mapa-de-leitura). Consulte-o antes de usar este material no intake.


Proposta de 29/10/2026, validada pelo dono em 30/10/2026 e já aplicada: guia das fatias de interface da onda 4 (#332). Desenhos nas abas **Telas pendentes** e **API** do canvas [conectar — visão alvo](https://claude.ai/artifact/HRPCVSu2nyqiCKmRxvS2Qn) (a aba **Visão alvo** guarda as seis telas da primeira rodada). Cópia no repositório: `target/Nome.dc.html` e `target/screenshots/Nome.png`. Como o resto desta pasta, **não é canônico**: decisões e regras já estão no [roadmap](../../../docs/product/roadmap.md) e no [`style.md`](../../../docs/reference/style.md), que prevalecem.

Cada prancheta usa os tokens e componentes do `style.md` e dados fictícios da Loja Aurora. Os selos amarelos (“onda 5”, “onda 6”, “onda 8”) marcam o que só entra quando aquela onda abrir; o desenho existe agora para a tela nascer com espaço para isso. `[VALIDADE]` é um valor que ninguém decidiu ainda.

## O que muda em relação ao plano atual

A onda 4 hoje leva acesso, projetos e organizações para o padrão **Coleção** (`DataGrid`) e as fichas para o **Registro** (`RecordPanel` + `RecordForm`) (#334, #335). As telas saem da grade: ela foi feita para editar valores de tabela, e estas servem a outras tarefas.

| Antes (issues de hoje) | Agora |
| --- | --- |
| Usuários, grupos e papéis: três itens de menu, cada um uma grade | Uma área **Pessoas e acesso** com abas Pessoas · Grupos · Papéis, cada aba no formato do seu assunto |
| Ficha = formulário gerado do model | Ficha diz **o que a pessoa pode fazer**, em frases, com os grupos editáveis ao lado |
| Papel = tabela de checkboxes por seção | Perfis por projeto que preenchem a matriz, com resumo em palavras |
| Projetos e organizações em grade | Projetos em cartões e organizações em lista de leitura, ambos com o painel padrão |
| Auditoria e e-mails: dois itens | Uma área **Atividade** com duas abas |
| Página própria do registro = painel esticado (#329) | Página para leitura: campos em duas colunas, relacionados em abas; editar no lugar |
| Ações da tela no topo (`content_for :page_actions`) | Topo só navega; criar, salvar e descartar ficam na tela |

## Padrões comuns

Prancheta **Padrões**. Valem para toda tela, nova ou já migrada.

| # | Padrão | Regra |
| --- | --- | --- |
| P1 | Cabeçalho | Trilha à esquerda. À direita, nesta ordem e só quando a tela tem: presença, Dados · Estrutura (tabelas), API (tabelas), tema (depois). Nenhuma ação de criar, adicionar, salvar, descartar ou exportar. Componente `Topbar` |
| P2 | Topo da página | Título 20/600 e uma linha de descrição; abas quando a área tem mais de uma lista ou estado |
| P3 | Barra da lista | Abaixo das abas. Busca sempre primeiro (280 px), depois filtros em chips e “+ Filtro”; à direita a contagem e as ações, principal por último |
| P4 | Lista | Tabela de leitura num cartão com hairline, ou cartões quando o assunto pede (Grupos, Papéis, Projetos). Linha 48 px, primeira coluna com nome e segunda linha em 12 px, ações da linha em menu no fim, linha aberta em `accent-soft` |
| P5 | Tags | Coluna ou cartão de tags mostra até 2 (3 em Projetos) e um “+N” com os demais no `title` e no nome acessível, como a pilha de avatares da presença |
| P6 | Painel lateral | Ao lado da lista, sem véu, 480 px, a medida do painel do registro (as pranchetas desenham 440). Medidas, ações, zona de risco e mensagens: [style.md § Painéis, diálogos e faixas](../../../docs/reference/style.md#painéis-diálogos-e-faixas) |
| P7 | Ações de editor | Registro e papel: na linha do título, à direita, e o painel sem rodapé. Configurações e conta: no rodapé de cada secção. Diálogo: Cancelar e a principal à direita ([style.md](../../../docs/reference/style.md#painéis-diálogos-e-faixas)) |
| P8 | Coluna de contexto | Opcional, 260 px, só a partir de 1440 px. Nada essencial mora nela: detalhes de apoio em kicker + 13 px, sem cartões, e os atalhos da tela sempre no fim. Não aparece junto do painel lateral |

O breakpoint de 1440 px é uma escolha de desenho (a prancheta tem essa largura); o pedido falava em telas grandes como 1080p, então pode subir para 1536 ou 1920 sem mudar nada na tela.

## Decisões

Aceitas em 30/10/2026; o resumo está na tabela “Decisões do dono por onda” do roadmap.

| # | Decisão | Resultado | Prancheta |
| --- | --- | --- | --- |
| D1 | Navegação do tenant e do admin | Secções **Tabelas** (tabelas publicadas + Estrutura), **Equipe** (Pessoas e acesso, Atividade) e **Configuração** (Configurações). Um item por área; as abas aparecem conforme a permissão (quem só tem `groups` vê só Grupos). Admin: **Plataforma** (Organizações), **Equipe**, **Configuração** | Sidebar, Pessoas |
| D2 | Grade só para registros | Acesso, projetos, organizações e e-mails usam lista de leitura + painel lateral, sem edição na célula nem `RecordForm` | Pessoas, Grupos, Projetos, AdminOrgs |
| D3 | Acesso efetivo em frases | Um resumo único gerado das permissões, usado na ficha da pessoa, no grupo, no papel e no diálogo de adicionar | Pessoas, Grupos, Papel, PessoaNova |
| D4 | Perfis da matriz | Por projeto: Sem acesso, Leitura, Edita os seus, Edita tudo, Administra; mexer à mão vira “Personalizado”. Coluna “Quais registros” só em tabela com dono. Cartão “Todos os projetos” para `project: "*"`. Geral com o alcance de `own` | Papel |
| D5 | Adicionar pessoa | Diálogo com três formas de entrada (código por e-mail, senha agora e, na onda 6, convite), grupos por `Combobox` e prévia do acesso | PessoaNova |
| D6 | Página própria do registro | **Ajustada pelo dono.** Título = campo de exibição, kicker `Tabela · #id`, metadados logo abaixo; campos em duas colunas; relacionados em abas (Histórico reservado para a onda 8); editar na mesma página. Sem chip de status no topo, porque o modelo só tem campo de exibição. Metadados não se repetem: a coluna de contexto traz só a referência à API e os atalhos | Registro |
| D7 | Destaque do registro | **Recusada.** Sem destaque: um campo de moeda não vale para todo modelo | Registro |
| D8 | Plano e uso no ambiente | Configurações → Ambiente mostra o plano e o uso (projetos, tabelas e pessoas contra o teto), com aviso perto do limite | Configuracoes |
| D9 | Preferências na conta | Aparência, idioma e **densidade da grade** (32/36/44, já prevista no `style.md` como escolha da pessoa) | Conta |
| D10 | Criação do ambiente | **Ajustada pelo dono.** Quatro etapas: Plano → Ambiente → Criação → Pronto; sem cartões laterais, em uma coluna. Fases ao vivo nomeadas pelo #340; tela de pronto com endereço, Abrir e próximos passos | Portal |
| D11 | Início do admin | Quatro contadores que abrem listas filtradas: ambientes com erro, na fila ou criando, e-mails que falharam em 24 h, cadastros em 7 dias | AdminConfig |
| D12 | Último acesso na lista de pessoas | Derivado da sessão mais recente; sem sessão, “nunca entrou”. Precisa caber no orçamento de consultas do R0 | Pessoas |
| D13 | Referência da API | **Pedido do dono.** Exemplos são o centro: pedido (curl, JS, Python; Bearer ou Basic) e resposta (por código) ocupam a coluna principal. Campos ficam na lateral e descem abaixo dos exemplos em telas com menos de cerca de 1450 px; clicar numa chave marca a linha nos exemplos, e vice-versa. Rotas de começar (token, envelope, erros) no mesmo formato. Canvas exclusivo, aba API | Api |
| D14 | Plano | **Pedido do dono.** Uma comparação só, sem cartões repetindo a tabela. Padrão = sem limite, como o código já faz; o teto de 15 pessoas passa a aparecer. O uso fica no ambiente (D8): o portal não abre o banco do tenant. Estados: no Teste, sem ambiente, no Padrão | Plano, Portal, Configuracoes, AdminConfig |

Outros ajustes do dono, já nas pranchetas: Conta na ordem Perfil, Grupos, Preferências, Segurança, Sessões; Grupos com membros acima de papéis (no painel padrão); status de organização em abas. Na mesma revisão entrou a lista de Papéis, que faltava desenhar.

Valores em aberto: validade do código por e-mail no texto do e-mail; validade do convite (onda 6).

## Inventário

| Tela | Host | Prancheta | Componentes (novos em negrito) | Fatia | Onda |
| --- | --- | --- | --- | --- | --- |
| Navegação e cabeçalho | tenant, portal, admin | Sidebar, Topbar | `AppShell` com variante por host, **`Topbar`** | #333 | 4 |
| Pessoas: lista e ficha | tenant, admin | Pessoas | **`ResourceList`**, **`ResourceToolbar`**, **`DetailPanel`**, **`AccessSummary`**, `Ui::Combobox`, `Ui::Tabs` | #334 | 4 |
| Adicionar pessoa | tenant, admin | PessoaNova | `Ui::Dialog`, `Ui::RadioGroup` em cartões, `AccessSummary` | #334 | 4 (convite: 6) |
| Grupos | tenant, admin | Grupos | `ResourceToolbar`, cartões, `DetailPanel`, `Ui::Combobox`, `AccessSummary` | #334 | 4 |
| Papéis: lista | tenant, admin | Papeis | `ResourceToolbar`, cartões, `AccessSummary` | #336 | 4 |
| Papel | tenant, admin | Papel | **`PermissionMatrix`**, `Ui::SegmentedControl`, `AccessSummary`, **`ContextRail`** | #336 | 4 |
| Projetos | tenant | Projetos | `ResourceToolbar`, cartões, `DetailPanel`, `Ui::CopyField` | #335 | 4 (arquivar: 5) |
| Organizações | admin | AdminOrgs | `ResourceToolbar`, `ResourceList`, `DetailPanel` | #335 | 4 |
| Atividade | tenant, admin | Atividade | `ResourceToolbar`, **`ActivityFeed`**, `DetailPanel` | #337 | 4 |
| Configurações do ambiente | tenant | Configuracoes | **`SettingsLayout`**, **`SettingsSection`**, `ContextRail`, `Ui::Switch`, `Ui::Progress`, `Ui::CopyField` | #338 | 4 (Entrada: 6) |
| Conta | portal, tenant, admin | Conta | `SettingsLayout`, `ContextRail`, **`CodeInput`** | #338 | 4 |
| Registro: página própria | tenant | Registro | **`RecordPage`** (campos do `RecordForm`, layout novo), `ContextRail` | nova | 4 |
| Referência da API | tenant | Api (aba API do canvas) | **`ApiReference`**, `Ui::Code`, `Ui::CopyField` | — | 5 |
| Exportar registros | tenant | Exportar | `Ui::Dialog` | — | 5 |
| Entrar, código, cadastro, senha | portal | AuthPortal | **`AuthCard`**, `CodeInput` | #339 | 4 |
| Ambiente, admin, reautenticação, convite | tenant, admin | AuthHosts | `AuthCard` | #339 | 4 (convite: 6) |
| Início e criação do ambiente | portal | Portal (13 estados) | **`ProvisioningStatus`**, `Ui::Stepper`, `Ui::Progress` | #340, #341 | 4 |
| Ambiente pronto | portal | PortalAmbiente | `Ui::CopyField` | #341 | 4 |
| Plano | portal | Plano | tabela própria, sem cartões | #341 | 4 |
| Início e configurações do admin | admin | AdminConfig | **`StatCard`**, `SettingsLayout` | #342 / 11 | 4 / 6 |
| 403, 404, 500, sem ambiente, vazios, e-mail | todos | Estados | `Ui::EmptyState`, layout de mailer | #342, #343 | 4 |

Componentes novos vivem em `app/components/` (ADR 0009). `DetailPanel` deve reaproveitar a moldura do `RecordPanel::Frame` sem o `RecordForm`. `ResourceToolbar` reaproveita a busca e os chips do `Collection::Toolbar`; vale verificar se ela não pode ser o próprio `Collection::Toolbar` com a busca primeiro, para a grade seguir P3 também.

Sem prancheta nesta rodada, por decisão: homes do tenant e do projeto e resultados da paleta (#342 só troca por componentes; painel na onda 8), landing (redesenho no fim) e primeiros passos dentro do ambiente vazio (onboarding da F7, onda 8; até lá valem os vazios de Estados). Grade, editor de estrutura, importação e paleta estão na primeira rodada.

Capturas: o estado inicial em `target/screenshots/Nome.png`; os demais estados em `target/screenshots/estados/`, gerados com `?state=` (ver README da pasta).

## Estados do provisionamento

Conferidos com `Platform::Organization`, `organizations/show` e `Platform::ProvisionTenantJob`. Cada estado do código tem o seu na prancheta Portal.

| Na prancheta | No código | O que a pessoa vê e faz |
| --- | --- | --- |
| `plano` | sem organização | Escolhe o plano; Padrão “Em breve” |
| `sem_senha` | `sign_in_method_missing?` | Sem senha e sem e-mail configurado: não vê o formulário, é levada a definir a senha |
| `ambiente` | sem organização, ou `retry_allowed?` | Nome e endereço; numa nova tentativa, com os dados do pedido anterior |
| `endereco_usado` | validação do `slug` (422) | Erro no campo, sem perder o que digitou |
| `fila` | `requested` | Pedido recebido; **Cancelar pedido** disponível |
| `criando` | `processing` | Fases ao vivo (#340); não dá mais para cancelar; pode fechar a página |
| `cancelando` | `canceling` | Aviso de que a criação não vai começar |
| `cancelado` | `canceled` com `retry_waiting?` | Pedir de novo bloqueado, com a contagem (1 hora, `RETRY_AFTER`) |
| `cancelado_liberado` | `canceled` com `retry_allowed?` | Pedir de novo leva à etapa Ambiente |
| `erro` | `error` com `retry_waiting?` | Tentar de novo bloqueado, com a contagem |
| `erro_liberado` | `error` com `retry_allowed?` | Tentar de novo leva à etapa Ambiente |
| `pronto` | `success` | Endereço, Abrir e próximos passos, com as etapas concluídas |
| `retorno` | `success`, em outra visita | O mesmo cartão em Início, sem as etapas |

O item **Ambiente** do portal mostra a ficha (PortalAmbiente) quando o ambiente está pronto; antes disso, leva ao assistente em Início. Hoje o código mostra tudo em `/dashboard/organization`, e `/dashboard` é um cartão vazio: a #341 decide a rota, mantendo as URLs do `behavior.md` ou atualizando-o na PR.

## Jornada por tela

- **Pessoas.** Quem administra quer saber “quem está aqui e o que pode fazer”. Lista com grupos e forma de entrada à vista; clicar abre a ficha ao lado sem perder a lista; a ficha começa pelo acesso efetivo, depois grupos (editáveis ali), entrada e o botão de remover com o motivo quando não pode (própria conta, último dono).
- **Adicionar pessoa.** Uma decisão por vez: como vai entrar, quem é, em que grupos. A prévia em frase evita dar acesso errado. “Adicionar outra depois” mantém o diálogo para cadastrar a equipe em sequência.
- **Grupos.** Cartões mostram quem está em cada grupo e os papéis. O painel empilha o que o grupo pode fazer, membros e papéis; a regra anti-escalada aparece onde ela bloqueia.
- **Papéis e papel (portão da F5).** A lista descreve cada papel em uma frase. No editor: abrir o papel → no cartão do projeto escolher “Edita os seus” → Salvar. Três cliques, e o resumo confirma em palavras antes de salvar, no fluxo principal, porque a coluna de contexto some em telas menores.
- **Projetos.** Poucos itens, então cartões com as tabelas de cada um; o painel concentra nome, identificador (que não muda), quem tem acesso e as ações de risco.
- **Atividade.** Pergunta típica: “quem mexeu nisto?”. Linha do tempo por dia, frases em vez de códigos, filtro de resultado para ver falhas e negados, diff legível no detalhe.
- **Configurações e Conta.** Navegação lateral, coluna de até 720 px, salvar por secção. A Conta segue a ordem de uso: Perfil, Grupos, Preferências, Segurança, Sessões. É um componente só nos três hosts: o portal tem Google e não tem Grupos; o ambiente tem Grupos e não tem Google até a onda 6; o admin tem Perfil, trocar senha e Preferências.
- **Registro.** Ler primeiro: título e quem criou no topo; campos em duas colunas; o que se liga ao registro logo abaixo. Editar não troca de tela, e Salvar e Descartar ficam ao lado do título.
- **Autenticação.** Um cartão por passo. No ambiente o cartão nomeia o ambiente; no admin só e-mail e senha. Código em seis caixas que aceitam colar e enviam ao completar.
- **Portal (portão da F6).** Cadastro → código → plano → nome e endereço → fila → criação ao vivo → pronto com Abrir. Nenhuma tela genérica no caminho, nem nos desvios: cancelar, erro, nova tentativa e falta de senha têm tela própria.
- **Admin.** Início mostra o que pede ação; organizações em lista de leitura, com o estado em abas e a auditoria no painel.

## Revisão final

Decisão do dono de 30/10/2026: acessibilidade, layout mobile, tema escuro, auditoria e transições não se revisam tela a tela. Saíram do critério de pronto de cada fatia e formam a fase F9, depois da remoção da casca (#345): primeiro #346 (transições), depois #347 (escuro, 375–1440 px, WCAG 2.2 AA em todas as telas). Valem as ressalvas do [roadmap](../../../docs/product/roadmap.md#revisão-da-plataforma): o que os primitivos `Ui::` já garantem continua; a landing fica fora, com redesenho próprio; telas das ondas 5 a 8 seguem as regras que a F9 deixar. O `criteria/specify.md` e o `criteria/review.md` pedem viewport estreito (375 px) desde a #347.

Anotado para a F9:

- As pranchetas foram desenhadas a 1440 px, salvo a API, em 1920. Nenhuma tem versão mobile.
- `Padroes`: a coluna de contexto e o painel lateral precisam de regra abaixo de 1440 px.
- `Papel`: a matriz é a tela mais difícil em telefone.
- Layout estreito: feito na #347 (ações à direita no estreito, switch à direita, inspetor do construtor no padrão de painel; [style.md § Painéis, diálogos e faixas](../../../docs/reference/style.md#painéis-diálogos-e-faixas)). Auditoria e análise nos comentários da #347. Seguem: respiro no mobile e seis telas redesenhadas (#409, desenho abaixo), tema escuro (#410) e WCAG 2.2 AA com a passada manual de teclado (#411).
- Transições: feitas na #346 (troca de página, casca, assistente, skeletons); regras em [style.md § Movimento da casca](../../../docs/reference/style.md#movimento-da-casca). Painel lateral e diálogo já animavam.

### Desenho mobile (#409)

Decisão do dono de 09/11/2026, entre opções desenhadas para cada tela. As pranchetas aprovadas estão na página **Mobile (#409)** de [`target/`](./target/) (`Mobile*.dc.html`, capturas em [`screenshots/`](./target/screenshots/), como [MobilePapel.png](./target/screenshots/MobilePapel.png)). Valem abaixo de `sm`; o desktop não muda.

| Regra comum | Decisão |
| --- | --- |
| Respiro | Página com 16 px de margem lateral em todo host (24 a partir de `md`); cartão de página com 16 px de padding (20/24 a partir de `sm`); sem cartão dentro de cartão: o bloco interno vira secção com hairline. Telas de entrada mantêm o cartão |
| Controles | 40 px no estreito, alvo de toque de 44; tabela que não cabe vira linhas, sem rolagem lateral |
| Abas reutilizáveis | `Ui::Tabs` (links, sem JS) no lugar de navegação e de secções empilhadas: o `DetailPanel` ganha abas quando tem mais de uma secção (página e painel lateral); o `SettingsLayout` troca a navegação lateral por abas, uma por secção |

| Tela | Decisão | Prancheta |
| --- | --- | --- |
| Papel (editar), tenant e admin | Cada área ou tabela é uma linha: nome à esquerda e "Quais" como select mínimo (sem borda) na mesma linha; abaixo, Ver, Criar, Editar e Excluir como botões de alternar que dividem a largura em quatro colunas (a que não se aplica deixa a coluna vazia). O perfil do projeto é o mesmo select no cabeçalho do cartão. Um cartão aberto por vez, e o aberto sobe para o topo; fechado mostra o perfil ou o resumo. O resumo em frases fica acima dos cartões | `MobilePapel` |
| Ambiente (portal) | Linha do título em duas colunas: ícone, nome e estado; Abrir ambiente à direita. Um cartão só: endereço em linha inteira para copiar e linhas de Plano, Identificador e Criado em (padrão `DetailPanel::Fact`) | `MobileAmbiente` |
| Início do portal | A mesma linha de identidade com Abrir ambiente ao lado; "Depois de abrir" vira secção do mesmo cartão | `MobilePortalInicio` |
| Início do admin | Os quatro contadores num cartão de lista: linhas de 64 px com rótulo e legenda à esquerda, número e seta à direita; cada linha abre a lista filtrada | `MobileAdminInicio` |
| Organização (admin) | Sem o painel branco; abas Detalhes e Auditoria (com a contagem) no `DetailPanel`; eventos como linhas de lista num cartão | `MobileOrganizacao` |
| Conta (3 hosts) | Abas Perfil, Grupos, Preferências, Segurança e Sessões no lugar das secções empilhadas (as que o host não tem somem: Grupos só no ambiente, Google só no portal). Trocar senha fica dentro do formulário de senha. Sessão: duas linhas à esquerda e a ação à direita; a atual leva um ponto verde antes do nome, em vez de "Esta sessão". O texto da coluna de contexto vira nota sob o título ou sob a secção | `MobileConta` |

## Mapa de ajustes

| Onde | Ajuste | Estado |
| --- | --- | --- |
| #332 | Fatias, dependências, portões e decisões; F9 no título | Feito |
| #333 | D1, `Topbar` e ações fora do topo também no tenant | Feito |
| #334 | Reescrita: Pessoas e Grupos em telas próprias | Feito |
| #335 | Reescrita: Projetos e Organizações; depende de #334 | Feito |
| #336 | Lista de Papéis + D4; depende de #334 | Feito |
| #337 | Uma área Atividade; depende de #334 | Feito |
| #338 | Ordem da Conta, D8 com pessoas, D9, `ContextRail` | Feito |
| #339, #343 | Desenho e detalhes de cada prancheta | Feito |
| #340 | Fases nomeadas; estados `requested`, `canceling`, `canceled` e `error` transmitidos | Feito |
| #341 | Assistente (D10) com os 13 estados, ficha do Ambiente e tela Plano (D14) | Feito |
| #342 | Início do admin (D11) e estados | Feito |
| #344 | Depende de #334–#337 | Feito |
| #345 | Depende também de #350; encerra a migração | Feito |
| #346, #347 | F9, com todas as telas; #347 depende de #346 | Feito |
| #350 (nova) | Página própria do registro (D6) | Feito |
| Roadmap | D1–D14 resumidas, critério de pronto por tela, F8 e F9 separadas | Feito |
| `style.md` | Topo, barra de lista, lista de leitura, tags, painel, página do registro, coluna de contexto, referência da API | Feito |
| `criteria/` | Viewport estreito só depois da F9 | Feito |
| `behavior.md` | Secções da sidebar (D1), ficha e adicionar pessoa (D3, D5), etapa de plano (D10), plano e uso (D8), densidade se for nova (D9) | Na PR de cada tela |
| Pranchetas `Main`, `Builder`, `Dark` | Ainda mostram ações no topo; não redesenhadas. A #333 segue P1 | Não muda |
| Prancheta `Pessoas` | A 1440 px, com o painel aberto, as ações da barra quebram para a segunda linha | Aceito; registrado na #334 |

Quando a onda 5 abrir: referência da API e diálogo de exportação (pranchetas Api e Exportar; exportar segue P3, na barra da lista), arquivar projeto (Projetos). Na onda 6: convite (PessoaNova, AuthHosts), Entrada nas Configurações, configurações do admin (AdminConfig) e o “entra direto” da tela de pronto (Portal).

## Ordem na faixa interface

1. #333 casca com D1 e `Topbar` (base de todas).
2. #339 autenticação e #343 e-mails, sem dependência.
3. #334 Pessoas e Grupos → #336 Papéis (portão da F5) → #335 Projetos e Organizações.
4. #337 Atividade e #338 Configurações e Conta.
5. #341 portal, depois de #340 (faixa domínio).
6. #350 página do registro.
7. #342 telas restantes; depois #344 (domínio) e #345, que encerra a migração.
8. Revisão final: #346 → #347.
