FactoryBot.define do
  factory :resource_group do
    sequence(:name) { |n| "Grupo #{n}" }
  end
end
