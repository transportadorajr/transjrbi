module SameTenant
  extend ActiveSupport::Concern

  class_methods do
    def validates_same_tenant(*associations)
      validate do
        associations.each do |association|
          record = public_send(association)
          errors.add(association, :other_tenant) if record && record.tenant_id != tenant_id
        end
      end
    end
  end
end
