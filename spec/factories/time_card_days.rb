FactoryBot.define do
  factory :time_card_day do
    time_card
    tenant { time_card.tenant }
    employee { time_card.employee }
    date { time_card.start_on }
    status_type { 'worked' }
  end
end
