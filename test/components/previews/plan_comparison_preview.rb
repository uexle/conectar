# The plans table of the portal (D14) in its three states.
class PlanComparisonPreview < ViewComponent::Preview
  # The environment is on the Test plan.
  def on_test = render(PlanComparison.new(current: "test"))

  # No environment yet: Test carries the button that starts one.
  def without_environment = render(PlanComparison.new(create_path: "#create"))

  # The environment is on the Standard plan: nothing left to request.
  def on_standard = render(PlanComparison.new(current: "standard"))
end
