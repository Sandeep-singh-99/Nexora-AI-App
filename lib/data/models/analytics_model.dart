import '../../domain/entities/analytics_entity.dart';

class AnalyticsModel extends AnalyticsEntity {
  const AnalyticsModel({
    required super.totalRequests,
    required super.totalTokensUsed,
    super.promptTokens,
    super.completionTokens,
    super.estimatedCostUsd,
    required super.dailyUsage,
    required super.providerBreakdown,
  });

  factory AnalyticsModel.fromJson(Map<String, dynamic> json) {
    final daily =
        ((json['timeline'] ?? json['daily_usage'] ?? json['daily']) as List?)
                ?.map((d) {
              final m = d as Map<String, dynamic>;
              return DailyTokenUsage(
                date: m['date'] as String? ?? '',
                label: m['label'] as String?,
                promptTokens: m['prompt_tokens'] as int? ?? 0,
                completionTokens: m['completion_tokens'] as int? ?? 0,
                totalTokens: m['total_tokens'] as int? ??
                    ((m['prompt_tokens'] as int? ?? 0) +
                        (m['completion_tokens'] as int? ?? 0)),
              );
            }).toList() ??
            [];

    final providers =
        ((json['provider_breakdown'] ?? json['providers']) as List?)?.map((p) {
              final m = p as Map<String, dynamic>;
              return ProviderBreakdown(
                provider: m['provider'] as String? ?? 'Gemini',
                requestsCount:
                    (m['requests'] ?? m['requests_count']) as int? ?? 0,
                totalTokens: (m['tokens'] ?? m['total_tokens']) as int? ?? 0,
              );
            }).toList() ??
            [];

    return AnalyticsModel(
      totalRequests: json['total_requests'] as int? ?? 0,
      totalTokensUsed:
          (json['total_tokens'] ?? json['total_tokens_used']) as int? ?? 0,
      promptTokens: json['prompt_tokens'] as int? ??
          daily.fold(0, (sum, point) => sum + point.promptTokens),
      completionTokens: json['completion_tokens'] as int? ??
          daily.fold(0, (sum, point) => sum + point.completionTokens),
      estimatedCostUsd: (json['estimated_cost_usd'] as num?)?.toDouble(),
      dailyUsage: daily,
      providerBreakdown: providers,
    );
  }
}
