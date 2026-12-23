module Atua
  MailboxMessage = Data.define(:sender, :subject, :text, :received_at) do
    def inspect
      "#<#{self.class.name} received_at=#{received_at.inspect}>"
    end
    alias_method :to_s, :inspect
  end
end
