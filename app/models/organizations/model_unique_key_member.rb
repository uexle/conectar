class Organizations::ModelUniqueKeyMember < Tenancy::Record
  belongs_to :unique_key, class_name: "Organizations::ModelUniqueKey", inverse_of: :members
  belongs_to :model_attribute, class_name: "Organizations::ModelAttribute", inverse_of: :unique_key_members
end
