module Landing
  class ModelDiagram < ViewComponent::Base
    ORDER_FIELDS = {
      code: [ "text-aa", "text" ], customer: [ "arrow-up-right", "relation" ],
      status: [ "list", "enum" ], date: [ "calendar-blank", "date" ],
      total: [ "hash", "money" ], invoice: [ "paperclip", "file" ]
    }.freeze
    CUSTOMER_FIELDS = { name: "text", tax_id: "CPF/CNPJ", postal_code: "CEP", phone: "phone" }.freeze
    CARD = "relative min-w-0 self-start overflow-hidden rounded-ui-lg border border-ui-border bg-ui-surface shadow-ui-1"
    FIELD = "flex min-h-5 flex-wrap items-center justify-between gap-x-1 px-2 text-[11px]/[14px] lg:min-h-6 lg:py-1 lg:text-xs/tight"

    def initialize(published:)
      @published = published
    end

    private

    def field_type(key)
      t("landing.mock.types.#{key}", default: key)
    end
  end
end
