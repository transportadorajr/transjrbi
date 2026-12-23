require 'rails_helper'

RSpec.describe Copilot::SplitReplyCommand do
  def split(text)
    described_class.call(text)
  end

  it 'keeps a short text in one message' do
    expect(split("  Oi!\nTudo bem?  ")).to eq(["Oi!\nTudo bem?"])
    expect(split('a' * 500)).to eq(['a' * 500])
  end

  it 'prefers to cut between paragraphs, then lines, then sentences and then words' do
    start = 'a' * 200
    rest = 'b' * 400

    expect(split("#{start}\n\nUma linha\nOutra frase. #{rest}")).to eq([start, "Uma linha\nOutra frase. #{rest}"])
    expect(split("#{start}\nUma frase. #{rest}")).to eq([start, "Uma frase. #{rest}"])
    expect(split("#{start}. Uma palavra #{rest}")).to eq(["#{start}.", "Uma palavra #{rest}"])
    expect(split("#{start} #{rest}")).to eq([start, rest])
  end

  it 'does not leave a tiny message behind' do
    expect(split("Oi!\n\n#{'a' * 300} #{'b' * 300}")).to eq(["Oi!\n\n#{'a' * 300}", 'b' * 300])
  end

  it 'cuts a text without spaces at the limit' do
    expect(split('a' * 700)).to eq(['a' * 500, 'a' * 200])
  end

  it 'sends at most four messages without losing any text' do
    text = Array.new(600) { |index| "palavra#{index}" }.join(' ')
    parts = split(text)

    expect(parts.size).to eq(4)
    expect(parts.first(3).map(&:length)).to all(be <= 500)
    expect(parts.join(' ')).to eq(text)
  end
end
