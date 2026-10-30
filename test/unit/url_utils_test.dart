import 'package:flutter_test/flutter_test.dart';
import 'package:noteloom/core/utils/url_utils.dart';

void main() {
  group('UrlUtils Tests', () {
    test('isValidWebUrl correctly validates URLs', () {
      expect(UrlUtils.isValidWebUrl('https://www.youtube.com/watch?v=123'), isTrue);
      expect(UrlUtils.isValidWebUrl('http://example.com/test'), isTrue);
      expect(UrlUtils.isValidWebUrl('ftp://example.com'), isFalse);
      expect(UrlUtils.isValidWebUrl('not a url'), isFalse);
      expect(UrlUtils.isValidWebUrl(''), isFalse);
      expect(UrlUtils.isValidWebUrl(null), isFalse);
    });

    test('extractFirstUrl retrieves URL from text containing description', () {
      const text = 'Check out this awesome recipe at https://youtube.com/watch?v=abc! It was amazing.';
      final url = UrlUtils.extractFirstUrl(text);
      expect(url, 'https://youtube.com/watch?v=abc!');
      final clean = UrlUtils.extractFirstUrl('https://youtu.be/def is great');
      expect(clean, 'https://youtu.be/def');
    });

    test('detectPlatform identifies platforms', () {
      expect(UrlUtils.detectPlatform('https://www.youtube.com/watch?v=abc'), 'YouTube');
      expect(UrlUtils.detectPlatform('https://youtu.be/abc'), 'YouTube');
      expect(UrlUtils.detectPlatform('https://www.instagram.com/reel/xyz/'), 'Instagram');
      expect(UrlUtils.detectPlatform('https://www.facebook.com/watch/?v=123'), 'Facebook');
      expect(UrlUtils.detectPlatform('https://medium.com/article'), 'Web');
    });

    test('normalizeUrl strips tracking query parameters', () {
      final normalized = UrlUtils.normalizeUrl(
          'https://www.youtube.com/watch?v=123&utm_source=twitter&utm_medium=social&si=abc');
      expect(normalized, 'https://www.youtube.com/watch?v=123');
    });

    test('extractHostOrTitle cleans host representation', () {
      expect(UrlUtils.extractHostOrTitle('https://www.github.com/flutter/flutter'), 'github.com');
      expect(UrlUtils.extractHostOrTitle('https://flutter.dev/docs'), 'flutter.dev');
    });
  });
}
