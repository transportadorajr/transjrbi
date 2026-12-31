module Evolution
  class CreatedInstance < Entity
    attribute :instance, type: InstanceDetails
    attribute :token, field: 'hash', type: :string
    attribute :qr_code, field: 'qrcode', type: QrCode
  end
end
