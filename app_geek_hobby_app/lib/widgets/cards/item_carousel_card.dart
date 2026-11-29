import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:hive/hive.dart';

import 'package:app_geek_hobby_app/models/group/anime_franchise.dart';
import 'package:app_geek_hobby_app/models/item/anime.dart';
import 'package:app_geek_hobby_app/models/item/game.dart';
import 'package:app_geek_hobby_app/models/item/item.dart';
import 'package:app_geek_hobby_app/enums/platforms/game_platform.dart';
import 'package:app_geek_hobby_app/screens/anime_franchise_detail.dart';
import 'package:app_geek_hobby_app/widgets/detail/anime_display.dart';
import 'package:app_geek_hobby_app/widgets/detail/game_display.dart';
import 'package:app_geek_hobby_app/widgets/common/app_title_text.dart';
import 'package:app_geek_hobby_app/widgets/common/loading_widget.dart';
import 'package:app_geek_hobby_app/screens/item_detail.dart';
import 'package:app_geek_hobby_app/services/collections_service.dart';
import 'package:app_geek_hobby_app/services/rawg_service.dart';

class ItemCarouselCard extends StatelessWidget {
  final dynamic item;
  final String Function(dynamic) getName;
  final double cardWidth;
  final double imageHeight;
  final double horizontalMargin;
  final int titleMaxLines;

