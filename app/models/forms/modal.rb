module Forms::Modal
  extend ActiveSupport::Concern

  included do
    class_attribute :modal_fields, instance_accessor: false, default: [].freeze
  end

  class_methods do
    def created_from_modal(*fields)
      self.modal_fields = fields.flatten.map(&:to_s)
    end

    def modal?
      modal_fields.present?
    end
  end
end
