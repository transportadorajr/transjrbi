class CreateEmptyLegReviews < ActiveRecord::Migration[8.1]
  def change
    create_enum :empty_leg_review_decision_type, %w[confirmed disregarded]

    create_table :empty_leg_reviews do |t|
      t.references :tenant, null: false, foreign_key: true, index: false
      t.references :user, foreign_key: { on_delete: :nullify }
      t.bigint :next_manifest_code, null: false
      t.bigint :previous_manifest_code
      t.enum :decision_type, enum_type: :empty_leg_review_decision_type, null: false
      t.text :reason, null: false

      t.timestamps
    end

    add_index :empty_leg_reviews, %i[tenant_id next_manifest_code]
  end
end
