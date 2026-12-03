# Indicadores ao vivo da jornada de atendimento humano, no padrão do monitoramento que a operação usava na Blip:
#   agora    - em espera na fila, maior espera, em atendimento, aguardando 1ª resposta
#   no dia   - finalizados e médias (TME, 1ª resposta, TMA, tempo no bot) dos marcos ocorridos desde `since`
# Usa os marcos gravados em conversations por ConversationJourneyHandler. Durações em segundos.
#
# O atendimento começa na atribuição a um agente ou na primeira resposta humana, o que vier primeiro. Assim uma conversa
# respondida por um supervisor sem atribuição sai da fila e entra em atendimento.
class V2::Reports::JourneyMetricsBuilder
  COLUMNS = %i[
    team_id assignee_id status created_at journey_started_at journey_opened_at journey_first_human_reply_at journey_closed_at
  ].freeze
  # Conversa que nasce direto na fila humana tem journey_started_at igual a created_at: não passou pelo bot.
  MIN_BOT_SECONDS = 1

  pattr_initialize [:account!, :since!, :team_id]

  def summary
    metrics_for(rows)
  end

  def by_team
    grouped_metrics(:team_id)
  end

  def by_agent
    grouped_metrics(:assignee_id)
  end

  private

  def rows
    @rows ||= begin
      scope = account.conversations.in_journey_since(since)
      scope = scope.where(team_id: team_id) if team_id
      scope.pluck(*COLUMNS).map { |values| COLUMNS.zip(values).to_h }
    end
  end

  def grouped_metrics(key)
    rows.group_by { |row| row[key] }.filter_map do |id, group_rows|
      metrics_for(group_rows).merge(key => id) if id
    end
  end

  def metrics_for(group_rows)
    live_metrics(group_rows).merge(day_metrics(group_rows))
  end

  def live_metrics(group_rows)
    waiting = group_rows.select { |row| waiting?(row) }
    in_service = group_rows.select { |row| in_service?(row) }

    {
      waiting: waiting.size,
      longest_wait: waiting.map { |row| (now - row[:journey_started_at]).round }.max,
      in_service: in_service.size,
      awaiting_first_reply: in_service.count { |row| row[:journey_first_human_reply_at].nil? }
    }
  end

  def day_metrics(group_rows)
    {
      resolved: group_rows.count { |row| in_period?(row[:journey_closed_at]) },
      average_wait: average_duration(group_rows) { |row| [row[:journey_started_at], service_started_at(row)] },
      average_first_reply: average_duration(group_rows) { |row| [row[:journey_started_at], row[:journey_first_human_reply_at]] },
      average_handling: average_duration(group_rows) { |row| [service_started_at(row), row[:journey_closed_at]] },
      average_bot_time: average_duration(group_rows.select { |row| bot_handled?(row) }) do |row|
        [row[:created_at], row[:journey_started_at]]
      end
    }
  end

  def waiting?(row)
    row[:status] == 'open' && row[:journey_started_at].present? && service_started_at(row).nil?
  end

  def in_service?(row)
    row[:status] == 'open' && service_started_at(row).present?
  end

  def service_started_at(row)
    [row[:journey_opened_at], row[:journey_first_human_reply_at]].compact.min
  end

  def bot_handled?(row)
    row[:journey_started_at].present? && row[:journey_started_at] - row[:created_at] >= MIN_BOT_SECONDS
  end

  def in_period?(time)
    time.present? && time >= since
  end

  # Média das etapas que terminaram no período. O bloco devolve [início, fim] de cada etapa.
  def average_duration(group_rows)
    durations = group_rows.filter_map do |row|
      start, finish = yield(row)
      finish - start if start.present? && in_period?(finish)
    end
    return if durations.empty?

    (durations.sum / durations.size).round
  end

  def now
    @now ||= Time.current
  end
end