  const ItemCarouselCard({
    super.key,
    required this.item,
    required this.getName,
    this.cardWidth = 90,
    this.imageHeight = 140,
    this.horizontalMargin = 8,
    this.titleMaxLines = 3,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final title = getName(item);
    final nameFontSize = (cardWidth * 0.13).clamp(11.0, 13.0);

    return GestureDetector(
      onLongPressStart: (details) =>
          _showCollectionMenu(context, details.globalPosition),
      child: InkWell(
        onTap: () async {
          if (item is Game) {
            final navigator = Navigator.of(context);
            final messenger = ScaffoldMessenger.of(context);

            showDialog(
              context: context,
              barrierDismissible: false,
              builder: (_) => const LoadingWidget(),
            );
            try {
              final detailed = await RawgService.instance.fetchGameDetails(
                item.id,
              );

              if (!navigator.mounted) return;
              navigator.pop();
              navigator.push(
                MaterialPageRoute(builder: (_) => GameDisplay(game: detailed)),
              );
            } catch (e) {
              if (navigator.mounted) navigator.pop();
              messenger.showSnackBar(
                SnackBar(content: Text('Error loading details: $e')),
              );
            }
            return;
          }

          if (item is Anime) {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => AnimeDisplay(anime: item)),
            );
            return;
          }

          if (item is AnimeFranchise) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => AnimeFranchiseDetailPage(franchise: item),
              ),
            );
            return;
          }

          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => ItemDetailPage(item: item)),
          );
        },
        child: Container(
          width: cardWidth,
          margin: EdgeInsets.symmetric(horizontal: horizontalMargin),
          child: Column(
            children: [
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      height: imageHeight,
                      width: cardWidth,
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerHighest,
                        border: Border.all(color: colorScheme.outlineVariant),
                      ),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              color: colorScheme.surfaceContainerHighest,
                              image: _getImageUrl(item) != null
                                  ? DecorationImage(
                                      image: NetworkImage(_getImageUrl(item)!),
                                      fit: BoxFit.cover,
                                    )
                                  : null,
                            ),
                            child: _getImageUrl(item) == null
                                ? Icon(
                                    Icons.image,
                                    size: 60,
                                    color: colorScheme.onSurfaceVariant,
                                  )
                                : null,
                          ),
                          if (item is Game)
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              child: _buildPlatformFooterStrip(
                                context,
                                item as Game,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              AppTitleText(
                title,
                style: textTheme.bodySmall?.copyWith(
                  fontSize: nameFontSize,
                  fontWeight: FontWeight.w600,
                  height: 1.18,
                ),
                maxLines: titleMaxLines,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showCollectionMenu(BuildContext context, Offset globalPosition) async {
    final menuItems = <PopupMenuEntry<String>>[];
    Game? game;
    Anime? anime;

    if (item is Game) {
      game = item as Game;
      final id = game.id;
      menuItems.addAll([
        _collectionMenuItem(
          'game_owned',
          Hive.box<int>('games_owned_collection_id').containsKey(id)
              ? 'Remove from owned'
              : 'Add to owned',
          Icons.inventory_2_outlined,
        ),
        _collectionMenuItem(
          'game_wishlist',
          Hive.box<int>('games_wishlist_collection_id').containsKey(id)
              ? 'Remove from wishlist'
              : 'Add to wishlist',
          Icons.bookmark_outline,
        ),
        _collectionMenuItem(
          'game_backlog',
          Hive.box<int>('games_backlog_collection_id').containsKey(id)
              ? 'Remove from backlog'
              : 'Add to backlog',
          Icons.queue_play_next_outlined,
        ),
        _collectionMenuItem(
          'game_completed',
          Hive.box<int>('games_completed_collection_id').containsKey(id)
              ? 'Remove from completed'
              : 'Add to completed',
          Icons.check_circle_outline,
        ),
      ]);
    } else if (item is Anime) {
      anime = item as Anime;
    } else if (item is AnimeFranchise) {
      final franchise = item as AnimeFranchise;
      for (final entry in franchise.entries) {
        if (entry.id == franchise.primaryAnimeId) {
          anime = entry;
          break;
        }
      }
      anime ??= franchise.entries.isEmpty ? null : franchise.entries.first;
    }

    if (anime != null) {
      final id = anime.id;
      menuItems.addAll([
        _collectionMenuItem(
          'anime_watched',
          Hive.box<int>('anime_watched_collection_id').containsKey(id)
              ? 'Remove from watched'
              : 'Add to watched',
          Icons.visibility_outlined,
        ),
        _collectionMenuItem(
          'anime_wishlist',
          Hive.box<int>('anime_wishlist_collection_id').containsKey(id)
              ? 'Remove from wishlist'
              : 'Add to wishlist',
          Icons.bookmark_outline,
        ),
      ]);
    }

    if (menuItems.isEmpty) return;
    final overlayRenderObject = Overlay.of(context).context.findRenderObject();
    if (overlayRenderObject is! RenderBox) return;
    final overlaySize = overlayRenderObject.size;
    final selection = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        globalPosition.dx,
        globalPosition.dy,
        overlaySize.width - globalPosition.dx,
        overlaySize.height - globalPosition.dy,
      ),
      items: menuItems,
    );

    if (selection == null || !context.mounted) return;
    if (game != null) {
      await _applyGameCollectionAction(context, game, selection);
    } else if (anime != null) {
      await _applyAnimeCollectionAction(context, anime, selection);
    }
  }

  PopupMenuItem<String> _collectionMenuItem(
    String value,
    String label,
    IconData icon,
  ) {
    return PopupMenuItem(
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 20),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _applyGameCollectionAction(
    BuildContext context,
    Game game,
    String action,
  ) async {
    final collections = CollectionsService.instance;
    final isOwned = Hive.box<int>('games_owned_collection_id').containsKey(game.id);
    final isBacklogged = Hive.box<int>('games_backlog_collection_id').containsKey(game.id);
    final isCompleted = Hive.box<int>('games_completed_collection_id').containsKey(game.id);

    try {
      switch (action) {
        case 'game_owned':
          if (isOwned) {
            await collections.removeFromOwned(game);
            await collections.removeFromBacklog(game);
            await collections.removeFromCompleted(game);
          } else {
            await collections.addToOwned(game);
          }
        case 'game_wishlist':
          if (Hive.box<int>('games_wishlist_collection_id').containsKey(game.id)) {
            await collections.removeFromWishlist(game);
          } else {
            await collections.addToWishlist(game);
          }
        case 'game_backlog':
          if (isBacklogged) {
            await collections.removeFromBacklog(game);
          } else {
            await collections.addToBacklog(game);
            if (isCompleted) await collections.removeFromCompleted(game);
          }
        case 'game_completed':
          if (isCompleted) {
            await collections.removeFromCompleted(game);
            if (isOwned) await collections.addToBacklog(game);
          } else {
            await collections.addToCompleted(game);
            await collections.removeFromBacklog(game);
          }
      }
    } catch (error, stackTrace) {
      debugPrint('Failed to update game collection: $error\n$stackTrace');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update collection: $error')),
        );
      }
    }
  }

  Future<void> _applyAnimeCollectionAction(
    BuildContext context,
    Anime anime,
    String action,
  ) async {
    final collections = CollectionsService.instance;
    try {
      switch (action) {
        case 'anime_watched':
          if (Hive.box<int>('anime_watched_collection_id').containsKey(anime.id)) {
            await collections.removeAnimeFromWatched(anime);
          } else {
            await collections.addAnimeToWatched(anime);
          }
        case 'anime_wishlist':
          if (Hive.box<int>('anime_wishlist_collection_id').containsKey(anime.id)) {
            await collections.removeAnimeFromWishlist(anime);
          } else {
            await collections.addAnimeToWishlist(anime);
          }
      }
    } catch (error, stackTrace) {
      debugPrint('Failed to update anime collection: $error\n$stackTrace');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update collection: $error')),
        );
      }
    }
  }

  String? _getImageUrl(dynamic value) {
    if (value is AnimeFranchise) {
      if (value.imageUrl != null && value.imageUrl!.isNotEmpty) {
        return value.imageUrl;
      }
      return null;
    }
    if (value is Item) {
      if (value.imageUrl != null && value.imageUrl!.isNotEmpty) {
        return value.imageUrl;
      }
    }
    return null;
  }

  Widget _buildPlatformFooterStrip(BuildContext context, Game game) {
    final colorScheme = Theme.of(context).colorScheme;
    final opacity = 0.65;
    final uniquePlatforms = game.platforms.toSet().toList();

    if (uniquePlatforms.isEmpty) {
      return const SizedBox.shrink();
    }

    final visible = uniquePlatforms.take(2).toList();
    final hiddenCount = uniquePlatforms.length - visible.length;
    final iconSize = (cardWidth * 0.11).clamp(9.0, 13.0);
    final bubbleSize = (cardWidth * 0.18).clamp(15.0, 20.0);
    final stripHeight = bubbleSize + 8;

    return ClipRRect(
      borderRadius: const BorderRadius.only(
        bottomLeft: Radius.circular(12),
        bottomRight: Radius.circular(12),
      ),
      child: Container(
        height: stripHeight,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              colorScheme.scrim.withOpacity(0.10),
              colorScheme.scrim.withOpacity(0.62),
            ],
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            for (var i = 0; i < visible.length; i++) ...[
              if (i > 0) const SizedBox(width: 4),
              Container(
                width: bubbleSize,
                height: bubbleSize,
                decoration: BoxDecoration(
                  color: colorScheme.surface.withOpacity(opacity),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: colorScheme.outlineVariant,
                    width: 0.7,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: _platformLogoWidget(
                    platform: visible[i],
                    size: iconSize,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
            ],
            if (hiddenCount > 0) ...[
              const SizedBox(width: 4),
              Container(
                height: bubbleSize,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  color: colorScheme.surface.withOpacity(0.9),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: colorScheme.outlineVariant,
                    width: 0.7,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  '+$hiddenCount',
                  style: TextStyle(
                    fontSize: (cardWidth * 0.09).clamp(9.0, 11.0),
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                    height: 1,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _platformLogoWidget({
    required GamePlatform platform,
    required double size,
    required Color color,
  }) {
    final logoPath = _platformLogoPath(platform);
    if (logoPath == null) {
      return Icon(Icons.devices_other, size: size, color: color);
    }

    return SvgPicture.asset(
      logoPath,
      width: size,
      height: size,
      fit: BoxFit.contain,
    );
  }

  String? _platformLogoPath(GamePlatform platform) {
    switch (platform) {
      case GamePlatform.pc:
        return 'assets/logos/platforms/Logo_Windows.svg';
      case GamePlatform.playstation:
        return 'assets/logos/platforms/Logo_Playstation.svg';
      case GamePlatform.xbox:
        return 'assets/logos/platforms/Logo_Xbox.svg';
      case GamePlatform.nintendo:
        return 'assets/logos/platforms/Logo_Nintendo.svg';
      case GamePlatform.mobile:
        return null;
      case GamePlatform.vr:
        return 'assets/logos/platforms/Logo_Meta.svg';
      case GamePlatform.other:
        return null;
    }
  }
}
