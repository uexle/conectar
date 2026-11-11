# The role's editor (P7, P8): the name as the title, who has the role under it, the actions on the
# title's line (what changed, discard, save), the content (the PermissionMatrix) and, from
# `xl`, the ContextRail with its shortcuts. The form is the `permission-matrix` controller's: the
# profiles, the count and the shortcuts live there. The actions stay on the name's line on a narrow
# screen too, the count only for screen readers there (the summary's badge shows it). Deleting the
# role is on its own page. `holders`: the line under the name. `discard_url`: where
# the editor was opened from (the role's page, or the list with its sheet); `from` keeps it past a 422.
class RolePage < ViewComponent::Base
  NAME = "w-full min-w-0 truncate rounded-ui-md bg-transparent px-1 -mx-1 text-ui-page font-semibold text-ui-text " \
         "placeholder:text-ui-text-3 aria-invalid:text-ui-danger #{Ui::Base::FOCUS_RING} max-sm:min-h-11"

  renders_one :holders

  def initialize(role:, form_url:, discard_url:, from: nil, platform: false)
    @role = role
    @form_url = form_url
    @discard_url = discard_url
    @from = from
    @platform = platform
  end

  private

  def name_param = "#{@role.model_name.param_key}[name]"

  def labels
    profiles = PermissionMatrix::PROFILES.keys + [ "custom" ]
    profiles.to_h { |profile| [ profile, t("permission_matrix.profiles.#{profile}") ] }.merge(
      no_changes: t("role_page.no_changes"), one_change: t("role_page.one_change"), many_changes: t("role_page.many_changes", count: "%{count}"),
      general_none: t("permission_matrix.general_count.zero"), general_one: t("permission_matrix.general_count.one"),
      general_many: t("permission_matrix.general_count.other", count: "%{count}")
    )
  end

  def shortcuts
    keys = @platform ? [] : [ { keys: "1–5", label: t("role_page.shortcuts.profile") } ]
    keys + [ { keys: "⌘ S", label: t("role_page.shortcuts.save") }, { keys: "Esc", label: t("role_page.shortcuts.discard") } ]
  end
end
