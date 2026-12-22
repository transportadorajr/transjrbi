module Evolution
  class MediaRequest < Entity
    attribute :external_id, field: %w[message key id], type: :string
    attribute :convert_to_mp4, field: 'convertToMp4', type: :boolean
  end
end
