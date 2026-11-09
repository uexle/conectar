module AccountHelper
  # Browsers are listed most specific first: Edge and Opera also say Chrome, and Chrome says Safari.
  BROWSERS = {
    /Edg(?:e|A|iOS)?\// => "Edge", /OPR\/|Opera/ => "Opera", /Firefox\/|FxiOS/ => "Firefox",
    /Chrome\/|CriOS/ => "Chrome", /Safari\// => "Safari"
  }.freeze
  SYSTEMS = {
    /Windows/ => "Windows", /Android/ => "Android", /iPhone|iPad|iPod/ => "iOS",
    /Mac OS X|Macintosh/ => "macOS", /CrOS/ => "ChromeOS", /Linux|X11/ => "Linux"
  }.freeze

  # Whose account this is, which the rail says from `xl` up and a note under the title below `sm`.
  def account_about = account_host == :tenant ? t("accounts.rail.account_tenant", environment: account_environment) : t("accounts.rail.account_#{account_host}")

  # The e-mail and, on the tenant, the environment after a 12 px gap in `text-3` (no "·" between them).
  def account_description
    return account_user.email unless account_host == :tenant

    safe_join([ account_user.email, tag.span(t("accounts.show.in_environment", environment: account_environment), class: "ms-2 text-ui-text-3") ], " ")
  end

  # The session's name; the current one after a green dot whose words are left to screen readers.
  def session_label(session, current:)
    return session_device(session) unless current

    safe_join([ render(Ui::Status.new(tone: :success)) { tag.span(t("accounts.sessions.current"), class: "sr-only") }, session_device(session) ], " ")
  end

  # "Chrome on macOS" from the client-supplied User-Agent. Only names from the lists above are ever
  # shown, never the raw header.
  def session_device(session)
    agent = session.user_agent.to_s.first(Authentication::SessionLifecycle::USER_AGENT_LIMIT)
    browser = BROWSERS.find { |pattern, _| agent.match?(pattern) }&.last
    system = SYSTEMS.find { |pattern, _| agent.match?(pattern) }&.last

    if browser && system then t("accounts.sessions.device", browser:, system:)
    else browser || system || t("accounts.sessions.unknown_device")
    end
  end
end
