module WhatsappConversationsHelper
  WHATSAPP_MODAL_ID = 'whatsapp_conversations_modal'.freeze
  WHATSAPP_LIST_FRAME_ID = 'whatsapp_conversations_list'.freeze
  WHATSAPP_THREAD_FRAME_ID = 'whatsapp_conversation_thread'.freeze
  WHATSAPP_PREVIEW_LENGTH = 80
  WHATSAPP_CONTENT_LABELS = {
    'audioMessage' => %i[audio mic], 'imageMessage' => %i[image image], 'videoMessage' => %i[video camera-video],
    'ptvMessage' => %i[video camera-video], 'documentMessage' => %i[document file-earmark],
    'documentWithCaptionMessage' => %i[document file-earmark], 'locationMessage' => %i[location geo-alt],
    'liveLocationMessage' => %i[location geo-alt], 'contactMessage' => %i[contact person-vcard],
    'contactsArrayMessage' => %i[contact person-vcard], 'stickerMessage' => %i[sticker emoji-smile],
    'reactionMessage' => %i[reaction hand-thumbs-up]
  }.freeze
  WHATSAPP_OTHER_LABEL = %i[other chat-square-dots].freeze
  WHATSAPP_STATUS_ICONS = { 'pending' => :clock, 'sent' => :check2, 'failed' => :'exclamation-circle-fill', 'unknown' => :'question-circle-fill' }.freeze
  WHATSAPP_TOOL_STATUSES = %w[ok not_found missing_filter no_access requested already_requested unavailable].freeze

  def whatsapp_conversations_button
    return unless can?(:read, :whatsapp_conversations)

    link_to whatsapp_conversations_path, id: 'whatsapp_conversations_button', class: 'navbar-action-btn', data: { turbo_stream: true },
                                         title: t('whatsapp.conversations.button_title'), aria: { label: t('whatsapp.conversations.button_title') } do
      concat content_tag(:span, icon(:whatsapp), class: 'navbar-action-icon')
      concat content_tag(:span, t('whatsapp.conversations.button'), class: 'navbar-action-label d-none d-md-inline')
    end
  end

  def whatsapp_conversations_list(filter_form, page, conversations)
    return whatsapp_filter_errors(filter_form) if filter_form.errors.any?
    return render('shared/no_content', message: t('whatsapp.conversations.empty')) if conversations.empty?

    render 'whatsapp/conversations/list', page:, conversations:
  end

  def whatsapp_thread_frame(conversation, page, before)
    return render('whatsapp/conversations/earlier', page:, before:) if before

    render 'whatsapp/conversations/thread', conversation:, page:
  end

  def whatsapp_conversation_name(conversation)
    conversation.name || conversation.formatted_phone || t('whatsapp.conversations.hidden_phone')
  end

  def whatsapp_conversation_phone(conversation)
    return t('whatsapp.conversations.hidden_phone') if conversation.hidden_phone?

    conversation.formatted_phone
  end

  def whatsapp_conversation_subtitle(conversation)
    profile = conversation.contact&.profile_type_name || t('whatsapp.conversations.unregistered')

    [whatsapp_conversation_phone(conversation), profile].join(' · ')
  end

  def whatsapp_conversation_time(message)
    sent_at = message.sent_at
    return l(sent_at, format: :hour_minute) if sent_at.today?
    return t('whatsapp.conversations.yesterday') if sent_at.yesterday?

    l(sent_at.to_date)
  end

  def whatsapp_day_label(date)
    return t('whatsapp.conversations.today') if date.today?
    return t('whatsapp.conversations.yesterday') if date.yesterday?

    l(date, format: :with_weekday)
  end

  def whatsapp_message_preview(message)
    text = whatsapp_message_text(message).to_s.squish.truncate(WHATSAPP_PREVIEW_LENGTH)

    safe_join([whatsapp_message_status(message), whatsapp_content_label(message), text.presence].compact, ' ')
  end

  def whatsapp_message_text(message)
    message.body.presence || message.copilot_message&.transcription.presence
  end

  def whatsapp_message_content(message)
    label = whatsapp_content_label(message)
    text = whatsapp_message_text(message)

    safe_join([(content_tag(:p, label, class: 'chat-bubble-kind') if label), (content_tag(:p, text, class: 'chat-bubble-text') if text)].compact)
  end

  def whatsapp_content_label(message)
    fallback = WHATSAPP_OTHER_LABEL if message.content_kind == :ignored
    kind, icon_name = WHATSAPP_CONTENT_LABELS.fetch(message.content_type, fallback)
    return if kind.nil?

    safe_join([icon(icon_name), t(kind, scope: 'whatsapp.conversations.content_types')], ' ')
  end

  def whatsapp_message_status(message)
    return unless message.sent?

    content_tag(:span, class: ['chat-status', "chat-status-#{message.status_type}"], title: message.status_type_name) do
      concat icon(WHATSAPP_STATUS_ICONS.fetch(message.status_type))
      concat content_tag(:span, message.status_type_name, class: 'visually-hidden')
    end
  end

  def whatsapp_message_error(message)
    return unless message.delivery_error?

    whatsapp_error_tag(t(message.status_type, scope: 'whatsapp.conversations.delivery_errors'), message.error_message)
  end

  def whatsapp_copilot_details(message)
    copilot_message = message.copilot_message
    return if copilot_message.nil?

    tools = copilot_message.tools_used.map { |tool| whatsapp_tool_tag(tool) }
    error = whatsapp_error_tag(t('whatsapp.conversations.copilot_error'), copilot_message.error_message) if copilot_message.error_message.present?
    details = [*tools, error].compact

    content_tag(:div, safe_join(details), class: 'chat-copilot') if details.any?
  end

  def whatsapp_conversation_error_icon(conversation)
    return unless conversation.with_error?

    title = t('whatsapp.conversations.with_error')
    content_tag(:span, class: 'text-danger', title:) do
      concat icon(:'exclamation-circle-fill')
      concat content_tag(:span, title, class: 'visually-hidden')
    end
  end

  def whatsapp_earlier_messages(page)
    return unless page.earlier?

    first = page.messages.first
    turbo_frame_tag whatsapp_earlier_frame_id(first), class: 'chat-earlier' do
      link_to t('whatsapp.conversations.load_earlier'), whatsapp_conversation_path(first, before: first.id),
              class: 'btn btn-sm btn-light btn-round', data: { action: 'chat#remember' }
    end
  end

  def whatsapp_earlier_frame_id(message)
    "whatsapp_messages_before_#{message.id}"
  end

  private

  def whatsapp_filter_errors(filter_form)
    content_tag(:div, filter_form.errors.full_messages.to_sentence, class: 'alert alert-danger m-3', role: :alert)
  end

  def whatsapp_tool_tag(tool)
    name = tool['name'].to_s
    subject = Dashboard::Copilot::SUBJECTS.include?(name) ? t(name, scope: 'copilot.metrics.subjects') : t('whatsapp.conversations.other_tool')
    status = WHATSAPP_TOOL_STATUSES.include?(tool['status'].to_s) ? tool['status'] : :other

    content_tag(:p, class: 'chat-copilot-tool') do
      concat icon(:robot, class: 'me-1')
      concat t('whatsapp.conversations.tool', subject:, status: t(status, scope: 'whatsapp.conversations.tool_statuses'))
    end
  end

  def whatsapp_error_tag(title, detail)
    content_tag(:p, class: 'chat-error') do
      concat icon(:'exclamation-circle-fill', class: 'me-1')
      concat [title, detail.presence].compact.join(': ')
    end
  end
end
