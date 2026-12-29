FactoryBot.define do
  factory :truck_group_plate do
    truck_group
    plate { 'BAV5A04' }
  end
end
