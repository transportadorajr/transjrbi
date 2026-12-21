module Evolution
  class InstanceRequest < Entity
    attribute :name, field: 'instanceName', type: :string
    attribute :token, type: :string
    attribute :integration, type: :string
    attribute :qr_code, field: 'qrcode', type: :boolean
  end
end
