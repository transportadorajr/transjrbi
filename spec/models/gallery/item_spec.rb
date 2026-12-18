require 'rails_helper'

RSpec.describe Gallery::Item do
  it 'previews only the images a browser can show' do
    expect(build(:gallery_item, content_type: 'image/jpeg')).to be_previewable
    expect(build(:gallery_item, content_type: 'image/heic')).not_to be_previewable
    expect(build(:gallery_item, content_type: 'application/pdf')).not_to be_previewable
  end

  it 'tells a PDF apart from the other files' do
    expect(build(:gallery_item, content_type: 'application/pdf')).to be_pdf
    expect(build(:gallery_item, content_type: 'image/jpeg')).not_to be_pdf
  end

  it 'views the browser images and the PDFs, but not the other files' do
    expect(build(:gallery_item, content_type: 'image/png')).to be_viewable
    expect(build(:gallery_item, content_type: 'application/pdf')).to be_viewable
    expect(build(:gallery_item, content_type: 'image/heic')).not_to be_viewable
  end

  it 'requires a unique key' do
    item = create(:gallery_item)

    expect(build(:gallery_item, key: item.key)).not_to be_valid
  end

  it 'refuses a folder of another tenant' do
    item = build(:gallery_item, tenant: create(:tenant))

    expect(item).not_to be_valid
    expect(item.errors[:folder]).to be_present
  end

  it 'is named after the file in the confirmations' do
    expect(build(:gallery_item, filename: 'freio.jpg').confirmation_name).to eq('freio.jpg')
  end
end
