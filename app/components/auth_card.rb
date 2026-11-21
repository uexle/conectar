# Shared authentication composition for the portal, tenant and staff hosts.
class AuthCard < Ui::Base
  renders_one :alternatives
  renders_one :footer

  def initialize(title:, home_path:, lede: nil, environment: nil, admin: false, flow: :sign_in, step: 0, **html)
    super(**html)
    raise ArgumentError, "#{self.class.name} needs a title" if title.blank?
    raise ArgumentError, "#{self.class.name}: environment: and admin: are different hosts" if environment && admin
    raise ArgumentError, "#{self.class.name}: environment: needs name: and host:" if environment && (environment[:name].blank? || environment[:host].blank?)

    @title = title
    @home_path = home_path
    @lede = lede.presence
    @environment = environment
    @admin = admin
    @flow = flow
    @step = step
  end

  private

  def portal? = !@environment && !@admin

  def window
    return :provisioning if @admin
    return :activity if @environment

    @flow == :signup ? :api : :orders
  end

  def title_id = "#{@html[:id] || "auth-card"}-title"

  def card_attributes
    root_attributes(aria: { labelledby: title_id }, class: "auth-form flex w-full min-w-0 flex-col gap-5 font-ui text-ui-text")
  end
end
