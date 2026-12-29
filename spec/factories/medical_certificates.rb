FactoryBot.define do
  factory :medical_certificate do
    employee
    tenant { employee.tenant }
  end
end
