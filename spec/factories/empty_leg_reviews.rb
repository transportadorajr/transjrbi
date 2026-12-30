FactoryBot.define do
  factory :empty_leg_review do
    tenant
    sequence(:previous_manifest_code) { |n| 41_000 + n }
    sequence(:next_manifest_code) { |n| 42_000 + n }
    decision_type { 'confirmed' }
    reason { 'Conferido com o motorista' }
  end
end
