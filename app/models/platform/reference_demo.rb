class Platform::ReferenceDemo
  class ProductJobPending < StandardError; end
  class ProvisioningCooldown < StandardError; end

  ANA = "ana@empresaa.example"
  BRUNO = "bruno@empresab.example"
  SOFIA = "sofia@empresaa.example"
  TIAGO = "tiago@empresaa.example"
  CATEGORY = "categoria_cd34ef"
  TECHNICIAN = "responsavel_ef56ab"
  TICKET = "chamado_ab12cd"
  COMMENT = "comentario_bc78de"
  JUNCTION = "chamado_responsavel_de90ab"
  SCREENSHOT = "captura-demo.png"
  RECORD_ACTIONS = %w[ read create update delete ].freeze

  def self.call(operations_email:, password: nil)
    new(operations_email:, password:).call
  end

  def initialize(operations_email:, password: nil)
    @operations_email = operations_email.to_s.strip.downcase
    @password = password
  end

  def call
    if @operations_email.blank? || @operations_email == Platform::StaffCredentials::DEFAULT_EMAIL
      Rails.logger.warn("[reference_demo] Set the operations email before seeding the demo")
      return
    end

    # Tenant schema creation uses the migration connection. Let the first provision finish
    # before requesting the next one.
    company_a = provision("empresaa", "Empresa A", ANA, "Ana")
    company_b = provision("empresab", "Empresa B", BRUNO, "Bruno")

    if company_a
      Tenancy::Record.with_tenant(company_a.slug) do
        seed_operations_owner
        seed_support_project
      end
    end

    Tenancy::Record.with_tenant(company_b.slug) { seed_operations_owner } if company_b
  end

  private

  def register(slug, name, email, first_name)
    owner = Platform::User.find_by(email:)
    organization = Platform::Organization.find_by(slug:)
    if organization && organization.created_by != owner
      Rails.logger.warn("[reference_demo] #{slug} belongs to another account")
      return
    end
    if organization.nil? && (owner&.organization || Tenancy::Record.tenant_exist?(slug))
      Rails.logger.warn("[reference_demo] #{slug} conflicts with an existing environment")
      return
    end

    owner ||= demo_user(Platform::User, email, first_name)
    return organization if organization && !organization.retry_allowed?

    Platform::Organization.register(platform_user: owner, name:, slug:).tap do |registered|
      raise "Could not register #{slug}" unless registered.persisted? && registered.slug == slug
    end
  end

  def provision(slug, name, email, first_name)
    organization = register(slug, name, email, first_name)
    return unless organization

    organization.reload
    raise ProvisioningCooldown, "#{slug} is waiting for a provisioning retry" if organization.retry_waiting?
    raise ProductJobPending, "#{slug} is awaiting provisioning" unless organization.success?

    organization
  end

  def demo_user(users, email, first_name)
    users.find_or_create_by!(email:) do |user|
      user.first_name = first_name
      user.last_name = "Demonstração"
      user.email_verified_at = Time.current
      user.password = @password || SecureRandom.urlsafe_base64(32)
    end
  end

  def seed_operations_owner
    owners = Organizations::Group.find_by!(identifier: "owners")
    existing = Organizations::User.find_by(email: @operations_email)
    if existing
      unless owners.memberships.exists?(organizations_user_id: existing.id)
        Rails.logger.warn("[reference_demo] Operations email is already in use in #{Tenancy::Record.current_tenant}")
      end
      return
    end

    # The audit event keeps the user label. SQL debug logs would also print that label.
    ActiveRecord::Base.logger.silence(Logger::INFO) do
      Organizations::User.transaction do
        user = Organizations::User.create!(
          email: @operations_email, first_name: "Operação", last_name: "Demonstração",
          email_verified_at: Time.current, skip_default_group: true
        )
        user.memberships.create!(group: owners)
      end
    end
  end

  def seed_support_project
    project = Organizations::Project.find(1)
    project.update!(name: "Suporte") if project.name == "Empresa A"

    category = project.models.find_or_create_by!(identifier: CATEGORY) { |model| model.name = "Categoria" }
    field(category, "nome", "Nome", "text", required: true, unique: true)
    publish(category)

    technician = project.models.find_or_create_by!(identifier: TECHNICIAN) { |model| model.name = "Responsável" }
    field(technician, "nome", "Nome", "text", required: true)
    publish(technician)

    ticket = project.models.find_or_create_by!(identifier: TICKET) do |model|
      model.name = "Chamado"
      model.owned = true
    end
    field(ticket, "titulo", "Título", "text", required: true)
    field(ticket, "descricao", "Descrição", "text")
    field(ticket, "situacao", "Situação", "enumeration", required: true, enum_values: [
      { value: "aberto", color: "info" },
      { value: "em atendimento", color: "warning" },
      { value: "resolvido", color: "success" }
    ])
    field(ticket, "categoria", "Categoria", "relation", required: true, cardinality: "n_to_one", related_model: category)
    field(ticket, "captura_do_erro", "Captura do erro", "file")
    junction = seed_junction(ticket, technician)
    publish(ticket)

    comment = project.models.find_or_create_by!(identifier: COMMENT) { |model| model.name = "Comentário" }
    field(comment, "texto", "Texto", "text", required: true)
    field(comment, "chamado", "Chamado", "relation", required: true, cardinality: "n_to_one", related_model: ticket)
    publish(comment)

    ana = Organizations::User.find_by!(email: ANA)
    sofia = demo_user(Organizations::User, SOFIA, "Sofia")
    tiago = demo_user(Organizations::User, TIAGO, "Tiago")
    seed_access(project, sofia, tiago)

    seed_entries(category, technician, ticket, comment, junction.reload, ana, sofia, tiago)
  end

  def field(model, identifier, name, kind, **options)
    model.model_attributes.find_or_create_by!(identifier:) { |attribute| attribute.assign_attributes(name:, kind:, **options) }
  end

  def seed_junction(ticket, technician)
    Organizations::Model.transaction do
      link = ticket.model_attributes.find_by(identifier: "responsaveis")
      unless link
        link = ticket.model_attributes.build(
          identifier: "responsaveis", name: "Responsáveis", kind: "relation", cardinality: "n_to_n",
          related_model: technician, junction_name: "Atendimento do chamado"
        )
        raise "Could not define the demo junction" unless link.save_with_junction

        link.junction_model.update!(identifier: JUNCTION)
      end
      field(link.junction_model, "papel_no_atendimento", "Papel no atendimento", "text")
      link.junction_model
    end
  end

  def publish(model)
    return if model.reload.publication_published?

    unless model.publication_publishing? || model.publish_later
      raise "Could not request publication of #{model.identifier}"
    end
    raise ProductJobPending, "#{model.identifier} is awaiting publication" unless model.reload.publication_published?
  end

  def seed_access(project, sofia, tiago)
    seed_group(project, sofia, "Solicitante", "Solicitantes", "d3a0f0e1c2b4", "d3a0f0e1c2b5", {
      TICKET => [ RECORD_ACTIONS, "own" ], CATEGORY => [ %w[ read ], "all" ], COMMENT => [ %w[ read create ], "all" ]
    })
    seed_group(project, tiago, "Técnico", "Técnicos", "d3a0f0e1c2b6", "d3a0f0e1c2b7", {
      TICKET => [ RECORD_ACTIONS, "all" ], CATEGORY => [ %w[ read ], "all" ],
      COMMENT => [ RECORD_ACTIONS, "all" ], TECHNICIAN => [ RECORD_ACTIONS, "all" ]
    })
  end

  def seed_group(project, user, role_name, group_name, role_identifier, group_identifier, grants)
    role = Organizations::Role.provision_identifier!(role_identifier, name: role_name)
    role.permissions.find_or_create_by!(project: "*", resource: "api", action: "read", scope: "all")
    grants.each do |resource, (actions, scope)|
      actions.each { |action| role.permissions.find_or_create_by!(project: project.identifier, resource:, action:, scope:) }
    end
    group = Organizations::Group.provision_identifier!(group_identifier, name: group_name)
    group.group_roles.find_or_create_by!(role:)
    user.memberships.find_or_create_by!(group:)
  end

  def seed_entries(category, technician, ticket, comment, junction, ana, sofia, tiago)
    categories = [ "Acesso e senha", "Erro no sistema", "Equipamento" ].map do |name|
      entry(category, ana, { nome: name })
    end
    technicians = [ "Lia Rocha", "Rafael Lima" ].map { |name| entry(technician, ana, { nome: name }) }
    tickets = [
      entry(ticket, ana, { titulo: "Painel de atendimento indisponível" },
        descricao: "O painel não carrega ao abrir a lista de solicitações.", situacao: "em atendimento", categoria_id: categories[1].id),
      entry(ticket, sofia, { titulo: "Não consigo acessar o portal" },
        descricao: "A tela de entrada informa que a sessão expirou.", situacao: "aberto", categoria_id: categories[0].id),
      entry(ticket, sofia, { titulo: "Teclado da recepção sem resposta" },
        descricao: "O teclado falha mesmo depois de reconectar o cabo.", situacao: "aberto", categoria_id: categories[2].id),
      entry(ticket, tiago, { titulo: "Exportação de chamados voltou a funcionar" },
        descricao: "A exportação foi conferida com uma lista de exemplo.", situacao: "resolvido", categoria_id: categories[1].id)
    ]

    attach_screenshot(tickets[0], ana)
    attach_screenshot(tickets[1], sofia)
    entry(comment, ana, { chamado_id: tickets[0].id, texto: "A equipe conseguiu reproduzir o erro no painel." })
    entry(comment, sofia, { chamado_id: tickets[1].id, texto: "O problema continua depois de abrir uma nova janela." })
    entry(comment, tiago, { chamado_id: tickets[3].id, texto: "A planilha gerada foi conferida." })

    entry(junction, ana, { chamado_id: tickets[0].id, responsavel_id: technicians[0].id }, papel_no_atendimento: "principal")
    entry(junction, ana, { chamado_id: tickets[0].id, responsavel_id: technicians[1].id }, papel_no_atendimento: "apoio")
    entry(junction, ana, { chamado_id: tickets[3].id, responsavel_id: technicians[1].id }, papel_no_atendimento: "principal")
  end

  def entry(model, actor, key, **attributes)
    rows = Organizations::Model::Entry.for(model)
    rows.with_discarded.find_by(key) || rows.new.tap do |record|
      raise "Could not write a demo #{model.identifier} record" unless record.persist_payload(key.merge(attributes), actor:, create: true)
    end
  end

  def attach_screenshot(ticket, actor)
    attachment = ticket.captura_do_erro
    return if ticket.discarded_at? || (attachment.attached? && attachment.filename.to_s != SCREENSHOT)
    return if attachment.attached? && attachment.blob.service.exist?(attachment.key)

    File.open(Rails.root.join("db/reference_demo", SCREENSHOT), "rb") do |image|
      if attachment.attached?
        # Active Storage uploads after committing the attachment. A failed upload leaves a
        # reference to the seed blob that can be filled on the next run.
        attachment.blob.upload_without_unfurling(image)
      else
        upload = { io: image, filename: SCREENSHOT, content_type: "image/png" }
        unless ticket.persist_payload({ captura_do_erro: upload }, actor:, create: false)
          raise "Could not attach the demo screenshot"
        end
      end
    end
  end
end
