# The one card of every sign-in screen (login, code, sign up, password, reauthentication) on the
# three hosts: lockup above, a title and its supporting line, the form in the body, alternatives
# below "or" and a footer line. The header names where the person is signing in: `environment:`
# (the tenant: initials, name and host) or `admin: true` (the shield and "Administration").
class AuthCard < Ui::Base
  renders_one :alternatives
  renders_one :footer

  def initialize(title:, home_path:, lede: nil, environment: nil, admin: false, **html)
    super(**html)
    raise ArgumentError, "#{self.class.name} needs a title" if title.blank?
    raise ArgumentError, "#{self.class.name}: environment: and admin: are different hosts" if environment && admin
    raise ArgumentError, "#{self.class.name}: environment: needs name: and host:" if environment && (environment[:name].blank? || environment[:host].blank?)

    @title = title
    @home_path = home_path
    @lede = lede.presence
    @environment = environment
    @admin = admin
  end

  private

  def title_id = "#{@html[:id] || "auth-card"}-title"

  def card_attributes
    root_attributes(aria: { labelledby: title_id }, class: "flex w-full flex-col gap-5 rounded-ui-xl border border-ui-border bg-ui-surface p-7 font-ui text-ui-text")
  end
end
