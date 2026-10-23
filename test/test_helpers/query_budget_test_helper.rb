# Cenário fixo dos orçamentos de consultas (`assert_queries_count`) das telas de registros, acesso e
# API. A contagem é exata e de propósito: a medição é determinística, e uma melhoria também quebra o
# teste, para que a PR que reduz consultas (R1/R2) registre o número novo e prove o ganho.
# No pedido, o cache de SQL do Rails já não conta uma consulta idêntica repetida; só conta o que muda
# de SQL ou vem depois de uma escrita.
# Os identificadores têm prefixo próprio: a classe de `Entry.for` vive no processo (tenant + tabela) e
# só acumula associações, então um `doctors` com outra forma noutro teste herdaria a deste cenário.
module QueryBudgetTestHelper
  # Doctor com 1 texto, 1 N:1 (customer) e 1 N:N (patients).
  def publish_budget_models(project)
    customers = publish_budget_model(project.models.create!(name: "Customer", identifier: "budget_customers"))
    patients = publish_budget_model(project.models.create!(name: "Patient", identifier: "budget_patients"))
    doctors = project.models.create!(name: "Doctor", identifier: "budget_doctors")
    doctors.model_attributes.create!(name: "Name", identifier: "name", kind: "text")
    doctors.model_attributes.create!(
      name: "Customer", identifier: "customer", kind: "relation",
      cardinality: "n_to_one", related_model: customers
    )
    assert doctors.model_attributes.new(
      name: "Patients", identifier: "patients", kind: "relation",
      cardinality: "n_to_n", related_model: patients
    ).save_with_junction
    publish_budget_model(doctors)
  end

  # Surgeon: a forma do doctor com uma segunda N:N (clients → customers). Depois de `publish_budget_models`.
  def publish_budget_surgeons(project)
    customers = project.models.find_by!(identifier: "budget_customers")
    patients = project.models.find_by!(identifier: "budget_patients")
    surgeons = project.models.create!(name: "Surgeon", identifier: "budget_surgeons")
    surgeons.model_attributes.create!(name: "Name", identifier: "name", kind: "text")
    surgeons.model_attributes.create!(
      name: "Customer", identifier: "customer", kind: "relation",
      cardinality: "n_to_one", related_model: customers
    )
    assert surgeons.model_attributes.new(
      name: "Patients", identifier: "patients", kind: "relation",
      cardinality: "n_to_n", related_model: patients
    ).save_with_junction
    assert surgeons.model_attributes.new(
      name: "Clients", identifier: "clients", kind: "relation",
      cardinality: "n_to_n", related_model: customers
    ).save_with_junction
    publish_budget_model(surgeons)
  end

  # Cada doctor com o seu customer e 2 registros em cada N:N; devolve os ids criados.
  def seed_budget_doctors(project, count, identifier: "budget_doctors")
    entry = ->(model) { Organizations::Model::Entry.for(model) }
    customers = entry.(project.models.find_by!(identifier: "budget_customers"))
    doctors = entry.(project.models.find_by!(identifier:))
    actor = Organizations::User.order(:id).first
    Array.new(count) do |index|
      doctor = doctors.create!(name: "Doctor #{index}", customer_id: customers.create!.id)
      doctors.link_rules.each do |rule|
        linked = entry.(Organizations::Model.find(rule[:related_model_id]))
        doctor.replace_links!(rule, [ linked.create!.id, linked.create!.id ], actor:)
      end
      doctor.id
    end
  end

  # Cada usuário no seu grupo, com o seu papel e uma permissão; o plano standard tira o teto do free.
  def seed_budget_members(count)
    Platform::Organization.find_by!(slug: Tenancy::Record.current_tenant).update!(plan: "standard")
    Array.new(count) do
      suffix = SecureRandom.hex(4)
      role = Organizations::Role.create!(name: "Budget #{suffix}")
      role.permissions.create!(project: "*", resource: "projects", action: "read", scope: "all")
      group = Organizations::Group.create!(name: "Budget #{suffix}")
      group.group_roles.create!(role:)
      user = Organizations::User.create!(
        first_name: "Budget", last_name: suffix, email: "budget-#{suffix}@example.com",
        password: "password", skip_default_group: true
      )
      user.memberships.create!(group:)
    end
  end

  private
    def publish_budget_model(model)
      assert model.publish_later
      model.apply_publication!
      model.reload
    end
end

ActiveSupport.on_load(:action_dispatch_integration_test) do
  include QueryBudgetTestHelper
end
