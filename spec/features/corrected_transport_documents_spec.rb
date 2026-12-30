require 'rails_helper'

describe 'Transport documents moved to another truck' do
  let!(:tenant) { create(:tenant) }
  let!(:owner) { create(:user, tenant:, user_type: :owner) }
  let!(:document) do
    create(:atua_transport_document, tenant:, number: '76437', plate: 'UBN0J40', original_plate: 'RHJ2C11',
                                     raw_data: { 'ds_observacao' => '###VEICULO ALTERADO PARA: UBN0J40 - RENAVAM 123456789##' })
  end
  let!(:replaced) { create(:atua_manifest, tenant:, number: '42146', code: 42_146, plate: 'RHJ2C11', status: 'Normal', issued_on: Date.new(2026, 12, 12)) }
  let!(:replacement) { create(:atua_manifest, tenant:, number: '42149', code: 42_149, plate: 'UBN0J40', issued_on: Date.new(2026, 12, 13)) }

  before do
    create(:resource, name: 'Manifestos', slug: 'manifests', writable: false)
    create(:resource, name: 'CT-es', slug: 'transport_documents', writable: false)
    [replaced, replacement].each do |manifest|
      create(:atua_manifest_document, tenant:, manifest_code: manifest.code, transport_document_number: document.number,
                                      transport_document_series: document.series, branch_name: document.branch_name)
    end
    login_as(owner, scope: :user)
  end

  scenario 'shows the original plate, the current one and the correction' do
    visit transport_document_path(document)

    expect(dl_to_hash('#transport')).to include('Placa' => 'UBN0J40', 'Placa original' => 'RHJ2C11', 'Correção no Atua' => 'VEICULO ALTERADO PARA: UBN0J40')
  end

  scenario 'tells when the original plate was not recorded' do
    document.update!(original_plate: nil)

    visit transport_document_path(document)

    expect(dl_to_hash('#transport')).to include('Placa original' => 'Não informada')
  end

  scenario 'marks the manifest replaced by the one of the other truck and links to it' do
    visit manifest_path(replaced)

    expect(page).to have_css('#manifest_superseded', text: 'Substituído')
    within('#manifest_superseded') { click_on '42149' }

    expect(page).to have_css('h1.page-title', text: 'Manifesto 42149')
    expect(page).to have_no_css('#manifest_superseded')
  end
end
