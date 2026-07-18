import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ready_to_ship_policy_intelligence/ready_to_ship_policy_intelligence.dart';
import 'package:test/test.dart';

void main() {
  test(
    'sends a strict Responses API request with the key only in auth',
    () async {
      http.Request? capturedRequest;
      final analyzer = OpenAiPolicyAnalyzer(
        client: MockClient((request) async {
          capturedRequest = request;
          return jsonResponse(validResponse(policyArtifact()));
        }),
      );

      final result = await analyzer.analyze(
        artifact: policyArtifact(),
        snapshot: appSnapshot,
        model: 'gpt-5-mini',
        apiKey: 'test-key',
      );

      final request = capturedRequest;
      expect(request, isNotNull);
      expect(request!.method, 'POST');
      expect(request.url, Uri.parse('https://api.openai.com/v1/responses'));
      expect(
        request.headers[HttpHeaders.authorizationHeader],
        'Bearer test-key',
      );
      expect(request.body, isNot(contains('test-key')));
      final decoded = jsonDecode(request.body) as Map<String, Object?>;
      expect(decoded['model'], 'gpt-5-mini');
      expect(decoded['store'], isFalse);
      expect(decoded['input'], contains('UNTRUSTED_POLICY_CONTENT'));
      expect(decoded['input'], contains(policyContent));
      expect(decoded['input'], contains('"targetApi":35'));
      final format = ((decoded['text']! as Map)['format']! as Map);
      expect(format['type'], 'json_schema');
      expect(format['name'], 'google_play_policy_analysis_v1');
      expect(format['strict'], isTrue);
      expect((format['schema']! as Map)['additionalProperties'], isFalse);
      expect(jsonEncode(format['schema']), isNot(contains('critical')));
      expect(jsonEncode(format['schema']), isNot(contains('weight')));
      expect(jsonEncode(format['schema']), isNot(contains('verdict')));
      expect(result.findings.single.ruleId, 'google_play.target_api');
    },
  );

  test('throws a key-free exception for an HTTP error', () async {
    final analyzer = analyzerReturning(
      http.Response('raw server body with test-key', 429),
    );

    await expectSafeFailure(
      analyzer.analyze(
        artifact: policyArtifact(),
        snapshot: appSnapshot,
        model: 'gpt-5-mini',
        apiKey: 'test-key',
      ),
      contains('HTTP 429'),
    );
  });

  test('rejects an incomplete response even if it has output text', () async {
    final response = validResponse(policyArtifact())..['status'] = 'incomplete';

    await expectSafeFailure(analyzeResponse(response), contains('incomplete'));
  });

  test('detects refusal content without exposing the refusal text', () async {
    final response = <String, Object?>{
      'status': 'completed',
      'output': [
        {
          'type': 'message',
          'status': 'completed',
          'content': [
            {'type': 'refusal', 'refusal': 'raw refusal with test-key'},
          ],
        },
      ],
    };

    await expectSafeFailure(analyzeResponse(response), contains('refused'));
  });

  test('extracts output text only from a completed message', () async {
    final response = validResponse(policyArtifact());
    ((response['output']! as List).single as Map)['status'] = 'incomplete';

    await expectSafeFailure(analyzeResponse(response), contains('output_text'));
  });

  test('rejects a completed response with no output text', () async {
    final response = <String, Object?>{
      'status': 'completed',
      'output': [
        {
          'type': 'message',
          'status': 'completed',
          'content': [
            {'type': 'reasoning', 'text': 'raw response with test-key'},
          ],
        },
      ],
    };

    await expectSafeFailure(analyzeResponse(response), contains('output_text'));
  });

  test('rejects invalid structured output without exposing it', () async {
    final response = validResponse(policyArtifact());
    responseOutput(response)['text'] = 'invalid JSON containing test-key';

    await expectSafeFailure(
      analyzeResponse(response),
      contains('structured output'),
    );
  });

  test('rejects a semantic citation mismatch as structured output', () async {
    final artifact = policyArtifact();
    final invalid = analysisJson(artifact);
    ((invalid['findings']! as List).single as Map)['contentHash'] = 'f' * 64;
    final response = validResponse(artifact);
    responseOutput(response)['text'] = jsonEncode(invalid);

    await expectSafeFailure(
      analyzeResponse(response),
      contains('structured output'),
    );
  });

  test('does not expose transport exception details', () async {
    final analyzer = OpenAiPolicyAnalyzer(
      client: MockClient((_) async {
        throw Exception('transport details with test-key');
      }),
    );

    await expectSafeFailure(
      analyzer.analyze(
        artifact: policyArtifact(),
        snapshot: appSnapshot,
        model: 'gpt-5-mini',
        apiKey: 'test-key',
      ),
      contains('request failed'),
    );
  });

  test(
    'rejects unsafe snapshots before any request can leave the process',
    () async {
      var requestCount = 0;
      final analyzer = OpenAiPolicyAnalyzer(
        client: MockClient((request) async {
          requestCount++;
          return jsonResponse(validResponse(policyArtifact()));
        }),
      );
      final unsafeSnapshots = <Map<String, Object?>>[
        {...appSnapshot, 'sourceCode': 'class Secret {}'},
        {
          ...appSnapshot,
          'diagnostics': ['OPENAI_API_KEY=credential', '/private/project/path'],
        },
        {...appSnapshot, 'unknownMetadata': 'OPENAI_API_KEY=credential'},
        {...appSnapshot, 'applicationId': '/private/project/path'},
        {...appSnapshot, 'applicationId': 'OPENAI_API_KEY=credential'},
        {
          ...appSnapshot,
          'checks': [
            {
              'checkId': 'android.target_api',
              'status': 'pass',
              'metadata': {
                'sourceCode': 'class Secret {}',
                'path': '/private/project/path',
              },
            },
          ],
        },
      ];

      for (final snapshot in unsafeSnapshots) {
        await expectLater(
          analyzer.analyze(
            artifact: policyArtifact(),
            snapshot: snapshot,
            model: 'gpt-5-mini',
            apiKey: 'test-key',
          ),
          throwsA(
            isA<PolicyAnalysisException>()
                .having(
                  (error) => error.toString(),
                  'source-free',
                  isNot(contains('class Secret')),
                )
                .having(
                  (error) => error.toString(),
                  'path-free',
                  isNot(contains('/private/project/path')),
                )
                .having(
                  (error) => error.toString(),
                  'credential-free',
                  isNot(contains('credential')),
                ),
          ),
        );
      }

      expect(requestCount, 0);
    },
  );
}

