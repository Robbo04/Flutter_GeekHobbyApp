import 'dart:convert';
import 'dart:io';

import 'package:app_geek_hobby_app/services/anilist/anilist_api.dart';
import 'package:app_geek_hobby_app/services/anilist/anilist_exceptions.dart';
import 'package:app_geek_hobby_app/services/anilist/anilist_rate_limiter.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:graphql_flutter/graphql_flutter.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  late Directory tempDirectory;

  setUp(() async {
    tempDirectory = await Directory.systemTemp.createTemp('anilist_limit_test_');
    Hive.init(tempDirectory.path);
    await Hive.openBox<int>('anilist_stats');
  });

  tearDown(() async {
    await Hive.close();
    if (tempDirectory.existsSync()) {
      await tempDirectory.delete(recursive: true);
    }
  });

  test('429 response reports rate limit and blocks immediate retry', () async {
    var requestCount = 0;
    final httpClient = MockClient((_) async {
      requestCount++;
      return http.Response(
        jsonEncode({
          'errors': [
            {
              'message': 'Too Many Requests.',
              'extensions': {'status': 429},
            },
          ],
        }),
        429,
        headers: {'content-type': 'application/json'},
      );
    });
    final client = GraphQLClient(
      link: HttpLink(
        'https://graphql.anilist.co',
        httpClient: httpClient,
      ),
      cache: GraphQLCache(),
    );
    final rateLimiter = AniListRateLimiter(Hive.box<int>('anilist_stats'));
    final api = AniListAPI(client, rateLimiter);

    await expectLater(
      api.searchAnime(search: 'test', page: 1, perPage: 1),
      throwsA(isA<AniListRateLimitException>()),
    );
    await expectLater(
      api.searchAnime(search: 'test', page: 1, perPage: 1),
      throwsA(isA<AniListRateLimitException>()),
    );

    expect(requestCount, 1);
  });
}