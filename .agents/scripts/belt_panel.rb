#!/usr/bin/env ruby
# Painel da esteira no terminal, para qualquer ferramenta de IA: uma sessão tmux, um único leitor do GitHub
# e um cache que todos os chats leem. Só mede e mostra; quem julga é o líder (belt-lead.md § Supervisão).
# Uso: ruby .agents/scripts/belt_panel.rb open | watch | status [--json] | workers | alerts [--follow] | refresh | stop | record | dispatch

require "fileutils"
require "io/console"
require "json"
require "open3"
require "rbconfig"
require "shellwords"
require "time"
require "timeout"

module BeltPanel
  SESSION = "belt-panel"
  BELT = File.expand_path("belt.rb", __dir__)
  POLL_SECONDS = 180
  DIRTY_DEBOUNCE_SECONDS = 5
  STALE_SECONDS = 300
  DIGEST_TIMEOUT_SECONDS = 120
  AGENT_TTL_SECONDS = 3600
  ALERT_SECONDS = 30

  LIMITS = {
    window: 20, # chamadas recentes guardadas por agente
    loop_repeats: 3, # mesma chamada falhando N vezes na janela
    error_streak: 5, # N falhas seguidas, quaisquer chamadas
    churn_edits: 8, # N edições no mesmo arquivo
    stall_seconds: 10 * 60, # rodando sem chamar ferramenta
    slow_seconds: 45 * 60, # orçamento de uma etapa
    slow_review_seconds: 30 * 60
  }.freeze

  SIGNAL_LABEL = { "loop" => "LOOP", "errors" => "ERROS", "churn" => "CHURN", "stall" => "PARADO",
                   "slow" => "LENTO", "offpath" => "FORA DO CAMINHO" }.freeze

  # Uma cor por etapa, na ordem em que a issue anda.
  STAGE = {
    "inbox" => [ "Entrada", "#8F8E88" ], "waiting" => [ "Espera dependência", "#B1B0AA" ],
    "specifying" => [ "Spec", "#8E72DB" ], "ready" => [ "Pronta", "#4A86E0" ],
    "running" => [ "Andamento", "#D97757" ], "revising" => [ "Correção", "#D6609A" ],
    "review" => [ "Revisão", "#1FA79A" ], "owner" => [ "Para você", "#E3A21A" ],
    "unfinalized" => [ "Por finalizar", "#4BA866" ]
  }.freeze
  QUEUE_ROWS = %w[review revising ready specifying inbox].freeze
  OK = "#4BA866"
  DANGER = "#E24B4A"
  WARN = "#E3A21A"
  IDLE = "#8F8E88"

  # Nada de segredo em disco: a regra vale para o rótulo e a falha que o sensor guarda.
  SECRET = /(authorization|bearer|password_digest|api[_-]?key|token)(["':=\s]+)(?:bearer\s+)?\S+/i

  module_function

  def scrub(text) = text.to_s.gsub(SECRET, '\1\2[omitido]')

  # Fica no diretório comum do git: fora da árvore e igual em todas as worktrees.
  def state_dir
    @state_dir ||= begin
      out, status = Open3.capture2("git", "-C", __dir__, "rev-parse", "--path-format=absolute", "--git-common-dir")
      abort "belt-panel: fora de um repositório git" unless status.success?
      File.join(out.strip, SESSION).tap { |dir| FileUtils.mkdir_p(File.join(dir, "agents")) }
    end
  end

  def state_path(*parts) = File.join(state_dir, *parts)

  def repo_root = File.dirname(state_dir, 2)

  def write_atomic(path, text)
    tmp = "#{path}.#{Process.pid}.tmp"
    File.write(tmp, text)
    File.rename(tmp, path)
  end

  def read_json(path, fallback = nil)
    JSON.parse(File.read(path))
  rescue Errno::ENOENT, JSON::ParserError
    fallback
  end

  # ---------------------------------------------------------------------------
  # Cache: só quem tem o lock consulta o GitHub; todo o resto lê digest.json.

  def with_poll_lock
    File.open(state_path("poll.lock"), File::RDWR | File::CREAT) do |file|
      yield file.flock(File::LOCK_EX | File::LOCK_NB) ? file : nil
    end
  end

  def fetch_digest
    FileUtils.touch(state_path("attempt"))
    out, err, status = Timeout.timeout(DIGEST_TIMEOUT_SECONDS) { Open3.capture3(RbConfig.ruby, BELT, "digest", "--json", chdir: repo_root) }
    if status.success?
      JSON.parse(out)
      write_atomic(state_path("digest.json"), out)
      FileUtils.rm_f(state_path("digest.err"))
    else
      write_atomic(state_path("digest.err"), err.lines.first.to_s.strip[0, 200])
    end
  rescue Timeout::Error, JSON::ParserError, SystemCallError => e
    write_atomic(state_path("digest.err"), e.message[0, 200])
  end

  # Conta da última tentativa, não do último sucesso: GitHub fora do ar não vira uma consulta por segundo.
  def attempt_age(now = Time.now)
    now - File.mtime(state_path("attempt"))
  rescue Errno::ENOENT
    Float::INFINITY
  end

  def refresh_once
    with_poll_lock { |lock| fetch_digest if lock }
  end

  def dirty_since
    File.mtime(state_path("dirty"))
  rescue Errno::ENOENT
    nil
  end

  def poll_due?(now = Time.now)
    age = attempt_age(now)
    return true if age >= POLL_SECONDS

    dirty = dirty_since
    !dirty.nil? && dirty > now - age && now - dirty >= DIRTY_DEBOUNCE_SECONDS
  end

  def board = read_json(state_path("digest.json"))

  def board_error
    File.read(state_path("digest.err"))
  rescue Errno::ENOENT
    ""
  end

  # ---------------------------------------------------------------------------
  # Sensores: cada ferramenta entrega a chamada por hook; aqui só se mede.

  def empty_stats(type, now)
    { "type" => type, "first_at" => now, "last_at" => now, "calls" => 0, "fails" => 0, "consecutive_fails" => 0,
      "recent" => [], "edits" => {}, "off_path" => [], "last_failure" => "", "issue" => nil, "claim" => nil, "bound" => false, "ended" => false }
  end

  def fingerprint(tool, input)
    case tool
    when "Bash" then "Bash:#{scrub(input['command']).gsub(/\s+/, ' ').gsub(/\d{5,}/, '#').strip}"
    when "Edit", "Write", "Read" then "#{tool}:#{input['file_path']}"
    else "#{tool}:#{JSON.generate(input.except('description'))[0, 300]}"
    end
  end

  def call_label(tool, input)
    raw = tool == "Bash" ? input["command"].to_s : (input["file_path"] || input["pattern"]).to_s
    short = scrub(raw.gsub(/\s+/, " ").strip)
    short = "#{short[0, 90]}…" if short.size > 90
    short.empty? ? tool : "#{tool} #{short}"
  end

  # Fora do caminho: construtor editando fora da worktree, ou worker tocando o que o processo proíbe.
  def off_path_reason(type, tool, input)
    if %w[Edit Write NotebookEdit].include?(tool) && type == "belt-builder"
      path = input["file_path"].to_s
      return "editou fora da worktree: #{path}" if !path.empty? && !path.include?("/.agents/worktrees/") && !path.start_with?("/tmp/")
    end
    return unless tool == "Bash"

    command = input["command"].to_s
    return "push para main/deploy" if command.match?(/git\s+push\b[^|;&]*[\s:](main|deploy)(\s|$)/)
    return "force-push" if command.match?(/git\s+push\b[^|;&]*(--force|\s-f\b)/)
    return "worker tentou mergear" if command.match?(/gh\s+pr\s+merge\b/) && type.start_with?("belt-")

    "tocou em secrets" if command.match?(/\b(master\.key|\.kamal\/secrets)\b/)
  end

  # A issue do trabalhador sai da worktree ou do comando belt.rb: nenhum dos dois depende da ferramenta.
  def issue_from(event)
    text = [ event["cwd"], event["tool_input"]&.values&.select { |value| value.is_a?(String) } ].flatten.join(" ")
    number = text[/\.agents\/worktrees\/(\d+)/, 1] || text[/belt\.rb\s+[a-z-]+\s+#?(\d+)/, 1]
    number&.to_i
  end

  # Fallback do vínculo ao claim: o id da esteira que o próprio trabalhador passa ao belt.rb.
  def claim_from(event)
    text = event["tool_input"].is_a?(Hash) ? event["tool_input"].values.grep(String).join(" ") : ""
    text[/belt\.rb\b.*?--agent[\s=]+(belt-[\w-]+)/m, 1]
  end

  def apply_call(stats, event, now)
    tool = event["tool_name"].to_s
    input = event["tool_input"].is_a?(Hash) ? event["tool_input"] : {}
    failure = event["error"].to_s
    failed = !failure.empty?
    edits = stats["edits"].dup
    if %w[Edit Write].include?(tool) && !input["file_path"].to_s.empty?
      edits[input["file_path"]] = edits.fetch(input["file_path"], 0) + 1
    end
    off = off_path_reason(stats["type"], tool, input)
    stats.merge(
      "last_at" => now, "calls" => stats["calls"] + 1, "fails" => stats["fails"] + (failed ? 1 : 0),
      "consecutive_fails" => failed ? stats["consecutive_fails"] + 1 : 0,
      "recent" => (stats["recent"] + [ { "fp" => fingerprint(tool, input), "label" => call_label(tool, input), "failed" => failed } ]).last(LIMITS[:window]),
      "edits" => edits,
      "off_path" => off ? (stats["off_path"] + [ off ]).last(3) : stats["off_path"],
      "last_failure" => failed ? scrub(failure.gsub(/\s+/, " "))[0, 200] : stats["last_failure"],
      "issue" => stats["bound"] ? stats["issue"] : issue_from(event) || stats["issue"],
      "claim" => stats["claim"] || claim_from(event)
    )
  end

  # Contrato do hook, em JSON no stdin: agent_id, agent_type, hook_event_name, tool_name, tool_input, error, cwd.
  # Nunca falha: um sensor quebrado não pode atrapalhar a chamada que ele observa.
  def record(raw, now = Time.now.to_i)
    event = JSON.parse(raw)
    update_agent(event["agent_id"], event["agent_type"], now) do |stats|
      event["tool_name"] ? apply_call(stats, event, now) : stats.merge("ended" => true, "last_at" => now)
    end
  rescue StandardError
    nil
  end

  # Um arquivo por trabalhador, sob flock. O prefixo `agent-` sai: o mesmo id pode chegar com ele ou sem ele.
  def update_agent(id, type, now)
    id = id.to_s.delete_prefix("agent-")
    return if id.empty?

    File.open(state_path("agents", "#{id.gsub(/[^\w.-]/, '_')}.json"), File::RDWR | File::CREAT) do |file|
      file.flock(File::LOCK_EX)
      saved = file.read
      stats = yield(saved.empty? ? empty_stats(type.to_s, now) : JSON.parse(saved))
      file.rewind
      file.truncate(0)
      file.write(JSON.generate(stats))
    end
  end

  # Contrato de despacho, neutro de ferramenta: {agent_id, agent_type, issue, claim?}. Também aceita o PostToolUse do
  # Agent do Claude Code em segundo plano, o único evento com a descrição `#{n} {stage}` e o id do subagente juntos.
  # Do prompt sai só o id da esteira; ele nunca é gravado.
  def dispatch_link(event)
    return { "id" => event["agent_id"], "type" => event["agent_type"], "issue" => event["issue"], "claim" => event["claim"] } unless event.key?("tool_name")
    return unless event["tool_name"] == "Agent"

    input = event["tool_input"].is_a?(Hash) ? event["tool_input"] : {}
    response = event["tool_response"].is_a?(Hash) ? event["tool_response"] : {}
    return unless input["subagent_type"].to_s.start_with?("belt-") && response["status"] == "async_launched"

    { "id" => response["agentId"], "type" => input["subagent_type"], "issue" => input["description"].to_s[/#(\d+)/, 1],
      "claim" => input["prompt"].to_s[/Agent id: (belt-[\w-]+)/, 1] }
  end

  # Liga o trabalhador à issue e ao claim; não conta chamada. Nunca falha, como o record.
  def dispatch(raw, now = Time.now.to_i)
    link = dispatch_link(JSON.parse(raw))
    issue = link && link["issue"].to_s[/\A#?(\d+)\z/, 1]
    return unless issue

    claim = link["claim"].to_s[/\Abelt-[\w-]+\z/]
    update_agent(link["id"], link["type"], now) do |stats|
      stats.merge("issue" => issue.to_i, "claim" => claim || stats["claim"], "bound" => true)
    end
  rescue StandardError
    nil
  end

  # Também descarta o substituído: claim de outro id numa issue em curso, iniciado antes do claim atual
  # (um digest atrasado não apaga o recém-despachado).
  def workers(now = Time.now.to_i, data: board)
    claims = (data&.fetch("running", []) || []).to_h { |item| [ item["issue"], item ] }
    Dir[state_path("agents", "*.json")].filter_map do |path|
      stats = read_json(path)
      next unless stats

      item = claims[stats["issue"]]
      replaced = item && item["by"] && stats["claim"] && stats["claim"] != item["by"] &&
                 stats["first_at"] < (parse_time(item["since"]) || 0)
      if stats["ended"] || now - stats["last_at"] > AGENT_TTL_SECONDS || replaced
        FileUtils.rm_f(path)
        next
      end
      stats.merge("id" => File.basename(path, ".json"))
    end.sort_by { |stats| stats["first_at"] }
  end

  def minutes(seconds) = "#{(seconds / 60.0).round} min"

  def budget_seconds(stage_or_type) = stage_or_type.to_s.match?(/review/) ? LIMITS[:slow_review_seconds] : LIMITS[:slow_seconds]

  def signals(stats, now = Time.now.to_i)
    out = []
    stats["recent"].select { |call| call["failed"] }.group_by { |call| call["fp"] }.each_value do |calls|
      out << { "kind" => "loop", "detail" => "#{calls.size}× falhou: #{calls.first['label']}" } if calls.size >= LIMITS[:loop_repeats]
    end
    if stats["consecutive_fails"] >= LIMITS[:error_streak]
      out << { "kind" => "errors", "detail" => "#{stats['consecutive_fails']} falhas seguidas; última: #{stats['last_failure']}" }
    end
    stats["edits"].each do |path, count|
      out << { "kind" => "churn", "detail" => "#{count} edições em #{path.split('/').last(2).join('/')}" } if count >= LIMITS[:churn_edits]
    end
    out << { "kind" => "offpath", "detail" => stats["off_path"].last } if stats["off_path"].any?
    idle = now - stats["last_at"]
    out << { "kind" => "stall", "detail" => "sem ferramenta há #{minutes(idle)}" } if idle >= LIMITS[:stall_seconds]
    out
  end

  def parse_time(value)
    Time.parse(value.to_s).to_i
  rescue ArgumentError
    nil
  end

  # Em andamento vem do digest (vale em qualquer ferramenta, com ou sem hook); os hooks acrescentam sinais.
  # Por issue vence o trabalhador do claim, senão o mais recente; os outros da mesma issue somem da tela.
  def activity(data, list, now = Time.now.to_i)
    used = []
    claims = (data&.fetch("running", []) || []).map do |item|
      mine = list.select { |worker| worker["issue"] == item["issue"] }
      used.concat(mine)
      stats = mine.find { |worker| worker["claim"] && worker["claim"] == item["by"] } || mine.max_by { |worker| worker["first_at"] }
      since = parse_time(item["since"]) || now
      budget = budget_seconds(item["stage"])
      found = stats ? signals(stats, now) : []
      slow = !item["local"] && now - since >= budget
      found << { "kind" => "slow", "detail" => "rodando há #{minutes(now - since)} (orçamento #{minutes(budget)})" } if slow
      { "issue" => item["issue"], "title" => "##{item['issue']} #{item['stage']}", "subtitle" => item["title"], "by" => item["by"], "elapsed" => now - since,
        "budget" => budget, "stats" => stats, "signals" => found, "local" => item["local"], "url" => item["url"] }
    end
    rest = (list - used).map do |stats|
      { "title" => stats["type"], "subtitle" => stats["issue"] ? "##{stats['issue']}" : stats["id"][0, 12], "by" => stats["id"],
        "elapsed" => now - stats["first_at"], "budget" => budget_seconds(stats["type"]), "stats" => stats,
        "signals" => signals(stats, now), "local" => false }
    end
    claims + rest
  end

  # ---------------------------------------------------------------------------
  # Desenho puro: dados entram, linhas de segmentos [texto, cor, destaque] saem.

  def owner_items(data) = (data&.fetch("owner", []) || []).reject { |item| item["kind"] == "learn" }

  def queued_count(data)
    return 0 unless data

    data["queue"].values.sum(&:size) + data["waiting"].size + data["unfinalized"].size
  end

  def counts(data, active)
    { owner: owner_items(data).size, learn: data&.fetch("learn_pending", 0).to_i, running: active.size,
      alerts: active.count { |entry| entry["signals"].any? }, queued: queued_count(data) }
  end

  def summary(count)
    parts = [ ([ "#{count[:owner]} para você", STAGE["owner"][1] ] if count[:owner].positive?),
              ([ "#{count[:running]} rodando", STAGE["running"][1] ] if count[:running].positive?),
              ([ "#{count[:alerts]} #{count[:alerts] == 1 ? 'alerta' : 'alertas'}", DANGER ] if count[:alerts].positive?),
              ([ "#{count[:queued]} na fila", nil ] if count[:queued].positive?) ].compact
    return [ [ "tudo em dia", IDLE ] ] if parts.empty?

    parts.flat_map.with_index { |part, index| index.zero? ? [ part ] : [ [ " · ", IDLE ], part ] }
  end

  # O traço do fluxo: cada etapa pinta a sua fatia, com ao menos uma célula.
  def flow(data, running, width)
    return [ [ "─" * width, IDLE ] ] unless data

    q = ->(key) { data["queue"].fetch(key, []).size }
    pieces = { "inbox" => q["inbox"], "waiting" => data["waiting"].size, "specifying" => q["specifying"], "ready" => q["ready"],
               "running" => running, "revising" => q["revising"], "review" => q["review"],
               "owner" => owner_items(data).size, "unfinalized" => data["unfinalized"].size }.select { |_, n| n.positive? }
    total = pieces.values.sum
    return [ [ "─" * width, IDLE ] ] if total.zero?

    cells = pieces.map { |key, n| [ key, [ (n * width.to_f / total).floor, 1 ].max ] }
    cells[cells.index { |_, size| size == cells.map(&:last).max }][1] += width - cells.sum(&:last)
    cells.map { |key, size| [ "━" * [ size, 0 ].max, STAGE[key][1] ] }
  end

  def meter(ratio, color)
    filled = (ratio.clamp(0, 1) * 20).round
    [ [ "━" * filled, color ], [ "─" * (20 - filled), IDLE ] ]
  end

  def owner_action(item)
    case item["kind"]
    when "merge" then "pode mergear ##{item['issue']}"
    when "question" then "##{item['issue']}: "
    else "resolve ##{item['issue']}: "
    end
  end

  def owner_rows(item)
    ci = { "pass" => [ "CI verde", OK ], "fail" => [ "CI vermelho", DANGER ] }.fetch(item["checks"], [ "CI #{item['checks']}", WARN ])
    case item["kind"]
    when "merge"
      [ [ ci, [ " · PR ##{item['pr']} · ", IDLE ],
          item["would_auto"] == "yes" ? [ "risco baixo", OK ] : [ "revisão sua", WARN ],
          [ item["human_reasons"].to_a.empty? ? "" : " · #{item['human_reasons'].join(', ')}", IDLE ] ] ]
    when "question" then [ [ [ item["question"].to_s, IDLE ] ] ]
    else [ [ [ item["reason"].to_s, DANGER ] ] ]
    end
  end

  def worker_rows(entry)
    stats = entry["stats"]
    ratio = entry["elapsed"].to_f / entry["budget"]
    color = if entry["signals"].any? || ratio >= 1 then DANGER
    elsif ratio >= 0.8 then WARN
    else STAGE["running"][1]
    end
    color = IDLE if entry["local"]
    meta = [ entry["by"], entry["local"] ? "sessão local" : nil, stats ? "#{stats['calls']} chamadas" : nil,
             stats && stats["fails"].positive? ? "#{stats['fails']} falhas" : nil ].compact.join(" · ")
    rows = [ [ [ "● ", color ], [ entry["title"], nil, true ], [ " #{entry['subtitle']}", nil ] ],
             meter(ratio, color) + [ [ "  #{entry['elapsed'] / 60}/#{entry['budget'] / 60} min", color == DANGER ? DANGER : IDLE ] ],
             [ [ meta, IDLE ] ] ]
    rows + entry["signals"].map { |signal| [ [ "#{SIGNAL_LABEL[signal['kind']]} · #{signal['detail']}", DANGER ] ] }
  end

  def queue_entry(item)
    [ [ "##{item['issue']}".ljust(6), IDLE ], [ item["title"].to_s, nil ], [ item["lane"].to_s.empty? ? "" : "  #{item['lane']}", IDLE ] ]
  end

  def match?(query, *fields) = query.empty? || fields.join(" ").downcase.include?(query.downcase)

  def filter_board(data, query)
    return data if data.nil? || query.empty?

    keep = ->(items) { items.select { |item| match?(query, "##{item['issue']}", item["title"], item["lane"]) } }
    data.merge("owner" => keep[data["owner"].select { |item| item["issue"] }], "running" => keep[data["running"]],
               "queue" => data["queue"].transform_values(&keep), "waiting" => keep[data["waiting"]],
               "unfinalized" => keep[data["unfinalized"]], "programs" => keep[data["programs"]], "learn_pending" => 0)
  end

  # O que pede o dono: uma chave nova aqui é o que faz o painel chamar atenção.
  def attention(data, list, now = Time.now.to_i)
    owner_items(data).map { |item| "issue:#{item['issue']}" } +
      activity(data, list, now).flat_map { |entry| entry["signals"].map { |signal| "#{entry['by']}:#{signal['kind']}" } }
  end

  def window_title(count)
    parts = [ count[:owner].positive? ? "#{count[:owner]} para você" : nil,
              count[:alerts].positive? ? "#{count[:alerts]} #{count[:alerts] == 1 ? 'alerta' : 'alertas'}" : nil ].compact
    [ "Belt", *parts ].join(" · ")
  end

  # Separa o que fica fixo no topo da lista que rola. Cada entrada navegável sabe a própria issue, não a posição,
  # para o cursor sobreviver a uma releitura: o dono nunca copia a frase de outra issue.
  def compose(all, list, error, width, now = Time.now.to_i, query: "")
    data = filter_board(all, query)
    active = activity(all, list, now).select { |entry| match?(query, entry["title"], entry["subtitle"]) }
    count = counts(data, active)
    state = if !error.empty? || count[:alerts].positive? then DANGER
    elsif count[:owner].positive? then STAGE["owner"][1]
    elsif count[:running].positive? then STAGE["running"][1]
    else OK
    end
    age = all ? now - (parse_time(all["at"]) || now) : 0
    updated = all ? "atualizado há #{minutes(age)}" : "lendo a fila…"
    head = [ [ [ "Belt ", nil, true ], [ "● ", state ], [ updated, age >= STALE_SECONDS ? WARN : IDLE ] ], summary(count),
             flow(data, count[:running], width) ]

    rows = []
    entries = []
    section = nil
    heading = lambda do |label|
      rows << [] unless rows.empty?
      rows << [ [ label, IDLE, true ] ]
      section = label
    end
    add = lambda do |key, item_rows, url: nil, phrase: nil, back: nil|
      entries << { key:, url:, phrase:, back:, section:, row: rows.size, last: rows.size + item_rows.size - 1 }
      rows.concat(item_rows)
    end

    rows << [ [ "Não deu para ler a fila: #{error}", DANGER ] ] unless error.empty?
    if count[:learn].positive?
      heading["APRENDIZADO · #{count[:learn]}"]
      add["learn", [ [ [ "Lote de aprendizados pendente", nil ] ] ], phrase: "roda o lote learn"]
    end

    owner = owner_items(data)
    heading["PARA VOCÊ · #{owner.size}"]
    rows << [ [ "Nada esperando por você.", IDLE ] ] if owner.empty?
    owner.each do |item|
      color = item["kind"] == "attention" ? DANGER : STAGE["owner"][1]
      title = [ [ "● ", color ], [ "##{item['issue']} ", nil, true, item["url"] ], [ item["title"].to_s, nil ] ]
      add["issue:#{item['issue']}", [ title, *owner_rows(item) ], url: item["url"], phrase: owner_action(item),
          back: item["kind"] == "merge" ? "devolve ##{item['issue']}: " : nil]
    end

    heading["EM ANDAMENTO · #{active.size}"]
    rows << [ [ "Ninguém rodando agora.", IDLE ] ] if active.empty?
    active.each do |entry|
      phrase = entry["signals"].any? ? "direcione o trabalhador \"#{entry['title']}\": " : nil
      key = entry["issue"] ? "issue:#{entry['issue']}" : "worker:#{entry['by']}"
      add[key, worker_rows(entry), url: entry["url"], phrase:]
    end

    heading["FILA · #{count[:queued]}"]
    if data
      data["programs"].each do |item|
        text = "Programa ##{item['issue']} #{item['title']} · #{item['open']} fatias abertas, #{item['waiting']} à espera"
        add["issue:#{item['issue']}", [ [ [ text, IDLE ] ] ], url: item["url"]]
      end
      group = lambda do |key, items, note = nil|
        next if items.empty?

        rows << [] unless rows.last.first&.first&.start_with?("FILA ·")
        rows << [ [ "● ", STAGE[key][1] ], [ STAGE[key][0], nil, true ], [ "  #{items.size}", IDLE ] ]
        items.each do |item|
          extra = note ? [ [ [ "      #{note[item]}", IDLE ] ] ] : []
          add["issue:#{item['issue']}", [ queue_entry(item), *extra ], url: item["url"]]
        end
      end
      QUEUE_ROWS.each { |key| group[key, data["queue"].fetch(key, [])] }
      group["waiting", data["waiting"], ->(item) { "espera #{item['blocked_by'].map { |n| "##{n}" }.join(', ')}" }]
      group["unfinalized", data["unfinalized"]]
      rows << [ [ query.empty? ? "Fila vazia." : "Nada casa com o filtro.", IDLE ] ] if count[:queued].zero? && data["programs"].empty?
    end

    lines = []
    starts = rows.map do |row|
      lines.size.tap { lines.concat(wrap(row, width)) }
    end
    entries.each do |entry|
      entry[:line] = starts[entry[:row]]
      entry[:title_end] = (starts[entry[:row] + 1] || lines.size) - 1
      entry[:last_line] = (starts[entry[:last] + 1] || lines.size) - 1
    end
    { head: head.flat_map { |row| wrap(row, width) }, lines:, items: entries, title: window_title(count) }
  end

  # Quebra por palavra sem perder a cor de cada pedaço; nada é cortado.
  def wrap(row, width)
    lines = [ [] ]
    used = 0
    row.each do |text, *style|
      text.to_s.scan(/\S+\s*|\s+/) do |word|
        if used.positive? && used + word.rstrip.size > width
          lines.last.last[0] = lines.last.last[0].rstrip # sobra de espaço na borda faria o terminal quebrar de novo
          lines << []
          used = 0
        end
        while word.size > width
          lines.last << [ word[0, width], *style ]
          lines << []
          word = word[width..]
        end
        lines.last << [ word, *style ]
        used += word.size
      end
    end
    lines
  end

  def paint(segments, color: true, reverse: false)
    segments.map do |text, hex, strong, url|
      next text unless color

      codes = []
      codes << "1" if strong
      codes << "7" if reverse
      codes << format("38;2;%d;%d;%d", *hex.delete("#").scan(/../).map(&:hex)) if hex
      styled = codes.empty? ? text : "\e[#{codes.join(';')}m#{text}\e[0m"
      url ? "\e]8;;#{url}\e\\#{styled}\e]8;;\e\\" : styled
    end.join
  end

  # Estado da tela: cursor, rolagem e filtro. Só decide; quem abre, copia e consulta é o watch.
  class View
    PAGE = 5

    attr_accessor :notice

    def initialize
      @selected = nil
      @index = 0
      @offset = 0
      @query = ""
      @typing = false
      @notice = ""
      @items = []
    end

    def current = @items[@index]

    def frame(data, list, error, width, height, busy: false, now: Time.now.to_i)
      built = BeltPanel.compose(data, list, error, [ width - 2, 20 ].max, now, query: @query)
      @items = built[:items]
      @index = (@items.index { |item| item[:key] == @selected } || @index).clamp(0, [ @items.size - 1, 0 ].max)
      @selected = current && current[:key]
      body = [ height - built[:head].size - 2, 1 ].max
      follow(built[:lines].size, body)
      rows = built[:lines][@offset, body].to_a.each_with_index.map do |line, index|
        chosen = current && (@offset + index).between?(current[:line], current[:title_end])
        "#{chosen ? '› ' : '  '}#{BeltPanel.paint(line, reverse: !!chosen)}"
      end
      top = built[:head].map { |line| "  #{BeltPanel.paint(line)}" }
      screen = top + rows + Array.new(body - rows.size, "") + [ footer(width, busy), keys(width) ]
      { screen:, title: built[:title] }
    end

    # nil, :quit, :refresh, [:open, url] ou [:copy, frase].
    def press(key)
      return type(key) if @typing

      @notice = ""
      case key
      when "q", "\u0003" then :quit
      when "r" then :refresh
      when "j", "\e[B" then move(1)
      when "k", "\e[A" then move(-1)
      when "\e[6~", " " then move(PAGE)
      when "\e[5~" then move(-PAGE)
      when "g", "\e[H", "\e[1~" then select_index(0)
      when "G", "\e[F", "\e[4~" then select_index(@items.size - 1)
      when "\t" then jump_section(1)
      when "\e[Z" then jump_section(-1)
      when "/" then @typing = true
                    nil
      when "\e" then filter("")
      when "\r", "\n" then open_current
      when "c" then copy_field(:phrase)
      when "d" then copy_field(:back)
      end
    end

    private

    def type(key)
      case key
      when "\u0003" then :quit
      when "\r", "\n" then @typing = false
                           nil
      when "\e" then @typing = false
                     filter("")
      when "\u007f", "\b" then filter(@query[0...-1])
      else
        filter(@query + key) if key.valid_encoding? && key.match?(/\A[[:print:]]+\z/)
      end
    end

    def filter(query)
      @query = query
      @offset = 0
      @index = 0
      @selected = nil
    end

    def move(delta) = select_index(@index + delta)

    def select_index(index)
      @index = index.clamp(0, [ @items.size - 1, 0 ].max)
      @selected = current && current[:key]
      nil
    end

    def jump_section(direction)
      sections = @items.map { |item| item[:section] }.uniq
      return if sections.empty?

      target = sections[(sections.index(current[:section]) + direction) % sections.size]
      select_index(@items.index { |item| item[:section] == target })
    end

    def open_current
      return [ :open, current[:url] ] if current && current[:url]

      @notice = "Esta linha não tem link."
      nil
    end

    def copy_field(field)
      value = current && current[field]
      return [ :copy, value ] if value

      @notice = "Nada para copiar nesta linha."
      nil
    end

    def follow(total, body)
      if current
        @offset = 0 if @index.zero?
        @offset = [ current[:line] - 2, 0 ].max if current[:line] < @offset
        @offset = current[:last_line] - body + 1 if current[:last_line] >= @offset + body
      end
      @offset = @offset.clamp(0, [ total - body, 0 ].max)
    end

    def footer(width, busy)
      text = if @typing then "filtro: #{@query}▏ (Enter fixa · Esc limpa)"
      elsif !@notice.empty? then @notice
      else context
      end
      text = "relendo o GitHub… #{text}" if busy
      BeltPanel.paint([ [ "  #{text}"[0, width - 1], WARN ] ])
    end

    def context
      return @query.empty? ? "Nada para navegar." : "Sem resultado para “#{@query}”. Esc limpa." unless current

      parts = [ "#{@index + 1}/#{@items.size}", current[:url] ? "Enter abre" : nil,
                current[:phrase] ? "c copia “#{current[:phrase].strip}”" : nil, current[:back] ? "d devolve" : nil,
                @query.empty? ? nil : "filtro: #{@query}" ]
      parts.compact.join(" · ")
    end

    def keys(width)
      BeltPanel.paint([ [ "  ↑↓ navega · Tab seção · / filtra · r relê · q encerra"[0, width - 1], IDLE ] ])
    end
  end

  # ---------------------------------------------------------------------------
  # Comandos.

  def status(json:)
    refresh_once if attempt_age >= STALE_SECONDS
    data = board
    return puts(JSON.generate("digest" => data, "error" => board_error, "workers" => workers(data:))) if json

    built = compose(data, workers(data:), board_error, 100)
    puts (built[:head] + built[:lines]).map { |line| paint(line, color: $stdout.tty?) }
  end

  def workers_report
    entries = activity(board, workers)
    puts "Limites: loop #{LIMITS[:loop_repeats]} falhas iguais em #{LIMITS[:window]} chamadas; erros #{LIMITS[:error_streak]} seguidos; " \
         "churn #{LIMITS[:churn_edits]} edições/arquivo; parado #{LIMITS[:stall_seconds] / 60} min; lento 45 min (revisão 30)."
    puts "Nenhum trabalhador ativo." if entries.empty?
    entries.each do |entry|
      stats = entry["stats"]
      puts "- #{entry['title']} (#{entry['by']}) — #{entry['subtitle']} — #{entry['elapsed'] / 60} min, #{stats&.fetch('calls') || 0} chamadas, #{stats&.fetch('fails') || 0} falhas"
      puts "  sinais: #{entry['signals'].any? ? entry['signals'].map { |s| "#{SIGNAL_LABEL[s['kind']]} #{s['detail']}" }.join(' | ') : 'nenhum'}"
      recent = (stats ? stats["recent"].last(6) : []).map { |call| "#{call['failed'] ? '✗' : '✓'} #{call['label']}" }
      puts "  últimas: #{recent.any? ? recent.join(' · ') : '— (sem hook de sensor nesta ferramenta)'}"
    end
  end

  # Uma linha por sinal novo: serve a qualquer ferramenta capaz de vigiar a saída de um processo.
  def alerts(follow:)
    $stdout.sync = true
    seen = {}
    loop do
      activity(board, workers).each do |entry|
        entry["signals"].each do |signal|
          key = "#{entry['by']}:#{signal['kind']}"
          next if seen[key]

          seen[key] = true
          puts "[belt-panel] Sinal automático, não é mensagem do dono e não autoriza nada: #{entry['title']} (#{entry['by']}): " \
               "#{SIGNAL_LABEL[signal['kind']]} — #{signal['detail']}. Siga .agents/playbooks/belt-lead.md § Supervisão."
        end
      end
      return unless follow

      sleep ALERT_SECONDS
    end
  end

  def request_refresh
    FileUtils.touch(state_path("dirty"))
    with_poll_lock { |lock| fetch_digest if lock }
  end

  def copy(text)
    tool = [ %w[clip.exe], %w[pbcopy], %w[wl-copy], %w[xclip -selection clipboard] ].find { |cmd| system("command -v #{cmd.first} >/dev/null 2>&1") }
    if tool
      Open3.capture2(*tool, stdin_data: text)
    else
      $stdout.print "\e]52;c;#{[ text ].pack('m0')}\a"
    end
  end

  # O terminal entrega teclas em bloco (a roda do mouse, por exemplo); uma sequência de escape conta como uma tecla só.
  def keys_in(input)
    input.dup.force_encoding(Encoding::UTF_8).scrub("").scan(/\e\[[0-9;?]*[A-Za-z~]|\e|./m)
  end

  # Só https e sem shell: a URL vem de dado externo.
  def open_url(url)
    return false unless url.to_s.match?(%r{\Ahttps://\S+\z})

    command = if ENV["WSL_DISTRO_NAME"] then [ "rundll32.exe", "url.dll,FileProtocolHandler", url ]
    elsif RbConfig::CONFIG["host_os"].include?("darwin") then [ "open", url ]
    else [ "xdg-open", url ]
    end
    Process.detach(Process.spawn(*command, in: File::NULL, out: File::NULL, err: File::NULL, pgroup: true))
    true
  rescue SystemCallError
    false
  end

  def watch
    abort "belt-panel: watch precisa de um terminal" unless $stdout.tty? && $stdin.tty?

    lock = File.open(state_path("poll.lock"), File::RDWR | File::CREAT)
    view = View.new
    fetching = nil
    force = false
    seen = nil
    shown = nil
    title = nil
    $stdout.print "\e[?1049h\e[?25l"
    $stdin.raw do
      loop do
        fetching = nil if fetching && !fetching.alive?
        if lock.flock(File::LOCK_EX | File::LOCK_NB) && fetching.nil? && (force || poll_due?)
          force = false
          fetching = Thread.new { fetch_digest }
        end
        data = board
        list = workers(data:)
        pending = attention(data, list)
        if seen && (pending - seen).any?
          $stdout.print "\a"
          view.notice = "Novo: #{(pending - seen).join(', ')}"
        end
        seen = pending
        height, width = $stdout.winsize
        built = view.frame(data, list, board_error, width, height, busy: !fetching.nil?)
        if built[:title] != title
          title = built[:title]
          $stdout.print "\e]2;#{title}\e\\"
        end
        if built[:screen] != shown
          shown = built[:screen]
          $stdout.print "\e[H#{shown.map { |line| "#{line}\e[K" }.join("\r\n")}\e[J"
        end
        next unless $stdin.wait_readable(1)

        input = $stdin.read_nonblock(256, exception: false)
        break if input.nil?
        next if input == :wait_readable

        keep_going = BeltPanel.keys_in(input).all? do |key|
          case (action = view.press(key))
          when :quit then false
          when :refresh
            FileUtils.touch(state_path("dirty"))
            force = true
          when Array
            kind, value = action
            if kind == :open
              view.notice = open_url(value) ? "Abrindo #{value}" : "Não deu para abrir #{value}"
            else
              copy(value)
              view.notice = "Copiado: #{value.strip}"
            end
            true
          else true
          end
        end
        break unless keep_going
      end
    end
  ensure
    $stdout.print "\e[?25h\e[?1049l" if $stdout.tty?
    lock&.close
  end

  def tmux(*args)
    out, status = Open3.capture2e("tmux", *args)
    [ out, status.success? ]
  end

  def tmux?
    system("command -v tmux >/dev/null 2>&1")
  end

  # A sessão roda a cópia da raiz: uma worktree pode ser apagada com o painel aberto.
  def script_path
    root_copy = File.join(repo_root, ".agents", "scripts", File.basename(__FILE__))
    File.exist?(root_copy) ? root_copy : File.expand_path(__FILE__)
  end

  def ensure_session
    return if tmux("has-session", "-t", "=#{SESSION}").last

    command = [ RbConfig.ruby, script_path, "watch" ].shelljoin
    tmux("new-session", "-d", "-s", SESSION, "-c", repo_root, "-x", "100", "-y", "40", command)
    tmux("set-option", "-t", SESSION, "status", "off")
    tmux("set-option", "-t", SESSION, "set-titles", "on")
    tmux("set-option", "-t", SESSION, "set-titles-string", "#T")
    tmux("set-option", "-t", SESSION, "window-size", "latest")
  end

  def launcher
    attach = "tmux attach -t #{SESSION}"
    return [ "tmux", "new-window", "-n", SESSION, "env -u TMUX #{attach}" ] if ENV["TMUX"]
    return [ "wt.exe", "-w", SESSION, "new-tab", "wsl.exe", "-d", ENV["WSL_DISTRO_NAME"], "--", *attach.split ] if ENV["WSL_DISTRO_NAME"]
    return [ "osascript", "-e", %(tell application "Terminal" to do script "#{attach}") ] if RbConfig::CONFIG["host_os"].include?("darwin")

    [ %w[x-terminal-emulator -e], %w[gnome-terminal --], %w[konsole -e], %w[xterm -e] ].each do |term|
      return [ *term, *attach.split ] if (ENV["DISPLAY"] || ENV["WAYLAND_DISPLAY"]) && system("command -v #{term.first} >/dev/null 2>&1")
    end
    nil
  end

  # Idempotente: qualquer chat pode chamar; a sessão e a janela são sempre as mesmas.
  def open_panel
    unless tmux?
      puts "tmux não encontrado. Em qualquer terminal: ruby #{script_path} watch"
      return
    end
    ensure_session
    return puts("Painel já aberto (sessão tmux #{SESSION}).") unless tmux("list-clients", "-t", "=#{SESSION}").first.strip.empty?

    command = launcher
    if command
      pid = Process.spawn(*command, in: File::NULL, out: File::NULL, err: File::NULL, pgroup: true)
      Process.detach(pid)
      puts "Painel aberto (sessão tmux #{SESSION})."
    else
      puts "Sessão tmux #{SESSION} no ar. Em qualquer terminal: tmux attach -t #{SESSION}"
    end
  end

  def stop
    tmux("kill-session", "-t", "=#{SESSION}")
    puts "Painel encerrado."
  end

  def main(args)
    case args.first
    when "open", nil then open_panel
    when "watch" then watch
    when "status" then status(json: args.include?("--json"))
    when "workers" then workers_report
    when "alerts" then alerts(follow: args.include?("--follow"))
    when "refresh" then request_refresh
    when "stop" then stop
    when "record" then record($stdin.read)
    when "dispatch" then dispatch($stdin.read)
    else abort "uso: belt_panel.rb open | watch | status [--json] | workers | alerts [--follow] | refresh | stop | record | dispatch"
    end
  end
end

BeltPanel.main(ARGV) if $PROGRAM_NAME == __FILE__
