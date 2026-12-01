FactoryBot.define do
  factory :time_card do
    employee
    tenant { employee.tenant }
    start_on { Date.new(2026, 11, 1) }
    end_on { start_on.end_of_month }
  end
end
