require "test_helper"

class Organizations::Model::PublicationRequiredTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  teardown do
    destroy_tenant "reqorg"
    ActiveStorage::Attachment.delete_all
    ActiveStorage::Blob.delete_all
  end

  test "an optional attribute with no empty record becomes required on publish" do
    seed_tenant

    Tenancy::Record.with_tenant("reqorg") do
      model, code = published_customers
      klass = Organizations::Model::Entry.for(model)
      klass.create!(code: "A")
      assert code.update(required: true)
      assert model.reload.unpublished_changes?
      assert_equal [ "Make Code required" ], Organizations::Model::Publication.new(model).operations.map(&:description)

      assert klass.new.valid?, "the contract only changes after Publish"
      publish(model)

      assert_not column(model, "code").null
      klass = Organizations::Model::Entry.for(model)
      assert klass.new.tap(&:valid?).errors.of_kind?(:code, :blank)
      assert_equal [ "A" ], klass.pluck(:code)
    end
  end

  test "empty records block with the count, text and enumeration count the empty string, boolean only NULL" do
    seed_tenant

    Tenancy::Record.with_tenant("reqorg") do
      model, code = published_customers
      flag = model.model_attributes.create!(name: "Flag", identifier: "flag", kind: "boolean")
      status = model.model_attributes.create!(name: "Status", identifier: "status", kind: "enumeration", enum_values: %w[ open closed ])
      publish(model)
      klass = Organizations::Model::Entry.for(model.reload)
      klass.create!(code: "A", flag: false, status: "open")
      klass.insert!({ code: "", flag: nil, status: "" }.merge(timestamps))
      klass.insert!({ code: nil, flag: false, status: nil }.merge(timestamps))
      [ code, flag, status ].each { |attribute| attribute.update!(required: true) }

      blocks = Organizations::Model::Publication.new(model.reload).blocks
      assert_equal [ :required_blanks ], blocks.map { |block| block[:code] }
      assert_equal 3, blocks.sole[:count]
      assert_equal [ "Code (2)", "Flag (1)", "Status (2)" ], blocks.sole[:sample]
      assert_not model.publish_later
    end
  end

  test "a record in the trash counts as empty" do
    seed_tenant

    Tenancy::Record.with_tenant("reqorg") do
      model, code = published_customers
      klass = Organizations::Model::Entry.for(model)
      klass.create!(code: "A")
      assert klass.create!.discard
      code.update!(required: true)

      block = Organizations::Model::Publication.new(model.reload).blocks.sole
      assert_equal :required_blanks, block[:code]
      assert_equal 1, block[:count]
    end
  end

  test "a backfill value fills the empty ones, applies NOT NULL in one go and never becomes the default" do
    seed_tenant

    Tenancy::Record.with_tenant("reqorg") do
      model, code = published_customers
      points = model.model_attributes.create!(name: "Points", identifier: "points", kind: "integer")
      publish(model)
      klass = Organizations::Model::Entry.for(model.reload)
      klass.create!(code: "A", points: 2)
      klass.insert!({ code: "", points: nil }.merge(timestamps))
      klass.insert!({ code: nil, points: nil }.merge(timestamps))
      code.reload.update!(required: true, backfill_value: "none")
      points.reload.update!(required: true, backfill_value: "0")

      assert_equal [ "Make Code required, filling the empty ones with none", "Make Points required, filling the empty ones with 0" ],
        Organizations::Model::Publication.new(model.reload).operations.map(&:description)
      publish(model)

      klass = Organizations::Model::Entry.for(model)
      assert_equal [ [ "A", 2 ], [ "none", 0 ], [ "none", 0 ] ], klass.order(:id).pluck(:code, :points)
      assert_not column(model, "code").null
      assert_not column(model, "points").null
      assert_nil code.reload.default_value
      assert_nil code.backfill_value, "the value belongs to the request and is dropped once used"
      assert_not model.unpublished_changes?
    end
  end

  test "unique with more than one empty record cannot be filled with a constant, one empty record can" do
    seed_tenant

    Tenancy::Record.with_tenant("reqorg") do
      model = project.models.create!(name: "Customer", identifier: "customers")
      sku = model.model_attributes.create!(name: "Sku", identifier: "sku", kind: "text", unique: true)
      publish(model)
      klass = Organizations::Model::Entry.for(model.reload)
      2.times { klass.create! }
      sku.reload.update!(required: true, backfill_value: "X")

      assert_equal [ :backfill_unique ], Organizations::Model::Publication.new(model.reload).blocks.map { |block| block[:code] }

      klass.order(:id).last.destroy
      assert Organizations::Model::Publication.new(model.reload).valid?
      publish(model)
      assert_equal [ "X" ], Organizations::Model::Entry.for(model).pluck(:sku)
    end
  end

  test "a relation and a file with empty records only pass once completed" do
    seed_tenant

    Tenancy::Record.with_tenant("reqorg") do
      company = project.models.create!(name: "Company", identifier: "companies")
      publish(company)
      model = project.models.create!(name: "Customer", identifier: "customers")
      owner = model.model_attributes.create!(name: "Company", identifier: "company", kind: "relation", cardinality: "n_to_one", related_model: company)
      photo = model.model_attributes.create!(name: "Photo", identifier: "photo", kind: "file")
      publish(model)
      row = Organizations::Model::Entry.for(model.reload).create!
      owner.update!(required: true)
      photo.update!(required: true)

      blocks = Organizations::Model::Publication.new(model.reload).blocks
      assert_equal [ :required_blanks_unfillable ], blocks.map { |block| block[:code] }
      assert_equal [ "Company (1)", "Photo (1)" ], blocks.sole[:sample]

      row.update_columns(company_id: Organizations::Model::Entry.for(company.reload).create!.id)
      row.photo.attach(io: StringIO.new("png"), filename: "p.png", content_type: "image/png")
      assert Organizations::Model::Publication.new(model.reload).valid?
      publish(model)
      assert_not column(model, "company_id").null
    end
  end

  test "an empty record written between the request and the job is caught inside the transaction" do
    seed_tenant

    Tenancy::Record.with_tenant("reqorg") do
      model, code = published_customers
      klass = Organizations::Model::Entry.for(model)
      klass.create!(code: "A")
      code.update!(required: true)
      assert model.publish_later

      klass.insert!({ code: nil }.merge(timestamps))

      assert_not model.apply_publication!
      assert model.reload.publication_error?
      assert column(model, "code").null
      assert_not code.reload.applied_required?
    end
  end

  test "a failure after a backfill rolls the backfill back" do
    seed_tenant

    Tenancy::Record.with_tenant("reqorg") do
      model, code = published_customers
      points = model.model_attributes.create!(name: "Points", identifier: "points", kind: "integer")
      publish(model)
      klass = Organizations::Model::Entry.for(model.reload)
      klass.insert!({ code: nil, points: nil }.merge(timestamps))
      code.reload.update!(required: true, backfill_value: "x")
      points.reload.update!(required: true, backfill_value: "1")
      assert model.publish_later

      operation = Organizations::Model::Publication::RequireAttribute
      original = operation.instance_method(:apply!)
      calls = 0
      operation.define_method(:apply!) do
        calls += 1
        original.bind_call(self)
        raise "forced failure" if calls == 2
      end
      begin
        assert_not model.apply_publication!
      ensure
        operation.define_method(:apply!, original)
      end

      assert_equal [ [ nil, nil ] ], klass.pluck(:code, :points)
      assert column(model, "code").null
      assert column(model, "points").null
    end
  end

  test "a new required attribute on an empty table is allowed with no default and ends NOT NULL" do
    seed_tenant

    Tenancy::Record.with_tenant("reqorg") do
      model, = published_customers
      model.model_attributes.create!(name: "Region", identifier: "region", kind: "text", required: true)
      photo = model.model_attributes.create!(name: "Photo", identifier: "photo", kind: "file", required: true)
      publish(model.reload)

      assert_not column(model, "region").null
      assert photo.reload.applied?
      assert Organizations::Model::Entry.for(model).new.tap(&:valid?).errors.of_kind?(:region, :blank)
    end
  end

  test "a new required attribute on a table with records takes the default for the existing rows" do
    seed_tenant

    Tenancy::Record.with_tenant("reqorg") do
      model, = published_customers
      klass = Organizations::Model::Entry.for(model)
      2.times { |index| klass.create!(code: "C#{index}") }
      model.model_attributes.create!(name: "Points", identifier: "points", kind: "integer", required: true, default_value: "5")
      model.model_attributes.create!(name: "Active", identifier: "active", kind: "boolean", required: true, default_value: "true")
      publish(model.reload)

      klass = Organizations::Model::Entry.for(model)
      assert_equal [ [ 5, true ], [ 5, true ] ], klass.order(:id).pluck(:points, :active)
      assert_not column(model, "points").null
      assert_equal 5, klass.new_with_defaults.points
    end
  end

  test "a new required attribute that cannot be filled is refused with the reason while records exist" do
    seed_tenant

    Tenancy::Record.with_tenant("reqorg") do
      company = project.models.create!(name: "Company", identifier: "companies")
      publish(company)
      model, = published_customers
      Organizations::Model::Entry.for(model).create!(code: "A")
      model.model_attributes.create!(name: "Owner", identifier: "owner", kind: "relation", cardinality: "n_to_one", related_model: company, required: true)
      model.model_attributes.create!(name: "Photo", identifier: "photo", kind: "file", required: true)
      model.model_attributes.create!(name: "Sku", identifier: "sku", kind: "text", unique: true, required: true)
      model.model_attributes.create!(name: "Moment", identifier: "moment", kind: "datetime", required: true)
      model.model_attributes.create!(name: "Label", identifier: "label", kind: "text", required: true)

      codes = Organizations::Model::Publication.new(model.reload).blocks.to_h { |block| [ block[:code], block[:sample] ] }
      assert_equal [ "Owner (1)", "Moment (1)", "Photo (1)" ], codes[:required_new_unfillable]
      assert_equal [ "Sku (1)" ], codes[:required_new_unique]
      assert_equal [ "Label (1)" ], codes[:required_new_needs_default]
    end
  end

  private
  def seed_tenant
    creator = platform_users(:one)
    Tenancy::Record.create_tenant("reqorg") do
      Organizations::Seed.call(
        email: creator.email,
        first_name: creator.first_name,
        last_name: creator.last_name,
        password_digest: creator.password_digest,
        project_name: "Req Org"
      )
    end
  end

  def project = Organizations::Project.order(:id).first

  def published_customers
    model = project.models.create!(name: "Customer", identifier: "customers")
    code = model.model_attributes.create!(name: "Code", identifier: "code", kind: "text")
    publish(model)
    [ model.reload, code ]
  end

  def publish(model)
    assert model.publish_later
    model.apply_publication!
    model.reload
    assert model.publication_published?
  end

  def column(model, name)
    Organizations::Model.connection.columns(model.assigned_table_name).find { |candidate| candidate.name == name }
  end

  def timestamps = { created_at: Time.current, updated_at: Time.current }
end
