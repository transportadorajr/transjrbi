class AddCopilotAnswerColumns < ActiveRecord::Migration[8.1]
  def change
    add_column :copilot_messages, :transcription, :text
    add_column :copilot_messages, :reply_delivery_id, :string
    add_column :copilot_conversations, :summarized_at, :datetime
  end
end
