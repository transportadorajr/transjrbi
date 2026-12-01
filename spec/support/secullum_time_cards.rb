module SecullumTimeCards
  HEADER = ['DATA', 'ENTRADA 1', 'SAÍDA 1', 'ENTRADA 2', 'SAÍDA 2', 'NORMAIS', 'FALTAS', 'EX50%', 'EX100%', 'EXNOT'].freeze

  def secullum_time_card_file(*cards)
    xlsx_file(cards.flat_map { |card| secullum_time_card_rows(**card) })
  end

  def secullum_time_card_rows(name:, days:, legal_id: nil, registration: nil, period: '01/11/2026 até 30/11/2026', totals: nil)
    [
      [nil, 'CARTÃO PONTO'],
      ["Período: #{period}."],
      ['EMPRESA:'],
      ['MM ESPINOLA TRANSPORTES LTDA'],
      ['NOME:', nil, nil, 'Nº FOLHA:'],
      [],
      [name, nil, nil, registration],
      ['C.T.P.S.:', 'CPF:'],
      [nil, legal_id],
      HEADER,
      *days,
      (['TOTAIS', nil, nil, nil, nil, *totals] if totals),
    ].compact
  end
end

RSpec.configure do |config|
  config.include SecullumTimeCards
end
