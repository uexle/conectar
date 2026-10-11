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
    visit tenant_login_path
    fill_in "Email", with: platform_users(:one).email
    fill_in "Password", with: "password"
    click_on "Log in"

    within("main") { click_on "Note" }
    click_on "New"
    assert_field "Title"
    assert_field "Photo"
    fill_in "Title", with: "Hello"
    attach_file "Photo", @photo
    activate "Create"

    assert_text "Hello"
    assert_text "photo.png"

    activate "Edit"
    assert_button "Save"
    fill_in "Title", with: "Later"
    activate "Save"
    assert_text "Later"

    activate "Delete"
    within "dialog[open]" do
      click_on "Delete"
    end
    assert_no_text "Later"
  end

  private
  def activate(name)
    page.execute_script("arguments[0].click()", find("main").find(:link_or_button, name))
  end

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
