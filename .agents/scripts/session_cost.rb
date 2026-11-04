#!/usr/bin/env ruby
# Custo estimado e uso de contexto das sessões do Claude Code deste projeto, lido dos transcritos locais.
# Uso: ruby .agents/scripts/session_cost.rb [--dir DIR] [--json]
# Preço de lista da API, só para comparar sessões entre si (assinatura não cobra por token).
# Retomar uma sessão copia o histórico em outro arquivo: cada requisição conta uma vez, no arquivo mais antigo.

require "json"
require "time"

module SessionCost
  # US$ por milhão de tokens: entrada, escrita 5 min, escrita 1 h, leitura de cache, saída.
  # Fonte: platform.claude.com/docs/en/about-claude/pricing em 22/10/2026. Modelo fora da tabela vira `unpriced`.
  PRICES = {
    "claude-opus-5-5" => [ 4.0, 5.0, 8.0, 0.20, 20.0 ],
    "claude-sonnet-5-5" => [ 2.0, 2.5, 4.0, 0.10, 10.0 ],
    "claude-haiku-5-5" => [ 0.10, 0.125, 0.20, 0.01, 0.50 ]
  }.freeze

  # Tetos de .claude/settings.json (sessões) e do frontmatter de .claude/agents/ (trabalhadores belt-*).
  CEILING = 512_000
  WORKER_CEILING = 256_000
  BUCKETS = { "<100k" => 100_000, "100-200k" => 200_000, "200-400k" => 400_000, ">400k" => Float::INFINITY }.freeze
  REBUILD_MIN_TOKENS = 60_000
  IDLE_SECONDS = 3600

  Request = Struct.new(:model, :usage, :time, keyword_init: true)

  module_function

  def default_dir
    File.join(Dir.home, ".claude", "projects", Dir.pwd.tr("/", "-"))
  end

  def analyze(dir)
    files = Dir.glob(File.join(dir, "**", "*.jsonl")).filter_map { |path| load_file(path) }
    files.sort_by! { |file| file[:first].to_s }

    titles = files.reject { |file| file[:sub] }.to_h { |file| [ session_id(file[:path]), file[:title] ] }
    claimed = {}
    state = new_state
    files.each { |file| account(file, titles, claimed, state) }
    finish(state, claimed.size)
  end

  def load_file(path)
    requests = {}
    title = nil
    path_parts = path.split("/")
    File.foreach(path) do |line|
      row = JSON.parse(line) rescue next
      title ||= row["customTitle"] || row["agentName"] if %w[ custom-title agent-name ].include?(row["type"])
      next unless row["type"] == "assistant"
      message = row["message"] || {}
      id = row["requestId"] || message["id"]
      requests[id] = Request.new(model: message["model"], usage: message["usage"] || {}, time: row["timestamp"]) if id
    end
    return if requests.empty?

    sub = path_parts.include?("subagents")
    { path: path, sub: sub, title: title, requests: requests.sort_by { |_id, r| r.time.to_s },
      role: sub ? role_of(path) : nil, issue: sub ? issue_of_task(path) : nil, first: requests.values.map(&:time).compact.min }
  end

  # Sessão local: "Belt local 329"; trabalhador despachado: descrição "#329 developing".
  def issue_of_title(title)
    title.to_s[/\bbelt\b\D*(\d{2,})/i, 1]
  end

  def issue_of_task(path)
    JSON.parse(File.read(path.sub(/\.jsonl\z/, ".meta.json")))["description"].to_s[/#(\d+)/, 1]
  rescue Errno::ENOENT, JSON::ParserError
    nil
  end

  def role_of(path)
    meta = JSON.parse(File.read(path.sub(/\.jsonl\z/, ".meta.json")))
    [ meta["agentType"] || "?", meta["model"], meta["effort"] ].compact.join("/")
  rescue Errno::ENOENT, JSON::ParserError
    "?"
  end

  def new_state
    { cost: { main: 0.0, sub: 0.0 }, issues: Hash.new { |h, k| h[k] = { cost: 0.0, sub_cost: 0.0, requests: 0 } }, sessions: Hash.new { |h, k| h[k] = { cost: 0.0, requests: 0, sub_cost: 0.0 } },
      roles: Hash.new { |h, k| h[k] = { runs: 0, cost: 0.0, requests: 0, peak_context: 0, over_ceiling: 0 } }, buckets: Hash.new { |h, k| h[k] = { requests: 0, read_cost: 0.0 } },
      over_ceiling: 0, main_requests: 0, rebuilds: { count: 0, idle_count: 0, extra: 0.0 }, unpriced: Hash.new(0), duplicates: 0 }
  end

  # Principal: .../<sessão>.jsonl. Subagente: .../<sessão>/subagents/agent-x.jsonl.
  def session_id(path)
    parts = path.split("/")
    parts.include?("subagents") ? parts[-3] : File.basename(path, ".jsonl")
  end

  def account(file, titles, claimed, state)
    id = session_id(file[:path])
    key = titles[id] || file[:title] || id[0, 8]
    issue = file[:issue] || issue_of_title(key)
    state[:roles][file[:role]][:runs] += 1 if file[:sub]
    previous = nil
    file[:requests].each do |id, request|
      before = previous
      previous = request
      if claimed[id]
        state[:duplicates] += 1
        next
      end
      claimed[id] = true
      prices = PRICES[request.model]
      if prices.nil?
        state[:unpriced][request.model] += 1 unless request.model.nil? || request.model == "<synthetic>"
        next
      end
      add_request(file, key, issue, request, prices, before, state)
    end
  end

  def add_request(file, key, issue, request, prices, before, state)
    usage = request.usage
    input, write5, write1, read, out = prices
    created = usage["cache_creation"] || {}
    w5 = created["ephemeral_5m_input_tokens"] || (created.empty? ? usage["cache_creation_input_tokens"].to_i : 0)
    w1 = created["ephemeral_1h_input_tokens"].to_i
    cache_read = usage["cache_read_input_tokens"].to_i
    cost = (usage["input_tokens"].to_i * input + w5 * write5 + w1 * write1 + cache_read * read + usage["output_tokens"].to_i * out) / 1e6
    kind = file[:sub] ? :sub : :main
    state[:cost][kind] += cost
    if issue
      state[:issues][issue][file[:sub] ? :sub_cost : :cost] += cost
      state[:issues][issue][:requests] += 1
    end
    if file[:sub]
      state[:sessions][key][:sub_cost] += cost
      role = state[:roles][file[:role]]
      role[:cost] += cost
      role[:requests] += 1
      context = usage["input_tokens"].to_i + cache_read + usage["cache_creation_input_tokens"].to_i
      role[:peak_context] = [ role[:peak_context], context ].max
      role[:over_ceiling] += 1 if context > WORKER_CEILING
    else
      state[:sessions][key][:cost] += cost
      state[:sessions][key][:requests] += 1
      context_stats(usage, cache_read, read, state)
      rebuild_stats(usage, w5 + w1, cache_read, write5, write1, w1, read, before, request, state)
    end
  end

  def context_stats(usage, cache_read, read_price, state)
    context = usage["input_tokens"].to_i + cache_read + usage["cache_creation_input_tokens"].to_i
    bucket = BUCKETS.find { |_name, limit| context < limit }.first
    state[:buckets][bucket][:requests] += 1
    state[:buckets][bucket][:read_cost] += cache_read * read_price / 1e6
    state[:main_requests] += 1
    state[:over_ceiling] += 1 if context > CEILING
  end

  # Turno que reescreve a maior parte do contexto: cache expirado ou invalidado.
  def rebuild_stats(usage, written, cache_read, write5, write1, w1, read_price, before, request, state)
    return unless before && written > REBUILD_MIN_TOKENS && written > cache_read * 0.5

    rate = w1.positive? ? write1 : write5
    state[:rebuilds][:count] += 1
    state[:rebuilds][:extra] += written * (rate - read_price) / 1e6
    gap = before.time && request.time ? Time.parse(request.time) - Time.parse(before.time) : 0
    state[:rebuilds][:idle_count] += 1 if gap >= IDLE_SECONDS
  end

  def finish(state, unique_requests)
    state.merge(total: state[:cost].values.sum, unique_requests: unique_requests)
  end

  def render(report)
    lines = []
    lines << format("Custo estimado (preço de lista): total US$ %.0f | sessões principais US$ %.0f | subagentes US$ %.0f", report[:total], report[:cost][:main], report[:cost][:sub])
    lines << format("Requisições únicas: %d (duplicadas de retomada ignoradas: %d)", report[:unique_requests], report[:duplicates])
    report[:unpriced].each { |model, n| lines << "Sem preço na tabela: #{model} (#{n} requisições, fora do total)" }
    lines << ""
    lines << "Sessões principais (US$ principal + subagentes):"
    report[:sessions].sort_by { |_k, v| -(v[:cost] + v[:sub_cost]) }.first(15).each do |key, v|
      lines << format("  %-46s %7.1f + %6.1f  (%d req)", key[0, 46], v[:cost], v[:sub_cost], v[:requests])
    end
    lines << ""
    lines << "Issues da esteira (US$ sessão local ou líder + trabalhadores; mais caras primeiro):"
    report[:issues].sort_by { |_k, v| -(v[:cost] + v[:sub_cost]) }.first(15).each do |number, v|
      lines << format("  #%-5s %7.1f + %6.1f = %7.1f  (%d req)", number, v[:cost], v[:sub_cost], v[:cost] + v[:sub_cost], v[:requests])
    end
    lines << ""
    lines << "Subagentes por papel/modelo/effort:"
    report[:roles].sort_by { |_k, v| -v[:cost] }.each do |role, v|
      lines << format("  %-34s %3d execuções  US$ %6.1f  %5d req  (US$ %.2f por execução)  pico %dk, %d req acima de %dk", role, v[:runs], v[:cost], v[:requests], v[:runs].zero? ? 0 : v[:cost] / v[:runs], v[:peak_context] / 1000, v[:over_ceiling], WORKER_CEILING / 1000)
    end
    lines << ""
    lines << "Contexto por requisição das sessões principais (leitura de cache em US$):"
    BUCKETS.each_key { |b| lines << format("  %-9s %5d req  US$ %6.1f", b, report[:buckets][b][:requests], report[:buckets][b][:read_cost]) }
    if report[:main_requests].positive?
      lines << format("  acima do teto de %dk: %d de %d requisições (%.0f%%)", CEILING / 1000, report[:over_ceiling], report[:main_requests], 100.0 * report[:over_ceiling] / report[:main_requests])
    end
    r = report[:rebuilds]
    lines << ""
    lines << format("Reconstruções de cache em sessões principais: %d (após ociosidade de 1 h ou mais: %d), custo extra ~US$ %.0f", r[:count], r[:idle_count], r[:extra])
    lines.join("\n")
  end

  def run(argv)
    json = argv.delete("--json")
    index = argv.index("--dir")
    dir = index ? argv[index + 1] : default_dir
    abort "Diretório não encontrado: #{dir}" unless dir && File.directory?(dir)

    report = analyze(dir)
    puts json ? JSON.pretty_generate(report) : render(report)
  end
end

SessionCost.run(ARGV) if $PROGRAM_NAME == __FILE__
