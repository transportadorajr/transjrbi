require 'rails_helper'

RSpec.describe Atua::ExtractOdometerCommand do
  it 'reads the odometer written after KM in the invoice text' do
    text = '-O.S.:282034-PLACA:TBR2J02 -CHASSI: 9BM963425SB393374-MODELO: 2548 LS/36-ANO FAB.: 2024-KM: 283275 ATRASO NOS PAGAMENTOS'

    expect(described_class.call(text)).to eq(283_275)
  end

  it 'reads an odometer written with thousand separators and without a colon' do
    expect(described_class.call('TROCA DE OLEO KM 283.275 PLACA TBR2J02')).to eq(283_275)
  end

  it 'returns nothing when the text has no odometer' do
    expect(described_class.call('- CODIGO NOTA:624533 - PLACA:JAO-4C22 - TRIB APROX R$:974,54')).to be_nil
    expect(described_class.call(nil)).to be_nil
  end

  it 'does not read a word that only ends in KM' do
    expect(described_class.call('PECAS PARA CAMINHAO TKM 1234 PLACA TBR2J02')).to be_nil
  end
end
