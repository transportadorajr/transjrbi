require 'rails_helper'

describe GerensatRequestForm do
  def form_for(key, values = {})
    described_class.new(endpoint: Gerensat::Endpoint.find(key), values:)
  end

  context 'when the endpoint has no parameters' do
    it 'is valid with no arguments' do
      form = form_for(:vehicles)

      expect(form).to be_valid
      expect(form.arguments).to eq({})
    end
  end

  context 'when the endpoint takes a required integer' do
    it 'casts the value' do
      form = form_for(:vehicle, 'cod_veiculo' => ' 1520 ')

      expect(form).to be_valid
      expect(form.arguments).to eq(cod_veiculo: 1520)
    end

    it 'requires the value' do
      form = form_for(:vehicle, 'cod_veiculo' => '')

      expect(form).not_to be_valid
      expect(form.errors.full_messages).to eq(['Informe o parâmetro cod_veiculo.'])
    end

    it 'refuses a value that is not an integer' do
      form = form_for(:vehicle, 'cod_veiculo' => '15a')

      expect(form).not_to be_valid
      expect(form.errors.full_messages).to eq(['O parâmetro cod_veiculo deve ser um número inteiro.'])
    end
  end

  context 'when the endpoint takes an optional integer' do
    it 'accepts a blank value as nil' do
      form = form_for(:events, 'cod_evento' => '')

      expect(form).to be_valid
      expect(form.arguments).to eq(cod_evento: nil)
    end

    it 'still refuses an invalid value' do
      expect(form_for(:events, 'cod_evento' => '-3')).not_to be_valid
    end
  end

  context 'when the endpoint takes a period' do
    it 'casts the dates' do
      form = form_for(:position_history, 'cod_veiculo' => '1520', 'di' => '2026-12-01', 'df' => '2026-12-10')

      expect(form).to be_valid
      expect(form.arguments).to eq(cod_veiculo: 1520, di: Date.new(2026, 12, 1), df: Date.new(2026, 12, 10))
    end

    it 'requires both dates' do
      form = form_for(:vehicle_events, 'cod_veiculo' => '1520', 'di' => '2026-12-01')

      expect(form).not_to be_valid
      expect(form.errors.full_messages).to eq(['Informe o parâmetro df.'])
    end

    it 'refuses an invalid date' do
      form = form_for(:position_history, 'cod_veiculo' => '1520', 'di' => '2026-02-30', 'df' => '2026-03-01')

      expect(form).not_to be_valid
      expect(form.errors.full_messages).to eq(['O parâmetro di deve ser uma data válida (AAAA-MM-DD).'])
    end

    it 'refuses a start date after the end date' do
      form = form_for(:position_history, 'cod_veiculo' => '1520', 'di' => '2026-12-10', 'df' => '2026-12-01')

      expect(form).not_to be_valid
      expect(form.errors.full_messages).to eq(['A data inicial (di) não pode ser depois da data final (df).'])
    end
  end

  context 'when the endpoint takes a boolean' do
    it 'casts a checked box to true' do
      expect(form_for(:last_positions, 'statusViagem' => 'true').arguments).to eq(statusViagem: true)
    end

    it 'casts an unchecked or missing box to false' do
      expect(form_for(:last_positions, 'statusViagem' => 'false').arguments).to eq(statusViagem: false)
      expect(form_for(:last_positions).arguments).to eq(statusViagem: false)
      expect(form_for(:last_positions)).to be_valid
    end
  end
end
