require "test_helper"

class Organizations::Model::Entry::AttachmentAccessTest < ActiveSupport::TestCase
  include EntryTestHelper

  self.use_transactional_tests = false

  teardown do
    destroy_tenant "modelorg", "otherorg", "fileorg"
    Platform::Organization.where(slug: %w[ modelorg otherorg fileorg ]).delete_all
    ActiveStorage::Attachment.delete_all
    ActiveStorage::Blob.delete_all
  end

  test "attachment_read_status is ok for a reader of the record and forbidden without read on the model" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      assets = publish_photos
      row = Organizations::Model::Entry.for(assets).new
      row.photo.attach(io: StringIO.new(mini_png), filename: "photo.png", content_type: "image/png")
      assert row.save
      outsider = Organizations::User.create!(
        first_name: "Out", last_name: "Sider", email: "outsider@example.com", password: "password",
        skip_default_group: true
      )

      assert_equal :ok, Organizations::Model::Entry.attachment_read_status(reader(assets), row.photo.blob)
      assert_equal :forbidden, Organizations::Model::Entry.attachment_read_status(outsider, row.photo.blob)
    end
  end

  test "attachment_read_status is not found for another tenant's blob and for no user" do
    seed_tenant
    foreign = Tenancy::Record.create_tenant("fileorg") do
      ActiveStorage::Blob.create_and_upload!(io: StringIO.new(mini_png), filename: "other.png", content_type: "image/png")
    end

    Tenancy::Record.with_tenant("modelorg") do
      assets = publish_photos
      row = Organizations::Model::Entry.for(assets).new
      row.photo.attach(io: StringIO.new(mini_png), filename: "photo.png", content_type: "image/png")
      assert row.save
      user = reader(assets)

      assert_equal :not_found, Organizations::Model::Entry.attachment_read_status(user, foreign)
      assert_equal :not_found, Organizations::Model::Entry.attachment_read_status(nil, row.photo.blob)
    end
  end
  test "attachment_read_status is not found while the record is in the trash" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      assets = publish_photos
      row = Organizations::Model::Entry.for(assets).new
      row.photo.attach(io: StringIO.new(mini_png), filename: "photo.png", content_type: "image/png")
      assert row.save
      user = reader(assets)
      assert row.discard

      assert_equal :not_found, Organizations::Model::Entry.attachment_read_status(user, row.photo.blob)
      assert row.restore
      assert_equal :ok, Organizations::Model::Entry.attachment_read_status(user, row.photo.blob)
    end
  end
end
