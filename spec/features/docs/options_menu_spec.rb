require 'rails_helper'

describe 'Documentation link in the options menu' do
  let!(:user) { create(:user) }

  before { login_as(user, scope: :user) }

  scenario 'links to the docs host' do
    visit vehicles_path

    expect(URI.parse(find_link('Documentação', visible: :all)[:href]).host).to eq(Rails.application.config.x.docs_host)
  end

  scenario 'does not serve the documentation on the logistics host' do
    visit '/novidades'

    expect(page.status_code).to eq(404)
  end
end
