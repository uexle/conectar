# The role's own page (`/roles/:id`): the name as the title (no underline), who has it, the actions on
# the title's line (delete, then edit last) and what it allows in sentences, with a card for each
# project it gives nothing in; from `xl`, the ContextRail with the shortcuts (E edits, Esc goes back
# to the list) and what the page means. Reading only: the editor is `/roles/:id/edit`. `record-page`
# (Stimulus) takes the shortcuts, as on a record's own page.
class RoleOverview < ViewComponent::Base
  renders_one :actions

  def initialize(role:, audience:, summary:, back_url:, outside: [], editable: false, platform: false)
    @role = role
    @audience = audience
    @summary = summary
    @back_url = back_url
    @outside = outside
    @editable = editable
    @platform = platform
  end

  private

  def shortcuts
    [ ({ keys: "E", label: t("role_page.shortcuts.edit") } if @editable), { keys: "Esc", label: t("role_page.shortcuts.back") } ].compact
  end
end
