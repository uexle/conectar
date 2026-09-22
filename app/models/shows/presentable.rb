module Shows::Presentable
  extend ActiveSupport::Concern

  included do
    class_attribute :show_attributes, instance_accessor: false
  end

  class_methods do
    def shown_by(*attributes)
      self.show_attributes = attributes.flatten.map(&:to_s)
    end

    def show_attribute_names
      return show_attributes if show_attributes.present?
      return listing_catalog.columns if respond_to?(:listing_catalog) && listing_catalog

      []
    end
  end
end