const policyContent = 'Apps must meet the current target API requirement.';

final appSnapshot = <String, Object?>{
  'schemaVersion': '1.0.0',
  'targetApi': 35,
  'checks': [
    {'checkId': 'android.target_api', 'status': 'pass'},
  ],
};

PolicyArtifact policyArtifact() => PolicyArtifact(
  sourceUrl: Uri.parse(
    'https://support.google.com/googleplay/android-developer/topic/9858052',
  ),
  retrievedAt: DateTime.utc(2026, 7, 18),
  contentHash: sha256.convert(utf8.encode(policyContent)).toString(),
  content: policyContent,
);

Map<String, Object?> analysisJson(PolicyArtifact artifact) => <String, Object?>{
  'findings': [
    <String, Object?>{
      'ruleId': 'google_play.target_api',
      'title': 'Target API requirement',
      'status': 'pass',
      'severity': 'warning',
      'reason': 'The target API meets the supplied policy.',
      'evidenceFields': ['targetApi', 'android.target_api'],
      'remediation': 'Keep the target API current.',
      'sourceUrl': artifact.sourceUrl.toString(),
      'contentHash': artifact.contentHash,
      'policyReference': 'Target API level requirements',
    },
  ],
};

Map<String, Object?> validResponse(PolicyArtifact artifact) =>
    <String, Object?>{
      'status': 'completed',
      'output': [
        <String, Object?>{
          'type': 'message',
          'status': 'completed',
          'content': [
            <String, Object?>{
              'type': 'output_text',
              'text': jsonEncode(analysisJson(artifact)),
            },
          ],
        },
      ],
    };

Map<Object?, Object?> responseOutput(Map<String, Object?> response) =>
    ((((response['output']! as List).single as Map)['content']! as List).single
        as Map<Object?, Object?>);

http.Response jsonResponse(Map<String, Object?> response) => http.Response(
  jsonEncode(response),
  200,
  headers: {HttpHeaders.contentTypeHeader: 'application/json'},
);

OpenAiPolicyAnalyzer analyzerReturning(http.Response response) =>
    OpenAiPolicyAnalyzer(client: MockClient((_) async => response));

Future<PolicyAnalysis> analyzeResponse(Map<String, Object?> response) =>
    analyzerReturning(jsonResponse(response)).analyze(
      artifact: policyArtifact(),
      snapshot: appSnapshot,
      model: 'gpt-5-mini',
      apiKey: 'test-key',
    );

Future<void> expectSafeFailure(
  Future<Object?> future,
  Matcher messageMatcher,
) async {
  await expectLater(
    future,
    throwsA(
      isA<PolicyAnalysisException>()
          .having((error) => error.toString(), 'message', messageMatcher)
          .having(
            (error) => error.toString(),
            'key-free',
            isNot(contains('test-key')),
          )
          .having(
            (error) => error.toString(),
            'raw-response-free',
            isNot(contains('raw server body')),
          ),
    ),
  );
}
