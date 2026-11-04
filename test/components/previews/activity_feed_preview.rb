class ActivityFeedPreview < ViewComponent::Preview
  def default
    now = Time.current
    rows = [ { id: 2, at: now, actor: "Ana Lima", text: "Ana Lima changed the permissions of Sales", source: "web", outcome: "success", outcome_label: "Success", tone: :success, url: "/audit?record=2" },
             { id: 1, at: now - 1.day, actor: "System", text: "System was denied access", source: "api", outcome: "denied", outcome_label: "Denied", tone: :warning, url: "/audit?record=1" } ]
    render ActivityFeed.new(rows:, current: 2)
  end

  def emails
    render ActivityFeed.new(rows: [ { id: 1, at: Time.current, text: "ana@example.com · Reset your password", source: "PasswordsMailer#reset", outcome: "failed", outcome_label: "Failed", tone: :danger, url: "/emails?record=1" } ])
  end

  def empty = render ActivityFeed.new(rows: [])
  def loading = render ActivityFeed.new(rows: [], state: :loading)
  def error = render ActivityFeed.new(rows: [], state: :error, retry_url: "/audit")
end
