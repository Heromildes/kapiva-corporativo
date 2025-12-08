class CreateTopicAttachments < ActiveRecord::Migration[8.1]
  def change
    create_table :topic_attachments do |t|
      t.references :trail, null: false, foreign_key: true
      t.string :topic_uid

      t.timestamps
    end
  end
end
