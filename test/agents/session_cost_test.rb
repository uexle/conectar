require "test_helper"
require "tmpdir"
require Rails.root.join(".agents/scripts/session_cost")

class SessionCostTest < ActiveSupport::TestCase
  setup do
    @dir = Dir.mktmpdir
    @transcripts = Pathname(@dir)
  end

  teardown { FileUtils.remove_entry(@dir) }

  test "prices tokens at list price and attributes subagents to the parent title" do
    write("main.jsonl", title("Belt"), assistant("r1", "claude-sonnet-5-5", "2026-10-22T10:00:00Z", input: 100, out: 1000, read: 200_000, write1h: 10_000))
    write("main/subagents/agent-a.jsonl", assistant("r2", "claude-opus-5-5", "2026-10-22T10:01:00Z", out: 1_000_000))
    write("main/subagents/agent-a.meta.json", { agentType: "belt-reviewer", model: "opus", effort: "high" }.to_json)

    report = SessionCost.analyze(@dir)

    assert_in_delta 0.0002 + 0.01 + 0.02 + 0.04, report[:cost][:main], 1e-9
    assert_in_delta 20.0, report[:cost][:sub], 1e-9
    assert_in_delta 20.0, report[:sessions]["Belt"][:sub_cost], 1e-9
    assert_equal 1, report[:roles]["belt-reviewer/opus/high"][:runs]
  end

  test "counts a request copied into a resumed session once" do
    row = assistant("r1", "claude-sonnet-5-5", "2026-10-22T10:00:00Z", out: 1_000_000)
    write("a.jsonl", title("Old"), row)
    write("b.jsonl", title("Resumed"), row)

    report = SessionCost.analyze(@dir)

    assert_in_delta 10.0, report[:total], 1e-9
    assert_equal 1, report[:duplicates]
  end

  test "reports models missing from the price table instead of costing them as zero" do
    write("a.jsonl", assistant("r1", "claude-unknown-9", "2026-10-22T10:00:00Z", out: 1_000_000))

    report = SessionCost.analyze(@dir)

    assert_equal 0.0, report[:total]
    assert_equal({ "claude-unknown-9" => 1 }, report[:unpriced])
  end

  test "flags a cache rebuild after an hour idle and requests over the ceiling" do
    write("a.jsonl",
      assistant("r1", "claude-sonnet-5-5", "2026-10-22T10:00:00Z", read: 300_000),
      assistant("r2", "claude-sonnet-5-5", "2026-10-22T12:00:00Z", write1h: 300_000))

    report = SessionCost.analyze(@dir)

    assert_equal 1, report[:rebuilds][:count]
    assert_equal 1, report[:rebuilds][:idle_count]
    assert_equal 2, report[:over_ceiling]
    assert_equal 2, report[:buckets]["200-400k"][:requests]
  end

  private

  def write(name, *lines)
    path = @transcripts.join(name)
    FileUtils.mkdir_p(path.dirname)
    path.write(lines.join("\n") + "\n")
  end

  def title(text)
    { type: "custom-title", customTitle: text }.to_json
  end

  def assistant(id, model, time, input: 0, out: 0, read: 0, write1h: 0)
    usage = { input_tokens: input, output_tokens: out, cache_read_input_tokens: read,
              cache_creation_input_tokens: write1h, cache_creation: { ephemeral_1h_input_tokens: write1h, ephemeral_5m_input_tokens: 0 } }
    { type: "assistant", requestId: id, timestamp: time, message: { id: "m#{id}", model: model, usage: usage } }.to_json
  end
end
