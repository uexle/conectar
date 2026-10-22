# Cenário fixo dos orçamentos de consultas (`assert_queries_count`) das telas de registros, acesso e
# API. A contagem é exata e de propósito: a medição é determinística, e uma melhoria também quebra o
# teste, para que a PR que reduz consultas (R1/R2) registre o número novo e prove o ganho.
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
    doctors.model_attributes.create!(
      name: "Patients", identifier: "patients", kind: "relation",
      cardinality: "n_to_n", related_model: patients
    )
    publish_budget_model(doctors)
  end

  # Cada doctor com o seu customer e 2 patients; devolve os ids criados.
  def seed_budget_doctors(project, count)
    entry = ->(identifier) { Organizations::Model::Entry.for(project.models.find_by!(identifier:)) }
    customers, patients, doctors = entry.("budget_customers"), entry.("budget_patients"), entry.("budget_doctors")
    actor = Organizations::User.order(:id).first
    Array.new(count) do |index|
      doctor = doctors.create!(name: "Doctor #{index}", customer_id: customers.create!.id)
      doctor.replace_links!(doctors.link_rules.first, [ patients.create!.id, patients.create!.id ], actor:)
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
