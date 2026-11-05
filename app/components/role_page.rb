# The role's own page (P7, P8): the name as the title, who the role is for, the actions on the
# title's line (what changed, discard, save), the sentences of what the role will do, the content
# (the PermissionMatrix) and, from `xl`, the ContextRail with its shortcuts. The form is the
# `permission-matrix` controller's: the profiles, the count, the preview and the shortcuts live there.
# Without `editable:` the name is a title and there is nothing to save. `groups:` the names the
# actor reads, `hidden_groups:` how many it does not; `delete_url:` only for who may delete.
class RolePage < ViewComponent::Base
  NAME = "w-full min-w-0 truncate rounded-ui-md bg-transparent px-1 -mx-1 text-ui-page font-semibold text-ui-text " \
         "placeholder:text-ui-text-3 aria-invalid:text-ui-danger #{Ui::Base::FOCUS_RING}"
  TITLE = "text-ui-page font-semibold text-ui-text"

  renders_one :summary

  def initialize(role:, form_url:, list_url:, preview_url:, groups:, hidden_groups:, people_count:, editable:, delete_url: nil, platform: false, protected: false)
    @role = role
    @form_url = form_url
    @list_url = list_url
    @preview_url = preview_url
    @groups = groups
    @hidden_groups = hidden_groups
    @people_count = people_count
    @editable = editable
    @delete_url = delete_url
    @platform = platform
    @protected = protected
  end

  private

  def name_param = "#{@role.model_name.param_key}[name]"

  def labels
    profiles = PermissionMatrix::PROFILES.keys + [ "custom" ]
    profiles.to_h { |profile| [ profile, t("permission_matrix.profiles.#{profile}") ] }.merge(
      no_changes: t("role_page.no_changes"), one_change: t("role_page.one_change"), many_changes: t("role_page.many_changes", count: "%{count}")
    )
  end

  def shortcuts
    keys = @platform ? [] : [ { keys: "1–5", label: t("role_page.shortcuts.profile") } ]
    keys + [ { keys: "⌘ S", label: t("role_page.shortcuts.save") }, { keys: "Esc", label: t("role_page.shortcuts.discard") } ]
  end
end
