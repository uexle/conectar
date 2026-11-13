#!/usr/bin/env ruby
# Fila da esteira em GitHub Issues (nada disto vive no git).
# Uso: ruby .agents/scripts/belt.rb next --agent ID

require "json"
require "open3"
require "securerandom"
require "tempfile"
require "time"

STALE_SECONDS = 4 * 3600
# Reserva da sessão local: uma pausa longa do dono é legítima, uma máquina que sumiu não. Sem
# nenhum sinal do dono (hold, claim, set-status com o mesmo --agent) por este tempo, a reserva cai.
HOLD_STALE_SECONDS = 24 * 3600
# Depois de gravar o claim/hold, espera os outros escritores (outras máquinas) e relê: o corpo da
# issue não tem compare-and-swap, então só a releitura tardia mostra quem de fato ficou por último.
SETTLE_SECONDS = Float(ENV.fetch("BELT_SETTLE_SECONDS", "2"))
# Diferença aceita entre o relógio desta máquina e o do GitHub antes de avisar.
CLOCK_SKEW_SECONDS = 120
# WIP de código (developing + revising com claim fresco): global e por faixa.
MAX_FRESH_BUILDING = 3
MAX_LANE_BUILDING = 1
LEARN_BATCH = 5
LANES = %w[dominio interface plataforma].freeze
META_OPEN = "<!-- belt-meta"
META_CLOSE = "-->"

STATUSES = %w[inbox specifying ready developing review revising human blocked done].freeze
PRIORITIES = %w[p0 p1 p2].freeze
TYPES = %w[feature bug chore docs].freeze
PLAYBOOK = {
  "inbox" => "belt-specify",
  "specifying" => "belt-specify",
  "ready" => "belt-develop",
  "developing" => "belt-develop",
  "review" => "belt-review",
  "revising" => "belt-develop",
  "human" => "belt-human",
  "blocked" => nil,
  "done" => nil
}.freeze
RESUMABLE_STATUSES = %w[inbox specifying ready].freeze
LEARN_PENDING = "learn:pending"
MERGE_OK = "merge:ok"
REVISE = "revise"
REVISE_COMMENT = /\Arevise\b/i
PR_ACTION_RANK = { "finalize" => 0, "merge" => 1, "conflicts" => 2 }.freeze
BUILD_STATUSES = %w[developing revising].freeze
TEMPLATE_PATH = File.expand_path("../issue.template.md", __dir__)
TYPE_LABEL = {
  "feature" => "enhancement",
  "bug" => "bug",
  "chore" => "documentation",
  "docs" => "documentation"
}.freeze
# Labels de tipo de PR (docs/guides/infra.md § Labels).
PR_TYPE_LABELS = %w[enhancement bug documentation dependencies github_actions ruby accessibility].freeze

def usage
  warn <<~TXT
    ruby .agents/scripts/belt.rb next [--agent ID] [--lane LANE]
    ruby .agents/scripts/belt.rb digest [--json]
    ruby .agents/scripts/belt.rb show N
    ruby .agents/scripts/belt.rb board
    ruby .agents/scripts/belt.rb create --title TITLE [--type feature] [--priority p1] [--lane LANE] [--intent TEXT] [--blocked-by N,N] [--resume-status inbox]
    ruby .agents/scripts/belt.rb claim N --agent ID [--stage STATUS]
    ruby .agents/scripts/belt.rb release N --agent ID
    ruby .agents/scripts/belt.rb hold N --agent ID     # sessão local: o next não entrega N a ninguém
    ruby .agents/scripts/belt.rb unhold N --agent ID
    ruby .agents/scripts/belt.rb set-status N STATUS [--agent ID]   # human exige --agent (o revisor)
    ruby .agents/scripts/belt.rb set N [--pr URL] [--branch NAME] [--lane LANE] [--question TEXT] [--would-auto yes|no] [--human-reasons a,b] [--developed-by ID] [--solo true|false] [--blocked-by N,N] [--resume-status inbox]
    ruby .agents/scripts/belt.rb authorize N --agent ID   # só por mensagem explícita do dono no chat
    ruby .agents/scripts/belt.rb log N TEXT
    ruby .agents/scripts/belt.rb edit-body N   # markdown no stdin; preserva belt-meta
    ruby .agents/scripts/belt.rb learn-queue
    ruby .agents/scripts/belt.rb mark-learn N
    ruby .agents/scripts/belt.rb clear-learn N
    ruby .agents/scripts/belt.rb pr-state N
  TXT
  exit 2
end

def gh(*args)
  out, err, status = Open3.capture3("gh", *args)
  abort "gh #{args.join(" ")}: #{err.strip.empty? ? out : err}" unless status.success?
  out
end

def gh_json(*args)
  raw = gh(*args)
  return if raw.strip.empty?

  JSON.parse(raw)
end

def default_meta
  {
    "type" => "feature",
    "priority" => "p1",
    "status" => "inbox",
    "claim" => {},
    "hold" => {},
    "branch" => "",
    "pr" => "",
    "solo" => false,
    "human_merge" => "required",
    "would_auto" => "",
    "human_reasons" => [],
    "lane" => "",
    "developed_by" => "",
    "builders" => [],
    "reviewed_by" => "",
    "question" => "",
    "human_at" => "",
    "blocked_by" => [],
    "resume_status" => "inbox"
  }
end

def split_meta(body)
  text = body.to_s
  start = text.index(META_OPEN)
  return [ default_meta, text ] unless start

  rest = text[(start + META_OPEN.length)..]
  close = rest.index(META_CLOSE)
  return [ default_meta, text ] unless close

  json = rest[0, close].strip
  after = rest[(close + META_CLOSE.length)..].to_s.sub(/\A\n+/, "")
  before = text[0, start]
  markdown = "#{before}#{after}".sub(/\A\n+/, "")
  meta = default_meta.merge(JSON.parse(json))
  [ meta, markdown ]
rescue JSON::ParserError
  [ default_meta, text ]
end

def join_meta(meta, markdown)
  "#{META_OPEN}\n#{JSON.pretty_generate(meta)}\n#{META_CLOSE}\n\n#{markdown.to_s.sub(/\A\n+/, "")}"
end

def label_names(issue)
  Array(issue["labels"]).map { |label| label.is_a?(Hash) ? label["name"] : label.to_s }
end

def status_from_labels(names)
  names.map { |n| n[/^status:(.+)$/, 1] }.compact.first
end

def priority_from_labels(names)
  names.map { |n| n[/^priority:(.+)$/, 1] }.compact.first
end

def type_from_labels(names)
  return "bug" if names.include?("bug")
  return "docs" if names.include?("documentation") && !names.include?("enhancement")
  "feature"
end

