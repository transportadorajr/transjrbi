module R2
  class AccountForm < IntegrationAccountForm
    ACCOUNT_ID_FORMAT = /\A\h{32}\z/
    BUCKET_FORMAT = /\A[a-z0-9][a-z0-9-]{1,61}[a-z0-9]\z/

    attribute :account_id, :string
    attribute :bucket, :string

    validates :account_id, :bucket, presence: true
    validates :account_id, format: { with: ACCOUNT_ID_FORMAT }, allow_blank: true
    validates :bucket, format: { with: BUCKET_FORMAT }, allow_blank: true

    class << self
      def account_class
        Account
      end

      def plain_attributes
        %i[account_id bucket]
      end
    end
  end
end
