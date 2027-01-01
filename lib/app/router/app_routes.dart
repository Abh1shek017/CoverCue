/// Typed route paths and names across CoverCue.
abstract final class AppRoutes {
  static const String onboarding = '/onboarding';
  static const String dashboard = '/';
  static const String scan = '/scan';
  static const String processing = '/processing/:documentId';
  static const String documents = '/documents';
  static const String documentDetail = '/documents/:documentId';
  static const String documentChat = '/documents/:documentId/chat';
  static const String settings = '/settings';

  static String processingPath(String documentId) => '/processing/$documentId';

  static String documentDetailPath(
    String documentId, {
    int? page,
    String? highlightChunkId,
    String? quote,
  }) {
    final params = <String, String>{};
    if (page != null) params['page'] = '$page';
    if (highlightChunkId != null && highlightChunkId.isNotEmpty) {
      params['highlight'] = highlightChunkId;
    }
    if (quote != null && quote.trim().isNotEmpty) {
      params['quote'] = quote.trim();
    }
    return Uri(
      path: '/documents/$documentId',
      queryParameters: params.isEmpty ? null : params,
    ).toString();
  }

  static String documentChatPath(String documentId) =>
      '/documents/$documentId/chat';
}
