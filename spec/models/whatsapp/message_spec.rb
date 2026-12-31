require 'rails_helper'

RSpec.describe Whatsapp::Message do
  it 'accepts a message without phone, sender name and body' do
    expect(build(:whatsapp_message, phone: nil, sender_name: nil, body: nil)).to be_valid
  end

  it 'requires the identification, the type and the sending time' do
    message = described_class.new

    expect(message).not_to be_valid
    expect(message.errors.attribute_names).to contain_exactly(:tenant, :external_id, :sender, :content_type, :sent_at)
  end

  it 'requires the recipient, the text and the status of a sent message' do
    message = described_class.new(direction_type: :sent, status_type: nil)

    expect(message).not_to be_valid
    expect(message.errors.attribute_names).to contain_exactly(:tenant, :phone, :body, :status_type, :content_type, :sent_at)
  end

  it 'requires the tenant' do
    message = build(:whatsapp_message, tenant: nil)

    expect(message).not_to be_valid
    expect(message.errors.attribute_names).to contain_exactly(:tenant)
  end

  it 'accepts a received message without status' do
    expect(build(:whatsapp_message, status_type: nil)).to be_valid
  end

  it 'refuses an unknown provider or status' do
    message = build(:whatsapp_message, :sent, provider_type: 'other', status_type: 'other')

    expect(message).not_to be_valid
    expect(message.errors.attribute_names).to contain_exactly(:provider_type, :status_type)
  end

  it 'classifies what the Copilot can do with the content' do
    kinds = {
      'conversation' => :text, 'extendedTextMessage' => :text, 'audioMessage' => :audio, 'imageMessage' => :image,
      'documentMessage' => :unsupported, 'videoMessage' => :unsupported, 'stickerMessage' => :ignored, 'reactionMessage' => :ignored
    }

    expect(kinds.keys.index_with { |content_type| build(:whatsapp_message, content_type:).content_kind }).to eq(kinds)
    expect(build(:whatsapp_message, body: nil).content_kind).to eq(:ignored)
  end

  context 'with messages on both sides of the retention period' do
    let!(:expired) { create(:whatsapp_message, provider_type: :evolution, sent_at: 181.days.ago) }
    let!(:old_history) { create(:whatsapp_message, sent_at: 181.days.ago) }

    before do
      create(:whatsapp_message, provider_type: :evolution, sent_at: 179.days.ago)
      described_class.where(id: old_history.id).update_all("provider_type = 'river_whatsapp'")
    end

    it 'expires the ones past it, whatever the provider' do
      expect(described_class.expired).to contain_exactly(expired, old_history)
    end
  end

  context 'with more than one number' do
    let!(:default_instance) { create(:evolution_instance) }
    let!(:team_instance) { create(:evolution_instance, :team, tenant: default_instance.tenant) }
    let!(:other_instance) { create(:evolution_instance) }

    it 'belongs to the number that received it, or to the default one of its tenant' do
      expect(build(:whatsapp_message, tenant: default_instance.tenant, evolution_instance: team_instance).instance).to eq(team_instance)
      expect(build(:whatsapp_message, tenant: default_instance.tenant).instance).to eq(default_instance)
    end

    it 'refuses a number of another tenant' do
      message = build(:whatsapp_message, tenant: default_instance.tenant, evolution_instance: other_instance)

      expect(message).not_to be_valid
      expect(message.errors.full_messages).to eq(['Número deve ser da mesma empresa da mensagem'])
    end
  end

  it 'translates the origins' do
    expect(described_class.origin_types.keys.map { |key| I18n.t("enums.whatsapp/message.origin_type.#{key}") }).to eq(%w[Sistema Aparelho])
  end

  it 'translates the providers and the statuses' do
    expect(described_class.provider_types.keys.map { |key| I18n.t("enums.whatsapp/message.provider_type.#{key}") })
      .to eq(['Evolution API'])
    expect(described_class.status_types.keys.map { |key| I18n.t("enums.whatsapp/message.status_type.#{key}") })
      .to eq(%w[Pendente Enviada Falhou Indefinida])
  end
end
