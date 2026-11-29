import 'package:app_geek_hobby_app/screens/collections_content.dart';
import 'package:flutter/material.dart';

import 'package:app_geek_hobby_app/data/collection_list_data.dart';
import 'package:app_geek_hobby_app/models/collection/itemlist.dart';
import 'package:hive/hive.dart';

import 'package:app_geek_hobby_app/widgets/common/collection_button.dart';
import 'package:app_geek_hobby_app/core/constants/app_spacing.dart';

class CollectionsPage extends StatelessWidget {
  const CollectionsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 48,
          title: const Text('My Collections'),
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.videogame_asset), text: 'Games'),
              Tab(icon: Icon(Icons.animation), text: 'Anime'),
              Tab(icon: Icon(Icons.movie), text: 'Movies'),
              Tab(icon: Icon(Icons.tv), text: 'TV'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildGamesTab(context),
            _buildAnimeTab(context),
            _buildMoviesTab(context),
            _buildTVTab(context),
          ],
        ),
      ),
    );
  }

  Widget _buildGamesTab(BuildContext context) {
    return ListView(
      padding: AppSpacing.paddingAll16,
      children: [
        _buildCollectionButton(
          context,
          gameOwnedCollection,
          'games_owned_collection_id',
          'Owned Games',
        ),
        _buildCollectionButton(
          context,
          gameWishlistCollection,
          'games_wishlist_collection_id',
          'Wishlist Games',
        ),
        _buildCollectionButton(
          context,
          gameBacklogCollection,
          'games_backlog_collection_id',
          'Backlog Games',
        ),
        _buildCollectionButton(
          context,
          gameCompletedCollection,
          'games_completed_collection_id',
          'Completed Games',
        ),
      ],
    );
  }

  Widget _buildAnimeTab(BuildContext context) {
    return ListView(
      padding: AppSpacing.paddingAll16,
      children: [
        _buildCollectionButton(
          context,
          animewishlistCollection,
          'anime_wishlist_collection_id',
          'Wishlist',
        ),
        _buildCollectionButton(
          context,
          animeWatchedCollection,
          'anime_watched_collection_id',
          'Watched/Watching',
        ),
      ],
    );
  }

  /// Helper method to build a collection button with navigation
  Widget _buildCollectionButton(
    BuildContext context,
    ItemList collectionList,
    String hiveBoxName,
    String title,
  ) {
    return CollectionButton(
      collectionList: collectionList,
      imageUrl: 'https://via.placeholder.com/150',
      onTap: () {
        final box = Hive.box<int>(hiveBoxName);
        final ids = box.values.toList();

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => CollectionsContentPage(
              itemIds: ids,
              title: title,
              collectionBoxName: hiveBoxName,
            ),
          ),
        );
      },
    );
  }

  Widget _buildMoviesTab(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: Padding(
        padding: AppSpacing.paddingAll32,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.movie, size: 64, color: colorScheme.onSurfaceVariant),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Movie Collections',
              style: textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Coming soon...',
              style: textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTVTab(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: Padding(
        padding: AppSpacing.paddingAll32,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.tv, size: 64, color: colorScheme.onSurfaceVariant),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'TV Show Collections',
              style: textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Coming soon...',
              style: textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}