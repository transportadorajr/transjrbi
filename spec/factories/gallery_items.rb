FactoryBot.define do
  factory :gallery_item, class: 'Gallery::Item' do
    folder factory: :gallery_folder
    tenant { folder.tenant }
    sequence(:key) { |n| "pasta/#{n}-foto.jpg" }
    filename { 'foto.jpg' }
    content_type { 'image/jpeg' }
    byte_size { 1024 }
  end
end
