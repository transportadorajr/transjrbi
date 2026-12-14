require 'rails_helper'

describe 'Disregard a trip for the empty leg' do
  let!(:tenant) { create(:tenant) }
  let!(:manifests_resource) { create(:resource, name: 'Manifestos', slug: 'manifests', writable: false) }
  let!(:transport_documents_resource) { create(:resource, name: 'CT-es', slug: 'transport_documents', writable: false) }
  let!(:empty_legs_resource) { create(:resource, name: 'Deslocamento vazio', slug: 'empty_legs', writable: true) }
  let!(:previous_manifest) { create(:atua_manifest, :with_transport_document, tenant:, code: 41_100, number: '40700', plate: 'RHJ4E07') }
  let!(:manifest) do
    create(:atua_manifest, :with_transport_document, tenant:, code: 41_200, number: '40772', plate: 'RHJ4E07', issued_on: Date.new(2026, 10, 3))
  end
  let!(:empty_leg) { create(:empty_leg, tenant:, plate: 'RHJ4E07', previous_manifest_code: 41_100, next_manifest_code: 41_200) }
  let!(:ce) do
    create(:atua_transport_document, tenant:, code: 94_633, number: '4633', document_kind: 'ce', plate: 'RHJ4E07',
                                     issued_at: Time.zone.local(2026, 10, 5, 10))
  end
  let!(:ce_leg) { create(:empty_leg, tenant:, plate: 'RHJ4E07', previous_manifest_code: 41_200, next_manifest_code: nil, next_transport_document_code: 94_633) }

  before { create(:empty_leg_transport_document, empty_leg: ce_leg, tenant:, transport_document_code: 94_633) }

  context 'when the owner is signed in' do
    let!(:owner) { create(:user, tenant:, name: 'Bruna Dona', user_type: :owner) }

    before { login_as(owner, scope: :user) }

    scenario 'disregards a manifest for the empty leg and considers it again' do
      travel_to Time.zone.local(2026, 12, 4, 10, 30) do
        visit manifest_path(manifest)

        expect { click_on 'Desconsiderar no KM vazio' }.to change(EmptyLeg, :count).by(-1)
          .and have_enqueued_job(EmptyLegs::CalculateJob).with(tenant.id, '2026-10-03')

        expect(page).to have_current_path(manifest_path(manifest))
        expect(page).to have_text('Manifesto desconsiderado no KM vazio. O KM vazio das próximas viagens da placa será recalculado em segundo plano.')
        expect(page).to have_css('#empty_leg_disregarded', text: 'Desconsiderado no KM vazio')
        expect(page).to have_css('#empty_leg_disregarded', text: 'Desconsiderado por Bruna Dona em 04/12/2026 10:30.')
        expect(page).to have_no_css('#manifest_empty_leg')
        expect(manifest.reload).to have_attributes(empty_leg_disregarded_at: Time.zone.local(2026, 12, 4, 10, 30), empty_leg_disregarded_by: owner)
        expect(EmptyLeg.exists?(empty_leg.id)).to be(false)

        expect { click_on 'Considerar no KM vazio' }.to have_enqueued_job(EmptyLegs::CalculateJob).with(tenant.id, '2026-10-03')

        expect(page).to have_text('Manifesto considerado novamente no KM vazio. O KM vazio será recalculado em segundo plano.')
        expect(page).to have_no_css('#empty_leg_disregarded')
        expect(page).to have_button('Desconsiderar no KM vazio')
        expect(manifest.reload).to have_attributes(empty_leg_disregarded_at: nil, empty_leg_disregarded_by: nil)
      end
    end

    scenario 'keeps the filters of the CT-e listing after disregarding and considering a CE' do
      listing_path = transport_documents_path(plate: 'RHJ4E07')

      visit transport_document_path(ce, return_to: listing_path)
      click_on 'Desconsiderar no KM vazio'

      expect(page).to have_current_path(transport_document_path(ce, return_to: listing_path))
      expect(ce.reload.empty_leg_disregarded?).to be(true)

      click_on 'Considerar no KM vazio'

      expect(page).to have_link(href: listing_path, class: 'btn-back')
      expect(ce.reload.empty_leg_disregarded?).to be(false)
    end

    scenario 'disregards a CE for the empty leg and considers it again' do
      travel_to Time.zone.local(2026, 12, 4, 11) do
        visit transport_document_path(ce)

        expect(page).to have_css("#empty_leg_#{ce_leg.id}")

        expect { click_on 'Desconsiderar no KM vazio' }.to change(EmptyLeg, :count).by(-1)
          .and have_enqueued_job(EmptyLegs::CalculateJob).with(tenant.id, '2026-10-05')

        expect(page).to have_current_path(transport_document_path(ce))
        expect(page).to have_text('CE desconsiderado no KM vazio. O KM vazio das próximas viagens da placa será recalculado em segundo plano.')
        expect(page).to have_css('#empty_leg_disregarded', text: 'Desconsiderado por Bruna Dona em 04/12/2026 11:00.')
        expect(ce.reload).to have_attributes(empty_leg_disregarded_at: Time.zone.local(2026, 12, 4, 11), empty_leg_disregarded_by: owner)
        expect(EmptyLeg.exists?(ce_leg.id)).to be(false)

        expect { click_on 'Considerar no KM vazio' }.to have_enqueued_job(EmptyLegs::CalculateJob).with(tenant.id, '2026-10-05')

        expect(page).to have_text('CE considerado novamente no KM vazio. O KM vazio será recalculado em segundo plano.')
        expect(ce.reload.empty_leg_disregarded?).to be(false)
      end
    end

    scenario 'tells that the manifest is already disregarded on a repeated request' do
      manifest.update!(empty_leg_disregarded: true, empty_leg_disregarded_by: owner)
      visit manifest_path(manifest)

      expect { page.driver.submit :patch, disregard_empty_leg_manifest_path(manifest), {} }.not_to have_enqueued_job(EmptyLegs::CalculateJob)

      expect(page).to have_current_path(manifest_path(manifest))
      expect(page).to have_text('Este manifesto já está desconsiderado no KM vazio.')
    end

    context 'with a CT-e carried in a manifest' do
      let!(:cte) { manifest.transport_documents.first }

      scenario 'does not offer to disregard it' do
        visit transport_document_path(cte)

        expect(page).to have_css('h1.page-title', text: "CT-e #{cte.number}")
        expect(page).to have_no_button('Desconsiderar no KM vazio')
        expect(page).to have_no_button('Considerar no KM vazio')
      end

      scenario 'cannot disregard it through a forged request' do
        page.driver.submit :patch, disregard_empty_leg_transport_document_path(cte), {}

        expect(page.status_code).to eq(404)
        expect(cte.reload.empty_leg_disregarded?).to be(false)
      end
    end

    context 'with a manifest of another tenant' do
      let!(:stranger) { create(:atua_manifest, :with_transport_document, tenant: create(:tenant)) }

      scenario 'cannot disregard it' do
        page.driver.submit :patch, disregard_empty_leg_manifest_path(stranger), {}

        expect(page.status_code).to eq(404)
        expect(stranger.reload.empty_leg_disregarded?).to be(false)
      end
    end
  end

  context 'when an operator is signed in' do
    let!(:operator) { create(:user, tenant:, name: 'Carla Operadora') }

    before do
      create(:access, user: operator, resource: manifests_resource, reads: true)
      create(:access, user: operator, resource: transport_documents_resource, reads: true)
      login_as(operator, scope: :user)
    end

    context 'with read access to the empty legs only' do
      before { create(:access, user: operator, resource: empty_legs_resource, reads: true) }

      scenario 'does not offer to disregard the trips' do
        visit manifest_path(manifest)

        expect(page).to have_css('h1.page-title', text: 'Manifesto 40772')
        expect(page).to have_no_button('Desconsiderar no KM vazio')

        visit transport_document_path(ce)

        expect(page).to have_css('h1.page-title', text: 'CE 4633')
        expect(page).to have_no_button('Desconsiderar no KM vazio')
      end

      scenario 'cannot disregard a trip through a forged request' do
        expect { page.driver.submit :patch, disregard_empty_leg_manifest_path(manifest), {} }.not_to have_enqueued_job(EmptyLegs::CalculateJob)

        expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
        expect(manifest.reload.empty_leg_disregarded?).to be(false)
        expect(EmptyLeg.exists?(empty_leg.id)).to be(true)
      end
    end

    context 'with write access to the empty legs' do
      before { create(:access, user: operator, resource: empty_legs_resource, reads: true, creates: true) }

      scenario 'disregards a manifest for the empty leg' do
        visit manifest_path(manifest)
        click_on 'Desconsiderar no KM vazio'

        expect(page).to have_css('#empty_leg_disregarded', text: 'Desconsiderado por Carla Operadora')
        expect(manifest.reload.empty_leg_disregarded_by).to eq(operator)
      end
    end
  end

  context 'when the manifest is opened on a phone', :js do
    let!(:owner) { create(:user, tenant:, name: 'Bruna Dona', user_type: :owner) }

    before { login_as(owner, scope: :user) }

    scenario 'asks for confirmation and disregards the manifest without scrolling sideways' do
      visit manifest_path(manifest)
      use_mobile_screen

      accept_confirm(/Desconsiderar esta viagem no KM vazio\?/) { click_on 'Desconsiderar no KM vazio' }

      expect(page).to have_css('#empty_leg_disregarded', text: 'Desconsiderado no KM vazio')
      expect(page).to have_button('Considerar no KM vazio')
      expect(manifest.reload.empty_leg_disregarded?).to be(true)
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end
  end
end
