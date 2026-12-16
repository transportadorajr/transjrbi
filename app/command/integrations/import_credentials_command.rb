module Integrations
  class ImportCredentialsCommand
    LEGACY_TENANT_COLUMNS = %i[atua_url atua_device_token atua_device_hash].freeze

    class << self
      def call(tenant)
        new(tenant).call
      end
    end

    def initialize(tenant)
      @tenant = tenant
    end

    def call
      import_atua
      import_whatsapp
      import_tomtom
    end

    private

    attr_reader :tenant

    def import_atua
      return if Atua::Account.exists?(tenant:)

      credentials = credential(:atua)
      attributes = {
        url: legacy_tenant_values[:atua_url].presence || credentials[:base_url],
        username: credentials[:username],
        password: credentials[:password],
        device_cookie: decrypt(legacy_tenant_values[:atua_device_token]) || credentials[:device_cookie],
        device_hash: decrypt(legacy_tenant_values[:atua_device_hash]) || credentials[:device_hash],
      }
      create(Atua::Account, attributes)
    end

    def import_whatsapp
      return if Whatsapp::Account.exists?(tenant:)

      create(Whatsapp::Account, credential(:whatsapp).slice(:url, :api_token, :webhook_token, :admin_token))
    end

    def import_tomtom
      return if Tomtom::Account.exists?(tenant:)

      create(Tomtom::Account, credential(:tomtom).slice(:api_key))
    end

    def create(model, attributes)
      values = attributes.transform_values(&:presence).compact
      return if values.empty?

      model.create!(tenant:, **values)
    end

    def legacy_tenant_values
      @legacy_tenant_values ||= LEGACY_TENANT_COLUMNS.zip(Tenant.where(id: tenant.id).pick(*LEGACY_TENANT_COLUMNS) || []).to_h
    end

    def decrypt(value)
      return if value.blank?

      ActiveRecord::Encryption.encryptor.decrypt(value).presence
    end

    def credential(key)
      Rails.application.credentials[key].to_h.symbolize_keys
    end
  end
end
