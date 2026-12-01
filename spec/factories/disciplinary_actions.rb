FactoryBot.define do
  factory :disciplinary_action do
    employee
    tenant { employee.tenant }
    kind_type { 'verbal_warning' }
    occurred_on { Date.new(2026, 11, 10) }
    reason { 'Atraso sem justificativa' }

    trait :suspension do
      kind_type { 'suspension' }
      suspension_days { 3 }
      suspension_start_on { Date.new(2026, 11, 11) }
    end
  end
end