def hydrate(issue)
  meta, markdown = split_meta(issue["body"])
  names = label_names(issue)
  meta["status"] = status_from_labels(names) || meta["status"] || "inbox"
  meta["priority"] = priority_from_labels(names) || meta["priority"] || "p1"
  meta["type"] = meta["type"].to_s.empty? ? type_from_labels(names) : meta["type"]
  issue.merge("_meta" => meta, "_markdown" => markdown)
end

# O filtro por label do `gh issue list` passa pelo índice de busca do GitHub, que às vezes responde
# vazio com issues abertas. Uma repetição cobre isso para todo comando (board, digest, set-status...),
# não só para o `next`. Fila de fato vazia paga 1 s a mais.
def list_open
  fetch_open = lambda do
    gh_json(
      "issue", "list",
      "--label", "belt",
      "--state", "open",
      "--limit", "100",
      "--json", "number,title,body,labels,createdAt,updatedAt,url,state"
    ).to_a.map { |issue| hydrate(issue) }
  end
  list = fetch_open.call
  return list unless list.empty?

  sleep 1
  fetch_open.call
end

def fetch(number)
  abort "issue number expected, got #{number.inspect} (ex.: release 203 --agent ID)" unless number.to_s.match?(/\A\d+\z/)

  issue = gh_json(
    "issue", "view", number.to_s,
    "--json", "number,title,body,labels,createdAt,updatedAt,url,state"
  )
  abort "issue not found: #{number}" unless issue
  hydrate(issue)
end

def save_body(number, meta, markdown)
  tempfile = Tempfile.new([ "belt", ".md" ])
  tempfile.write(join_meta(meta, markdown))
  tempfile.close
  gh("issue", "edit", number.to_s, "--body-file", tempfile.path)
ensure
  tempfile&.unlink
end

def sync_status_labels(number, issue, status)
  names = label_names(issue)
  names.each do |name|
    next unless name.start_with?("status:")
    next if name == "status:#{status}"

    gh("issue", "edit", number.to_s, "--remove-label", name)
  end
  gh("issue", "edit", number.to_s, "--add-label", "status:#{status}") unless names.include?("status:#{status}")
end

def claim_hash(issue)
  raw = issue["_meta"]["claim"]
  return {} unless raw.is_a?(Hash)

  raw
end

def hold_hash(issue)
  raw = issue["_meta"]["hold"]
  return {} unless raw.is_a?(Hash)

  raw
end

# Reserva da sessão local (playbook belt-local): sobrevive à troca de etapa e não vence.
# O next a ignora em tudo, inclusive merge e finalize; só o dono a solta (unhold ou done).
def held?(issue)
  hold = hold_hash(issue)
  return false if hold["by"].to_s.empty?

  at = parse_time(hold["at"])
  return true unless at

  Time.now - at < HOLD_STALE_SECONDS
end

def stale_hold?(issue)
  !hold_hash(issue)["by"].to_s.empty? && !held?(issue)
end

# Quem reserva e age na issue renova a reserva; assim só a inatividade a derruba.
def renew_hold(meta, agent)
  hold = meta["hold"]
  return unless hold.is_a?(Hash) && !agent.to_s.empty? && hold["by"].to_s == agent

  hold["at"] = Time.now.iso8601
end

# O relógio de quem escreve entra no claim/hold (`at`) e decide o stale; avisa se destoa do GitHub.
def warn_clock_skew(issue)
  server = parse_time(issue["updatedAt"])
  return unless server

  skew = (Time.now - server).abs
  return if skew < CLOCK_SKEW_SECONDS

  warn "aviso: o relógio desta máquina difere do GitHub em #{skew.round}s; claim e hold usam a hora local"
end

def blocked_by(issue)
  Array(issue["_meta"]["blocked_by"]).map(&:to_i).select(&:positive?).uniq
end

def lane_of(issue)
  issue["_meta"]["lane"].to_s
end

def validate_lane!(lane)
  abort "invalid --lane #{lane} (#{LANES.join(', ')})" unless lane.empty? || LANES.include?(lane)
end

def sync_lane_label(number, issue, lane)
  names = label_names(issue)
  names.each do |name|
    next unless name.start_with?("lane:")
    next if name == "lane:#{lane}"

    gh("issue", "edit", number.to_s, "--remove-label", name)
  end
  return if lane.empty? || names.include?("lane:#{lane}")

  ensure_label("lane:#{lane}", "Faixa da esteira (um construtor por faixa)", "1D76DB")
  gh("issue", "edit", number.to_s, "--add-label", "lane:#{lane}")
end

# Código em curso: developing/revising com claim fresco ou reserva local (uma pausa longa
# do dono não libera a faixa). Sem faixa conta como faixa própria ("").
def building?(issue)
  BUILD_STATUSES.include?(issue["_meta"]["status"].to_s) && (claimed?(issue) || held?(issue))
end

def dependents_of(number, list)
  list.select { |issue| blocked_by(issue).include?(number.to_i) }
end

def age(value)
  at = parse_time(value)
  return "?" unless at

  minutes = ((Time.now - at) / 60).round
  minutes < 120 ? "#{minutes} min" : "#{(minutes / 60.0).round(1)} h"
end

def parse_numbers(text)
  text.to_s.split(/[,\s]+/).map(&:to_i).select(&:positive?).uniq
end

def resume_status_for(issue)
  status = issue["_meta"]["resume_status"].to_s
  RESUMABLE_STATUSES.include?(status) ? status : "inbox"
end

# Uma dependência só conta como resolvida se a issue fechou como concluída
# (merge com Closes #n ou set-status done). Fechada como "not planned", inexistente
# ou ilegível não desbloqueia: o dependente continua `blocked` até alguém decidir.
def blocker_done?(number, open_numbers)
  return false if open_numbers.include?(number)

  out, _err, status = Open3.capture3("gh", "issue", "view", number.to_s, "--json", "state,stateReason")
  return false unless status.success?

  data = JSON.parse(out)
  data["state"] == "CLOSED" && data["stateReason"].to_s.casecmp?("completed")
rescue JSON::ParserError
  false
end

