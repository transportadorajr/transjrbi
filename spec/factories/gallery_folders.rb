FactoryBot.define do
  factory :gallery_folder, class: 'Gallery::Folder' do
    tenant
    sequence(:name) { |n| "Pasta #{n}" }
  end
end
