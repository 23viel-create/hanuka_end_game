import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hanukkah_hunt/services/gemini_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

final _jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3]);

Map<String, dynamic> _okBody(String text) => {
  'candidates': [
    {
      'content': {
        'parts': [
          {'text': text},
        ],
      },
      'finishReason': 'STOP',
    },
  ],
};

GeminiService _service(MockClientHandler handler, {String key = 'KEY'}) =>
    GeminiService(
      apiKey: key,
      client: MockClient(handler),
      maxAttempts: 2,
      timeout: const Duration(seconds: 2),
    );

Future<GeminiException> _expectError(Future<Object?> future) async {
  try {
    await future;
  } on GeminiException catch (e) {
    return e;
  }
  fail('Expected GeminiException');
}

void main() {
  test('sends a well-formed request and parses a passing verdict', () async {
    late http.Request captured;
    final service = _service((req) async {
      captured = req;
      return http.Response(
        jsonEncode(
          _okBody(
            '{"confidence": 85, "passed": true, "reason": "רואים חנוכייה"}',
          ),
        ),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    final verdict = await service.verifyImage(image: _jpeg, task: 'חנוכייה');
    expect(verdict.passed, isTrue);
    expect(verdict.confidence, 85);
    expect(verdict.reason, 'רואים חנוכייה');

    expect(
      captured.url.path,
      '/v1beta/models/gemini-2.5-flash:generateContent',
    );
    // API key goes in the header, never in the URL.
    expect(captured.headers['x-goog-api-key'], 'KEY');
    expect(captured.url.hasQuery, isFalse);
    expect(captured.url.toString(), isNot(contains('KEY')));
    final body = jsonDecode(captured.body) as Map<String, dynamic>;
    final parts = body['contents'][0]['parts'] as List;
    expect(parts[1]['inline_data']['mime_type'], 'image/jpeg');
    expect(base64Decode(parts[1]['inline_data']['data'] as String), _jpeg);
    expect(body['generationConfig']['responseMimeType'], 'application/json');
  });

  group('threshold >= 60', () {
    test('59 fails even if the model says passed', () {
      final v = GeminiService.parseVerdictText(
        '{"confidence": 59, "passed": true, "reason": "x"}',
      );
      expect(v.passed, isFalse);
      expect(v.modelPassed, isTrue);
    });

    test('60 passes', () {
      expect(
        GeminiService.parseVerdictText(
          '{"confidence": 60, "passed": false, "reason": "x"}',
        ).passed,
        isTrue,
      );
    });
  });

  test('integer 1 means 1% (not scaled to 100) and fails', () {
    final v = GeminiService.parseVerdictText(
      '{"confidence": 1, "passed": false, "reason": "x"}',
    );
    expect(v.confidence, 1);
    expect(v.passed, isFalse);
    expect(
      GeminiService.parseVerdictText(
        '{"confidence": 1.0, "passed": false, "reason": "x"}',
      ).confidence,
      1,
    );
    expect(
      GeminiService.parseVerdictText(
        '{"confidence": 0.65, "passed": true, "reason": "x"}',
      ).confidence,
      65,
    );
  });

  test('tolerates markdown fences, string numbers and fractions', () {
    final fenced = GeminiService.parseVerdictText(
      '```json\n{"confidence": "72%", "passed": "true", "reason": "ok"}\n```',
    );
    expect(fenced.confidence, 72);
    expect(fenced.passed, isTrue);
    expect(
      GeminiService.parseVerdictText(
        '{"confidence": 0.9, "passed": true, "reason": ""}',
      ).confidence,
      90,
    );
  });

  test('garbage text is a badResponse error', () {
    expect(
      () => GeminiService.parseVerdictText('I think it is a menorah'),
      throwsA(
        isA<GeminiException>().having(
          (e) => e.type,
          'type',
          GeminiErrorType.badResponse,
        ),
      ),
    );
  });

  test('429 maps to quota error in Hebrew without retrying', () async {
    var calls = 0;
    final e = await _expectError(
      _service((_) async {
        calls++;
        return http.Response(
          jsonEncode({
            'error': {'code': 429, 'status': 'RESOURCE_EXHAUSTED'},
          }),
          429,
        );
      }).verifyImage(image: _jpeg, task: 't'),
    );
    expect(e.type, GeminiErrorType.quotaExceeded);
    expect(e.messageHe, contains('מכסת'));
    expect(calls, 1);
  });

  test('invalid API key', () async {
    final e = await _expectError(
      _service(
        (_) async => http.Response(
          jsonEncode({
            'error': {
              'code': 400,
              'status': 'INVALID_ARGUMENT',
              'message': 'API key not valid. Please pass a valid API key.',
            },
          }),
          400,
        ),
      ).verifyImage(image: _jpeg, task: 't'),
    );
    expect(e.type, GeminiErrorType.invalidApiKey);
  });

  test('network failure is retried, then reported in Hebrew', () async {
    var calls = 0;
    final e = await _expectError(
      _service((_) async {
        calls++;
        throw const SocketException('no route');
      }).verifyImage(image: _jpeg, task: 't'),
    );
    expect(calls, 2);
    expect(e.type, GeminiErrorType.network);
    expect(e.messageHe, contains('אינטרנט'));
  });

  test('503 then success recovers', () async {
    var calls = 0;
    final v = await _service((_) async {
      calls++;
      if (calls == 1) return http.Response('overloaded', 503);
      return http.Response(
        jsonEncode(_okBody('{"confidence":90,"passed":true,"reason":"r"}')),
        200,
      );
    }).verifyImage(image: _jpeg, task: 't');
    expect(v.passed, isTrue);
    expect(calls, 2);
  });

  test('blocked prompt', () async {
    final e = await _expectError(
      _service(
        (_) async => http.Response(
          jsonEncode({
            'promptFeedback': {'blockReason': 'SAFETY'},
          }),
          200,
        ),
      ).verifyImage(image: _jpeg, task: 't'),
    );
    expect(e.type, GeminiErrorType.blocked);
  });

  test('missing API key fails fast', () async {
    final e = await _expectError(
      _service(
        (_) async => fail('should not call'),
        key: '',
      ).verifyImage(image: _jpeg, task: 't'),
    );
    expect(e.type, GeminiErrorType.missingApiKey);
  });

  test('mime sniffing', () {
    expect(
      GeminiService.mimeTypeOf(
        Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0, 0, 0, 0]),
      ),
      'image/png',
    );
    expect(GeminiService.mimeTypeOf(_jpeg), 'image/jpeg');
  });
}
