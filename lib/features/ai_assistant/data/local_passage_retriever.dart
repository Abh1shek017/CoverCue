import 'dart:math' as math;

import '../../documents/domain/models/document_models.dart';

/// Pure-Dart local passage retriever using BM25-style scoring with phrase,
/// section-heading, and numeric/currency boosting for insurance documents.
class LocalPassageRetriever {
  const LocalPassageRetriever();

  static const Set<String> _stopWords = {
    'a',
    'an',
    'and',
    'are',
    'as',
    'at',
    'be',
    'by',
    'can',
    'do',
    'does',
    'for',
    'from',
    'how',
    'i',
    'in',
    'is',
    'it',
    'me',
    'my',
    'of',
    'on',
    'or',
    'tell',
    'that',
    'the',
    'this',
    'to',
    'under',
    'was',
    'what',
    'when',
    'where',
    'which',
    'who',
    'will',
    'with',
    'would',
  };

  List<TextChunk> retrieve({
    required String query,
    required List<TextChunk> chunks,
    int topK = 6,
  }) {
    if (chunks.isEmpty) return const [];
    if (chunks.length <= topK) return List<TextChunk>.from(chunks);

    final queryTokens = _tokenize(query);
    if (queryTokens.isEmpty) {
      return chunks.take(topK).toList();
    }

    final normalizedQuery = query.toLowerCase().trim();
    final docTokensList = chunks
        .map((c) => _tokenize('${c.sectionTitle ?? ''} ${c.content}'))
        .toList();
    final avgDocLen = docTokensList.fold<int>(0, (s, t) => s + t.length) /
        math.max(1, docTokensList.length);

    // Document frequency per query token
    final df = <String, int>{};
    for (final token in queryTokens.toSet()) {
      df[token] = docTokensList.where((tokens) => tokens.contains(token)).length;
    }

    const k1 = 1.4;
    const b = 0.72;
    final n = chunks.length;

    final scored = <(TextChunk, double)>[];
    for (var i = 0; i < chunks.length; i++) {
      final chunk = chunks[i];
      final tokens = docTokensList[i];
      if (tokens.isEmpty) continue;

      final tf = <String, int>{};
      for (final tok in tokens) {
        tf[tok] = (tf[tok] ?? 0) + 1;
      }

      var score = 0.0;
      for (final qTok in queryTokens.toSet()) {
        final freq = tf[qTok] ?? 0;
        if (freq == 0) continue;
        final docFreq = df[qTok] ?? 0;
        final idf = math.log(1 + (n - docFreq + 0.5) / (docFreq + 0.5));
        final denom = freq + k1 * (1 - b + b * (tokens.length / avgDocLen));
        score += idf * ((freq * (k1 + 1)) / denom);

        // Boost numbers, currency values, and policy codes
        if (RegExp(r'\d').hasMatch(qTok)) {
          score += 0.9;
        }
      }

      // Exact phrase bonus
      final lowerContent = chunk.content.toLowerCase();
      if (normalizedQuery.length >= 6 && lowerContent.contains(normalizedQuery)) {
        score += 2.0;
      }

      // Heading bonus
      final heading = chunk.sectionTitle?.toLowerCase() ?? '';
      if (heading.isNotEmpty) {
        final headingMatches =
            queryTokens.toSet().where((t) => heading.contains(t)).length;
        score += headingMatches * 0.65;
      }

      if (score > 0) {
        scored.add((chunk, score));
      }
    }

    if (scored.isEmpty) {
      return chunks.take(topK).toList();
    }

    scored.sort((a, b) => b.$2.compareTo(a.$2));
    return scored.take(topK).map((e) => e.$1).toList();
  }

  List<String> _tokenize(String input) {
    final cleaned = input
        .toLowerCase()
        .replaceAll(RegExp(r'[^\p{L}\p{N}\s/-]', unicode: true), ' ');
    return cleaned
        .split(RegExp(r'\s+'))
        .where((t) => t.length >= 2 && !_stopWords.contains(t))
        .toList();
  }
}
