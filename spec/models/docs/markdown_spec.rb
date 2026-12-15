require 'rails_helper'

describe Docs::Markdown do
  describe '.render' do
    it 'renders headings, emphasis, lists and tables' do
      html = described_class.render("## Fretes\n\n**Bruto** e *líquido*\n\n- Ranking\n\n| Tela | Uso |\n| --- | --- |\n| Fretes | Faturamento |\n")

      expect(html).to include('<h2>Fretes</h2>', '<strong>Bruto</strong>', '<em>líquido</em>', '<li>Ranking</li>', '<th>Tela</th>', '<td>Faturamento</td>')
    end

    it 'escapes raw html instead of rendering it' do
      html = described_class.render("<script>alert('x')</script>\n")

      expect(html).not_to include('<script>')
      expect(html).to include('&lt;script&gt;')
    end

    it 'turns a bare address into a link' do
      expect(described_class.render('Veja https://example.com')).to include('<a href="https://example.com">https://example.com</a>')
    end

    it 'renders a text that is not utf-8 encoded' do
      expect(described_class.render('Início'.dup.force_encoding(Encoding::ASCII_8BIT))).to include('Início')
    end

    it 'renders nothing for an empty text' do
      expect(described_class.render(nil)).to eq('')
    end
  end
end
