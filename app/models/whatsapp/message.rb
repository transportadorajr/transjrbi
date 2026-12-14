module Whatsapp
  class Message < ApplicationRecord
    validates :external_id, :sender, :content_type, :sent_at, presence: true
  end
end

# == Schema Information
#
# Table name: whatsapp_messages
#
#  id           :bigint           not null, primary key
#  body         :text
#  content_type :string           not null
#  phone        :string
#  sender       :string           not null
#  sender_name  :string
#  sent_at      :datetime         not null
#  created_at   :datetime         not null
#  updated_at   :datetime         not null
#  external_id  :string           not null
#
# Indexes
#
#  index_whatsapp_messages_on_phone                   (phone)
#  index_whatsapp_messages_on_sender_and_external_id  (sender,external_id) UNIQUE
#  index_whatsapp_messages_on_sent_at                 (sent_at)
#
