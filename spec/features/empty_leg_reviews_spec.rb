require 'rails_helper'

describe 'Empty leg reviews' do
  let!(:tenant) { create(:tenant) }
  let!(:resource) { create(:resource, name: 'Deslocamento vazio', slug: 'empty_legs', writable: true) }
  let!(:manifests_resource) { create(:resource, name: 'Manifestos', slug: 'manifests', writable: false) }
  let!(:previous_trip) do
    create(:atua_manifest, :with_transport_document, tenant:, code: 42_401, number: '42401', plate: 'RHJ4A05', issued_on: Date.new(2026, 12, 8),
                                                     trip_started_at: Time.zone.local(2026, 12, 8, 7), closed_at: Time.zone.local(2026, 12, 10, 18))
  end
  let!(:next_trip) do
    create(:atua_manifest, :with_transport_document, tenant:, code: 42_402, number: '42402', plate: 'RHJ4A05', issued_on: Date.new(2026, 12, 10),
                                                     trip_started_at: Time.zone.local(2026, 12, 10, 8))
  end
  let!(:empty_leg) do
    create(:empty_leg, tenant:, plate: 'RHJ4A05', previous_manifest_code: 42_401, next_manifest_code: 42_402, distance_km: BigDecimal('612.5'))
  end

  before do
    travel_to Time.zone.local(2026, 12, 20, 10)
    previous_trip.documents.sole.update!(origin_city: 'IPATINGA', origin_state: 'MG', destination_city: 'CASCAVEL', destination_state: 'PR')
    next_trip.documents.sole.update!(origin_city: 'CONTAGEM', origin_state: 'MG', destination_city: 'BETIM', destination_state: 'MG')
  end

  context 'when the owner is signed in' do
    let!(:owner) { create(:user, tenant:, name: 'Bruna Dona', user_type: :owner) }

    before { login_as(owner, scope: :user) }

    scenario 'marks the overlapping trip and shows both trips side by side without changing the km' do
      visit empty_legs_path

      expect(EmptyLeg.count).to eq(1)
      expect(html_table_to_rows(table: find_by_id('empty_legs')).last).to eq(['10/12/2026', 'RHJ4A05 Conferir', 'Outras', '612,50 km', ''])
      expect(page).to have_css('.counter-card', text: 'Viagens a conferir 1', normalize_ws: true)

      visit empty_leg_path(empty_leg)

      expect(page).to have_css('#empty_leg_overlap', text: 'Horários sobrepostos')
      expect(dl_to_hash('#empty_leg_previous_trip')).to eq(
        'Número' => '42401', 'Início da viagem' => '08/12/2026 07:00', 'Encerrado em' => '10/12/2026 18:00', 'Origem' => 'IPATINGA/MG', 'Destino' => 'CASCAVEL/PR',
      )
      expect(dl_to_hash('#empty_leg_next_trip')).to eq(
        'Número' => '42402', 'Início da viagem' => '10/12/2026 08:00', 'Encerrado em' => '-', 'Origem' => 'CONTAGEM/MG', 'Destino' => 'BETIM/MG',
      )
    end

    scenario 'confirms the empty km on a phone and keeps the history', :js do
      visit empty_leg_path(empty_leg)
      use_mobile_screen
      click_on 'Registrar conferência'

      within('#empty_leg_review_modal') do
        select 'Confirmar o KM vazio', from: 'Decisão'
        fill_in 'Motivo', with: 'Houve nova coleta'
      end

      expect do
        within('#empty_leg_review_modal') { click_on 'Registrar' }
        expect(page).to have_text('KM vazio confirmado. A viagem saiu da lista a conferir.')
      end.to change(EmptyLegReview, :count).by(1)
      expect(page).to have_css('#empty_leg_reviews', text: 'Houve nova coleta')
      expect(page).to have_css('#empty_leg_reviews', text: 'Bruna Dona')
      expect(page).to have_no_link('Registrar conferência')
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
      expect(EmptyLegReview.sole).to have_attributes(decision_type: 'confirmed', reason: 'Houve nova coleta', user: owner)
      expect(empty_leg.reload.distance_km).to eq(BigDecimal('612.5'))
    end

    scenario 'keeps the modal open while the reason is missing', :js do
      visit empty_leg_path(empty_leg)
      click_on 'Registrar conferência'

      within('#empty_leg_review_modal') do
        select 'Confirmar o KM vazio', from: 'Decisão'
        page.execute_script("document.getElementById('empty_leg_review_form').noValidate = true")
        click_on 'Registrar'

        expect(page).to have_text('não pode ficar em branco')
      end
      expect(EmptyLegReview.count).to eq(0)
    end

    scenario 'disregards the trip and shows the reason on the manifest' do
      expect do
        page.driver.submit :post, empty_leg_review_path(empty_leg), { empty_leg_review: { decision_type: 'disregarded', reason: 'Horário errado' } }
      end.to change(EmptyLegReview, :count).by(1).and change(EmptyLeg, :count).by(-1)

      expect(page).to have_current_path(empty_legs_path)
      expect(page).to have_text('Viagem desconsiderada no KM vazio.')

      visit manifest_path(next_trip)

      expect(page).to have_css('#empty_leg_disregarded')
      expect(page).to have_css('#empty_leg_reviews', text: 'Horário errado')
    end

    context 'with a leg of another tenant' do
      let!(:stranger) { create(:empty_leg, tenant: create(:tenant)) }

      scenario 'cannot review it' do
        page.driver.submit :post, empty_leg_review_path(stranger), { empty_leg_review: { decision_type: 'confirmed', reason: 'Teste' } }

        expect(page.status_code).to eq(404)
        expect(EmptyLegReview.count).to eq(0)
      end
    end
  end

  context 'when an operator only reads the empty legs' do
    let!(:operator) { create(:user, tenant:, name: 'Carla Operadora') }

    before do
      create(:access, user: operator, resource:, reads: true)
      login_as(operator, scope: :user)
    end

    scenario 'sees the alert but cannot record a decision' do
      visit empty_leg_path(empty_leg)

      expect(page).to have_css('#empty_leg_overlap')
      expect(page).to have_no_link('Registrar conferência')

      page.driver.submit :post, empty_leg_review_path(empty_leg), { empty_leg_review: { decision_type: 'confirmed', reason: 'Teste' } }

      expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
      expect(EmptyLegReview.count).to eq(0)
    end
  end
end
