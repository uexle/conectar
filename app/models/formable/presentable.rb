module Formable::Presentable
  extend ActiveSupport::Concern

  included do
    class_attribute :show_attributes, instance_accessor: false
  end

  class_methods do
    def shown_by(*attributes)
      self.show_attributes = attributes.flatten.map(&:to_s)
    end

    def show_attribute_names
      show_attributes || []
    end
  end
end
