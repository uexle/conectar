require "test_helper"

class Organizations::PublishModelJobTest < ActiveJob::TestCase
  self.use_transactional_tests = false

  teardown do
    destroy_tenant "schemaalpha", "schemabeta"
    Platform::Organization.delete_all
  end

  test "publishes the model inside the current tenant" do
    provision("schemaalpha")
    model = nil

    Tenancy::Record.with_tenant("schemaalpha") do
      model = Organizations::Project.order(:id).first.models.create!(name: "Customer", identifier: "customers")
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      assert model.publish_later
    end

    perform_enqueued_jobs

    Tenancy::Record.with_tenant("schemaalpha") do
      model.reload
      assert model.publication_published?
      assert Organizations::Model.connection.table_exists?(model.assigned_table_name)
    end
  end

  test "marks error without leaving a half-built table" do
    provision("schemaalpha")

    Tenancy::Record.with_tenant("schemaalpha") do
      model = Organizations::Project.order(:id).first.models.create!(name: "Customer", identifier: "customers")
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      model.update_columns(physical_table_name: "missing_table", publication_status: "publishing")

      assert_not model.apply_publication!
      model.reload
      assert model.publication_error?
      assert_predicate model.publication_error, :present?
      assert_not Organizations::Model.connection.table_exists?("missing_table")
    end
  end

  test "a failed republish leaves the table intact and the model live" do
    provision("schemaalpha")

    Tenancy::Record.with_tenant("schemaalpha") do
      model = Organizations::Project.order(:id).first.models.create!(name: "Customer", identifier: "customers")
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      assert model.publish_later
    end
    perform_enqueued_jobs

    Tenancy::Record.with_tenant("schemaalpha") do
      model = Organizations::Model.find_by!(identifier: "customers")
      Organizations::Model::Entry.for(model).create!(title: "keeps the table non-empty")
      extra = model.model_attributes.create!(name: "Code", identifier: "code", kind: "text")
      assert model.publish_later
      extra.update_columns(required: true)
    end
    perform_enqueued_jobs

    Tenancy::Record.with_tenant("schemaalpha") do
      model = Organizations::Model.find_by!(identifier: "customers")
      assert model.publication_error?
      assert model.live?
      assert_equal %w[ customers ], Organizations::Model.published_identifiers
      assert_not Organizations::Model.connection.column_exists?(model.assigned_table_name, "code")
      assert model.publish_later || model.errors.any?
    end
  end

  test "does not write another tenant sqlite" do
    provision("schemaalpha")
    provision("schemabeta")
    table_name = nil

    Tenancy::Record.with_tenant("schemaalpha") do
      model = Organizations::Project.order(:id).first.models.create!(name: "Customer", identifier: "customers")
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      table_name = model.assigned_table_name
      assert model.publish_later
    end

    perform_enqueued_jobs

    Tenancy::Record.with_tenant("schemabeta") do
      assert_not Organizations::Model.connection.table_exists?(table_name)
      assert_equal 0, Organizations::Model.where(publication_status: "published").count
    end

    Tenancy::Record.with_tenant("schemaalpha") do
      assert Organizations::Model.find_by!(identifier: "customers").publication_published?
      assert Organizations::Model.connection.table_exists?(table_name)
    end
  end

  test "the publication events land in the tenant that ran the job, never in the control plane" do
    provision("schemaalpha")
    Platform::AuditEvent.delete_all

    Tenancy::Record.with_tenant("schemaalpha") do
      Organizations::AuditEvent.delete_all
      model = Organizations::Project.order(:id).first.models.create!(name: "Customer", identifier: "customers")
      model.model_attributes.create!(name: "Title", identifier: "title", kind: "text")
      assert model.publish_later
    end

    perform_enqueued_jobs

    Tenancy::Record.with_tenant("schemaalpha") do
      assert_equal %w[ model.publish_requested model.published ], Organizations::AuditEvent.order(:id).pluck(:action)
      assert_equal "job", Organizations::AuditEvent.find_by!(action: "model.published").source
    end
    assert_empty Platform::AuditEvent.where("action LIKE ?", "model.%")
  end

  private
  def provision(slug)
    user = slug == "schemaalpha" ? platform_users(:one) : platform_users(:two)
    organization = Platform::Organization.register(platform_user: user, name: "Acme", slug:)
    Platform::ProvisionTenantJob.perform_now(organization)
  end
end
