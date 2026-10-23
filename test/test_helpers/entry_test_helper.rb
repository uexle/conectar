# Cenário dos testes de `Organizations::Model::Entry` e dos seus concerns: o tenant `modelorg` (e
# `otherorg`), modelos publicados e um leitor. Incluído só nesses testes; o teardown fica em cada um.
module EntryTestHelper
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
    relation = doctors.model_attributes.new(
      name: "Patients", identifier: "patients", kind: "relation",
      cardinality: "n_to_n", related_model: patients
    )
    assert relation.save_with_junction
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
