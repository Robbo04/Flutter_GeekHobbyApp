import 'dart:io';

import 'package:app_geek_hobby_app/enums/age_ratings/game_age.dart';
import 'package:app_geek_hobby_app/core/themes/app_theme.dart';
import 'package:app_geek_hobby_app/models/item/game.dart';
import 'package:app_geek_hobby_app/services/anilist_service.dart';
import 'package:app_geek_hobby_app/services/rawg_service.dart';
import 'package:app_geek_hobby_app/screens/suggestions.dart';
import 'package:app_geek_hobby_app/widgets/cards/swipable_itemcard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

class _FakeRawgService implements RawgService {
  _FakeRawgService(this.games);

  final List<Game> games;

  @override
  Future<List<Game>> fetchGames({
    String search = '',
    String? genre,
    int page = 1,
    int pageSize = 20,
    String ordering = '-added',
    int daysToCache = 30,
    Duration cacheTTLHours = const Duration(days: 3),
    bool searchPrecise = false,
    String excludeStores = '',
    String excludePlatforms = '',
    int minRatingsCount = 0,
  }) async => games;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAniListService implements AniListService {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late Directory tempDirectory;

  setUp(() async {
    tempDirectory = await Directory.systemTemp.createTemp(
      'suggestions_landscape_test_',
    );
    Hive.init(tempDirectory.path);
    await Hive.openBox<int>('games_owned_collection_id');
    await Hive.openBox<int>('games_wishlist_collection_id');
    await Hive.openBox<int>('games_backlog_collection_id');
    await Hive.openBox<int>('games_completed_collection_id');

    RawgService.instance = _FakeRawgService([
      Game(
        id: 1,
        name: 'Landscape test game',
        studio: 'Test studio',
        yearReleased: 2024,
        imageUrl: null,
        genres: const [],
        platforms: const [],
        ageRating: GameAge.pegi3,
        metacriticRating: -1,
        websiteUrl: '',
        ratingCount: 0,
      ),
    ]);
    AniListService.instance = _FakeAniListService();
  });

  tearDown(() async {
    await Hive.close();
    if (tempDirectory.existsSync()) {
      await tempDirectory.delete(recursive: true);
    }
  });

  testWidgets('Suggestions adapts to a landscape viewport', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme(),
        home: const SuggestionsPage(),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(844, 390);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Landscape test game'), findsOneWidget);
    expect(tester.getSize(find.byType(SwipeCard)).height, greaterThan(0));
  });
}