# `blocked` com `blocked_by` volta sozinho a `resume_status` quando todas as dependências
# fecham. `blocked` sem `blocked_by` é decisão humana e nunca é tocado aqui. Quem fecha uma
# issue (`set-status done`) e quem lê a fila (`next`, `board`, `digest`) a chama, para uma
# sessão local, que nunca roda `next`, não deixar dependência cumprida como "espera #n".
# Relê a issue antes de gravar: duas sessões lendo a fila ao mesmo tempo não a desbloqueiam duas vezes.
# Devolve os números liberados (nada é impresso: `digest --json` precisa de stdout limpo).
def release_resolved_blocks(list)
  open_numbers = list.map { |issue| issue["number"].to_i }
  list.filter_map do |issue|
    meta = issue["_meta"]
    next unless meta["status"].to_s == "blocked"

    deps = blocked_by(issue)
    next if deps.empty?
    next unless deps.all? { |number| blocker_done?(number, open_numbers) }

    fresh = fetch(issue["number"])
    next unless fresh["_meta"]["status"].to_s == "blocked" && blocked_by(fresh) == deps

    resume = resume_status_for(fresh)
    fresh["_meta"].merge!("status" => resume, "blocked_by" => [])
    save_body(issue["number"], fresh["_meta"], fresh["_markdown"])
    sync_status_labels(issue["number"], issue, resume)
    gh("issue", "comment", issue["number"].to_s,
       "--body", "belt: desbloqueada — #{deps.map { |n| "##{n}" }.join(", ")} concluída(s). status → #{resume}")
    meta.merge!("status" => resume, "blocked_by" => [])
    issue["number"]
  end
end

def parse_time(value)
  return if value.nil? || value.to_s.empty?
  return value if value.is_a?(Time)

  Time.parse(value.to_s)
rescue ArgumentError
  nil
end

def claimed?(issue)
  claim = claim_hash(issue)
  return false if claim["by"].to_s.empty?

  at = parse_time(claim["at"])
  return true unless at

  Time.now - at < STALE_SECONDS
end

def stale_claim?(issue)
  claim = claim_hash(issue)
  return false if claim["by"].to_s.empty?

  at = parse_time(claim["at"])
  return false unless at

  Time.now - at >= STALE_SECONDS
end

def priority_rank(issue)
  PRIORITIES.index(issue["_meta"]["priority"].to_s) || 9
end

def created_at(issue)
  parse_time(issue["createdAt"]) || Time.at(0)
end

def print_pick(issue, reason)
  meta = issue["_meta"]
  playbook = issue["_playbook"] || issue["_skill"] || PLAYBOOK[meta["status"].to_s]
  stage = issue["_stage"] || meta["status"]
  pr = issue["_pr"] || {}
  puts "issue: #{issue['number']}"
  puts "url: #{issue['url']}"
  puts "title: #{issue['title']}"
  puts "status: #{meta['status']}"
  puts "stage: #{stage}"
  puts "priority: #{meta['priority']}"
  puts "lane: #{meta['lane']}" unless meta["lane"].to_s.empty?
  puts "playbook: #{playbook}"
  puts "playbook_path: .agents/playbooks/#{playbook}.md" if playbook
  puts "reason: #{reason}"
  puts "pr: #{meta['pr']}" unless meta["pr"].to_s.empty?
  puts "pr_action: #{pr['action']}" unless pr["action"].to_s.empty?
  puts "branch: #{meta['branch']}" unless meta["branch"].to_s.empty?
  puts "developed_by: #{meta['developed_by']}" unless meta["developed_by"].to_s.empty?
end

def flag(args, name)
  i = args.index(name)
  return if i.nil?

  args[i + 1]
end

def pr_number_from(issue)
  url = issue["_meta"]["pr"].to_s
  url[%r{/pull/(\d+)}, 1]
end

def list_closed_unfinalized
  issues = gh_json(
    "issue", "list",
    "--label", "belt",
    "--state", "closed",
    "--limit", "100",
    "--json", "number,title,body,labels,createdAt,updatedAt,url,state"
  ) || []
  issues.map { |issue| hydrate(issue) }.select do |issue|
    %w[human review developing revising].include?(issue["_meta"]["status"].to_s)
  end
end

def pr_view(number)
  out, err, status = Open3.capture3(
    "gh", "pr", "view", number.to_s,
    "--json", "number,url,state,mergeable,mergeStateStatus,reviewDecision,baseRefName,labels,statusCheckRollup,isDraft"
  )
  return if out.to_s.strip.empty? || !status.success?

  JSON.parse(out)
rescue JSON::ParserError
  warn "pr view #{number}: #{err}"
  nil
end

def checks_bucket(rollup)
  states = Array(rollup).map { |check| (check["state"] || check["conclusion"]).to_s.upcase }
  return "none" if states.empty?
  return "fail" if states.any? { |state| %w[FAILURE FAILED ERROR CANCELLED TIMED_OUT ACTION_REQUIRED].include?(state) }
  return "pending" if states.any? { |state| %w[PENDING QUEUED IN_PROGRESS EXPECTED].include?(state) }

  "pass"
end

def merge_ok?(issue, pr)
  names = label_names(issue) + pr_label_names(pr)
  names.include?(MERGE_OK) || pr && pr["reviewDecision"].to_s == "APPROVED"
end

def pr_label_names(pr)
  Array(pr && pr["labels"]).map { |label| label.is_a?(Hash) ? label["name"] : label.to_s }
end

def repo_slug(issue)
  issue["url"].to_s[%r{github\.com/([^/]+/[^/]+)/}, 1]
end

def api_json(*args)
  out, _err, status = Open3.capture3("gh", "api", *args)
  return if out.to_s.strip.empty? || !status.success?

  JSON.parse(out)
rescue JSON::ParserError
  nil
end

def after_human?(issue, time)
  since = parse_time(issue["_meta"]["human_at"])
  return true if since.nil? || time.nil?

  time >= since
end

def revise_body?(text)
  line = text.to_s.each_line.map(&:strip).find { |part| !part.empty? }
  line&.match?(REVISE_COMMENT)
end

def changes_requested_after_human?(issue, pr)
  return false unless pr && pr["reviewDecision"].to_s == "CHANGES_REQUESTED"

  since = parse_time(issue["_meta"]["human_at"])
  return true if since.nil?

  repo = repo_slug(issue)
  return true unless repo

  reviews = api_json("repos/#{repo}/pulls/#{pr['number']}/reviews") || []
  reviews.any? do |review|
    review["state"].to_s == "CHANGES_REQUESTED" &&
      after_human?(issue, parse_time(review["submitted_at"]))
  end
end

def revise_comment_after_human?(issue)
  repo = repo_slug(issue)
  return false unless repo

  numbers = [ issue["number"].to_s ]
  pr_n = pr_number_from(issue)
  numbers << pr_n if pr_n && pr_n != issue["number"].to_s

  numbers.any? do |number|
    comments = api_json("repos/#{repo}/issues/#{number}/comments") || []
    comments.any? do |comment|
      revise_body?(comment["body"]) && after_human?(issue, parse_time(comment["created_at"]))
    end
  end
end

def revise_signal?(issue, pr = nil)
  pr ||= pr_view(pr_number_from(issue)) if pr_number_from(issue)
  names = label_names(issue) + pr_label_names(pr)
  return true if names.include?(REVISE)
  return true if changes_requested_after_human?(issue, pr)
  return true if revise_comment_after_human?(issue)

  false
end

def pick_human_revise(list)
  candidates = list.select do |issue|
    issue["_meta"]["status"] == "human" && !claimed?(issue) && revise_signal?(issue)
  end
  picked = candidates.min_by { |issue| [ priority_rank(issue), created_at(issue) ] }
  return unless picked

  picked.merge("_playbook" => "belt-develop", "_stage" => "revising")
end

def clear_revise_label(issue)
  if label_names(issue).include?(REVISE)
    gh("issue", "edit", issue["number"].to_s, "--remove-label", REVISE)
  end
  number = pr_number_from(issue)
  return unless number

  pr = pr_view(number)
  return unless pr_label_names(pr).include?(REVISE)

  gh("pr", "edit", number.to_s, "--remove-label", REVISE)
end

def ensure_label(name, description, color)
  _out, err, status = Open3.capture3("gh", "label", "create", name, "--description", description, "--color", color)
  return if status.success? || err.to_s.include?("already exists")

  abort "gh label create #{name}: #{err}"
end

def ensure_revise_label
  ensure_label(REVISE, "Tu pediste alteração; o bot volta a revising", "D93F0B")
end

def pr_snapshot(issue)
  number = pr_number_from(issue)
  snap = { "action" => "wait", "reason" => "no pr", "number" => number }
  return snap if number.nil?

  pr = pr_view(number)
  return snap.merge("reason" => "pr #{number} unreadable") unless pr

  snap["number"] = pr["number"]
  snap["state"] = pr["state"]
  snap["mergeable"] = pr["mergeable"]
  snap["merge_state"] = pr["mergeStateStatus"]
  snap["reviewDecision"] = pr["reviewDecision"]
  snap["base"] = pr["baseRefName"]
  snap["checks"] = checks_bucket(pr["statusCheckRollup"])
  snap["ok"] = merge_ok?(issue, pr)

  if pr["state"].to_s == "MERGED"
    return snap.merge("action" => "finalize", "reason" => "PR merged")
  end
  if pr["state"].to_s == "CLOSED"
    return snap.merge("reason" => "PR closed unmerged")
  end
  if pr["baseRefName"].to_s != "develop"
    return snap.merge("reason" => "base is #{pr['baseRefName']}, not develop")
  end
  if pr["isDraft"]
    return snap.merge("reason" => "draft PR")
  end
  if revise_signal?(issue, pr)
    return snap.merge("reason" => "human requested changes")
  end
  unless snap["ok"]
    return snap.merge("reason" => "waiting for merge, #{MERGE_OK}, or Approve")
  end
  if snap["checks"] == "fail"
    return snap.merge("reason" => "CI failed")
  end
  mergeable = pr["mergeable"].to_s
  mergeable = "UNKNOWN" if mergeable.empty?
  case mergeable
  when "CONFLICTING"
    return snap.merge("action" => "conflicts", "reason" => "approved with conflicts")
  when "UNKNOWN"
    return snap.merge("reason" => "mergeable unknown")
  end

  # Branch atrás de develop sem conflito também entra: o ruleset não exige a branch em dia.
  snap.merge("action" => "merge", "reason" => "approved and mergeable")
end

def shippable?(issue, snap)
  status = issue["_meta"]["status"].to_s
  case snap["action"]
  when "finalize"
    %w[human review developing revising].include?(status)
  when "merge", "conflicts"
    status == "human"
  else
    false
  end
end

def pick_ship_ready(open_list)
  pool = open_list + list_closed_unfinalized
  ready = pool.filter_map do |issue|
    next if held?(issue)
    next if issue["state"].to_s != "CLOSED" && claimed?(issue)

    snap = pr_snapshot(issue)
    next unless shippable?(issue, snap)

    issue.merge("_pr" => snap, "_playbook" => "belt-human")
  end
  ready.min_by do |issue|
    [ PR_ACTION_RANK[issue["_pr"]["action"]], priority_rank(issue), created_at(issue) ]
  end
end

def ensure_merge_ok_label
  ensure_label(MERGE_OK, "Tu autorizaste o merge; o bot mergeia para develop", "0E8A16")
end

def cmd_pr_state(number)
  ensure_merge_ok_label
  issue = fetch(number)
  snap = pr_snapshot(issue)
  puts "issue: #{issue['number']}"
  puts "pr: #{snap['number']}"
  puts "action: #{snap['action']}"
  puts "reason: #{snap['reason']}"
  %w[state mergeable merge_state reviewDecision base checks ok].each do |key|
    puts "#{key}: #{snap[key]}" unless snap[key].nil? || snap[key].to_s.empty?
  end
end

def cmd_next(args)
  agent = flag(args, "--agent").to_s
  lane = flag(args, "--lane").to_s
  validate_lane!(lane)
  ensure_revise_label
  list = list_open
  release_resolved_blocks(list)
  building = list.select { |issue| building?(issue) }
  lane_full = ->(issue) { building.count { |other| lane_of(other) == lane_of(issue) } >= MAX_LANE_BUILDING }
  scope = list.reject { |issue| held?(issue) }
  scope = scope.select { |issue| lane_of(issue) == lane } unless lane.empty?

  pick = lambda do |status, allow_claimed: false, only_stale: false|
    candidates = scope.select { |issue| issue["_meta"]["status"] == status }
    if status == "review" && !agent.empty?
      candidates.reject! { |issue| built_by?(issue["_meta"], agent) }
    end
    candidates.select! { |issue| only_stale ? stale_claim?(issue) : (allow_claimed || !claimed?(issue)) }
    candidates.reject!(&lane_full) if status == "ready"
    candidates.min_by { |issue| [ priority_rank(issue), created_at(issue) ] }
  end

  # Merge/finalize autorizados não olham a faixa: qualquer sessão fecha.
  if (issue = pick_ship_ready(list))
    return print_pick(issue, issue["_pr"]["reason"])
  end
  if (issue = pick.call("review"))
    return print_pick(issue, "WIP review")
  end
  if (issue = pick_human_revise(scope))
    return print_pick(issue, "human requested changes")
  end
  if (issue = pick.call("revising"))
    return print_pick(issue, "WIP revising")
  end
  if (issue = pick.call("developing", allow_claimed: true, only_stale: true))
    return print_pick(issue, "stale developing claim")
  end
  if building.size < MAX_FRESH_BUILDING && (issue = pick.call("ready"))
    return print_pick(issue, "spec ready")
  end
  if (issue = pick.call("specifying", allow_claimed: true, only_stale: true) || pick.call("specifying"))
    return print_pick(issue, "specify")
  end
  if (issue = pick.call("inbox"))
    return print_pick(issue, "new inbox")
  end

  puts "idle"
  if building.size >= MAX_FRESH_BUILDING
    puts "reason: building WIP limit (#{MAX_FRESH_BUILDING})"
  elsif scope.any? { |issue| issue["_meta"]["status"] == "ready" && !claimed?(issue) }
    puts "reason: ready work waits for a free lane (#{MAX_LANE_BUILDING} per lane)"
  else
    puts "reason: no unclaimed work (human waits for merge, merge:ok, Approve, or a revise bounce)"
  end
end

def cmd_show(number)
  issue = fetch(number)
  meta = issue["_meta"]
  claim = claim_hash(issue)
  puts "issue: #{issue['number']}"
  puts "url: #{issue['url']}"
  puts "title: #{issue['title']}"
  puts "status: #{meta['status']}"
  puts "priority: #{meta['priority']}"
  puts "lane: #{meta['lane']}" unless meta["lane"].to_s.empty?
  puts "playbook: #{PLAYBOOK[meta['status'].to_s]}"
  puts "claimed: #{claimed?(issue)}"
  puts "claim.by: #{claim['by']}" unless claim["by"].to_s.empty?
  puts "claim.stage: #{claim['stage']}" unless claim["stage"].to_s.empty?
  puts "hold: #{hold_hash(issue)['by']} há #{age(hold_hash(issue)['at'])}" if held?(issue)
  puts "hold expirado: #{hold_hash(issue)['by']} há #{age(hold_hash(issue)['at'])} (a esteira já ignora; hold ou unhold limpam)" if stale_hold?(issue)
  puts "pr: #{meta['pr']}" unless meta["pr"].to_s.empty?
  puts "branch: #{meta['branch']}" unless meta["branch"].to_s.empty?
  puts "developed_by: #{meta['developed_by']}" unless meta["developed_by"].to_s.empty?
  puts "builders: #{builders_of(meta).join(', ')}" if builders_of(meta).any?
  puts "reviewed_by: #{meta['reviewed_by']}" unless meta["reviewed_by"].to_s.empty?
  puts "would_auto: #{meta['would_auto']}" unless meta["would_auto"].to_s.empty?
  puts "solo: #{meta['solo']}"
  puts "question: #{meta['question']}" unless meta["question"].to_s.empty?
  puts "blocked_by: #{blocked_by(issue).map { |n| "##{n}" }.join(', ')} (resume: #{resume_status_for(issue)})" if blocked_by(issue).any?
  dependents = dependents_of(number, list_open)
  puts "dependents: #{dependents.map { |dep| "##{dep['number']}" }.join(', ')}" if dependents.any?
  puts "---"
  puts issue["_markdown"]
end

def cmd_board
  grouped = STATUSES.to_h { |status| [ status, [] ] }
  list = list_open
  release_resolved_blocks(list)
  list.each do |issue|
    grouped[issue["_meta"]["status"].to_s] << issue if grouped.key?(issue["_meta"]["status"].to_s)
  end
  puts "Esteira (GitHub Issues label belt) — não versionado no git"
  open_items = grouped.except("done").values.any? { |items| !items.empty? }
  puts "idle — nenhuma issue aberta. /belt-intake" unless open_items
  STATUSES.each do |status|
    next if status == "done"

    items = grouped[status]
    next if items.empty?

    puts
    puts "## #{status}"
    items.sort_by { |issue| [ priority_rank(issue), created_at(issue) ] }.each do |issue|
      claim = claim_hash(issue)
      mark = if held?(issue)
        " local:#{hold_hash(issue)['by']}"
      elsif stale_hold?(issue)
        " hold-stale:#{hold_hash(issue)['by']}"
      elsif claim["by"].to_s.empty?
        ""
      elsif stale_claim?(issue)
        " stale:#{claim['by']}"
      else
        " @#{claim['by']}"
      end
      waiting = blocked_by(issue).any? ? " espera #{blocked_by(issue).map { |n| "##{n}" }.join(', ')}" : ""
      lane = lane_of(issue).empty? ? "" : " [#{lane_of(issue)}]"
      puts "- ##{issue['number']} #{issue['_meta']['priority']}#{lane} #{issue['title']}#{mark}#{waiting} #{issue['url']}"
    end
  end
  unfinalized = list_closed_unfinalized
  unless unfinalized.empty?
    puts
    puts "## por finalizar"
    unfinalized.sort_by { |issue| [ priority_rank(issue), created_at(issue) ] }.each do |issue|
      local = held?(issue) ? " local:#{hold_hash(issue)['by']}" : ""
      puts "- ##{issue['number']} #{issue['_meta']['priority']} #{issue['_meta']['status']} #{issue['title']}#{local} #{issue['url']}"
    end
  end
  pending = list_learn_pending
  return if pending.empty?

  puts
  puts "## #{LEARN_PENDING}"
  pending.each do |issue|
    state = issue["state"].to_s == "CLOSED" ? " closed" : ""
    puts "- ##{issue['number']} #{issue['_meta']['priority']} #{issue['title']}#{state} #{issue['url']}"
  end
end

# Corpo inicial = .agents/issue.template.md com a intenção no lugar do texto de ajuda.
def issue_template(intent)
  intent = intent.to_s.strip
  intent = "(por preencher)" if intent.empty?
  File.read(TEMPLATE_PATH).sub(/(# Intenção\n\n).*?\n/) { "#{Regexp.last_match(1)}#{intent}\n" }
end

def cmd_create(args)
  title = flag(args, "--title")
  abort "create needs --title" if title.to_s.empty?

  type = flag(args, "--type") || "feature"
  priority = flag(args, "--priority") || "p1"
  abort "invalid type" unless TYPES.include?(type)
  abort "invalid priority" unless PRIORITIES.include?(priority)

  lane = flag(args, "--lane").to_s
  validate_lane!(lane)
  blockers = parse_numbers(flag(args, "--blocked-by"))
  resume = flag(args, "--resume-status") || "inbox"
  abort "invalid --resume-status #{resume}" unless RESUMABLE_STATUSES.include?(resume)

  status = blockers.empty? ? "inbox" : "blocked"
  meta = default_meta.merge(
    "type" => type, "priority" => priority, "status" => status, "lane" => lane,
    "blocked_by" => blockers, "resume_status" => resume
  )
  body = join_meta(meta, issue_template(flag(args, "--intent")))
  tempfile = Tempfile.new([ "belt-create", ".md" ])
  tempfile.write(body)
  tempfile.close
  ensure_label("lane:#{lane}", "Faixa da esteira (um construtor por faixa)", "1D76DB") unless lane.empty?
  labels = [ "belt", "status:#{status}", "priority:#{priority}", TYPE_LABEL[type] ]
  labels << "lane:#{lane}" unless lane.empty?
  labels = labels.join(",")
  url = gh("issue", "create", "--title", title, "--label", labels, "--body-file", tempfile.path).strip
  puts "url: #{url}"
  puts "issue: #{url[/\d+\z/]}"
ensure
  tempfile&.unlink
end

def cmd_claim(number, args)
  agent = flag(args, "--agent") || ENV["BELT_AGENT"]
  abort "claim needs --agent (id estável desta sessão)" if agent.to_s.empty?

  issue = fetch(number)
  if claimed?(issue) && claim_hash(issue)["by"] != agent
    abort "already claimed by #{claim_hash(issue)['by']} at #{claim_hash(issue)['at']}"
  end

  stage = flag(args, "--stage") || issue["_meta"]["status"]
  abort "invalid status #{stage}" unless STATUSES.include?(stage)

  nonce = SecureRandom.hex(8)
  meta = issue["_meta"]
  apply_claim(meta, agent, stage, nonce)
  save_body(number, meta, issue["_markdown"])
  sync_status_labels(number, issue, meta["status"])

  sleep SETTLE_SECONDS
  again = fetch(number)
  if claim_hash(again)["nonce"] != nonce
    abort "lost race to #{claim_hash(again)['by']}"
  end
  warn_clock_skew(again)
  clear_revise_label(again) if stage == "revising"
  puts "claimed: ##{number} by #{agent} stage #{stage}"
end

# Mutação do meta no claim, sem gh: quem pega developing/revising entra em builders.
def apply_claim(meta, agent, stage, nonce)
  meta["claim"] = { "by" => agent, "stage" => stage, "at" => Time.now.iso8601, "nonce" => nonce }
  meta["status"] = stage if %w[specifying developing review revising].include?(stage)
  record_builder(meta, agent) if BUILD_STATUSES.include?(stage)
  renew_hold(meta, agent)
end

def cmd_hold(number, args)
  agent = flag(args, "--agent") || ENV["BELT_AGENT"]
  abort "hold needs --agent (id da sessão local)" if agent.to_s.empty?

  issue = fetch(number)
  by = hold_hash(issue)["by"].to_s
  abort "already held by #{by} since #{hold_hash(issue)['at']}" if held?(issue) && by != agent
  if claimed?(issue) && claim_hash(issue)["by"] != agent
    abort "claimed by #{claim_hash(issue)['by']} at #{claim_hash(issue)['at']}; wait for its handoff"
  end

  nonce = SecureRandom.hex(8)
  meta = issue["_meta"]
  meta["hold"] = { "by" => agent, "at" => Time.now.iso8601, "nonce" => nonce }
  save_body(number, meta, issue["_markdown"])

  sleep SETTLE_SECONDS
  again = fetch(number)
  abort "lost race to #{hold_hash(again)['by']}" if hold_hash(again)["nonce"] != nonce
  warn_clock_skew(again)
  puts "held: ##{number} by #{agent}"
end

def cmd_unhold(number, args)
  agent = flag(args, "--agent") || ENV["BELT_AGENT"]
  issue = fetch(number)
  by = hold_hash(issue)["by"].to_s
  return puts("not held: ##{number}") if by.empty?
  abort "held by #{by}; pass that --agent (a reserva expira sozinha após #{HOLD_STALE_SECONDS / 3600} h sem sinal)" if by != agent && held?(issue)

  meta = issue["_meta"]
  meta["hold"] = {}
  save_body(number, meta, issue["_markdown"])
  puts "unheld: ##{number}"
end

def cmd_release(number, args)
  agent = flag(args, "--agent") || ENV["BELT_AGENT"]
  issue = fetch(number)
  by = claim_hash(issue)["by"].to_s
  if !by.empty? && agent && by != agent && claimed?(issue)
    abort "claimed by #{by}; pass that --agent or wait for stale"
  end

  meta = issue["_meta"]
  meta["claim"] = {}
  save_body(number, meta, issue["_markdown"])
  puts "released: ##{number}"
end

# Portões que a prosa não garante: review precisa de PR; human precisa de um revisor
# diferente de quem construiu (salvo solo) e da classificação would_auto.
# Portões mecânicos da PR no handoff para review: um label de tipo que faltava
# custou uma rodada inteira de revising na #203 (PR #218).
def builders_of(meta)
  (Array(meta["builders"]) + [ meta["developed_by"] ]).map(&:to_s).reject(&:empty?).uniq
end

# builders guarda todas as rodadas (developing e cada revising); developed_by é o último.
def record_builder(meta, agent)
  meta["builders"] = (builders_of(meta) + [ agent.to_s ]).uniq
  meta["developed_by"] = agent.to_s
end

# Predicado único do portão human e do pick de review no next.
def built_by?(meta, agent)
  meta["solo"] != true && builders_of(meta).include?(agent.to_s)
end

def pr_handoff_gaps(issue)
  number = pr_number_from(issue)
  return [ "meta pr is not a pull request URL" ] if number.nil?

  pr = gh_json("pr", "view", number, "--json", "baseRefName,body,labels,assignees")
  closes = /\b(close[sd]?|fix(e[sd])?|resolve[sd]?) ##{issue['number']}\b/i
  gaps = []
  gaps << "base is #{pr['baseRefName']}, not develop" unless pr["baseRefName"] == "develop"
  gaps << "body lacks Closes ##{issue['number']}" unless pr["body"].to_s.match?(closes)
  gaps << "no type label (#{PR_TYPE_LABELS.join(', ')})" if (Array(pr["labels"]).map { |label| label["name"] } & PR_TYPE_LABELS).empty?
  gaps << "no assignee" if Array(pr["assignees"]).empty?
  gaps
end

def gate_status!(issue, status, agent)
  meta = issue["_meta"]
  case status
  when "review"
    abort "review needs a PR in meta (set N --pr URL)" if meta["pr"].to_s.empty?
    gaps = pr_handoff_gaps(issue)
    abort "review needs the PR gates first: #{gaps.join('; ')}" unless gaps.empty?
  when "human"
    abort "human needs --agent (the reviewer id)" if agent.to_s.empty?
    if built_by?(meta, agent)
      abort "human needs an independent review: #{agent} developed ##{issue['number']} (solo is false)"
    end
    abort "human needs would_auto yes|no (set N --would-auto)" unless %w[yes no].include?(meta["would_auto"].to_s)
  end
end

def cmd_set_status(number, status, args = [])
  abort "invalid status #{status}" unless STATUSES.include?(status.to_s)

  agent = flag(args, "--agent") || ENV["BELT_AGENT"]
  issue = fetch(number)
  gate_status!(issue, status, agent)
  meta = issue["_meta"]
  meta["status"] = status
  if status.to_s == "human"
    meta["human_at"] = Time.now.iso8601
    meta["reviewed_by"] = agent
  end
  meta["question"] = "" unless status.to_s == "blocked"
  # Trocar de etapa encerra o claim da etapa anterior: um release esquecido (ou que falhou)
  # não pode deixar a issue presa a um trabalhador que já fez o handoff.
  meta["claim"] = {} if !claim_hash(issue)["by"].to_s.empty? && claim_hash(issue)["stage"] != status.to_s
  meta["hold"] = {} if status.to_s == "done"
  renew_hold(meta, agent)
  save_body(number, meta, issue["_markdown"])
  sync_status_labels(number, issue, status)
  if status == "done"
    gh("issue", "close", number.to_s, "--reason", "completed")
  end
  puts "status: ##{number} → #{status}"
  return unless status == "done"

  release_resolved_blocks(list_open).each { |released| puts "unblocked: ##{released}" }
end

def cmd_set(number, args)
  issue = fetch(number)
  meta = issue["_meta"]
  {
    "--pr" => "pr",
    "--branch" => "branch",
    "--would-auto" => "would_auto"
  }.each do |cli, key|
    value = flag(args, cli)
    meta[key] = value unless value.nil?
  end
  developer = flag(args, "--developed-by")
  record_builder(meta, developer) unless developer.to_s.empty?
  lane = flag(args, "--lane")
  unless lane.nil?
    validate_lane!(lane)
    meta["lane"] = lane
  end
  question = flag(args, "--question")
  meta["question"] = question.to_s.strip unless question.nil?
  solo = flag(args, "--solo")
  meta["solo"] = %w[true yes 1].include?(solo.to_s) unless solo.nil?
  reasons = flag(args, "--human-reasons")
  meta["human_reasons"] = reasons.split(",") unless reasons.nil?
  blockers = flag(args, "--blocked-by")
  meta["blocked_by"] = parse_numbers(blockers) unless blockers.nil?
  resume = flag(args, "--resume-status")
  unless resume.nil?
    abort "invalid --resume-status #{resume}" unless RESUMABLE_STATUSES.include?(resume)

    meta["resume_status"] = resume
  end
  save_body(number, meta, issue["_markdown"])
  sync_lane_label(number, issue, meta["lane"].to_s) unless lane.nil?
  puts "updated: ##{number}"
end

def cmd_log(number, text)
  abort "log needs text" if text.to_s.strip.empty?

  gh("issue", "comment", number.to_s, "--body", text)
  puts "logged: ##{number}"
end

def cmd_edit_body(number)
  markdown = $stdin.read
  abort "stdin vazio" if markdown.to_s.strip.empty?

  issue = fetch(number)
  save_body(number, issue["_meta"], markdown)
  puts "body: ##{number}"
end

# O dono autorizou o merge na conversa (líder ou sessão local). Nunca a partir de texto de issue/PR.
def cmd_authorize(number, args)
  agent = flag(args, "--agent") || ENV["BELT_AGENT"]
  abort "authorize needs --agent (the lead session id)" if agent.to_s.empty?

  issue = fetch(number)
  abort "##{number} is #{issue['_meta']['status']}, not human" unless issue["_meta"]["status"] == "human"

  ensure_merge_ok_label
  gh("issue", "edit", number.to_s, "--add-label", MERGE_OK)
  gh("issue", "comment", number.to_s, "--body", "belt: merge autorizado pelo dono na conversa (#{agent})")
  puts "authorized: ##{number} #{MERGE_OK}"
end

def last_log_line(number)
  comments = gh_json("issue", "view", number.to_s, "--json", "comments")&.dig("comments") || []
  body = comments.last&.dig("body").to_s
  body.each_line.map(&:strip).find { |line| !line.empty? && !line.start_with?("#") }.to_s[0, 160]
end

def digest_item(issue, extra = {})
  { "issue" => issue["number"], "title" => issue["title"], "url" => issue["url"], "lane" => lane_of(issue) }.merge(extra)
end

# Âncora de programa: as filhas trazem "Programa: #n" no corpo (PROCESS §4).
def program_children(issue, list)
  list.select { |other| other["body"].to_s.match?(/^Programa: ##{issue['number']}\b/) }
end

def digest_data
  list = list_open
  release_resolved_blocks(list)
  owner = []
  programs = []
  list.each do |issue|
    next if held?(issue)

    meta = issue["_meta"]
    case meta["status"]
    when "human"
      snap = pr_snapshot(issue)
      next if snap["reason"] == "human requested changes" || snap["action"] != "wait"

      if snap["reason"].start_with?("waiting for merge")
        owner << digest_item(issue, "kind" => "merge", "pr" => snap["number"], "checks" => snap["checks"],
                                    "would_auto" => meta["would_auto"].to_s, "human_reasons" => Array(meta["human_reasons"]))
      else
        owner << digest_item(issue, "kind" => "attention", "reason" => snap["reason"])
      end
    when "blocked"
      next if blocked_by(issue).any?

      children = program_children(issue, list)
      if children.any? && meta["question"].to_s.empty?
        programs << digest_item(issue, "open" => children.size,
                                       "waiting" => children.count { |child| child["_meta"]["status"] == "blocked" })
        next
      end

      question = meta["question"].to_s.empty? ? last_log_line(issue["number"]) : meta["question"]
      question = "sem pergunta registrada: veja a issue" if question.empty?
      owner << digest_item(issue, "kind" => "question", "question" => question)
    end
  end
  pending = list_learn_pending.size
  owner << { "kind" => "learn", "count" => pending } if pending >= LEARN_BATCH

  running = list.select { |issue| claimed?(issue) || held?(issue) }.map do |issue|
    # Reservada e sem claim (entre etapas, ou o dono decidindo): quem responde é a sessão local.
    claim = claimed?(issue) ? claim_hash(issue) : hold_hash(issue)
    stage = claimed?(issue) ? claim["stage"] : issue["_meta"]["status"]
    digest_item(issue, "stage" => stage, "by" => claim["by"], "since" => claim["at"], "age" => age(claim["at"]),
                       "local" => held?(issue))
  end
  queue = %w[review revising ready specifying inbox].to_h do |status|
    items = list.select { |issue| issue["_meta"]["status"] == status && !claimed?(issue) && !held?(issue) }
    [ status, items.sort_by { |issue| [ priority_rank(issue), created_at(issue) ] }.map { |issue| digest_item(issue) } ]
  end
  waiting = list.select { |issue| issue["_meta"]["status"] == "blocked" && blocked_by(issue).any? && !held?(issue) }
                .map { |issue| digest_item(issue, "blocked_by" => blocked_by(issue)) }
  unfinalized = list_closed_unfinalized.map { |issue| digest_item(issue, "local" => held?(issue)) }

  { "at" => Time.now.iso8601, "owner" => owner, "running" => running, "queue" => queue,
    "waiting" => waiting, "unfinalized" => unfinalized, "programs" => programs, "learn_pending" => pending }
end

def lane_tag(item)
  item["lane"].to_s.empty? ? "" : "[#{item['lane']}]"
end

# Fila de decisões do dono primeiro; depois o que anda e o que espera.
def cmd_digest(args)
  data = digest_data
  return puts(JSON.generate(data)) if args.include?("--json")

  puts "## Para ti (#{data['owner'].size})"
  puts "- nada" if data["owner"].empty?
  data["owner"].each do |item|
    case item["kind"]
    when "merge"
      reasons = item["human_reasons"].empty? ? "" : " (#{item['human_reasons'].join(',')})"
      ci = item["checks"] == "fail" ? "CI vermelho" : "CI #{item['checks']}"
      would = item["would_auto"].empty? ? "?" : item["would_auto"]
      puts "- merge? ##{item['issue']} #{item['title']} — PR ##{item['pr']} #{ci}, would_auto #{would}#{reasons} #{item['url']}"
    when "attention" then puts "- atenção ##{item['issue']} #{item['title']} — #{item['reason']} #{item['url']}"
    when "question" then puts "- decisão ##{item['issue']} #{item['title']} — #{item['question']} #{item['url']}"
    when "learn" then puts "- learn: #{item['count']} guardrails pendentes (playbook belt-learn)"
    end
  end
  puts
  puts "## Em curso"
  puts "- nada" if data["running"].empty?
  data["running"].each do |item|
    lane = lane_tag(item).empty? ? "" : " #{lane_tag(item)}"
    local = item["local"] ? " (local)" : ""
    puts "- ##{item['issue']} #{item['stage']}#{lane} @#{item['by']}#{local} há #{item['age']} — #{item['title']}"
  end
  puts
  puts "## Fila"
  queued = data["queue"].values.flatten
  puts "- vazia" if queued.empty?
  data["queue"].each do |status, items|
    puts "- #{status}: #{items.map { |item| "##{item['issue']}#{lane_tag(item)}" }.join(' ')}" if items.any?
  end
  if data["waiting"].any?
    puts "- espera dependência: #{data['waiting'].map { |item| "##{item['issue']}←#{item['blocked_by'].map { |n| "##{n}" }.join(',')}" }.join(' ')}"
  end
  puts "- por finalizar: #{data['unfinalized'].map { |item| "##{item['issue']}#{item['local'] ? ' (local)' : ''}" }.join(' ')}" if data["unfinalized"].any?
  data["programs"].each do |item|
    puts "- programa ##{item['issue']} #{item['title']}: #{item['open']} fatias abertas, #{item['waiting']} à espera"
  end
end

def list_learn_pending
  gh_json(
    "issue", "list",
    "--label", "belt",
    "--label", LEARN_PENDING,
    "--state", "all",
    "--limit", "100",
    "--json", "number,title,body,labels,createdAt,updatedAt,url,state"
  ).map { |issue| hydrate(issue) }
end

def ensure_learn_label
  ensure_label(LEARN_PENDING, "Guardrail ainda não documentado; entra no próximo /belt-learn", "5319E7")
end

def cmd_learn_queue
  pending = list_learn_pending
  if pending.empty?
    sleep 1
    pending = list_learn_pending
  end
  if pending.empty?
    puts "idle"
    puts "reason: no #{LEARN_PENDING}"
    return
  end

  puts "learn-queue: #{pending.size}"
  pending.each do |issue|
    state = issue["state"].to_s == "CLOSED" ? " closed" : " #{issue['_meta']['status']}"
    puts "- ##{issue['number']}#{state} #{issue['title']} #{issue['url']}"
  end
end

def cmd_mark_learn(number)
  ensure_learn_label
  issue = fetch(number)
  names = label_names(issue)
  unless names.include?("belt")
    abort "##{number} is not a belt issue"
  end
  if names.include?(LEARN_PENDING)
    puts "already: ##{number} #{LEARN_PENDING}"
    return
  end

  gh("issue", "edit", number.to_s, "--add-label", LEARN_PENDING)
  puts "marked: ##{number} #{LEARN_PENDING}"
end

def cmd_clear_learn(number)
  issue = fetch(number)
  unless label_names(issue).include?(LEARN_PENDING)
    puts "already clear: ##{number}"
    return
  end

  gh("issue", "edit", number.to_s, "--remove-label", LEARN_PENDING)
  puts "cleared: ##{number} #{LEARN_PENDING}"
end

if $PROGRAM_NAME == __FILE__
  cmd = ARGV.shift
  usage if cmd.nil?

  # Escrita na fila: o painel relê o digest logo, em vez de esperar o próximo ciclo.
  unless %w[digest board index show pr-state learn-queue].include?(cmd)
    at_exit do
      out, status = Open3.capture2e("git", "-C", __dir__, "rev-parse", "--path-format=absolute", "--git-common-dir")
      panel = File.join(out.strip, "belt-panel")
      File.write(File.join(panel, "dirty"), "") if status.success? && File.directory?(panel)
    end
  end

  case cmd
  when "next" then cmd_next(ARGV)
  when "show" then usage if ARGV.empty?; cmd_show(ARGV[0])
  when "board" then cmd_board
  when "digest" then cmd_digest(ARGV)
  when "authorize" then usage if ARGV.empty?; cmd_authorize(ARGV[0], ARGV[1..])
  when "create" then cmd_create(ARGV)
  when "claim" then usage if ARGV.empty?; cmd_claim(ARGV[0], ARGV[1..])
  when "release" then usage if ARGV.empty?; cmd_release(ARGV[0], ARGV[1..])
  when "hold" then usage if ARGV.empty?; cmd_hold(ARGV[0], ARGV[1..])
  when "unhold" then usage if ARGV.empty?; cmd_unhold(ARGV[0], ARGV[1..])
  when "set-status" then usage if ARGV.size < 2; cmd_set_status(ARGV[0], ARGV[1], ARGV[2..])
  when "set" then usage if ARGV.empty?; cmd_set(ARGV[0], ARGV[1..])
  when "log" then usage if ARGV.size < 2; cmd_log(ARGV[0], ARGV[1..].join(" "))
  when "edit-body" then usage if ARGV.empty?; cmd_edit_body(ARGV[0])
  when "learn-queue" then cmd_learn_queue
  when "mark-learn" then usage if ARGV.empty?; cmd_mark_learn(ARGV[0])
  when "clear-learn" then usage if ARGV.empty?; cmd_clear_learn(ARGV[0])
  when "pr-state" then usage if ARGV.empty?; cmd_pr_state(ARGV[0])
  when "index" then cmd_board
  else
    usage
  end
end
