require "test_helper"

class TenantHomeHelperTest < ActionView::TestCase
  Person = Struct.new(:first_name)
  Steps = Struct.new(:done_count)
  Item = Organizations::Attention::Item

  test "greets by the hour of the day" do
    ana = Person.new("Ana")

    assert_equal I18n.t("tenant.homes.show.greeting.morning", first_name: "Ana"), tenant_home_greeting(ana, now: Time.zone.local(2026, 11, 18, 5))
    assert_equal I18n.t("tenant.homes.show.greeting.afternoon", first_name: "Ana"), tenant_home_greeting(ana, now: Time.zone.local(2026, 11, 18, 12))
    assert_equal I18n.t("tenant.homes.show.greeting.evening", first_name: "Ana"), tenant_home_greeting(ana, now: Time.zone.local(2026, 11, 18, 4))
  end

  test "the line under it speaks of the return, then of the first steps, then of the environment" do
    organization = Struct.new(:name).new("Acme")

    assert_equal I18n.t("tenant.homes.show.description.return", distance: time_ago_in_words(4.days.ago)), tenant_home_description(organization, since: 4.days.ago, steps: Steps.new(1))
    assert_equal I18n.t("tenant.homes.show.description.first_steps", count: 3), tenant_home_description(organization, steps: Steps.new(2))
    assert_equal I18n.t("tenant.homes.show.description.default", environment: "Acme"), tenant_home_description(organization)
  end

  test "failed e-mails go to the failed e-mails and keep their tone" do
    row = tenant_home_attention_rows([ Item.new(kind: :emails, tone: :warning, count: 2, subject: nil, at: nil) ]).sole

    assert_equal tenant_emails_path(status: [ "failed" ]), row[:href]
    assert_equal :warning, row[:tone]
    assert_equal I18n.t("tenant.homes.attention.emails.title", count: 2), row[:title]
  end

  test "the feed's avatar is the person's name without the e-mail of the label" do
    assert_equal "Ana Silva", send(:tenant_home_actor, Organizations::AuditEvent.new(action: "user.created", category: "user", actor_label: "Ana Silva (ana@example.com)"))
    assert_nil send(:tenant_home_actor, Organizations::AuditEvent.new(action: "user.created", category: "user", actor_label: "system"))
  end
end
