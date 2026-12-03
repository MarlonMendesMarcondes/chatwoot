class AddJourneyIndexesToConversations < ActiveRecord::Migration[8.0]
  disable_ddl_transaction!

  def change
    add_index :conversations, [:account_id, :journey_started_at], algorithm: :concurrently
    add_index :conversations, [:account_id, :journey_closed_at], algorithm: :concurrently
  end
end
