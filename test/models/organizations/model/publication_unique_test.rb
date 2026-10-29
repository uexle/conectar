require "test_helper"

class Organizations::Model::PublicationUniqueTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  teardown { destroy_tenant "uniqorg", "uniqother" }

  test "an attribute with no repeated value becomes unique and the index is created on publish" do
    seed_tenant("uniqorg")

    Tenancy::Record.with_tenant("uniqorg") do
      model, code = published_customers
      klass = Organizations::Model::Entry.for(model)
      %w[ A B ].each { |value| klass.create!(code: value) }
      2.times { klass.create! }
      assert code.update(unique: true)
      assert model.reload.unpublished_changes?
      assert_equal [ "Make Code unique" ], Organizations::Model::Publication.new(model).operations.map(&:description)
      assert klass.new(code: "A").valid?, "the contract only changes after Publish"

      publish(model)

      assert unique_index?(model, "code")
      assert_not code.reload.shape_pending?
      klass = Organizations::Model::Entry.for(model)
      assert klass.new(code: "A").tap(&:valid?).errors.of_kind?(:code, :taken)
      assert klass.new(code: "C").valid?
    end
  end

  test "repeated values block with the groups, the records they touch and at most ten samples" do
    seed_tenant("uniqorg")

    Tenancy::Record.with_tenant("uniqorg") do
      model, code = published_customers
      klass = Organizations::Model::Entry.for(model)
      12.times { |index| 2.times { klass.create!(code: "V#{format('%02d', index)}") } }
      klass.create!(code: "A")
      klass.create!(code: "A")
      klass.create!(code: "A")
      2.times { klass.create! }
      2.times { klass.insert!({ code: "", created_at: Time.current, updated_at: Time.current }) }
      code.update!(unique: true)

      block = Organizations::Model::Publication.new(model.reload).blocks.sole
      assert_equal :duplicate_values, block[:code]
      assert_equal 13, block[:count]
      assert_equal 27, block[:records], "NULL and the empty string are blank, not a repeated value"
      assert_equal 10, block[:sample].size
      assert_equal "Code: A (3)", block[:sample].first
      assert_match(/13 values are repeated in 27 records/, Organizations::Model::Publication.new(model).error_message)
      assert_not model.publish_later
      assert_not unique_index?(model, "code")
    end
  end

  test "records in the trash count as repeated values and as a repeated key" do
    seed_tenant("uniqorg")

    Tenancy::Record.with_tenant("uniqorg") do
      model, code = published_customers
      company = model.model_attributes.create!(name: "Company", identifier: "company", kind: "text")
      publish(model)
      klass = Organizations::Model::Entry.for(model.reload)
      klass.create!(code: "A", company: "Acme")
      assert klass.create!(code: "A", company: "Acme").discard
      code.update!(unique: true)
      model.unique_keys.create!(attribute_ids: [ company.id, code.id ])

      assert_equal %i[ duplicate_values duplicate_keys ], Organizations::Model::Publication.new(model.reload).blocks.map { |block| block[:code] }
      assert_not model.publish_later
    end
  end

  test "the empty string becomes NULL in the same transaction and new records write NULL" do
    seed_tenant("uniqorg")

    Tenancy::Record.with_tenant("uniqorg") do
      model, code = published_customers
      klass = Organizations::Model::Entry.for(model)
      2.times { klass.insert!({ code: "", created_at: Time.current, updated_at: Time.current }) }
      klass.create!(code: "A")
      code.update!(unique: true)
      publish(model)

      klass = Organizations::Model::Entry.for(model)
      assert_equal [ nil, nil, "A" ], klass.order(:id).pluck(:code)
      actor = Organizations::User.first
      2.times do
        record = klass.new
        assert record.persist_payload({ "code" => "" }, actor:, create: true, values: :json)
        assert_nil record.reload.code
      end
      form = klass.new
      assert form.persist_payload({ "code" => "" }, actor:, create: true)
      assert_nil form.reload.code
    end
  end

  test "a value repeated between the request and the job is caught inside the transaction and nothing changes" do
    seed_tenant("uniqorg")

    Tenancy::Record.with_tenant("uniqorg") do
      model, code = published_customers
      klass = Organizations::Model::Entry.for(model)
      klass.create!(code: "A")
      klass.insert!({ code: "", created_at: Time.current, updated_at: Time.current })
      code.update!(unique: true)
      assert model.publish_later

      klass.create!(code: "A")

      assert_not model.apply_publication!
      assert model.reload.publication_error?
      assert_not unique_index?(model, "code")
      assert_equal [ "A", "", "A" ], klass.order(:id).pluck(:code), "the blank-to-NULL step was rolled back too"
      assert_not code.reload.applied_unique?
    end
  end

  test "N:1 to 1:1 creates the unique index of the foreign key, and repeated foreign keys block" do
    seed_tenant("uniqorg")

    Tenancy::Record.with_tenant("uniqorg") do
      company = project.models.create!(name: "Company", identifier: "companies")
      publish(company)
      firm = Organizations::Model::Entry.for(company.reload)
      first, second = Array.new(2) { firm.create! }
      model = project.models.create!(name: "Customer", identifier: "customers")
      relation = model.model_attributes.create!(name: "Company", identifier: "company", kind: "relation", cardinality: "n_to_one", related_model: company)
      publish(model)
      klass = Organizations::Model::Entry.for(model.reload)
      2.times { klass.create!(company_id: first.id) }
      klass.create!(company_id: second.id)
      klass.create!

      assert relation.reload.update(cardinality: "one_to_one")
      block = Organizations::Model::Publication.new(model.reload).blocks.sole
      assert_equal [ :duplicate_values, 1, 2 ], [ block[:code], block[:count], block[:records] ]
      assert_equal [ "Company: #{first.id} (2)" ], block[:sample]

      klass.where(company_id: first.id).order(:id).last.destroy
      publish(model.reload)

      assert unique_index?(model, "company_id")
      assert relation.reload.applied_unique?
      assert_equal "one_to_one", relation.applied_cardinality
      klass = Organizations::Model::Entry.for(model)
      assert klass.new(company_id: first.id).tap(&:valid?).errors.of_kind?(:company_id, :taken)
      assert klass.new(company_id: nil).valid?
    end
  end

  test "a failure after the blank-to-NULL step rolls it back" do
    seed_tenant("uniqorg")

    Tenancy::Record.with_tenant("uniqorg") do
      model, code = published_customers
      other = model.model_attributes.create!(name: "Other", identifier: "other", kind: "text")
      publish(model)
      klass = Organizations::Model::Entry.for(model.reload)
      klass.insert!({ code: "", other: "", created_at: Time.current, updated_at: Time.current })
      code.update!(unique: true)
      other.update!(unique: true)
      assert model.publish_later

      operation = Organizations::Model::Publication::CreateUniqueIndex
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

      assert_equal [ [ "", "" ] ], klass.pluck(:code, :other)
      assert_not unique_index?(model, "code")
      assert_not unique_index?(model, "other")
    end
  end

  test "another tenant's repeated values do not block this one" do
    seed_tenant("uniqorg")
    seed_tenant("uniqother")

    Tenancy::Record.with_tenant("uniqother") do
      model, code = published_customers
      2.times { Organizations::Model::Entry.for(model).create!(code: "A") }
      code.update!(unique: true)
      assert_equal [ :duplicate_values ], Organizations::Model::Publication.new(model.reload).blocks.map { |block| block[:code] }
    end

    Tenancy::Record.with_tenant("uniqorg") do
      model, code = published_customers
      Organizations::Model::Entry.for(model).create!(code: "A")
      code.update!(unique: true)
      assert Organizations::Model::Publication.new(model.reload).valid?
    end
  end

  private
  def seed_tenant(slug)
    creator = platform_users(:one)
    Tenancy::Record.create_tenant(slug) do
      Organizations::Seed.call(
        email: creator.email,
        first_name: creator.first_name,
        last_name: creator.last_name,
        password_digest: creator.password_digest,
        project_name: "Uniq Org"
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

  def unique_index?(model, column)
    Organizations::Model.connection.indexes(model.assigned_table_name).any? { |index| index.unique && index.columns == [ column ] }
  end
end
