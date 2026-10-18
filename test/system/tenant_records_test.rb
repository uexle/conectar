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

  test "sorting after a listing edit keeps the table" do
    Tenancy::Record.with_tenant("acme") do
      model = Organizations::Project.order(:id).first.models.find_by!(identifier: "notes")
      notes = Organizations::Model::Entry.for(model)
      notes.create!(title: "Alpha")
      notes.create!(title: "Beta")
    end

    sign_in_tenant
    activate "Note"
    assert_text "Alpha"
    assert_text "Beta"

    open_listing_row_action "Alpha", "Edit"
    within "dialog[open]" do
      assert_field "Title", with: "Alpha"
      fill_labeled "Title", with: "Alpha later"
    end
    submit_open_dialog "Save"
    assert_text "Alpha later"
    assert_no_text "Content missing"

    page.execute_script("arguments[0].click()", find("button[aria-label='Sort']"))
    descending = find(:link_or_button, "Descending")
    page.execute_script("arguments[0].click()", descending)
    assert_no_text "Content missing"
    assert_text "Alpha later"
    assert_text "Beta"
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

  def mini_png
    [ "89504E470D0A1A0A0000000D49484452000000010000000108060000001F15C4890000000A49444154789C63000100000500010D0A2DB40000000049454E44AE426082" ].pack("H*")
  end
end
