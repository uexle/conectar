require "application_system_test_case"

class TenantRecordsTest < ApplicationSystemTestCase
  self.use_transactional_tests = false

  setup do
    provision_organization(platform_users(:one), "acme")
    Capybara.app_host = "http://acme.conectar.localhost"
    self.default_url_options = { host: "acme.conectar.localhost" }
    @photo = Rails.root.join("tmp/system-photo.png")
    File.binwrite(@photo, mini_png)
    publish_notes
  end

  teardown do
    Capybara.app_host = "http://conectar.localhost"
    self.default_url_options = { host: "conectar.localhost" }
    File.delete(@photo) if @photo.exist?
    destroy_tenant "acme"
    Platform::Organization.delete_all
    ActiveStorage::Attachment.delete_all
    ActiveStorage::Blob.delete_all
  end

  test "creating editing and deleting a published record" do
    sign_in_tenant
    activate "Note"
    assert_selector :link_or_button, "New"
    activate "New"
    assert_field "Title"
    assert_field "Photo"
    fill_labeled "Title", with: "Hello"
    attach_file "Photo", @photo
    submit_main "Create"

    assert_text "Hello"
    assert_text "photo.png"

    activate "Edit"
    assert_button "Save"
    assert_field "Title", with: "Hello"
    fill_labeled "Title", with: "Later"
    submit_main "Save"
    assert_text "Later"

    activate "Delete"
    submit_open_dialog "Delete"
    assert_no_text "Later"
  end

  test "searching, filtering and sorting the grid and opening a record" do
    project = Tenancy::Record.with_tenant("acme") do
      project = Organizations::Project.order(:id).first
      model = project.models.create!(name: "Task", identifier: "tasks")
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      model.model_attributes.create!(name: "Stage", identifier: "stage", kind: "enumeration", enum_values: %w[ todo done ])
      assert model.publish_later
      model.apply_publication!
      tasks = Organizations::Model::Entry.for(model.reload)
      tasks.create!(title: "Alpha", stage: "todo")
      tasks.create!(title: "Beta", stage: "done")
      tasks.create!(title: "Gamma", stage: "todo")
      project
    end

    sign_in_tenant
    visit tenant_records_path(project, "tasks")
    assert_equal %w[ Alpha Beta Gamma ], grid_titles

    find("input[name=q]").send_keys("gam")
    assert_selector "tbody tr", count: 1, text: "Gamma"
    assert_equal "q", evaluate_script("document.activeElement.name")
    find("input[name=q]").send_keys(*([ :backspace ] * 3))
    assert_selector "tbody tr", count: 3

    activate "Add filter"
    activate "Stage: todo"
    assert_selector "[data-filter=stage]", text: "Stage: todo"
    assert_equal %w[ Alpha Gamma ], grid_titles

    activate "Title"
    assert_selector "th[aria-sort=ascending]", text: "Title"
    activate "Title"
    assert_selector "th[aria-sort=descending]", text: "Title"
    assert_equal %w[ Gamma Alpha ], grid_titles

    find("tbody tr", text: "Alpha").click
    assert_current_path %r{\A#{tenant_records_path(project, "tasks")}/\d+\z}
    assert_text "Alpha"
  end

  private
  def publish_notes
    Tenancy::Record.with_tenant("acme") do
      project = Organizations::Project.order(:id).first
      model = project.models.create!(name: "Note", identifier: "notes")
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text", required: true)
      model.model_attributes.create!(name: "Photo", identifier: "photo", kind: "file")
      assert model.publish_later
      model.apply_publication!
    end
  end

  def grid_titles = all("tbody td:nth-child(2)").map(&:text)

  def mini_png
    [ "89504E470D0A1A0A0000000D49484452000000010000000108060000001F15C4890000000A49444154789C63000100000500010D0A2DB40000000049454E44AE426082" ].pack("H*")
  end
end
