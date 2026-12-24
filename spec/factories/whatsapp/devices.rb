FactoryBot.define do
  factory :whatsapp_device, class: 'Whatsapp::Device' do
    user
    tenant { user.tenant }
  end
end
