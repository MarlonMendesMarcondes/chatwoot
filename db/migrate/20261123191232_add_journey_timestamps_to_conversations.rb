class AddJourneyTimestampsToConversations < ActiveRecord::Migration[8.0]
  def change
    add_column :conversations, :journey_started_at, :datetime
    add_column :conversations, :journey_opened_at, :datetime
    add_column :conversations, :journey_first_human_reply_at, :datetime
    add_column :conversations, :journey_closed_at, :datetime
    add_column :conversations, :journey_bot_started_at, :datetime
  end
end
