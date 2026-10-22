require "test_helper"

class Organizations::Model::EntryTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  teardown do
    destroy_tenant "modelorg", "otherorg", "fileorg"
    Platform::Organization.where(slug: %w[ modelorg otherorg fileorg ]).delete_all
    ActiveStorage::Attachment.delete_all
    ActiveStorage::Blob.delete_all
  end

  test "maps a published table and persists catalog values" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = publish_notes
      klass = Organizations::Model::Entry.for(model)
      row = klass.new(title: "Hello", status: "open", amount: 3)

      assert_equal "p#{model.project_id}_notes", klass.table_name
      assert_equal "Organizations::Model::Entry::ModelorgP#{model.project_id}Notes", klass.name
      assert_equal "record", klass.model_name.param_key
      assert_equal "Title", klass.human_attribute_name(:title)
      assert row.save
      assert_equal "Hello", klass.find(row.id).title

      model.model_attributes.create!(name: "Notes", identifier: "notes", kind: "text")
      publish(model.reload)
      klass = Organizations::Model::Entry.for(model)
      assert klass.find(row.id).update(notes: "Later")
    end
  end

  test "validates required unique enumeration and integer fields" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = publish_notes
      klass = Organizations::Model::Entry.for(model)
      blank = klass.new
      assert_not blank.valid?
      assert blank.errors.of_kind?(:title, :blank)

      klass.create!(title: "One", status: "open")
      taken = klass.new(title: "One", status: "open")
      assert_not taken.valid?
      assert taken.errors.of_kind?(:title, :taken)

      bad_enum = klass.new(title: "Two", status: "nope")
      assert_not bad_enum.valid?
      assert bad_enum.errors.of_kind?(:status, :inclusion)

      bad_number = klass.new(title: "Two", status: "open", amount: "x")
      assert_not bad_number.valid?
      assert bad_number.errors.of_kind?(:amount, :not_a_number)
    end
  end

  test "visible_to recuts owned rows by own versus all" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      model = publish_notes(owned: true)
      klass = Organizations::Model::Entry.for(model)
      owner = Organizations::User.order(:id).first
      member = reader(model)
      klass.create!(title: "Mine", status: "open", owned_by_id: member.id)
      klass.create!(title: "Theirs", status: "open", owned_by_id: owner.id)

      assert_equal %w[ Mine Theirs ], klass.visible_to(owner, model, action: :read).order(:id).pluck(:title)
      assert_equal %w[ Mine ], klass.visible_to(member, model, action: :read).pluck(:title)
      stranger = Organizations::User.create!(
        first_name: "Out", last_name: "Side", email: "out@example.com", password: "password"
      )
      assert_equal 0, klass.visible_to(stranger, model, action: :read).count
    end
  end

  test "includes a foreign key in the catalog and blocks destroy when referenced" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      customers = publish_named("Customer", "customers")
      orders = project.models.create!(name: "Order", identifier: "orders")
      orders.model_attributes.create!(
        name: "Customer", identifier: "customer", kind: "relation",
        cardinality: "n_to_one", related_model: customers, required: true
      )
      publish(orders)

      customer_class = Organizations::Model::Entry.for(customers.reload)
      order_class = Organizations::Model::Entry.for(orders)
      customer = customer_class.create!
      order = order_class.new(customer_id: customer.id)

      assert_includes order_class.created_with_attribute_names, "customer_id"
      assert_equal customer_class, order_class.reflect_on_association(:customer).klass
      assert_equal customer_class.table_name, order.customer.class.table_name
      refute_equal order_class.table_name, order.customer.class.table_name
      assert order.save
      assert_equal customer.id, order_class.find(order.id).customer_id
      assert_equal customer.id, order_class.find(order.id).customer.id
      assert_not customer.destroy
      assert customer.errors.of_kind?(:base, :restrict_dependent)
      assert customer_class.exists?(customer.id)

      assert order.destroy
      assert customer.destroy
    end
  end

  test "persist_payload silent drops an invisible foreign key and strict rejects it" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      customers = project.models.create!(name: "Customer", identifier: "customers", owned: true)
      publish(customers)
      orders = project.models.create!(name: "Order", identifier: "orders")
      orders.model_attributes.create!(
        name: "Customer", identifier: "customer", kind: "relation",
        cardinality: "n_to_one", related_model: customers, required: true
      )
      publish(orders)

      customer_class = Organizations::Model::Entry.for(customers)
      order_class = Organizations::Model::Entry.for(orders)
      owner = Organizations::User.order(:id).first
      member = reader(customers)
      role = Organizations::Role.create!(name: "Order clerk")
      role.permissions.create!(project: project.identifier, resource: "orders", action: "manage", scope: "own")
      group = Organizations::Group.create!(name: "Order clerks")
      group.group_roles.create!(role:)
      member.memberships.create!(group:)
      hidden = customer_class.create!(owned_by_id: owner.id)

      rejected = order_class.new
      assert_not rejected.persist_payload(
        { "customer" => hidden.id },
        actor: member, create: true, relations: :strict, values: :json
      )
      assert rejected.errors.of_kind?(:customer_id, :invalid)
      assert_equal 0, order_class.count

      dropped = order_class.new
      assert_not dropped.persist_payload(
        { "customer_id" => hidden.id },
        actor: member, create: true, relations: :silent
      )
      assert_not dropped.errors.of_kind?(:customer_id, :invalid)
      assert_equal 0, order_class.count
    end
  end

  test "json persist rejects boolean strings file strings and owned_by_id on patch" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      flags = project.models.create!(name: "Flag", identifier: "flags")
      flags.model_attributes.create!(name: "On", identifier: "on", kind: "boolean")
      publish(flags)
      notes = publish_notes(owned: true)
      assets = publish_photos
      actor = Organizations::User.order(:id).first
      other = reader(notes)

      flag = Organizations::Model::Entry.for(flags).new
      assert_not flag.persist_payload({ "on" => "false" }, actor:, create: true, relations: :strict, values: :json)
      assert flag.errors.of_kind?(:on, :invalid)

      asset = Organizations::Model::Entry.for(assets).new
      assert_not asset.persist_payload({ "photo" => "signed-id" }, actor:, create: true, relations: :strict, values: :json)
      assert asset.errors.of_kind?(:photo, :invalid)

      huge = { "filename" => "huge.png", "content_type" => "image/png", "data" => Base64.strict_encode64("x" * (Organizations::Model::Entry::FILE_MAX_BYTES + 1)) }
      heavy = Organizations::Model::Entry.for(assets).new
      assert_not heavy.persist_payload({ "photo" => huge }, actor:, create: true, relations: :strict, values: :json)
      assert heavy.errors.of_kind?(:photo, :file_too_large)

      klass = Organizations::Model::Entry.for(notes)
      row = klass.create!(title: "Mine", status: "open", owned_by_id: other.id)
      assert row.persist_payload({ "owned_by_id" => actor.id, "title" => "Mine" }, actor: other, create: false, values: :json)
      assert_equal other.id, row.reload.owned_by_id
    end
  end

  test "syncs a many-to-many without extras and skips when the junction has extras" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors, patients, junction, _relation = publish_doctors_patients
      doctor_class = Organizations::Model::Entry.for(doctors)
      patient_class = Organizations::Model::Entry.for(patients)
      junction_class = Organizations::Model::Entry.for(junction)
      actor = Organizations::User.order(:id).first
      doctor = doctor_class.create!
      first_patient = patient_class.create!
      second_patient = patient_class.create!
      rule = doctor_class.link_rules.first
      assert_equal patients, doctor_class.link_target_model(rule)

      this_col, other_col = doctor_class.junction_columns(rule)
      assert doctor.replace_links!(rule, [ first_patient.id, second_patient.id ], actor:)
      assert_equal 2, junction_class.where(this_col => doctor.id).count

      assert doctor.replace_links!(rule, [ first_patient.id ], actor:)
      assert_equal [ first_patient.id ], junction_class.where(this_col => doctor.id).pluck(other_col)

      junction.model_attributes.create!(name: "Starts at", identifier: "starts_at", kind: "datetime")
      publish(junction.reload)
      doctor_class = Organizations::Model::Entry.for(doctors.reload)
      rule = doctor_class.link_rules.first
      assert doctor_class.junction_has_extras?(rule)
      assert_equal junction, doctor_class.link_target_model(rule)
      assert doctor.replace_links!(rule, [ second_patient.id ], actor:)
      assert_equal [ first_patient.id ], Organizations::Model::Entry.for(junction).where(this_col => doctor.id).pluck(other_col)
    end
  end

  test "replace_links keeps targets the actor cannot read" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors, patients, junction, = publish_doctors_patients(owned_patients: true)
      doctor_class = Organizations::Model::Entry.for(doctors)
      patient_class = Organizations::Model::Entry.for(patients)
      junction_class = Organizations::Model::Entry.for(junction)
      owner = Organizations::User.order(:id).first
      member = reader(patients)
      doctor = doctor_class.create!
      visible = patient_class.create!(owned_by_id: member.id)
      hidden = patient_class.create!(owned_by_id: owner.id)
      rule = doctor_class.link_rules.first
      this_col, other_col = doctor_class.junction_columns(rule)

      assert doctor.replace_links!(rule, [ visible.id, hidden.id ], actor: owner)
      assert doctor.replace_links!(rule, [ visible.id ], actor: member)
      assert_equal [ hidden.id, visible.id ].sort, junction_class.where(this_col => doctor.id).pluck(other_col).sort

      assert doctor.remove_links!(rule, [ hidden.id ], actor: member)
      assert_equal [ hidden.id, visible.id ].sort, junction_class.where(this_col => doctor.id).pluck(other_col).sort
    end
  end

  test "linked extras recut owned junction rows" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      doctors, patients, junction, = publish_doctors_patients(owned_doctors: true)
      junction.model_attributes.create!(name: "Starts at", identifier: "starts_at", kind: "datetime")
      publish(junction.reload)

      doctor_class = Organizations::Model::Entry.for(doctors.reload)
      patient_class = Organizations::Model::Entry.for(patients)
      junction_class = Organizations::Model::Entry.for(junction)
      owner = Organizations::User.order(:id).first
      member = reader(junction)
      doctor = doctor_class.create!
      mine = patient_class.create!
      theirs = patient_class.create!
      rule = doctor_class.link_rules.first
      this_col, other_col = doctor_class.junction_columns(rule)
      visible = junction_class.create!(this_col => doctor.id, other_col => mine.id, owned_by_id: member.id)
      hidden = junction_class.create!(this_col => doctor.id, other_col => theirs.id, owned_by_id: owner.id)

      found = doctor_class.linked_choices(rule, actor: member, record: doctor)
      assert_equal [ visible.id ], found.pluck(:id)
      assert_not_includes found.pluck(:id), hidden.id
    end
  end

  test "search_choices limits and filters by id" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      customers = publish_named("Customer", "customers")
      orders = project.models.create!(name: "Order", identifier: "orders")
      orders.model_attributes.create!(
        name: "Customer", identifier: "customer", kind: "relation",
        cardinality: "n_to_one", related_model: customers, required: true
      )
      publish(orders)
      customer_class = Organizations::Model::Entry.for(customers)
      order_class = Organizations::Model::Entry.for(orders)
      actor = Organizations::User.order(:id).first
      first = customer_class.create!
      customer_class.create!
      rule = order_class.catalog_rule_for("customer_id")
      found = order_class.search_choices(rule, actor:, record: order_class.new, q: first.id.to_s)

      assert_equal [ first.id ], found.pluck(:id)
    end
  end

  test "rejects oversized files on the standard plan" do
    Platform::Organization.create!(
      name: "Acme",
      slug: "modelorg",
      created_by: platform_users(:one),
      plan: "standard",
      status: "success"
    )
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      assets = publish_photos
      actor = Organizations::User.order(:id).first
      huge = {
        "filename" => "huge.png",
        "content_type" => "image/png",
        "data" => Base64.strict_encode64("x" * (Organizations::Model::Entry::FILE_MAX_BYTES + 1))
      }
      heavy = Organizations::Model::Entry.for(assets).new

      assert_not heavy.persist_payload({ "photo" => huge }, actor:, create: true, relations: :strict, values: :json)
      assert heavy.errors.of_kind?(:photo, :file_too_large)
    end
  ensure
    Platform::Organization.where(slug: "modelorg").delete_all
  end

  test "attaches a catalog file under the tenant prefix and rejects the rest" do
    seed_tenant
    signed_id = Tenancy::Record.create_tenant("fileorg") do
      ActiveStorage::Blob.create_and_upload!(
        io: StringIO.new(mini_png), filename: "other.png", content_type: "image/png"
      ).signed_id
    end

    Tenancy::Record.with_tenant("modelorg") do
      model = publish_photos(required: true)
      klass = Organizations::Model::Entry.for(model)
      assert_includes klass.created_with_attribute_names, "photo"
      assert_includes klass.file_param_names, "photo"

      blank = klass.new
      assert_not blank.valid?
      assert blank.errors.of_kind?(:photo, :blank)

      stolen = klass.new
      stolen.photo.attach(signed_id)
      assert_not stolen.valid?
      assert stolen.errors.of_kind?(:photo, :invalid)

      typed = klass.new
      typed.photo.attach(io: StringIO.new("hello"), filename: "note.txt", content_type: "text/plain")
      assert_not typed.valid?
      assert typed.errors.of_kind?(:photo, :content_type)

      heavy = klass.new
      blob = ActiveStorage::Blob.create_and_upload!(
        io: StringIO.new(mini_png), filename: "photo.png", content_type: "image/png"
      )
      blob.update_column(:byte_size, 6.megabytes)
      heavy.photo.attach(blob)
      assert_not heavy.valid?
      assert heavy.errors.of_kind?(:photo, :file_too_large)

      row = klass.new
      row.photo.attach(io: StringIO.new(mini_png), filename: "photo.png", content_type: "image/png")
      assert row.save
      assert row.photo.attached?
      assert_equal "image/png", row.photo.content_type
      assert row.photo.blob.key.start_with?("modelorg/")
    end
  end

  test "refuses unpublished models and isolates tenant class names" do
    seed_tenant
    seed_other

    Tenancy::Record.with_tenant("modelorg") do
      draft = project.models.create!(name: "Draft", identifier: "drafts")
      assert_raises(ArgumentError) { Organizations::Model::Entry.for(draft) }

      model = publish_notes
      klass = Organizations::Model::Entry.for(model)
      assert_includes klass.name, "Modelorg"
    end

    Tenancy::Record.with_tenant("otherorg") do
      model = publish_notes
      klass = Organizations::Model::Entry.for(model)
      assert_includes klass.name, "Otherorg"
    end
  end

  test "listing catalog filters enum matches exact integers and counts links" do
    seed_tenant

    Tenancy::Record.with_tenant("modelorg") do
      notes = publish_notes(owned: true)
      klass = Organizations::Model::Entry.for(notes)
      actor = Organizations::User.order(:id).first
      klass.create!(title: "Three", status: "open", amount: 3, owned_by_id: actor.id)
      klass.create!(title: "Thirteen", status: "closed", amount: 13, owned_by_id: actor.id)

      assert_equal %w[ open closed ], klass.listing_catalog.filters["status"]
      assert_equal "enumeration", klass.listing_catalog.rule_for("status")[:kind]
      assert_includes klass.listing_catalog.columns, "owned_by"
      assert_equal "relation", klass.listing_catalog.rule_for("owned_by")[:kind]
      assert_includes klass.listing_catalog.includes, :owned_by
      assert_includes klass.listing_catalog.equals, "id"
      assert_includes klass.listing_catalog.equals, "amount"
      assert_equal %w[ Three ], klass.listing(q: "3").pluck(:title)
      assert_equal %w[ Three ], klass.listing(filter: "open").pluck(:title)

      doctors, patients, = publish_doctors_patients
      doctor_class = Organizations::Model::Entry.for(doctors)
      patient_class = Organizations::Model::Entry.for(patients)
      doctor = doctor_class.create!
      first = patient_class.create!
      second = patient_class.create!
      rule = doctor_class.link_rules.first
      assert doctor.replace_links!(rule, [ first.id, second.id ], actor:)
      assert_includes doctor_class.listing_catalog.columns, "patients"
      assert_not_includes doctor_class.listing_catalog.sorts, "patients"
      assert_equal "n_to_n", doctor_class.listing_catalog.rule_for("patients")[:cardinality]
      assert_equal 2, doctor_class.link_counts_for([ doctor ], rule, actor:)[doctor.id]
    end
  end

  private
  def seed_tenant
    creator = platform_users(:one)
    Tenancy::Record.create_tenant("modelorg") do
      Organizations::Seed.call(
        email: creator.email,
        first_name: creator.first_name,
        last_name: creator.last_name,
        password_digest: creator.password_digest,
        project_name: "Model Org"
      )
    end
  end

  def seed_other
    creator = platform_users(:one)
    Tenancy::Record.create_tenant("otherorg") do
      Organizations::Seed.call(
        email: creator.email,
        first_name: creator.first_name,
        last_name: creator.last_name,
        password_digest: creator.password_digest,
        project_name: "Other Org"
      )
    end
  end

  def project
    Organizations::Project.order(:id).first
  end

  def publish(model)
    assert model.publish_later
    model.apply_publication!
    model.reload
    assert model.publication_published?
    model
  end

  def mini_png
    [ "89504E470D0A1A0A0000000D49484452000000010000000108060000001F15C4890000000A49444154789C63000100000500010D0A2DB40000000049454E44AE426082" ].pack("H*")
  end

  def publish_photos(required: false)
    model = project.models.create!(name: "Asset", identifier: "assets")
    model.model_attributes.create!(name: "Photo", identifier: "photo", kind: "file", required:)
    publish(model)
    model
  end

  def publish_notes(owned: false)
    model = project.models.create!(name: "Note", identifier: "notes", owned:)
    model.model_attributes.create!(name: "Title", identifier: "title", kind: "text", required: true, unique: true)
    model.model_attributes.create!(name: "Status", identifier: "status", kind: "enumeration", enum_values: %w[ open closed ])
    model.model_attributes.create!(name: "Amount", identifier: "amount", kind: "integer")
    publish(model)
    model
  end

  def publish_named(name, identifier)
    model = project.models.create!(name:, identifier:)
    publish(model)
    model
  end

  def publish_doctors_patients(owned_patients: false, owned_doctors: false)
    doctors = project.models.create!(name: "Doctor", identifier: "doctors", owned: owned_doctors)
    patients = project.models.create!(name: "Patient", identifier: "patients", owned: owned_patients)
    publish(patients)
    relation = doctors.model_attributes.create!(
      name: "Patients", identifier: "patients", kind: "relation",
      cardinality: "n_to_n", related_model: patients
    )
    junction = Organizations::Model.find(relation.junction_model_id)
    publish(doctors)
    [ doctors.reload, patients.reload, junction.reload, relation.reload ]
  end

  def reader(model)
    role = Organizations::Role.create!(name: "Note reader")
    role.permissions.create!(
      project: model.project.identifier,
      resource: model.identifier,
      action: "read",
      scope: "own"
    )
    group = Organizations::Group.create!(name: "Note readers")
    group.group_roles.create!(role:)
    user = Organizations::User.create!(
      first_name: "Mem", last_name: "Ber", email: "member@example.com", password: "password",
      skip_default_group: true
    )
    user.memberships.create!(group:)
    user
  end
end
