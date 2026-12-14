module Whatsapp
  class Message < ApplicationRecord
    belongs_to :device, optional: true

    enum :direction_type, %i[received sent].index_with(&:to_s), validate: true

    validates :content_type, :sent_at, presence: true
    validates :external_id, :sender, presence: true, if: :received?
    validates :phone, :body, presence: true, if: :sent?
  end
end

# == Schema Information
#
# Table name: whatsapp_messages
#
#  id             :bigint           not null, primary key
#  body           :text
#  content_type   :string           not null
#  direction_type :enum             default("received"), not null
#  phone          :string
#  sender         :string
#  sender_name    :string
#  sent_at        :datetime         not null
#  created_at     :datetime         not null
#  updated_at     :datetime         not null
#  device_id      :bigint
#  external_id    :string
#
# Indexes
#
#  index_whatsapp_messages_on_device_id                      (device_id)
#  index_whatsapp_messages_on_device_sender_and_external_id  (device_id,sender,external_id) UNIQUE NULLS NOT DISTINCT WHERE (external_id IS NOT NULL)
#  index_whatsapp_messages_on_phone                          (phone)
#  index_whatsapp_messages_on_sent_at                        (sent_at)
#
# Foreign Keys
#
#  fk_rails_...  (device_id => whatsapp_devices.id)
#
