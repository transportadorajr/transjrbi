class AddAttendantRequestedAtToCopilotConversations < ActiveRecord::Migration[8.1]
  def change
    add_column :copilot_conversations, :attendant_requested_at, :datetime
  end
end
