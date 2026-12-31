require 'rails_helper'

RSpec.describe VehicleStops::ClassifyCommand do
  before { travel_to Time.zone.local(2026, 12, 14, 9) }

  let(:client) { instance_double(Tomtom::Client) }
  let!(:tenant) { create(:tenant) }
  let!(:sender) { create(:atua_customer, tenant:, name: 'USIMINAS', street: 'Rua do Aço', city: 'Ipatinga', state: 'MG') }
  let!(:recipient) { create(:atua_customer, tenant:, name: 'GERDAU', street: 'Rua do Porto', city: 'Rio de Janeiro', state: 'RJ') }
  let!(:manifest) { create(:atua_manifest, tenant:, plate: 'RHJ4E07', trip_started_at: Time.zone.local(2026, 12, 12, 12), closed_at: nil) }
  let!(:document) do
    create(:atua_transport_document, tenant:, sender_code: sender.code, recipient_code: recipient.code, origin_city: 'Ipatinga', origin_state: 'MG',
                                     destination_city: 'Rio de Janeiro', destination_state: 'RJ')
  end
  let!(:manifest_document) { create(:atua_manifest_document, tenant:, manifest_code: manifest.code, transport_document_number: document.number) }
  let!(:locations) do
    [create_location('Rua do Aço', 'Ipatinga', 'MG', -19.47, -42.53), create_location('Rua do Porto', 'Rio de Janeiro', 'RJ', -22.9, -43.2)]
  end

  def create_location(street, city, state, latitude, longitude)
    create(:location, lookup_key: Location.lookup_key_for(street:, city:, state:), street:, city:, state:, latitude:, longitude:, precision_type: 'address')
  end

  def create_loading(**attributes)
    create(:vehicle_stop, tenant:, arrived_at: Time.zone.local(2026, 12, 12, 7), left_at: Time.zone.local(2026, 12, 12, 11), **attributes)
  end

  def classify
    described_class.call(tenant, client:)
  end

  it 'finds the loading at the sender and the unloading in progress at the recipient' do
    loading = create_loading(latitude: -19.48)
    unloading = create(:vehicle_stop, tenant:, arrived_at: 3.hours.ago, left_at: nil, address: 'Rua B, Rio de Janeiro - RJ', latitude: -22.9, longitude: -43.2)
    classify

    expect(loading.reload).to have_attributes(kind_type: 'loading', precision_type: 'address', customer_name: 'USIMINAS', city: 'Ipatinga', state: 'MG',
                                              manifest_code: manifest.code)
    expect(unloading.reload).to have_attributes(kind_type: 'unloading', precision_type: 'address', customer_name: 'GERDAU', city: 'Rio de Janeiro',
                                                state: 'RJ', manifest_code: manifest.code)
  end

  context 'when the recipient is not in the destination city of the document' do
    let!(:recipient) { create(:atua_customer, tenant:, name: 'GERDAU', street: 'Rua da Nota', city: 'Nova Iguaçu', state: 'RJ') }
    let!(:destination_stop) do
      create(:vehicle_stop, tenant:, arrived_at: Time.zone.local(2026, 12, 13, 1), left_at: Time.zone.local(2026, 12, 13, 9),
                            address: 'Rua C, Rio de Janeiro - RJ', latitude: -22.9, longitude: -43.2)
    end
    let!(:recipient_stop) do
      create(:vehicle_stop, tenant:, arrived_at: Time.zone.local(2026, 12, 13, 12), left_at: Time.zone.local(2026, 12, 13, 15),
                            address: 'Rua D, Nova Iguaçu - RJ', latitude: -22.75, longitude: -43.45)
    end

    context 'when the truck stopped at the address of the recipient' do
      let!(:recipient_location) { create_location('Rua da Nota', 'Nova Iguaçu', 'RJ', -22.75, -43.45) }

      it 'finds the unloading at the address of the recipient' do
        classify

        expect(recipient_stop.reload).to have_attributes(kind_type: 'unloading', precision_type: 'address', customer_name: 'GERDAU', city: 'Nova Iguaçu',
                                                         state: 'RJ', manifest_code: manifest.code)
        expect(destination_stop.reload.kind_type).to be_nil
      end
    end

    context 'when the truck stopped only in the city of the recipient' do
      let!(:recipient_location) { create_location('Rua da Nota', 'Nova Iguaçu', 'RJ', -22.6, -43.45) }

      it 'takes the stop in the city of the recipient' do
        classify

        expect(recipient_stop.reload).to have_attributes(kind_type: 'unloading', precision_type: 'city', city: 'Nova Iguaçu')
        expect(destination_stop.reload.kind_type).to be_nil
      end
    end

    context 'when the recipient is abroad' do
      let!(:recipient) { create(:atua_customer, tenant:, name: 'GERDAU', street: 'Rua da Nota', city: 'ASUNCION', state: 'EX') }

      it 'keeps the destination of the document' do
        classify

        expect(destination_stop.reload).to have_attributes(kind_type: 'unloading', precision_type: 'city', customer_name: 'GERDAU', city: 'Rio de Janeiro')
        expect(recipient_stop.reload.kind_type).to be_nil
      end
    end

    context 'when the recipient has no city' do
      let!(:recipient) { create(:atua_customer, tenant:, name: 'GERDAU', street: 'Rua da Nota', city: nil, state: 'RJ') }

      it 'keeps the destination of the document' do
        classify

        expect(destination_stop.reload).to have_attributes(kind_type: 'unloading', precision_type: 'city', customer_name: 'GERDAU', city: 'Rio de Janeiro')
        expect(recipient_stop.reload.kind_type).to be_nil
      end
    end

    context 'when the recipient has no state' do
      let!(:recipient) { create(:atua_customer, tenant:, name: 'GERDAU', street: 'Rua da Nota', city: 'Nova Iguaçu', state: nil) }

      it 'keeps the destination of the document' do
        classify

        expect(destination_stop.reload).to have_attributes(kind_type: 'unloading', precision_type: 'city', customer_name: 'GERDAU', city: 'Rio de Janeiro')
        expect(recipient_stop.reload.kind_type).to be_nil
      end
    end

    context 'when the recipient is not registered' do
      let!(:recipient) { build(:atua_customer, tenant:) }

      it 'keeps the destination of the document' do
        classify

        expect(destination_stop.reload).to have_attributes(kind_type: 'unloading', precision_type: 'city', customer_name: nil, city: 'Rio de Janeiro')
        expect(recipient_stop.reload.kind_type).to be_nil
      end
    end
  end

  context 'when the sender is not in the origin city of the document' do
    let!(:sender) { create(:atua_customer, tenant:, name: 'USIMINAS', street: 'Rua do Aço', city: 'Betim', state: 'MG') }
    let!(:loading) { create_loading }

    it 'keeps the loading in the origin city of the document' do
      classify

      expect(loading.reload).to have_attributes(kind_type: 'loading', precision_type: 'city', customer_name: 'USIMINAS', city: 'Ipatinga')
    end
  end

  it 'takes the longest stop in the city when none was at the address' do
    short = create_loading(latitude: -19.6, arrived_at: Time.zone.local(2026, 12, 12, 1), left_at: Time.zone.local(2026, 12, 12, 2))
    long = create_loading(latitude: -19.7)
    classify

    expect(long.reload).to have_attributes(kind_type: 'loading', precision_type: 'city', customer_name: 'USIMINAS')
    expect(short.reload.kind_type).to be_nil
  end

  it 'leaves out stops in another city, out of the time of the trip, too short or of another truck' do
    stops = [
      create_loading(address: 'Rua A, Betim - MG', latitude: -19.9),
      create_loading(arrived_at: Time.zone.local(2026, 12, 9, 7), left_at: Time.zone.local(2026, 12, 9, 11)),
      create_loading(arrived_at: Time.zone.local(2026, 12, 12, 11, 30), left_at: Time.zone.local(2026, 12, 12, 11, 50)),
      create_loading(plate: 'BBB1B01'),
    ]
    classify

    expect(stops.map { |stop| stop.reload.kind_type }).to all(be_nil)
  end

  context 'when the truck moves inside the customer' do
    let!(:earlier) { create_loading(left_at: Time.zone.local(2026, 12, 12, 8)) }
    let(:later_times) { { arrived_at: Time.zone.local(2026, 12, 12, 8, 15), left_at: Time.zone.local(2026, 12, 12, 11) } }

    it 'joins the stops into one, from the first arrival to the last departure' do
      middle = create_loading(latitude: -19.476, arrived_at: Time.zone.local(2026, 12, 12, 8, 15), left_at: Time.zone.local(2026, 12, 12, 9))
      last = create_loading(latitude: -19.482, arrived_at: Time.zone.local(2026, 12, 12, 11), left_at: nil, last_seen_at: Time.zone.local(2026, 12, 12, 12))
      classify

      expect(VehicleStop.sole).to eq(last)
      expect(last.reload).to have_attributes(kind_type: 'loading', arrived_at: earlier.arrived_at, left_at: nil, latitude: -19.482)
      expect(VehicleStop.exists?(middle.id)).to be(false)
      expect { classify }.not_to(change { last.reload.attributes })
    end

    it 'keeps two visits with more than 2 hours or another stop between them' do
      create_loading(arrived_at: Time.zone.local(2026, 12, 12, 10, 1), left_at: Time.zone.local(2026, 12, 12, 11))
      create_loading(address: 'Rua A, Betim - MG', latitude: -19.9, arrived_at: Time.zone.local(2026, 12, 12, 11, 15), left_at: Time.zone.local(2026, 12, 12, 12))
      create_loading(arrived_at: Time.zone.local(2026, 12, 12, 12, 15), left_at: Time.zone.local(2026, 12, 12, 13))

      expect { classify }.not_to change(VehicleStop, :count)
    end

    it 'keeps the stops of different customers apart' do
      other = create(:atua_customer, tenant:, name: 'ARCELOR', street: 'Rua Nova', city: 'Ipatinga', state: 'MG')
      other_document = create(:atua_transport_document, tenant:, sender_code: other.code, origin_city: 'Ipatinga', origin_state: 'MG')
      create(:atua_manifest_document, tenant:, manifest_code: manifest.code, transport_document_number: other_document.number)
      create_location('Rua Nova', 'Ipatinga', 'MG', -19.6, -42.53)
      later = create_loading(latitude: -19.6, **later_times)
      classify

      expect([earlier, later].map { |stop| stop.reload.customer_name }).to eq(%w[USIMINAS ARCELOR])
    end

    it 'does not join over a manual adjustment' do
      create_loading(kind_type: 'loading', customer_name: 'OUTRO', adjusted_at: Time.current, arrived_at: Time.zone.local(2026, 12, 12, 8, 2),
                     left_at: Time.zone.local(2026, 12, 12, 8, 12))
      create_loading(latitude: -19.476, **later_times)

      expect { classify }.not_to change(VehicleStop, :count)
    end
  end

  it 'changes nothing when it runs again' do
    stop = create_loading
    classify

    expect { classify }.not_to(change { stop.reload.attributes })
  end

  it 'undoes the classification when the trip is canceled' do
    stop = create_loading
    classify
    manifest.update!(status: Atua::Manifest::CANCELED_STATUS)

    expect { classify }.to change { stop.reload.attributes.values_at('kind_type', 'customer_name', 'manifest_code') }.to([nil, nil, nil])
  end

  it 'keeps a manual adjustment and does not classify another stop of the same time' do
    adjusted = create_loading(kind_type: 'unloading', customer_name: 'OUTRO', adjusted_at: Time.current)
    repeated = create_loading(arrived_at: Time.zone.local(2026, 12, 12, 8))
    classify

    expect(adjusted.reload).to have_attributes(kind_type: 'unloading', customer_name: 'OUTRO')
    expect(repeated.reload.kind_type).to be_nil
  end

  it 'uses the origin of the forwarded shipment while there is no document' do
    manifest_document.destroy!
    city = create(:city, tenant:, name: 'Ipatinga', state: 'MG')
    create(:cargo_shipment, tenant:, plate: 'RHJ4E07', origin_city: city, customer_name: 'ARCELOR', loading_on: Date.new(2026, 12, 14))
    stop = create(:vehicle_stop, tenant:, arrived_at: 3.hours.ago, left_at: nil)
    classify

    expect(stop.reload).to have_attributes(kind_type: 'loading', precision_type: 'city', customer_name: 'ARCELOR', manifest_code: nil)
  end

  it 'falls back to the city, asking only once, when TomTom does not answer' do
    Location.delete_all
    allow(client).to receive(:geocode).and_raise(Tomtom::RateLimitError)
    loading = create_loading
    create(:vehicle_stop, tenant:, arrived_at: 3.hours.ago, left_at: nil, address: 'Rua B, Rio de Janeiro - RJ')
    classify

    expect(loading.reload.precision_type).to eq('city')
    expect(client).to have_received(:geocode).once
  end

  it 'leaves the stops of another tenant alone' do
    other = create(:vehicle_stop, arrived_at: Time.zone.local(2026, 12, 12, 7), left_at: Time.zone.local(2026, 12, 12, 11))
    classify

    expect(other.reload.kind_type).to be_nil
  end
end
