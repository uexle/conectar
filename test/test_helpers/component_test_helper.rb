# For ViewComponent::TestCase. Every Ui:: primitive has a preview with the same six scenarios,
# in this order, so Lookbook looks the same for all of them.
module ComponentTestHelper
  PREVIEW_SCENARIOS = %w[default empty loading error disabled dark].freeze

  # Fails unless the preview has exactly the six scenarios in order and each one renders.
  def assert_preview_scenarios(preview_class)
    # Ruby does not list methods in definition order; the source line does.
    scenarios = preview_class.public_instance_methods(false).sort_by { |name| preview_class.instance_method(name).source_location.last }.map(&:to_s)
    assert_equal PREVIEW_SCENARIOS, scenarios, "#{preview_class} scenarios"

    scenarios.each do |scenario|
      render_preview(scenario, from: preview_class)
    end
  end
end
