import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:hive/hive.dart';

import 'package:app_geek_hobby_app/widgets/common/empty_state_widget.dart';
import 'package:app_geek_hobby_app/widgets/common/error_widget.dart';
import 'package:app_geek_hobby_app/widgets/common/loading_widget.dart';
import 'package:app_geek_hobby_app/widgets/common/offline_retry_banner.dart';
import 'package:app_geek_hobby_app/widgets/common/skeleton_placeholders.dart';
import 'package:app_geek_hobby_app/widgets/common/app_title_text.dart';
import 'package:app_geek_hobby_app/core/constants/app_spacing.dart';
import 'package:app_geek_hobby_app/core/themes/app_semantic_colors.dart';
import 'package:app_geek_hobby_app/widgets/cards/swipable_itemcard.dart';
import 'package:app_geek_hobby_app/services/rawg_service.dart';
import 'package:app_geek_hobby_app/services/anilist_service.dart';
import 'package:app_geek_hobby_app/models/group/anime_franchise.dart';
import 'package:app_geek_hobby_app/models/item/game.dart';
import 'package:app_geek_hobby_app/services/collections_service.dart';

enum ContentType { games, anime }

class SuggestionsPage extends StatefulWidget {
  const SuggestionsPage({super.key, this.autoFetchOnInit = true});

  final bool autoFetchOnInit;

  @override
  State<SuggestionsPage> createState() => _SuggestionsPageState();
}

class _SuggestionsPageState extends State<SuggestionsPage> {
  static const String _prefsBoxName = 'app_preferences';
  static const String _contentTypeKey = 'suggestions_content_type';

  final List<Game> _gameItems = [];
  final List<AnimeFranchise> _animeItems = [];
  final RawgService _rawg = RawgService.instance;
  final AniListService _anilist = AniListService.instance;
  final CollectionsService _collections = CollectionsService.instance;

  int _gamePage = 1;
  int _animePage = 1;
  final int _pageSize = 20;
  bool _isLoading = false;
  bool _gamesHasMore = true;
  bool _animeHasMore = true;
  String? _loadErrorMessage;
  final int _prefetchThreshold = 6;

  Offset _cardOffset = Offset.zero;
  ContentType _contentType = ContentType.games;

  @override
  void initState() {
    super.initState();
    _restorePreferences();
    if (widget.autoFetchOnInit) {
      _fetchNextPage();
    }
  }

  Future<void> _restorePreferences() async {
    if (Hive.isBoxOpen(_prefsBoxName)) {
      final box = Hive.box<String>(_prefsBoxName);
      final savedType = box.get(_contentTypeKey);

      if (savedType == ContentType.anime.name) {
        _contentType = ContentType.anime;
      }
    }

    if (mounted) {
      setState(() {});
    }

  }

  Future<void> _savePreference(String key, String value) async {
    if (!Hive.isBoxOpen(_prefsBoxName)) return;
    await Hive.box<String>(_prefsBoxName).put(key, value);
  }

  Future<void> _retryCurrentFeed() async {
    setState(() {
      _loadErrorMessage = null;
      if (_contentType == ContentType.games) {
        _gamesHasMore = true;
      } else {
        _animeHasMore = true;
      }
    });
    if (widget.autoFetchOnInit) {
      await _fetchNextPage();
    }
  }

  void _onContentTypeChanged(ContentType newType) {
    if (newType == _contentType) return;

    setState(() {
      _contentType = newType;
      _cardOffset = Offset.zero;
    });

    _savePreference(_contentTypeKey, newType.name);

    if (!widget.autoFetchOnInit) return;

    // Only fetch if the new content type has no items yet
    if (newType == ContentType.games && _gameItems.isEmpty) {
      _fetchNextPage();
    } else if (newType == ContentType.anime && _animeItems.isEmpty) {
      _fetchNextPage();
    }
  }

  String _friendlyErrorMessage(Object error) {
    final raw = error.toString();
    if (raw.contains('status: 502')) {
      return 'RAWG is temporarily unavailable (502). Please retry in a moment.';
    }
    if (raw.contains('SocketException') || raw.contains('TimeoutException')) {
      return 'Network connection issue. Check your internet and retry.';
    }
    return 'Could not load suggestions right now.';
  }

