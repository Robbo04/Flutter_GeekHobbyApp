import 'dart:io';

import 'package:app_geek_hobby_app/enums/age_ratings/game_age.dart';
import 'package:app_geek_hobby_app/models/item/game.dart';
import 'package:app_geek_hobby_app/widgets/cards/item_carousel_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('item_carousel_card_test_');
    Hive.init(tempDir.path);
    await Hive.openBox<int>('games_owned_collection_id');
    await Hive.openBox<int>('games_wishlist_collection_id');
    await Hive.openBox<int>('games_backlog_collection_id');
    await Hive.openBox<int>('games_completed_collection_id');
  });

  tearDownAll(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  testWidgets('long pressing a game card opens collection actions', (
    tester,
  ) async {
    final game = Game(
      id: 1,
      name: 'Test game',
      studio: 'Test studio',
      yearReleased: 2024,
      imageUrl: null,
      genres: const [],
      platforms: const [],
      ageRating: GameAge.pegi3,
      metacriticRating: -1,
      websiteUrl: '',
      ratingCount: 0,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: ItemCarouselCard(
              item: game,
              getName: (item) => (item as Game).name,
            ),
          ),
        ),
      ),
    );

    await tester.longPress(find.byType(ItemCarouselCard));
    await tester.pumpAndSettle();

    expect(find.text('Add to owned'), findsOneWidget);
    expect(find.text('Add to wishlist'), findsOneWidget);
    expect(find.text('Add to backlog'), findsOneWidget);
    expect(find.text('Add to completed'), findsOneWidget);

    await tester.tap(find.text('Add to wishlist'));
    await tester.pumpAndSettle();

    expect(
      Hive.box<int>('games_wishlist_collection_id').containsKey(game.id),
      isTrue,
    );
  });
}