module Atua
  class MailboxMessage < Entity
    attribute :sender, type: :string
    attribute :subject, type: :string
    attribute :text, type: :string
    attribute :received_at, type: :datetime

    def inspect
      "#<#{self.class.name} received_at=#{received_at.inspect}>"
    end
    alias to_s inspect
  end
end
