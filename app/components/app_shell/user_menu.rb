class AppShell
  # The person at the foot of the sidebar: name and role, and a menu with the account and log out.
  class UserMenu < ViewComponent::Base
    TRIGGER = "flex h-12 w-full items-center gap-2 rounded-ui-md px-2 text-left transition-colors duration-[120ms] ease-ui hover:bg-ui-muted " \
              "group-data-[collapsed=true]/side:size-10 group-data-[collapsed=true]/side:justify-center group-data-[collapsed=true]/side:px-0 #{Ui::Base::FOCUS_RING}"

    def initialize(account:)
      @account = account
      @uid = "account-menu-#{SecureRandom.hex(4)}"
    end

    private

    def panel_id = "#{@uid}-panel"
  end
end
