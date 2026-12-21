FactoryBot.define do
  factory :copilot_faq, class: 'Copilot::Faq' do
    tenant
    question { 'Onde envio o comprovante de entrega?' }
    answer { 'Entregue o comprovante no administrativo.' }
    category { 'Documentos' }
  end
end
