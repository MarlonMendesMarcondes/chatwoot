# Marcos da jornada de atendimento humano do ciclo atual da conversa:
#   journey_started_at           - entrada na fila humana (status passa a open vindo do bot, de uma resolução ou já na criação)
#   journey_opened_at            - primeira atribuição a um agente humano no ciclo (igual a journey_started_at se já havia agente)
#   journey_first_human_reply_at - primeira resposta pública de agente humano depois de journey_started_at
#   journey_closed_at            - conversa marcada como resolvida
#   journey_bot_started_at       - entrada no bot do ciclo (criação em inbox com bot ou volta para o bot)
# Voltar para o bot (pending) ou reabrir uma conversa resolvida inicia um novo ciclo e zera os marcos humanos.
# Sair de snoozed não é um novo ciclo.
module ConversationJourneyHandler
  extend ActiveSupport::Concern

  JOURNEY_KEYS = %w[journey_started_at journey_opened_at journey_first_human_reply_at journey_closed_at].freeze

  included do
    # Conversas que pesam nos indicadores ao vivo: abertas já na jornada humana, ou que entraram na fila ou foram
    # resolvidas desde `since`. Uma conversa atribuída ou respondida no período ou ainda está aberta ou foi resolvida nele.
    scope :in_journey_since, lambda { |since|
      where(status: :open).where.not(journey_started_at: nil)
                          .or(where(journey_started_at: since..))
                          .or(where(journey_closed_at: since..))
    }
  end

  def record_human_first_reply(message)
    return if journey_started_at.blank? || journey_first_human_reply_at.present?

    # update_columns: sem callbacks nem CONVERSATION_UPDATED, para não reavaliar regras de automação "conversa atualizada".
    # O valor chega ao painel no evento que a própria resposta dispara logo depois (waiting_since/first_reply).
    # rubocop:disable Rails/SkipsModelValidations
    update_columns(
      journey_first_human_reply_at: [message.created_at, journey_started_at].max,
      updated_at: Time.current
    )
    # rubocop:enable Rails/SkipsModelValidations
  end

  private

  def track_journey
    now = new_record? ? created_at : Time.current
    track_journey_status(now) if new_record? || status_changed?
    self.journey_opened_at = now if human_assigned_in_queue?
  end

  def human_assigned_in_queue?
    assignee_id_changed? && assignee_id.present? && open? && journey_started_at.present? && journey_opened_at.blank?
  end

  def track_journey_status(now)
    case status
    when 'open'
      open_journey_status(now)
    when 'pending'
      reset_journey
      self.journey_bot_started_at = now
    when 'resolved'
      self.journey_closed_at = now
    end
  end

  def open_journey_status(now)
    return if !new_record? && status_was == 'snoozed'

    start_journey_cycle(now)
    # Reabertura de uma conversa resolvida ou criação direto na fila: o ciclo não tem bot.
    self.journey_bot_started_at = nil if new_record? || status_was == 'resolved'
  end

  def start_journey_cycle(now)
    reset_journey
    self.journey_started_at = now
    self.journey_opened_at = now if assignee_id.present?
  end

  def reset_journey
    JOURNEY_KEYS.each { |key| self[key] = nil }
  end
end
