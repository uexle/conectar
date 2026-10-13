#!/usr/bin/env ruby
# Fila da esteira em GitHub Issues (nada disto vive no git).
# Uso: ruby .agents/scripts/belt.rb next --agent ID

require "json"
require "open3"
require "securerandom"
require "tempfile"
require "time"

STALE_SECONDS = 4 * 3600
MAX_FRESH_DEVELOPING = 2
META_OPEN = "<!-- belt-meta"
META_CLOSE = "-->"

STATUSES = %w[inbox specifying ready developing review revising human blocked done].freeze
PRIORITIES = %w[p0 p1 p2].freeze
TYPES = %w[feature bug chore docs].freeze
NEXT_SKILL = {
  "inbox" => "belt-specify",
  "specifying" => "belt-specify",
  "ready" => "belt-develop",
  "developing" => "belt-develop",
  "review" => "belt-review",
  "revising" => "belt-develop",
  "human" => nil,
  "blocked" => nil,
  "done" => nil
}.freeze
LEARN_PENDING = "learn:pending"
TYPE_LABEL = {
  "feature" => "enhancement",
  "bug" => "bug",
  "chore" => "documentation",
  "docs" => "documentation"
}.freeze

def usage
  warn <<~TXT
    ruby .agents/scripts/belt.rb next [--agent ID]
    ruby .agents/scripts/belt.rb show N
    ruby .agents/scripts/belt.rb board
    ruby .agents/scripts/belt.rb create --title TITLE [--type feature] [--priority p1] [--intent TEXT]
    ruby .agents/scripts/belt.rb claim N --agent ID [--stage STATUS]
    ruby .agents/scripts/belt.rb release N --agent ID
    ruby .agents/scripts/belt.rb set-status N STATUS
    ruby .agents/scripts/belt.rb set N [--pr URL] [--branch NAME] [--would-auto yes|no] [--developed-by ID] [--solo true|false]
    ruby .agents/scripts/belt.rb log N TEXT
    ruby .agents/scripts/belt.rb edit-body N   # markdown no stdin; preserva belt-meta
    ruby .agents/scripts/belt.rb learn-queue
    ruby .agents/scripts/belt.rb mark-learn N
    ruby .agents/scripts/belt.rb clear-learn N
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
    "branch" => "",
    "pr" => "",
    "solo" => false,
    "human_merge" => "required",
    "would_auto" => "",
    "human_reasons" => [],
    "developed_by" => ""
  }
end

def split_meta(body)
  text = body.to_s
  start = text.index(META_OPEN)
  return [default_meta, text] unless start

  rest = text[(start + META_OPEN.length)..]
  close = rest.index(META_CLOSE)
  return [default_meta, text] unless close

  json = rest[0, close].strip
  after = rest[(close + META_CLOSE.length)..].to_s.sub(/\A\n+/, "")
  before = text[0, start]
  markdown = "#{before}#{after}".sub(/\A\n+/, "")
  meta = default_meta.merge(JSON.parse(json))
  [meta, markdown]
rescue JSON::ParserError
  [default_meta, text]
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

def list_open
  gh_json(
    "issue", "list",
    "--label", "belt",
    "--state", "open",
    "--limit", "100",
    "--json", "number,title,body,labels,createdAt,updatedAt,url,state"
  ).map { |issue| hydrate(issue) }
end

def fetch(number)
  issue = gh_json(
    "issue", "view", number.to_s,
    "--json", "number,title,body,labels,createdAt,updatedAt,url,state"
  )
  abort "issue not found: #{number}" unless issue
  hydrate(issue)
end

def save_body(number, meta, markdown)
  tempfile = Tempfile.new(["belt", ".md"])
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
  skill = NEXT_SKILL[meta["status"].to_s]
  puts "issue: #{issue['number']}"
  puts "url: #{issue['url']}"
  puts "title: #{issue['title']}"
  puts "status: #{meta['status']}"
  puts "priority: #{meta['priority']}"
  puts "skill: #{skill}"
  puts "reason: #{reason}"
  puts "pr: #{meta['pr']}" unless meta["pr"].to_s.empty?
  puts "branch: #{meta['branch']}" unless meta["branch"].to_s.empty?
  puts "developed_by: #{meta['developed_by']}" unless meta["developed_by"].to_s.empty?
