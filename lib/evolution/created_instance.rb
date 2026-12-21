module Evolution
  class CreatedInstance < Entity
    attribute :instance, type: Instance
    attribute :token, field: 'hash', type: :string
    attribute :qr_code, field: 'qrcode', type: QrCode
  end
end
