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

  # What every one-time code input shares; callers add the placeholder, class and any override.
  def code_input_options(**extra)
    { required: true, maxlength: Authentication::OneTimeCode::LENGTH, inputmode: "numeric",
      pattern: "[0-9 ]*", autocomplete: "one-time-code" }.merge(extra)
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
