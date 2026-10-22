# Cenário dos testes de `Organizations::ModelAttribute` e dos seus concerns: o tenant `modelorg`, o
# primeiro projeto e a publicação de um modelo. Incluído só nesses testes; o teardown fica em cada um.
module ModelAttributeTestHelper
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

  def publish(model)
    assert model.publish_later
    model.apply_publication!
    model.reload
    assert model.publication_published?
  end

  def project
    Organizations::Project.order(:id).first
  end
end
