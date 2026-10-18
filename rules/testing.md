# Testes

Seguir [docs/reference/testing.md](../docs/reference/testing.md). O que deve existir (negativos, banca, API): [docs/product/behavior.md](../docs/product/behavior.md) § Testes.

- Espelho 1:1 com `app/` — sem arquivo novo para “outro comportamento” do mesmo unit.
- Model/job = domínio; controller = HTTP/authz/host; system = só jornada da banca.
- Sem chrome cosmético (`assert_select` de layout/daisyUI) nem gêmeos HTML/turbo.
- Fixtures no plano de controle; tenant via `provision_organization`. Sem FactoryBot/RSpec.
