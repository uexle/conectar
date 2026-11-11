class Staff::HomesController < StaffController
  def show
    @greeting = t(".#{greeting_period}", first_name: current_platform_user.first_name)
    @cards = []
    @cards.concat(organization_cards) if current_platform_user.allow?(:organizations, :read)
    @cards << failed_emails_card if current_platform_user.allow?(:emails, :read)
    @cards << new_users_card if current_platform_user.allow?(:platform_users, :read)
  end

  private
  def greeting_period
    case Time.current.hour
    when 5...12 then :morning
    when 12...18 then :afternoon
    else :evening
    end
  end

  def organization_cards
    tabs = Staff::OrganizationsController::TABS
    creating = tabs.fetch("creating")
    error = tabs.fetch("error")
    counts = Platform::Organization.where(status: creating + error).group(:status).count
    error_count = counts.fetch("error", 0)
    caption = if error_count.positive?
      oldest_error = Platform::Organization.where(status: error).minimum(:updated_at)
      oldest_error ? t(".errors.oldest", distance: helpers.distance_of_time_in_words(oldest_error, Time.current)) : t(".errors.none")
    else
      t(".errors.none")
    end

    [
      StatCard.new(label: t(".errors.label"), count: error_count, caption:,
                   href: staff_organizations_path(tab: "error"), tone: :danger),
      StatCard.new(label: t(".creating.label"), count: counts.values_at(*creating).compact.sum,
                   caption: t(".creating.caption"), href: staff_organizations_path(tab: "creating"), tone: :accent)
    ]
  end

  def failed_emails_card
    count = Platform::MailDelivery.where(status: "failed", created_at: 24.hours.ago..).count
    StatCard.new(label: t(".failed_emails.label"), count:, caption: t(".failed_emails.caption"),
                 href: staff_emails_path(status: [ "failed" ]), tone: :warning)
  end

  def new_users_card
    count = Platform::User.where(created_at: 7.days.ago..).count
    StatCard.new(label: t(".new_users.label"), count:, caption: t(".new_users.caption"),
                 href: staff_users_path, tone: :neutral)
  end
end
