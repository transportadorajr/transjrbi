require 'rails_helper'

RSpec.describe EmptyLeg do
  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant) }

  describe 'validations' do
    it 'requires the distance of a calculated leg' do
      leg = build(:empty_leg, tenant:, status_type: 'calculated', distance_km: nil)

      expect(leg).not_to be_valid
      expect(leg.errors[:distance_km]).to be_present
    end

    it 'accepts a leg without distance when the address was not located' do
      expect(build(:empty_leg, tenant:, status_type: 'unlocated', distance_km: nil, precision_type: nil)).to be_valid
    end

    it 'keeps a single leg per next manifest of the tenant' do
      create(:empty_leg, tenant:, next_manifest_code: 41_300)

      expect(build(:empty_leg, tenant:, next_manifest_code: 41_300)).not_to be_valid
      expect(build(:empty_leg, tenant: other_tenant, next_manifest_code: 41_300)).to be_valid
    end

    it 'accepts a leg that ends or starts at a CE instead of a manifest' do
      to_ce = build(:empty_leg, tenant:, next_manifest_code: nil, next_transport_document_code: 94_633)
      from_ce = build(:empty_leg, tenant:, previous_manifest_code: nil, previous_transport_document_code: 94_633)

      expect(to_ce).to be_valid
      expect(from_ce).to be_valid
    end

    it 'requires a previous and a next trip' do
      leg = build(:empty_leg, tenant:, previous_manifest_code: nil, next_manifest_code: nil)

      expect(leg).not_to be_valid
      expect(leg.errors[:previous_manifest_code]).to be_present
      expect(leg.errors[:next_manifest_code]).to be_present
    end

    it 'keeps a single leg per next CE of the tenant' do
      create(:empty_leg, tenant:, next_manifest_code: nil, next_transport_document_code: 94_633)

      expect(build(:empty_leg, tenant:, next_manifest_code: nil, next_transport_document_code: 94_633)).not_to be_valid
      expect(build(:empty_leg, tenant: other_tenant, next_manifest_code: nil, next_transport_document_code: 94_633)).to be_valid
    end

    it 'rejects an unknown status' do
      expect(build(:empty_leg, tenant:, status_type: 'pending')).not_to be_valid
    end
  end

  describe 'associations' do
    let!(:previous_manifest) { create(:atua_manifest, tenant:, code: 41_100) }
    let!(:next_manifest) { create(:atua_manifest, tenant:, code: 41_200) }
    let!(:leg) { create(:empty_leg, tenant:, previous_manifest_code: 41_100, next_manifest_code: 41_200) }

    before do
      create(:atua_manifest, tenant: other_tenant, code: 41_100)
      create(:atua_manifest, tenant: other_tenant, code: 41_200)
    end

    it 'reaches both manifests inside the tenant' do
      expect(leg.previous_manifest).to eq(previous_manifest)
      expect(leg.next_manifest).to eq(next_manifest)
      expect(next_manifest.empty_leg).to eq(leg)
    end
  end

  describe 'a leg up to a CE' do
    let!(:ce) { create(:atua_transport_document, tenant:, code: 94_633, number: '4633', document_kind: 'ce', issued_at: Time.zone.local(2026, 11, 25, 23, 28)) }
    let!(:leg) { create(:empty_leg, tenant:, next_manifest_code: nil, next_transport_document_code: 94_633) }

    before { create(:atua_transport_document, tenant: other_tenant, code: 94_633, document_kind: 'ce') }

    it 'reaches the CE inside the tenant and takes its issue date as the trip date' do
      expect(leg.next_transport_document).to eq(ce)
      expect(ce.ce_empty_leg).to eq(leg)
      expect(leg.trip_on).to eq(Date.new(2026, 11, 25))
      expect(leg.next_trip_label).to eq('CE 4633')
    end

    it 'is filtered by the local issue date of the CE' do
      expect(described_class.by_trip_start('2026-11-25').by_trip_end('2026-11-25')).to contain_exactly(leg)
      expect(described_class.by_trip_start('2026-11-26')).to be_empty
    end
  end

  describe 'listing filters' do
    let!(:vale_do_aco) { create(:macro_region, tenant:) }
    let!(:coamo) { create(:customer_group, tenant:, name: 'COAMO') }
    let!(:near) { create(:empty_leg, tenant:, plate: 'EXU0F72', next_manifest_code: 41_200, distance_km: BigDecimal('48.2')) }
    let!(:far) { create(:empty_leg, tenant:, plate: 'QWE1A23', next_manifest_code: 41_300, distance_km: BigDecimal('612.5')) }
    let!(:unregioned) { create(:empty_leg, tenant:, plate: 'QWE1A23', next_manifest_code: 41_400, distance_km: BigDecimal('150')) }

    before do
      create(:atua_manifest, tenant:, code: 41_200, plate: 'EXU0F72', trip_started_at: Time.zone.local(2026, 9, 30, 22))
      create(:atua_manifest, tenant:, code: 41_300, plate: 'QWE1A23', trip_started_at: nil, departure_on: Date.new(2026, 10, 15))
      create(:atua_manifest, tenant:, code: 41_400, plate: 'QWE1A23', trip_started_at: Time.zone.local(2026, 11, 2, 8))
      create(:atua_customer, tenant:, code: 7501, customer_group: coamo)
      create(:atua_transport_document, tenant:, code: 90_001, taker_code: 7501, origin_macro_region: vale_do_aco)
      create(:atua_transport_document, tenant:, code: 90_002, origin_macro_region: nil)
      create(:atua_transport_document, tenant:, code: 90_003, origin_macro_region: nil)
      create(:empty_leg_transport_document, empty_leg: far, transport_document_code: 90_001)
      create(:empty_leg_transport_document, empty_leg: far, transport_document_code: 90_002)
      create(:empty_leg_transport_document, empty_leg: unregioned, transport_document_code: 90_003)
    end

    it 'filters by the trip date of the next manifest' do
      expect(described_class.by_trip_start('2026-10-01')).to contain_exactly(far, unregioned)
      expect(described_class.by_trip_end('2026-10-31')).to contain_exactly(near, far)
      expect(described_class.by_trip_start('2026-10-01').by_trip_end('2026-10-31')).to contain_exactly(far)
    end

    it 'filters by the plate typed in any format' do
      expect(described_class.by_plate('exu-0f72')).to contain_exactly(near)
    end

    it 'keeps only the legs that ran at least the minimum distance' do
      expect(described_class.by_min_distance('150')).to contain_exactly(far, unregioned)
    end

    it 'filters by the macro region of the first loaded transport document' do
      expect(described_class.by_loading_macro_region(vale_do_aco.id.to_s)).to contain_exactly(far)
      expect(described_class.by_loading_macro_region(MacroRegion::OTHERS)).to contain_exactly(near, unregioned)
    end

    it 'filters by the customer group of the loaded transport documents' do
      expect(described_class.by_customer_group(coamo.id)).to contain_exactly(far)
    end

    it 'reads the name of the loading macro region' do
      legs = described_class.with_loading_macro_region.index_by(&:id)

      expect(legs[far.id][:loading_macro_region_name]).to eq('VALE DO AÇO/MG')
      expect(legs[unregioned.id][:loading_macro_region_name]).to be_nil
    end
  end

  it 'translates every exported header' do
    columns = described_class.export_columns.reject { |column| described_class::EXPORT_EXCEPTIONS.include?(column.name) }

    expect(columns).to all(be_translated)
  end

  it 'translates the status and the precision' do
    leg = build(:empty_leg, status_type: 'unrouted', precision_type: 'city')

    expect(leg.status_type_name).to eq('Rota não encontrada')
    expect(leg.precision_type_name).to eq('Centro da cidade')
  end

  describe '.of_own_fleet' do
    let!(:fleet_leg) { create(:empty_leg, tenant:, plate: 'RVR3A11') }
    let!(:third_party_leg) { create(:empty_leg, tenant:, plate: 'MAM5101') }

    context 'with the own fleet registered' do
      let!(:own_fleet) { create(:own_fleet, tenant:, plates: %w[RVR3A11]) }

      it 'keeps only the legs of the own fleet trucks' do
        expect(described_class.of_own_fleet(own_fleet)).to contain_exactly(fleet_leg)
      end
    end

    context 'with an own fleet without plates' do
      let!(:own_fleet) { create(:own_fleet, tenant:, plates: []) }

      it 'keeps every leg, since the third parties cannot be told apart' do
        expect(described_class.of_own_fleet(own_fleet)).to contain_exactly(fleet_leg, third_party_leg)
      end
    end

    it 'keeps every leg while the own fleet is not registered' do
      expect(described_class.of_own_fleet(nil)).to contain_exactly(fleet_leg, third_party_leg)
    end
  end

  describe 'transport documents repeated in another manifest' do
    let!(:repeated_document) { create(:atua_transport_document, tenant:, number: '76387') }
    let!(:own_document) { create(:atua_transport_document, tenant:, number: '76500') }
    let!(:first_trip) { create(:atua_manifest, tenant:, code: 42_121, number: '42121', plate: 'RHJ4A05') }
    let!(:repeated_trip) { create(:atua_manifest, tenant:, code: 42_159, number: '42159', plate: 'RHJ4A05') }
    let!(:other_plate_trip) { create(:atua_manifest, tenant:, code: 42_115, number: '42115', plate: 'RHQ5D12') }
    let!(:canceled_trip) { create(:atua_manifest, tenant:, code: 42_200, number: '42200', plate: 'RHJ2C11', status: 'Cancelado') }
    let!(:new_trip) { create(:atua_manifest, tenant:, code: 42_300, number: '42300', plate: 'RHJ4A05') }
    let!(:repeated_leg) { create(:empty_leg, tenant:, plate: 'RHJ4A05', next_manifest_code: 42_159, distance_km: BigDecimal('1338.12')) }
    let!(:new_leg) { create(:empty_leg, tenant:, plate: 'RHJ4A05', next_manifest_code: 42_300) }
    let!(:canceled_only_leg) { create(:empty_leg, tenant:, plate: 'RHQ5D12', next_manifest_code: 42_115) }

    def link(manifest, document)
      create(:atua_manifest_document, tenant:, manifest_code: manifest.code, transport_document_number: document.number,
                                      transport_document_series: document.series, branch_name: document.branch_name)
    end

    before do
      link(first_trip, repeated_document)
      link(repeated_trip, repeated_document)
      link(new_trip, own_document)
      link(other_plate_trip, create(:atua_transport_document, tenant:, number: '76004'))
      link(canceled_trip, Atua::TransportDocument.find_by!(tenant:, number: '76004'))
    end

    it 'marks only the legs whose manifest repeats a transport document of another valid manifest' do
      expect(described_class.with_repeated_documents).to contain_exactly(repeated_leg)
      expect(described_class.by_review('1')).to contain_exactly(repeated_leg)
      expect(described_class.by_review('0')).to contain_exactly(repeated_leg, new_leg, canceled_only_leg)
    end

    it 'flags each listed leg and names the other manifests with the same transport documents' do
      flags = described_class.select(described_class.arel_table[Arel.star]).with_review_flag.order(:id).map(&:pending_review?)

      expect(flags).to eq([true, false, false])
      expect(repeated_leg.repeated_manifests).to eq([first_trip])
      expect(new_leg.repeated_manifests).to be_empty
      expect(canceled_only_leg.repeated_manifests).to be_empty
    end
  end

  describe 'trips with overlapping times' do
    let!(:previous_trip) { create(:atua_manifest, tenant:, code: 42_401, plate: 'RHJ4A05', closed_at: Time.zone.local(2026, 12, 10, 18)) }
    let!(:next_trip) { create(:atua_manifest, tenant:, code: 42_402, plate: 'RHJ4A05', trip_started_at: Time.zone.local(2026, 12, 10, 8)) }
    let!(:leg) do
      create(:empty_leg, tenant:, plate: 'RHJ4A05', previous_manifest_code: 42_401, next_manifest_code: 42_402, distance_km: BigDecimal('50.01'))
    end

    it 'marks the leg to check without a repeated document' do
      expect(described_class.overlapping).to eq([leg])
      expect(described_class.with_repeated_documents).to be_empty
      expect(described_class.by_review('1')).to eq([leg])
      expect(leg).to be_overlapping
      expect(leg).to be_pending_review
    end

    it 'does not mark a leg of up to 50 km nor a trip started after the previous one was closed' do
      leg.update!(distance_km: 50)
      expect(described_class.pending_review).to be_empty

      leg.update!(distance_km: 300)
      next_trip.update!(trip_started_at: previous_trip.closed_at + 1.minute)
      expect(described_class.pending_review).to be_empty
    end

    it 'follows the last decision about the same two trips' do
      create(:empty_leg_review, tenant:, previous_manifest_code: 42_400, next_manifest_code: 42_402)
      create(:empty_leg_review, tenant: other_tenant, previous_manifest_code: 42_401, next_manifest_code: 42_402)
      expect(leg).to be_pending_review

      confirmed = create(:empty_leg_review, tenant:, previous_manifest_code: 42_401, next_manifest_code: 42_402)
      expect(leg).not_to be_pending_review
      expect(leg.reviews).to eq([confirmed])

      create(:empty_leg_review, tenant:, previous_manifest_code: 42_401, next_manifest_code: 42_402, decision_type: 'disregarded')
      expect(leg).to be_pending_review
    end
  end

  describe 'the same cargo reissued in another transport document' do
    let(:cargo) { { tenant:, sender_code: 7100, goods_invoice_numbers: %w[1267717], weight_kg: 33_657 } }
    let!(:first_trip) { create(:atua_manifest, tenant:, code: 42_086, number: '42086', plate: 'RHJ5E00') }
    let!(:reissued_trip) { create(:atua_manifest, tenant:, code: 42_089, number: '42089', plate: 'RHJ5E00') }
    let!(:leg) { create(:empty_leg, tenant:, plate: 'RHJ5E00', next_manifest_code: 42_089) }
    let!(:first_document) { create(:atua_transport_document, **cargo, number: '76326', plate: 'RHJ5E00') }
    let!(:reissued_document) { create(:atua_transport_document, **cargo, number: '76329', plate: 'RHJ5E00') }

    before do
      create(:atua_manifest_document, tenant:, manifest_code: first_trip.code, transport_document_number: '76326')
      create(:atua_manifest_document, tenant:, manifest_code: reissued_trip.code, transport_document_number: '76329')
    end

    it 'marks the leg to check and names the manifest that carried the same invoice and weight on the plate' do
      expect(described_class.with_repeated_documents).to contain_exactly(leg)
      expect(leg.repeated_manifests).to eq([first_trip])
    end

    it 'does not mark the leg when the plate, the weight, the sender or the invoice is another one' do
      [{ plate: 'QWE1A23' }, { weight_kg: 20_000 }, { sender_code: 7200 }, { goods_invoice_numbers: %w[1] }].each do |difference|
        original = reissued_document.slice(*difference.keys)
        reissued_document.update!(difference)
        expect(described_class.with_repeated_documents).to be_empty
        reissued_document.update!(original)
      end
    end

    it 'does not mark the leg when the first document is in disagreement, since its manifest is no longer a trip' do
      first_document.update!(disagreed_at: Time.current, removed_from_atua_at: Time.current)

      expect(described_class.with_repeated_documents).to be_empty
      expect(leg.repeated_manifests).to be_empty
    end
  end
end
