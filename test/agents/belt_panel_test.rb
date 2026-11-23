require "test_helper"
require "tmpdir"
require Rails.root.join(".agents/scripts/belt_panel")

class BeltPanelTest < ActiveSupport::TestCase
  NOW = 1_800_000_000

  setup do
    @dir = Dir.mktmpdir
    FileUtils.mkdir_p(File.join(@dir, "agents"))
    BeltPanel.instance_variable_set(:@state_dir, @dir)
  end

  teardown do
    BeltPanel.instance_variable_set(:@state_dir, nil)
    FileUtils.remove_entry(@dir)
  end

  test "records a worker's calls and raises a loop signal on repeated failures" do
    3.times { BeltPanel.record(call("gh pr view 1", error: "Exit code 1\nnope"), NOW) }
    BeltPanel.record(call("ls"), NOW)

    stats = BeltPanel.workers(NOW).sole
    assert_equal "belt-builder", stats["type"]
    assert_equal [ 4, 3, 0 ], stats.values_at("calls", "fails", "consecutive_fails")
    assert_includes kinds(stats), "loop"
  end

  test "treats a streak of different failures as errors" do
    5.times { |i| BeltPanel.record(call("cmd #{i}", error: "Exit code 1"), NOW) }

    assert_equal %w[errors], kinds(BeltPanel.workers(NOW).sole)
  end

  test "flags churn, a stalled worker and the path violations" do
    8.times { BeltPanel.record(edit("/repo/.agents/worktrees/7/app/a.rb"), NOW) }
    stats = BeltPanel.workers(NOW).sole
    assert_equal 7, stats["issue"]
    assert_equal %w[churn], kinds(stats)
    assert_includes kinds(stats, NOW + 601), "stall"

    BeltPanel.record(edit("/repo/app/a.rb"), NOW)
    assert_includes BeltPanel.signals(BeltPanel.workers(NOW).sole, NOW).map { |s| s["detail"] }, "editou fora da worktree: /repo/app/a.rb"
    assert_equal "force-push", BeltPanel.off_path_reason("belt-builder", "Bash", { "command" => "git push --force" })
    assert_equal "worker tentou mergear", BeltPanel.off_path_reason("belt-reviewer", "Bash", { "command" => "gh pr merge 3" })
    assert_nil BeltPanel.off_path_reason("belt-builder", "Bash", { "command" => "git push origin feat/x" })
  end

  test "never keeps a credential in what it stores" do
    BeltPanel.record(call("curl -H 'Authorization: Bearer abc.def' x", error: "token=s3cr3t rejected"), NOW)

    stored = File.read(Dir[File.join(@dir, "agents", "*.json")].sole)
    assert_not_includes stored, "abc.def"
    assert_not_includes stored, "s3cr3t"
  end

  test "ignores what is not a worker and never raises on a broken event" do
    assert_nil BeltPanel.record("não é json", NOW)
    BeltPanel.record({ tool_name: "Bash" }.to_json, NOW)

    assert_empty BeltPanel.workers(NOW)
  end

  test "drops a worker when it ends or goes silent past the ttl" do
    BeltPanel.record(call("ls"), NOW)
    assert_empty BeltPanel.workers(NOW + BeltPanel::AGENT_TTL_SECONDS + 1)

    BeltPanel.record(call("ls"), NOW)
    BeltPanel.record({ agent_id: "a1", hook_event_name: "SubagentStop" }.to_json, NOW)
    assert_empty BeltPanel.workers(NOW)
  end

  test "reports a slow claim from the digest alone, with no hook, and spares local sessions" do
    data = board("running" => [ running(7, "review", 31), running(8, "developing", 31), running(9, "review", 90, local: true) ])

    active = BeltPanel.activity(data, [], NOW)
    assert_equal [ %w[slow], [], [] ], active.map { |entry| entry["signals"].map { |s| s["kind"] } }
  end

  test "joins a worker to its claim by issue and lists the unmatched apart" do
    BeltPanel.record(call("ruby .agents/scripts/belt.rb log 7 oi"), NOW)
    BeltPanel.record(call("ls", id: "a2"), NOW)

    active = BeltPanel.activity(board("running" => [ running(7, "developing", 1) ]), BeltPanel.workers(NOW), NOW)
    assert_equal [ "#7 developing", "belt-builder" ], active.map { |entry| entry["title"] }
    assert_equal 1, active.first.dig("stats", "calls")
  end

  test "binds a background belt dispatch to its issue and claim without counting a call" do
    BeltPanel.dispatch(dispatch_event, NOW)

    stats = BeltPanel.workers(NOW).sole
    assert_equal [ "a1", 491, "belt-abc12345", "belt-reviewer", 0 ], stats.values_at("id", "issue", "claim", "type", "calls")
    assert_not_includes File.read(File.join(@dir, "agents", "a1.json")), "Revise a PR"
  end

  test "takes the tool-neutral dispatch contract the same way" do
    BeltPanel.dispatch({ agent_id: "agent-a1", agent_type: "belt-reviewer", issue: 491, claim: "belt-abc12345" }.to_json, NOW)

    stats = BeltPanel.workers(NOW).sole
    assert_equal [ "a1", 491, "belt-abc12345", "belt-reviewer", 0 ], stats.values_at("id", "issue", "claim", "type", "calls")
  end

  test "ignores a dispatch that is not a background belt worker" do
    [ dispatch_event(type: "Explore"), dispatch_event(status: "completed"), dispatch_event(description: "review"),
      dispatch_event(tool: "Task"), "não é json", "[1]", { agent_id: "a1", agent_type: "belt-builder" }.to_json ].each do |raw|
      assert_nil BeltPanel.dispatch(raw, NOW)
    end

    assert_empty Dir[File.join(@dir, "agents", "*")]
  end

  test "keeps the counters whether the dispatch lands before or after the first call" do
    BeltPanel.record(call("ls"), NOW)
    BeltPanel.dispatch(dispatch_event, NOW)
    BeltPanel.dispatch(dispatch_event(id: "a2"), NOW)
    BeltPanel.record(call("ls", id: "a2"), NOW)

    assert_equal [ [ 1, 491, "belt-abc12345" ] ] * 2, BeltPanel.workers(NOW).map { |stats| stats.values_at("calls", "issue", "claim") }
  end

  test "a dispatch binding beats the issue guessed from a call, which stays the fallback" do
    BeltPanel.dispatch(dispatch_event, NOW)
    BeltPanel.record(edit("/repo/.agents/worktrees/7/app/a.rb"), NOW)
    BeltPanel.record(call("ruby .agents/scripts/belt.rb show 498"), NOW)
    BeltPanel.record(edit("/repo/.agents/worktrees/7/app/a.rb", id: "a2"), NOW)
    BeltPanel.record(call("ruby .agents/scripts/belt.rb claim 7 --agent belt-def67890 --stage developing", id: "a2"), NOW)
    BeltPanel.record(call("ruby .agents/scripts/belt.rb release 7 --agent belt-other", id: "a2"), NOW)

    assert_equal [ [ 491, "belt-abc12345" ], [ 7, "belt-def67890" ] ], BeltPanel.workers(NOW).map { |stats| stats.values_at("issue", "claim") }
  end

  test "shows a reviewer on its claim from the dispatch alone, with no loose line" do
    BeltPanel.dispatch(dispatch_event, NOW)
    BeltPanel.record(call("gh pr view 501", id: "a1"), NOW)

    active = BeltPanel.activity(board("running" => [ running(491, "reviewing", 1, by: "belt-abc12345") ]), BeltPanel.workers(NOW), NOW)
    assert_equal [ "#491 reviewing" ], active.map { |entry| entry["title"] }
    assert_equal [ "a1", 1 ], active.sole["stats"].values_at("id", "calls")
  end

  test "the newest worker of an issue wins and the older one raises no stall" do
    BeltPanel.record(call("ruby .agents/scripts/belt.rb log 490 oi"), NOW - LIMITS_STALL - 60)
    BeltPanel.record(call("ruby .agents/scripts/belt.rb show 490", id: "a2"), NOW)

    active = BeltPanel.activity(board("running" => [ running(490, "developing", 1) ]), BeltPanel.workers(NOW), NOW)
    assert_equal [ "#490 developing" ], active.map { |entry| entry["title"] }
    assert_equal "a2", active.sole.dig("stats", "id")
    assert_empty active.sole["signals"]
  end

  test "drops the replaced worker of a claim, but not one newer than a stale digest" do
    BeltPanel.dispatch(dispatch_event(id: "a1", issue: 497, claim: "belt-old"), NOW - 3000)
    BeltPanel.dispatch(dispatch_event(id: "a2", issue: 497, claim: "belt-new"), NOW)
    data = board("running" => [ running(497, "developing", 1, by: "belt-new") ])

    list = BeltPanel.workers(NOW, data:)
    assert_equal [ "#497 developing" ], BeltPanel.activity(data, list, NOW).map { |entry| entry["title"] }
    assert_equal [ "a2" ], list.map { |stats| stats["id"] }
    assert_not File.exist?(File.join(@dir, "agents", "a1.json"))

    stale = board("running" => [ running(497, "developing", 60, by: "belt-old") ])
    assert_equal [ "a2" ], BeltPanel.workers(NOW, data: stale).map { |stats| stats["id"] }
  end

  test "composes every section, with no cap on a long queue" do
    long = Array.new(9) { |i| { "issue" => 10 + i, "title" => "Fila #{i}", "url" => "https://x/#{10 + i}", "lane" => "interface" } }
    built = BeltPanel.compose(sample_board("queue" => { "review" => long }), [], "", 60, NOW)
    text = (built[:head] + built[:lines]).map { |line| line.map(&:first).join }

    [ "APRENDIZADO · 5", "PARA VOCÊ · 2", "CI verde · PR #2 · risco baixo", "Qual?", "EM ANDAMENTO · 0", "FILA · 10", "espera #4", "#18   Fila 8  interface" ].each do |piece|
      assert text.any? { |line| line.include?(piece) }, "#{piece} ausente em:\n#{text.join("\n")}"
    end
    assert_empty text.grep(/\+\d+ mais/)
    assert_equal "Belt · 2 para você", built[:title]
  end

  test "separates the queue's stages with a blank line, but not from the section title" do
    review = [ { "issue" => 4, "title" => "Rever", "url" => "https://x/4" } ]
    text = BeltPanel.compose(sample_board("queue" => { "review" => review }), [], "", 60, NOW)[:lines].map { |line| line.map(&:first).join }

    fila = text.index { |line| line.start_with?("FILA ·") }
    assert text[fila + 1].include?("Revisão")
    assert_equal "", text[text.index { |line| line.include?("Espera dependência") } - 1]
  end

  test "navigates every item and hands Enter the url of the selected issue" do
    view = rendered_view

    assert_equal "learn", view.current[:key]
    assert_nil view.press("\r")
    assert_equal "Esta linha não tem link.", view.notice

    view.press("\e[B")
    assert_equal [ :open, "https://x/1" ], view.press("\r")
    assert_equal [ :copy, "pode mergear #1" ], view.press("c")
    assert_equal [ :copy, "devolve #1: " ], view.press("d")

    view.press("G")
    assert_equal "issue:5", view.current[:key]
    view.press("g")
    assert_equal "learn", view.current[:key]
  end

  test "keeps the cursor on the same issue when the list changes under it" do
    view = rendered_view
    view.press("j")
    view.press("j")
    assert_equal "issue:3", view.current[:key]

    data = sample_board
    data["owner"].shift
    view.frame(data, [], "", 80, 24, now: NOW)

    assert_equal "issue:3", view.current[:key]
    assert_equal [ :copy, "#3: " ], view.press("c")
  end

  test "jumps between sections and scrolls to keep the selection on screen" do
    long = Array.new(30) { |i| { "issue" => 100 + i, "title" => "Fila #{i}", "url" => "https://x/#{100 + i}" } }
    data = sample_board("queue" => { "review" => long })
    view = BeltPanel::View.new
    view.frame(data, [], "", 80, 12, now: NOW)

    view.press("\t")
    assert_equal "PARA VOCÊ · 2", view.current[:section]
    view.press("\e[Z")
    assert_equal "APRENDIZADO · 5", view.current[:section]

    view.press("G")
    screen = view.frame(data, [], "", 80, 12, now: NOW)[:screen].join("\n")
    assert_includes screen, "› "
    assert_includes screen, "Depende"
    assert_includes screen, "34/34"
  end

  test "filters as you type by number, title or lane and clears with escape" do
    data = sample_board("queue" => { "review" => [ { "issue" => 4, "title" => "Rever", "url" => "https://x/4", "lane" => "dominio" } ] })
    view = BeltPanel::View.new
    view.frame(data, [], "", 80, 24, now: NOW)

    view.press("/")
    "DOMIN".each_char { |char| assert_nil view.press(char) }
    view.press("\r")
    view.frame(data, [], "", 80, 24, now: NOW)
    assert_equal "issue:4", view.current[:key]
    assert_equal [ :open, "https://x/4" ], view.press("\r")

    view.press("\e")
    view.frame(data, [], "", 80, 24, now: NOW)
    assert_equal "learn", view.current[:key]
  end

  test "quits with q but lets q be typed in the filter" do
    view = rendered_view
    view.press("/")

    assert_nil view.press("q")
    view.press("\r")
    assert_equal :quit, view.press("q")
  end

  test "attention grows with a new decision or a new signal" do
    before = BeltPanel.attention(board, [], NOW)
    after = BeltPanel.attention(sample_board, [], NOW)

    assert_empty before
    assert_equal %w[issue:1 issue:3], after
  end

  test "splits a burst of input into keys and swallows unknown sequences whole" do
    assert_equal [ "\e[B", "\e[B", "\e[B" ], BeltPanel.keys_in("\e[B\e[B\e[B".b)
    assert_equal [ "j", "\e[1;5q", "é" ], BeltPanel.keys_in("j\e[1;5qé".b)
  end

  test "opens only https links" do
    assert_not BeltPanel.open_url("javascript:alert(1)")
    assert_not BeltPanel.open_url("https://x/1 --flag")
  end

  test "wraps to the width without cutting a word or losing its color" do
    lines = BeltPanel.wrap([ [ "uma frase bastante longa para caber", "#111111" ], [ " aqui", "#222222" ] ], 12)

    assert lines.all? { |line| line.sum { |text, _| text.size } <= 12 }
    assert_equal "uma frase bastante longa para caber aqui", lines.map { |line| line.map(&:first).join }.join(" ")
    assert_equal [ "#111111", "#222222" ], lines.flatten(1).map { |seg| seg[1] }.uniq
  end

  test "colors and links only when asked" do
    segment = [ "#1", "#FF0000", true, "http://x" ]

    assert_equal "#1", BeltPanel.paint([ segment ], color: false)
    assert_equal "\e]8;;http://x\e\\\e[1;38;2;255;0;0m#1\e[0m\e]8;;\e\\", BeltPanel.paint([ segment ])
  end

  test "polls on schedule or after a write, and a failure does not retry at once" do
    assert BeltPanel.poll_due?

    FileUtils.touch(File.join(@dir, "attempt"))
    assert_not BeltPanel.poll_due?

    FileUtils.touch(File.join(@dir, "dirty"), mtime: Time.now - 10)
    FileUtils.touch(File.join(@dir, "attempt"), mtime: Time.now - 20)
    assert BeltPanel.poll_due?
  end

  test "only the lock holder gets to poll" do
    BeltPanel.with_poll_lock do |outer|
      assert outer
      BeltPanel.with_poll_lock { |inner| assert_nil inner }
    end
  end

  private

  def call(command, error: nil, id: "a1")
    { agent_id: id, agent_type: "belt-builder", hook_event_name: error ? "PostToolUseFailure" : "PostToolUse", tool_name: "Bash",
      tool_input: { command: }, error: }.compact.to_json
  end

  LIMITS_STALL = BeltPanel::LIMITS[:stall_seconds]

  def dispatch_event(id: "a1", type: "belt-reviewer", description: "#491 review", status: "async_launched", tool: "Agent",
                     issue: nil, claim: "belt-abc12345")
    description = "##{issue} review" if issue
    { session_id: "s", hook_event_name: "PostToolUse", tool_name: tool,
      tool_input: { description:, prompt: "Revise a PR. Agent id: #{claim}. Issue.", subagent_type: type },
      tool_response: { status:, agentId: id, description:, outputFile: "/tmp/x" } }.to_json
  end

  def edit(path, id: "a1")
    { agent_id: id, agent_type: "belt-builder", tool_name: "Edit", tool_input: { file_path: path } }.to_json
  end

  def kinds(stats, now = NOW) = BeltPanel.signals(stats, now).map { |signal| signal["kind"] }

  def running(issue, stage, age_minutes, local: false, by: "w")
    { "issue" => issue, "stage" => stage, "by" => by, "title" => "T#{issue}", "url" => "http://x", "local" => local,
      "since" => Time.at(NOW - (age_minutes * 60)).iso8601 }
  end

  def rendered_view
    BeltPanel::View.new.tap { |view| view.frame(sample_board, [], "", 80, 24, now: NOW) }
  end

  def sample_board(overrides = {})
    board(
      { "owner" => [ { "kind" => "merge", "issue" => 1, "title" => "Merge me", "url" => "https://x/1", "pr" => 2, "checks" => "pass", "would_auto" => "yes", "human_reasons" => [] },
                     { "kind" => "question", "issue" => 3, "title" => "Ask", "url" => "https://x/3", "question" => "Qual?" } ],
        "waiting" => [ { "issue" => 5, "title" => "Depende", "url" => "https://x/5", "blocked_by" => [ 4 ] } ],
        "learn_pending" => 5 }.merge(overrides)
    )
  end

  def board(overrides = {})
    { "at" => Time.at(NOW).iso8601, "owner" => [], "running" => [], "queue" => {}, "waiting" => [], "unfinalized" => [],
      "programs" => [], "learn_pending" => 0 }.merge(overrides)
  end
end
