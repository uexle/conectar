module Formable::Presentable
  extend ActiveSupport::Concern

  included do
    class_attribute :show_attributes, instance_accessor: false
    class_attribute :editable_attributes, instance_accessor: false, default: [].freeze
    class_attribute :created_with_attributes, instance_accessor: false, default: [].freeze
  end

  class_methods do
    def shown_by(*attributes)
      self.show_attributes = attributes.flatten.map(&:to_s)
    end

    def edited_by(*attributes)
      names = attributes.flatten.map(&:to_s)
      missing = names - show_attribute_names
      raise ArgumentError, "#{name} edited_by includes #{missing.join(", ")} not in shown_by" if missing.any?

      self.editable_attributes = names
    end

    def created_with(*attributes)
      self.created_with_attributes = attributes.flatten.map(&:to_s)
    end

    def show_attribute_names
      show_attributes || []
    end

    def editable_attribute_names
      editable_attributes || []
    end

    def created_with_attribute_names
      created_with_attributes || []
    end

    def created_with?
      created_with_attribute_names.any?
    end
  end
end