end

def flag(args, name)
  i = args.index(name)
  return if i.nil?

  args[i + 1]
end

def cmd_next(args)
  agent = flag(args, "--agent").to_s
  list = list_open
  if list.empty?
    sleep 1
    list = list_open
  end
  fresh_developing = list.count { |issue| issue["_meta"]["status"] == "developing" && claimed?(issue) }

  pick = lambda do |status, allow_claimed: false, only_stale: false|
    candidates = list.select { |issue| issue["_meta"]["status"] == status }
    if status == "review" && !agent.empty?
      candidates.reject! do |issue|
        developed = issue["_meta"]["developed_by"].to_s
        !developed.empty? && developed == agent && issue["_meta"]["solo"] != true
      end
    end
    candidates.select! { |issue| only_stale ? stale_claim?(issue) : (allow_claimed || !claimed?(issue)) }
    candidates.min_by { |issue| [priority_rank(issue), created_at(issue)] }
  end

  if (issue = pick.call("review"))
    return print_pick(issue, "WIP review")
  end
  if (issue = pick.call("revising"))
    return print_pick(issue, "WIP revising")
  end
  if (issue = pick.call("developing", allow_claimed: true, only_stale: true))
    return print_pick(issue, "stale developing claim")
  end
  if fresh_developing >= MAX_FRESH_DEVELOPING
    puts "idle"
    puts "reason: developing WIP limit (#{MAX_FRESH_DEVELOPING})"
    return
  end
  if (issue = pick.call("ready"))
    return print_pick(issue, "spec ready")
  end
  if (issue = pick.call("specifying", allow_claimed: true, only_stale: true) || pick.call("specifying"))
    return print_pick(issue, "specify")
  end
  if (issue = pick.call("inbox"))
    return print_pick(issue, "new inbox")
  end

  puts "idle"
  puts "reason: no unclaimed work (human/blocked do not auto-pick)"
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
  puts "skill: #{NEXT_SKILL[meta['status'].to_s]}"
  puts "claimed: #{claimed?(issue)}"
  puts "claim.by: #{claim['by']}" unless claim["by"].to_s.empty?
  puts "claim.stage: #{claim['stage']}" unless claim["stage"].to_s.empty?
  puts "pr: #{meta['pr']}" unless meta["pr"].to_s.empty?
  puts "branch: #{meta['branch']}" unless meta["branch"].to_s.empty?
  puts "developed_by: #{meta['developed_by']}" unless meta["developed_by"].to_s.empty?
  puts "would_auto: #{meta['would_auto']}" unless meta["would_auto"].to_s.empty?
  puts "solo: #{meta['solo']}"
  puts "---"
  puts issue["_markdown"]
end

def cmd_board
  grouped = STATUSES.to_h { |status| [status, []] }
  list_open.each do |issue|
    grouped[issue["_meta"]["status"].to_s] << issue if grouped.key?(issue["_meta"]["status"].to_s)
  end
  puts "Esteira (GitHub Issues label belt) — não versionado no git"
  if grouped.except("done").values.all?(&:empty?)
    puts "idle — nenhuma issue aberta. /belt-intake"
    return
  end
  STATUSES.each do |status|
    next if status == "done"

    items = grouped[status]
    next if items.empty?

    puts
    puts "## #{status}"
    items.sort_by { |issue| [priority_rank(issue), created_at(issue)] }.each do |issue|
      claim = claim_hash(issue)
      mark = if claim["by"].to_s.empty?
        ""
      elsif stale_claim?(issue)
        " stale:#{claim['by']}"
      else
        " @#{claim['by']}"
      end
      puts "- ##{issue['number']} #{issue['_meta']['priority']} #{issue['title']}#{mark} #{issue['url']}"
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