  Future<void> _fetchNextPage() async {
    final hasMore = _contentType == ContentType.games
        ? _gamesHasMore
        : _animeHasMore;
    if (_isLoading || !hasMore) return;
    setState(() {
      _isLoading = true;
      _loadErrorMessage = null;
    });

    try {
      if (_contentType == ContentType.games) {
        await _fetchGames();
      } else {
        await _fetchAnime();
      }
    } catch (e) {
      debugPrint('Error fetching suggestions: $e');
      final message = _friendlyErrorMessage(e);
      if (mounted) {
        _showSnackBar(message);
        setState(() => _loadErrorMessage = message);
      }
      if (_contentType == ContentType.games) {
        _gamesHasMore = false;
      } else {
        _animeHasMore = false;
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _fetchGames() async {
    final fetched = await _rawg.fetchGames(
      page: _gamePage,
      pageSize: _pageSize,
    );

    final existingIds = _gameItems.map((item) => item.id).toSet();
    final newGames = <Game>[];
    for (final g in fetched) {
      if (existingIds.contains(g.id)) continue;
      if (await _collections.isGameInAnyCollection(g.id)) continue;
      newGames.add(g);
    }

    if (fetched.length < _pageSize) _gamesHasMore = false;

    if (newGames.isNotEmpty) {
      setState(() => _gameItems.addAll(newGames));
    } else {
      if (fetched.isNotEmpty && _gamesHasMore) {
        _gamePage++;
        await _fetchNextPage();
        return;
      }
    }

    _gamePage++;
  }

  Future<void> _fetchAnime() async {
    final fetched = await _anilist.fetchTrendingFranchises(
      page: _animePage,
      perPage: _pageSize,
    );

    final existingIds = _animeItems.map((item) => item.franchiseId).toSet();
    final wishlistedIds = (await _collections.getAnimeWishlistIds()).toSet();
    final watchedIds = (await _collections.getAnimeWatchedIds()).toSet();
    final newAnime = <AnimeFranchise>[];
    for (final a in fetched) {
      if (existingIds.contains(a.franchiseId)) continue;
      final primary = a.entries.where((e) => e.id == a.primaryAnimeId).firstOrNull;
      final primaryAnime = primary ?? a.entries.firstOrNull;
      if (primaryAnime == null) continue;
      if (wishlistedIds.contains(primaryAnime.id) ||
          watchedIds.contains(primaryAnime.id)) {
        continue;
      }
      newAnime.add(a);
    }

    if (fetched.length < _pageSize) _animeHasMore = false;

    if (newAnime.isNotEmpty) {
      setState(() => _animeItems.addAll(newAnime));
    } else {
      if (fetched.isNotEmpty && _animeHasMore) {
        _animePage++;
        await _fetchNextPage();
        return;
      }
    }

    _animePage++;
  }

  // Shared remove handler
  void _removeTop() {
    final items = _contentType == ContentType.games ? _gameItems : _animeItems;
    if (items.isEmpty) return;
    items.removeAt(0);
    setState(() {
      _cardOffset = Offset.zero;
    });

    // Prefetch next page if running low
    final hasMore = _contentType == ContentType.games
        ? _gamesHasMore
        : _animeHasMore;
    if (items.length <= _prefetchThreshold && hasMore) {
      _fetchNextPage();
    }
  }

  void _showSnackBar(String message) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  // Add to wishlist and remove from suggestions
  Future<void> _addToWishlistAndRemove() async {
    final items = _contentType == ContentType.games ? _gameItems : _animeItems;
    if (items.isEmpty) return;
    final item = items.first;

    try {
      if (_contentType == ContentType.games) {
        final game = item as Game;
        await _collections.addToWishlist(game);
        _showSnackBar('Added "${game.name}" to wishlist');
      } else {
        final franchise = item as AnimeFranchise;
        final primary = franchise.entries
            .where((e) => e.id == franchise.primaryAnimeId)
            .firstOrNull;
        final primaryAnime = primary ?? franchise.entries.firstOrNull;
        if (primaryAnime == null) {
          _showSnackBar('Could not add anime to wishlist');
          return;
        }

        await _collections.addAnimeToWishlist(primaryAnime);
        _showSnackBar('Added "${franchise.title}" to wishlist');
      }
    } catch (e) {
      _showSnackBar('Failed to add to wishlist: $e');
      return;
    }

    _removeTop();
  }

  void _onSkipPressed() {
    final items = _contentType == ContentType.games ? _gameItems : _animeItems;
    if (items.isEmpty) return;
    final name = _contentType == ContentType.games
        ? (items.first as Game).name
        : (items.first as AnimeFranchise).title;
    _removeTop();
    _showSnackBar('Skipped $name');
  }

  // Mark a game as owned and remove it from suggestions (games only)
  Future<void> _markAsOwnedAndRemove() async {
    if (_gameItems.isEmpty || _contentType != ContentType.games) return;
    final game = _gameItems.first;

    try {
      await _collections.addToOwned(game, removeFromOthers: true);
      _showSnackBar('Marked "${game.name}" as owned');
    } catch (e) {
      _showSnackBar('Failed to mark as owned: $e');
      return;
    }

    _removeTop();
  }

  Widget _buildCard(dynamic item, double width, double height) {
    final String? image;
    final IconData fallbackIcon;

    if (item is Game) {
      image = (item.imageUrl != null && item.imageUrl!.isNotEmpty)
          ? item.imageUrl!
          : null;
      fallbackIcon = Icons.videogame_asset;
    } else if (item is AnimeFranchise) {
      image = (item.imageUrl != null && item.imageUrl!.isNotEmpty)
          ? item.imageUrl!
          : null;
      fallbackIcon = Icons.movie;
    } else {
      image = null;
      fallbackIcon = Icons.help_outline;
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: width,
        height: height,
        child: image != null
            ? Image.network(
                image,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Container(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  child: Center(
                    child: Icon(
                      fallbackIcon,
                      size: 48,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return Container(
                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                    child: const LoadingWidget.compact(),
                  );
                },
              )
            : Container(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: Center(
                  child: Icon(
                    fallbackIcon,
                    size: 48,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
      ),
    );
  }

  // Swipe handlers - delegate to button handlers for consistency
  Future<void> _onSwipedRight() => _addToWishlistAndRemove();

  void _onSwipedLeft() => _onSkipPressed();

  Widget _buildLandscapeSuggestionLayout(BoxConstraints constraints) {
    final colorScheme = Theme.of(context).colorScheme;
    final semantic = context.semanticColors;
    final textTheme = Theme.of(context).textTheme;
    final isGame = _contentType == ContentType.games;
    final item = isGame ? _gameItems.first : _animeItems.first;
    final cardWidth = math.min(
      constraints.maxWidth * 0.4,
      constraints.maxHeight * 0.55,
    );
    final cardHeight = math.min(cardWidth * 1.5, constraints.maxHeight * 0.9);
    final titleFont = (constraints.maxWidth * 0.025).clamp(14.0, 22.0);
    final subtitleFont = (constraints.maxWidth * 0.016).clamp(11.0, 14.0);
    final actionIconSize = (cardWidth * 0.11).clamp(18.0, 28.0);

    return SizedBox.expand(
      child: Row(
        children: [
          Expanded(
            flex: 5,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      color: _cardOffset.dx < 0
                          ? semantic.warning.withOpacity(
                              (_cardOffset.dx.abs() / 200).clamp(0.0, 1.0),
                            )
                          : _cardOffset.dx > 0
                          ? semantic.success.withOpacity(
                              (_cardOffset.dx.abs() / 200).clamp(0.0, 1.0),
                            )
                          : const Color(0x00000000),
                    ),
                  ),
                ),
                Center(
                  child: SwipeCard(
                    key: ValueKey(
                      isGame
                          ? _gameItems.first.id
                          : _animeItems.first.franchiseId,
                    ),
                    width: cardWidth,
                    height: cardHeight,
                    onDrag: (offset) => setState(() => _cardOffset = offset),
                    onSwipeRight: _onSwipedRight,
                    onSwipeLeft: _onSwipedLeft,
                    child: _buildCard(item, cardWidth, cardHeight),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 4,
            child: SingleChildScrollView(
              padding: AppSpacing.paddingAll8,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AppTitleText(
                    isGame
                        ? _gameItems.first.name
                        : _animeItems.first.title,
                    style: textTheme.titleMedium?.copyWith(
                      fontSize: titleFont,
                      fontWeight: FontWeight.w700,
                      height: 1.15,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                  ),
                  AppSpacing.verticalXs,
                  if (isGame)
                    Text(
                      'Platforms: ${_gameItems.first.platforms.map((platform) => platform.toString().split('.').last).join(', ')}',
                      style: textTheme.bodySmall?.copyWith(
                        fontSize: subtitleFont,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    )
                  else
                    Text(
                      '${_animeItems.first.entries.length} entries • ${_animeItems.first.totalEpisodes} total episodes',
                      style: textTheme.bodySmall?.copyWith(
                        fontSize: subtitleFont,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  AppSpacing.verticalSm,
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircleAvatar(
                        radius: actionIconSize * 0.9,
                        backgroundColor: colorScheme.surfaceContainerHighest,
                        child: IconButton(
                          icon: Icon(
                            Icons.close,
                            color: semantic.warning,
                            size: actionIconSize,
                          ),
                          onPressed: _onSkipPressed,
                          tooltip: 'Skip',
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (isGame) ...[
                        CircleAvatar(
                          radius: actionIconSize,
                          backgroundColor: colorScheme.surfaceContainerHighest,
                          child: IconButton(
                            icon: Icon(
                              Icons.inventory_2,
                              color: semantic.success,
                              size: actionIconSize,
                            ),
                            onPressed: _markAsOwnedAndRemove,
                            tooltip: 'I already own this',
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      CircleAvatar(
                        radius: actionIconSize * 0.9,
                        backgroundColor: colorScheme.surfaceContainerHighest,
                        child: IconButton(
                          icon: Icon(
                            Icons.favorite,
                            color: semantic.info,
                            size: actionIconSize,
                          ),
                          onPressed: _addToWishlistAndRemove,
                          tooltip: 'Like',
                        ),
                      ),
                    ],
                  ),
                  AppSpacing.verticalXs,
                  Text(
                    'Swipe left to skip, swipe right to keep.',
                    style: textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                  if (_isLoading) ...[
                    AppSpacing.verticalXs,
                    const LoadingWidget.inline(),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final semantic = context.semanticColors;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Suggestions')),
      body: Column(
        children: [
          // Content type selector
          Container(
            padding: AppSpacing.paddingAll12,
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerLow,
              border: Border(
                bottom: BorderSide(color: colorScheme.outlineVariant),
              ),
            ),
            child: Column(
              children: [
                // Content type selector (Games vs Anime)
                Row(
                  children: [
                    Expanded(
                      child: SegmentedButton<ContentType>(
                        segments: const [
                          ButtonSegment(
                            value: ContentType.games,
                            label: Text('Games'),
                            icon: Icon(Icons.videogame_asset, size: 18),
                          ),
                          ButtonSegment(
                            value: ContentType.anime,
                            label: Text('Anime'),
                            icon: Icon(Icons.movie, size: 18),
                          ),
                        ],
                        selected: {_contentType},
                        onSelectionChanged: (Set<ContentType> selection) {
                          _onContentTypeChanged(selection.first);
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          OfflineRetryBanner(
            isVisible: _loadErrorMessage != null,
            message: _loadErrorMessage ?? '',
            onRetry: _retryCurrentFeed,
          ),

          // Main content area
          Expanded(
            child:
                (_contentType == ContentType.games ? _gameItems : _animeItems)
                    .isEmpty
                ? Center(
                    child: _isLoading
                    ? const SuggestionCardSkeleton()
                        : _loadErrorMessage != null
                        ? AppErrorWidget.withRetry(
                            message: _loadErrorMessage!,
                            onRetry: () {
                              setState(() {
                                if (_contentType == ContentType.games) {
                                  _gamesHasMore = true;
                                } else {
                                  _animeHasMore = true;
                                }
                              });
                              _fetchNextPage();
                            },
                          )
                        : EmptyStateWidget.withAction(
                            message: 'No suggestions available',
                            actionLabel: 'Fetch More Suggestions',
                            onAction: () {
                              setState(() {
                                if (_contentType == ContentType.games) {
                                  _gamesHasMore = true;
                                } else {
                                  _animeHasMore = true;
                                }
                              });
                              _fetchNextPage();
                            },
                          ),
                  )
                : LayoutBuilder(
                    builder: (context, constraints) {
                      if (constraints.maxWidth > constraints.maxHeight) {
                        return _buildLandscapeSuggestionLayout(constraints);
                      }

                      // Reserve minimum space for bottom content (~180px)
                      final minBottomSpace = 180.0;
                      final availableForTop = math.max(
                        0.0,
                        constraints.maxHeight - minBottomSpace,
                      );

                      // Keep the portrait card within the space left by the details panel.
                      final topAreaHeight = math.min(
                        constraints.maxHeight * 0.52,
                        availableForTop,
                      );

                      // Compute a responsive width based on available width
                      final rawWidth = constraints.maxWidth * 0.55;
                      final boxWidth = rawWidth.clamp(
                        math.min(180.0, constraints.maxWidth),
                        math.min(380.0, constraints.maxWidth),
                      ).toDouble();

                      // Preferred aspect ratio for card: height = width * 1.5 (slightly shorter)
                      final preferredHeight = boxWidth * 1.5;

                      // Ensure the box height fits within the top area (leave padding)
                      final boxHeight =
                          (preferredHeight <= topAreaHeight * 0.88)
                          ? preferredHeight
                          : (topAreaHeight * 0.88);

                      // Centering offsets for the card within the top area
                      final centerTop = (topAreaHeight - boxHeight) / 2;
                      final centerLeft = (constraints.maxWidth - boxWidth) / 2;

                      // Compute scalable font sizes based on boxWidth (slightly smaller)
                      final double titleFont = (boxWidth * 0.06).clamp(
                        14.0,
                        22.0,
                      );
                      final double subtitleFont = (boxWidth * 0.04).clamp(
                        11.0,
                        14.0,
                      );

                      // Icon sizing for bottom action bar (slightly smaller)
                      final double actionIconSize = (boxWidth * 0.10).clamp(
                        18.0,
                        32.0,
                      );

                      return Column(
                        children: [
                          // TOP AREA (60%): single card centered
                          SizedBox(
                            height: topAreaHeight,
                            width: constraints.maxWidth,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                // background color feedback for drag direction
                                Positioned.fill(
                                  child: IgnorePointer(
                                    child: AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 120,
                                      ),
                                      color: _cardOffset.dx < 0
                                          ? semantic.warning.withOpacity(
                                              (_cardOffset.dx.abs() / 200)
                                                  .clamp(0.0, 1.0),
                                            )
                                          : _cardOffset.dx > 0
                                          ? semantic.success.withOpacity(
                                              (_cardOffset.dx.abs() / 200)
                                                  .clamp(0.0, 1.0),
                                            )
                                          : const Color(0x00000000),
                                    ),
                                  ),
                                ),

                                // TOP interactive card only - centered (no visible card underneath)
                                if ((_contentType == ContentType.games
                                        ? _gameItems
                                        : _animeItems)
                                    .isNotEmpty)
                                  Positioned(
                                    top: centerTop,
                                    left: centerLeft,
                                    child: SwipeCard(
                                      key: ValueKey(
                                        _contentType == ContentType.games
                                            ? _gameItems.first.id
                                            : _animeItems.first.franchiseId,
                                      ),
                                      width: boxWidth,
                                      height: boxHeight,
                                      onDrag: (off) =>
                                          setState(() => _cardOffset = off),
                                      onSwipeRight: () => _onSwipedRight(),
                                      onSwipeLeft: () => _onSwipedLeft(),
                                      child: _buildCard(
                                        _contentType == ContentType.games
                                            ? _gameItems.first
                                            : _animeItems.first,
                                        boxWidth,
                                        boxHeight,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),

                          // BOTTOM AREA (remaining space) - can hold metadata / controls
                          Expanded(
                            child: SingleChildScrollView(
                              child: Padding(
                                padding: AppSpacing.paddingH16V8,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    // Title + metadata (scaled)
                                    if ((_contentType == ContentType.games
                                            ? _gameItems
                                            : _animeItems)
                                        .isNotEmpty)
                                      AppTitleText(
                                        _contentType == ContentType.games
                                            ? _gameItems.first.name
                                            : _animeItems.first.title,
                                        style: textTheme.titleMedium?.copyWith(
                                          fontSize: titleFont,
                                          fontWeight: FontWeight.w700,
                                          height: 1.2,
                                        ),
                                        textAlign: TextAlign.center,
                                        maxLines: 2,
                                      ),
                                    AppSpacing.verticalSm,
                                    if (_gameItems.isNotEmpty &&
                                        _contentType == ContentType.games)
                                      Text(
                                        'Platforms: ${_gameItems.first.platforms.map((p) => p.toString().split('.').last).join(', ')}',
                                        style: textTheme.bodySmall?.copyWith(
                                          fontSize: subtitleFont,
                                          color: colorScheme.onSurfaceVariant,
                                        ),
                                        textAlign: TextAlign.center,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    if (_animeItems.isNotEmpty &&
                                        _contentType == ContentType.anime) ...[
                                      Text(
                                        '${_animeItems.first.entries.length} entries • ${_animeItems.first.totalEpisodes} total episodes',
                                        style: textTheme.bodySmall?.copyWith(
                                          fontSize: subtitleFont,
                                          color: colorScheme.onSurfaceVariant,
                                        ),
                                        textAlign: TextAlign.center,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                    AppSpacing.verticalMd,

                                    // Action buttons row: Skip, Owned (games only), Like
                                    Padding(
                                      padding: AppSpacing.paddingV8,
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          // Skip (left swipe equivalent)
                                          CircleAvatar(
                                            radius: actionIconSize * 0.9,
                                            backgroundColor: colorScheme.surfaceContainerHighest,
                                            child: IconButton(
                                              icon: Icon(
                                                Icons.close,
                                                color: semantic.warning,
                                                size: actionIconSize,
                                              ),
                                              onPressed: _onSkipPressed,
                                              tooltip: 'Skip',
                                            ),
                                          ),
                                          SizedBox(width: boxWidth * 0.08),
                                          // Owned (games only)
                                          if (_contentType ==
                                              ContentType.games) ...[
                                            CircleAvatar(
                                              radius: actionIconSize * 1.1,
                                              backgroundColor: colorScheme.surfaceContainerHighest,
                                              child: IconButton(
                                                icon: Icon(
                                                  Icons.inventory_2,
                                                  color: semantic.success,
                                                  size: actionIconSize * 1.05,
                                                ),
                                                onPressed:
                                                    _markAsOwnedAndRemove,
                                                tooltip: 'I already own this',
                                              ),
                                            ),
                                            SizedBox(width: boxWidth * 0.08),
                                          ],
                                          // Like (right swipe equivalent)
                                          CircleAvatar(
                                            radius: actionIconSize * 0.9,
                                            backgroundColor: colorScheme.surfaceContainerHighest,
                                            child: IconButton(
                                              icon: Icon(
                                                Icons.favorite,
                                                color: semantic.info,
                                                size: actionIconSize,
                                              ),
                                              onPressed:
                                                  _addToWishlistAndRemove,
                                              tooltip: 'Like',
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),

                                    AppSpacing.verticalSm,
                                    const Text(
                                      'Swipe left to skip, swipe right to keep.',
                                      style: TextStyle(fontSize: 12),
                                    ),
                                    AppSpacing.verticalSm,
                                    if (_isLoading)
                                      const Padding(
                                        padding: EdgeInsets.only(top: 8),
                                        child: LoadingWidget.inline(),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),

                          AppSpacing.verticalLg,
                        ],
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
