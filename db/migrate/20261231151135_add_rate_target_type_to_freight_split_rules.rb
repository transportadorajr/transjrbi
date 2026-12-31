class AddRateTargetTypeToFreightSplitRules < ActiveRecord::Migration[8.1]
  def change
    create_enum :freight_split_rule_rate_target_type, %w[international fleet]

    add_column :freight_split_rules, :rate_target_type, :enum, enum_type: :freight_split_rule_rate_target_type, null: false, default: 'international'
  end
end
