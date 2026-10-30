import 'package:flutter/foundation.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:noteloom/core/utils/url_utils.dart';
import 'package:noteloom/domain/entities/extracted_content.dart';
import 'package:noteloom/domain/entities/note.dart';

class WebPageParserResult {
  const WebPageParserResult({
    required this.title,
    required this.canonicalUrl,
    required this.status,
    this.description,
    this.bodyText,
    this.publishedAt,
    this.links = const [],
    this.headings = const [],
    this.warnings = const [],
  });

  final String title;
  final String canonicalUrl;
  final ExtractionStatus status;
  final String? description;
  final String? bodyText;
  final DateTime? publishedAt;
  final List<String> links;
  final List<String> headings;
  final List<String> warnings;
}

class WebPageParserParams {
  const WebPageParserParams({
    required this.html,
    required this.sourceUrl,
  });

  final String html;
  final String sourceUrl;
}

/// Standalone top-level function that can be run in compute()
WebPageParserResult parseWebPageInIsolate(WebPageParserParams params) {
  final html = params.html;
  final sourceUrl = params.sourceUrl;
  final warnings = <String>[];

  final doc = html_parser.parse(html);

  // 1. Title: og:title > <title> > h1 > fallback
  String? title;
  for (final meta in doc.querySelectorAll('meta')) {
    final prop = meta.attributes['property']?.toLowerCase() ?? meta.attributes['name']?.toLowerCase();
    if (prop == 'og:title') {
      title = meta.attributes['content']?.trim();
      break;
    }
  }
  if (title == null || title.isEmpty) {
    title = doc.querySelector('title')?.text.trim();
  }
  if (title == null || title.isEmpty) {
    title = doc.querySelector('h1')?.text.trim();
  }
  if (title == null || title.isEmpty) {
    title = UrlUtils.extractHostOrTitle(sourceUrl);
  }

  // 2. Canonical URL
  String canonicalUrl = sourceUrl;
  final linkCanonical = doc.querySelector('link[rel="canonical"]')?.attributes['href'];
  if (linkCanonical != null && linkCanonical.trim().isNotEmpty) {
    final parsedCanonical = Uri.tryParse(linkCanonical.trim());
    if (parsedCanonical != null &&
        (parsedCanonical.scheme == 'http' || parsedCanonical.scheme == 'https')) {
      canonicalUrl = UrlUtils.normalizeUrl(linkCanonical.trim());
    } else {
      final baseUri = Uri.tryParse(sourceUrl);
      if (baseUri != null) {
        final resolved = baseUri.resolve(linkCanonical.trim());
        if (resolved.scheme == 'http' || resolved.scheme == 'https') {
          canonicalUrl = UrlUtils.normalizeUrl(resolved.toString());
        }
      }
    }
  }

  // 3. Meta description
  String? description;
  for (final meta in doc.querySelectorAll('meta')) {
    final prop = meta.attributes['property']?.toLowerCase() ?? meta.attributes['name']?.toLowerCase();
    if (prop == 'og:description' || prop == 'description') {
      final content = meta.attributes['content']?.trim();
      if (content != null && content.isNotEmpty) {
        description = content;
        break;
      }
    }
  }

  // 4. Published date
  DateTime? publishedAt;
  for (final meta in doc.querySelectorAll('meta')) {
    final prop = meta.attributes['property']?.toLowerCase() ?? meta.attributes['name']?.toLowerCase();
    if (prop == 'article:published_time' || prop == 'date' || prop == 'pubdate') {
      final dateStr = meta.attributes['content']?.trim();
      if (dateStr != null) {
        publishedAt = DateTime.tryParse(dateStr);
        if (publishedAt != null) break;
      }
    }
  }
  if (publishedAt == null) {
    final timeEl = doc.querySelector('time[datetime]');
    if (timeEl != null) {
      final dateStr = timeEl.attributes['datetime']?.trim();
      if (dateStr != null) {
        publishedAt = DateTime.tryParse(dateStr);
      }
    }
  }

  // 5. Headings (h1 - h3)
  final headings = <String>[];
  for (final el in doc.querySelectorAll('h1, h2, h3')) {
    final text = el.text.trim();
    if (text.isNotEmpty && !headings.contains(text)) {
      headings.add(text);
    }
  }

  // 6. Collect useful outbound links (http/https only, de-duplicated, stripped tracking, cap 50)
  final links = <String>[];
  for (final a in doc.querySelectorAll('a[href]')) {
    final href = a.attributes['href']?.trim();
    if (href == null || href.isEmpty) continue;
    final parsed = Uri.tryParse(href);
    if (parsed == null) continue;

    String? fullUrl;
    if (parsed.scheme == 'http' || parsed.scheme == 'https') {
      fullUrl = href;
    } else if (href.startsWith('/')) {
      final baseUri = Uri.tryParse(sourceUrl);
      if (baseUri != null) {
        fullUrl = baseUri.resolve(href).toString();
      }
    }

    if (fullUrl != null) {
      final clean = UrlUtils.normalizeUrl(fullUrl);
      if (!links.contains(clean) && clean != sourceUrl && clean != canonicalUrl) {
        links.add(clean);
        if (links.length >= 50) break;
      }
    }
  }

  // 7. Strip unwanted tags and hidden elements for readable text extraction
  // Elements to remove:
  final elementsToRemove = doc.querySelectorAll(
    'script, style, noscript, nav, header, footer, aside, form, iframe, svg, [hidden], [aria-hidden="true"]',
  );
  for (final el in elementsToRemove) {
    el.remove();
  }

  // Also check inline style for display:none
  for (final el in doc.querySelectorAll('[style*="display:none"], [style*="display: none"]')) {
    el.remove();
  }

  // Heuristic: prefer <article> or <main>, otherwise look for block with highest text density
  dom.Element? contentContainer = doc.querySelector('article') ?? doc.querySelector('main');
  if (contentContainer == null) {
    // Search body divs / sections for highest text density
    final candidates = doc.body?.querySelectorAll('div, section') ?? [];
    int maxLen = 0;
    dom.Element? bestCandidate;

    for (final candidate in candidates) {
      final textLen = candidate.text.trim().length;
      if (textLen > maxLen) {
        maxLen = textLen;
        bestCandidate = candidate;
      }
    }
    contentContainer = bestCandidate ?? doc.body;
  }

  String rawBody = contentContainer?.text ?? '';
  // Collapse whitespace
  rawBody = rawBody.replaceAll(RegExp(r'\s+'), ' ').trim();

  // Cap at ~30k chars with a warning
  String? finalBody;
  if (rawBody.isNotEmpty) {
    if (rawBody.length > 30000) {
      finalBody = rawBody.substring(0, 30000);
      warnings.add('Content exceeded 30,000 characters and was truncated.');
    } else {
      finalBody = rawBody;
    }
  }

  // Determine ExtractionStatus
  ExtractionStatus status = ExtractionStatus.full;
  if (finalBody == null || finalBody.length < 150) {
    status = ExtractionStatus.partial;
    warnings.add('Page contains minimal static text and may rely on JavaScript rendering. You can paste text manually.');
  }

  return WebPageParserResult(
    title: title,
    canonicalUrl: canonicalUrl,
    status: status,
    description: description,
    bodyText: finalBody,
    publishedAt: publishedAt,
    links: links,
    headings: headings,
    warnings: warnings,
  );
}

class WebPageContentExtractorHelper {
  const WebPageContentExtractorHelper();

  Future<ExtractedContent> parseHtml({
    required String html,
    required String sourceUrl,
  }) async {
    final params = WebPageParserParams(html: html, sourceUrl: sourceUrl);
    // Execute parser in isolate or compute
    final result = await compute(parseWebPageInIsolate, params);

    return ExtractedContent(
      sourceUrl: sourceUrl,
      canonicalUrl: result.canonicalUrl,
      platform: SourcePlatform.other,
      title: result.title,
      status: result.status,
      description: result.description,
      bodyText: result.bodyText,
      publishedAt: result.publishedAt,
      links: result.links,
      headings: result.headings,
      warnings: result.warnings,
      fieldOrigins: const {
        'title': ContentFieldOrigin.extracted,
        'bodyText': ContentFieldOrigin.extracted,
      },
    );
  }
}