def issue_template(intent)
  intent = intent.to_s.strip
  intent = "(por preencher)" if intent.empty?
  <<~MD
    # Intenção

    #{intent}

    # Contexto

    Docs canónicos a ler (paths). O que já existe no código que isto toca.

    # Aceite

    - [ ] 

    # Fora de escopo

    # Plano de teste

    # UI / API

    # Aprendizados candidatos
  MD
end

def cmd_create(args)
  title = flag(args, "--title")
  abort "create needs --title" if title.to_s.empty?

  type = flag(args, "--type") || "feature"
  priority = flag(args, "--priority") || "p1"
  abort "invalid type" unless TYPES.include?(type)
  abort "invalid priority" unless PRIORITIES.include?(priority)

  meta = default_meta.merge("type" => type, "priority" => priority, "status" => "inbox")
  body = join_meta(meta, issue_template(flag(args, "--intent")))
  tempfile = Tempfile.new(["belt-create", ".md"])
  tempfile.write(body)
  tempfile.close
  labels = ["belt", "status:inbox", "priority:#{priority}", TYPE_LABEL[type]].join(",")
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
  meta["claim"] = { "by" => agent, "stage" => stage, "at" => Time.now.iso8601, "nonce" => nonce }
  meta["status"] = stage if %w[specifying developing review revising].include?(stage)
  save_body(number, meta, issue["_markdown"])
  sync_status_labels(number, issue, meta["status"])

  again = fetch(number)
  if claim_hash(again)["nonce"] != nonce
    abort "lost race to #{claim_hash(again)['by']}"
  end
  puts "claimed: ##{number} by #{agent} stage #{stage}"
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

def cmd_set_status(number, status)
  abort "invalid status #{status}" unless STATUSES.include?(status.to_s)

  issue = fetch(number)
  meta = issue["_meta"]
  meta["status"] = status
  save_body(number, meta, issue["_markdown"])
  sync_status_labels(number, issue, status)
  if status == "done"
    gh("issue", "close", number.to_s, "--reason", "completed")
  end
  puts "status: ##{number} → #{status}"
end

def cmd_set(number, args)
  issue = fetch(number)
  meta = issue["_meta"]
  {
    "--pr" => "pr",
    "--branch" => "branch",
    "--would-auto" => "would_auto",
    "--developed-by" => "developed_by"
  }.each do |cli, key|
    value = flag(args, cli)
    meta[key] = value unless value.nil?
  end
  solo = flag(args, "--solo")
  meta["solo"] = %w[true yes 1].include?(solo.to_s) unless solo.nil?
  reasons = flag(args, "--human-reasons")
  meta["human_reasons"] = reasons.split(",") unless reasons.nil?
  save_body(number, meta, issue["_markdown"])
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
  _out, _err, status = Open3.capture3(
    "gh", "label", "create", LEARN_PENDING,
    "--description", "Guardrail ainda não documentado; entra no próximo /belt-learn",
    "--color", "5319E7"
  )
  return if status.success? || _err.to_s.include?("already exists")

  abort "gh label create #{LEARN_PENDING}: #{_err}"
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

cmd = ARGV.shift
usage if cmd.nil?

case cmd
when "next" then cmd_next(ARGV)
when "show" then usage if ARGV.empty?; cmd_show(ARGV[0])
when "board" then cmd_board
when "create" then cmd_create(ARGV)
when "claim" then usage if ARGV.empty?; cmd_claim(ARGV[0], ARGV[1..])
when "release" then usage if ARGV.empty?; cmd_release(ARGV[0], ARGV[1..])
when "set-status" then usage if ARGV.size < 2; cmd_set_status(ARGV[0], ARGV[1])
when "set" then usage if ARGV.empty?; cmd_set(ARGV[0], ARGV[1..])
when "log" then usage if ARGV.size < 2; cmd_log(ARGV[0], ARGV[1..].join(" "))
when "edit-body" then usage if ARGV.empty?; cmd_edit_body(ARGV[0])
when "learn-queue" then cmd_learn_queue
when "mark-learn" then usage if ARGV.empty?; cmd_mark_learn(ARGV[0])
when "clear-learn" then usage if ARGV.empty?; cmd_clear_learn(ARGV[0])
when "index" then cmd_board
else
  usage
end
