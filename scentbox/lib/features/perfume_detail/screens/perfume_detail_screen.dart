import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../features/activity/providers/activity_provider.dart';
import '../../../features/auth/providers/auth_provider.dart';
import '../../../features/lists/widgets/add_to_list_sheet.dart';
import '../../../features/log/widgets/log_sheet.dart';
import '../../../features/profile/providers/profile_provider.dart';
import '../../../shared/models/note_model.dart';
import '../../../shared/models/perfume_model.dart';
import '../../../shared/models/review_model.dart';
import '../providers/perfume_detail_provider.dart';

class PerfumeDetailScreen extends ConsumerWidget {
  final String slug;
  const PerfumeDetailScreen({super.key, required this.slug});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(perfumeDetailProvider(slug));

    return state.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Text('Yüklenemedi', style: AppTextStyles.bodyMedium),
        ),
      ),
      data: (perfume) {
        if (perfume == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('Parfüm bulunamadı')),
          );
        }
        return _DetailBody(perfume: perfume);
      },
    );
  }
}

// ─── Body ──────────────────────────────────────────────────────────────────────

class _DetailBody extends ConsumerWidget {
  final PerfumeModel perfume;
  const _DetailBody({required this.perfume});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          _HeroAppBar(perfume: perfume),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                // Name + brand
                Text(perfume.name, style: AppTextStyles.displayMedium),
                const SizedBox(height: 4),
                GestureDetector(
                  onTap: () => context.push('/brand/${perfume.brand?.slug}'),
                  child: Text(
                    perfume.brandName,
                    style: AppTextStyles.headlineMedium.copyWith(
                      color: AppColors.secondary,
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Badges row
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    if (perfume.gender != null)
                      _Badge(label: perfume.gender!.label),
                    if (perfume.concentration != null)
                      _Badge(label: perfume.concentration!),
                    if (perfume.releaseYear != null)
                      _Badge(label: '${perfume.releaseYear}'),
                  ],
                ),
                const SizedBox(height: 16),

                // Rating row
                _RatingRow(perfume: perfume),
                const SizedBox(height: 24),

                // Description
                if (perfume.description != null &&
                    perfume.description!.isNotEmpty) ...[
                  Text('Hakkında', style: AppTextStyles.headlineSmall),
                  const SizedBox(height: 8),
                  Text(perfume.description!, style: AppTextStyles.bodyMedium),
                  const SizedBox(height: 24),
                ],

                // Notes pyramid
                if (perfume.notes != null && perfume.notes!.isNotEmpty) ...[
                  Text('Koku Piramidi', style: AppTextStyles.headlineSmall),
                  const SizedBox(height: 12),
                  _NotesPyramid(notes: perfume.notes!),
                  const SizedBox(height: 24),
                ],

                // Accords
                if (perfume.accords != null && perfume.accords!.isNotEmpty) ...[
                  Text('Karakterler', style: AppTextStyles.headlineSmall),
                  const SizedBox(height: 12),
                  _AccordBars(accords: perfume.accords!),
                  const SizedBox(height: 24),
                ],

                // Aggregated user ratings (kalıcılık/sillage/mevsim/cinsiyet)
                _AggregateStatsSection(perfumeId: perfume.id),

                // Reviews (most liked)
                Row(
                  children: [
                    Expanded(
                      child: Text('En Beğenilen Yorumlar',
                          style: AppTextStyles.headlineSmall),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        final isAuth = ref.read(isAuthenticatedProvider);
                        if (!isAuth) {
                          context.push('/sign-in');
                          return;
                        }
                        context.push('/perfume/${perfume.slug}/write-review');
                      },
                      icon: const Icon(Icons.edit_note_rounded, size: 18),
                      label: const Text('Yorum Yaz'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.secondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _ReviewsSection(perfumeId: perfume.id),
              ]),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          final isAuth = ref.read(isAuthenticatedProvider);
          if (!isAuth) {
            context.push('/sign-in');
            return;
          }
          showLogSheet(context, ref, perfume);
        },
        backgroundColor: AppColors.secondary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Günlüğe Ekle'),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }
}

// ─── Hero App Bar ──────────────────────────────────────────────────────────────

class _HeroAppBar extends ConsumerWidget {
  final PerfumeModel perfume;
  const _HeroAppBar({required this.perfume});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SliverAppBar(
      expandedHeight: 300,
      pinned: true,
      backgroundColor: Colors.white,
      foregroundColor: AppColors.textPrimary,
      iconTheme: const IconThemeData(color: AppColors.textPrimary),
      leading: Padding(
        padding: const EdgeInsets.all(6),
        child: _CircleIconButton(
          icon: Icons.arrow_back_rounded,
          onTap: () => context.pop(),
        ),
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.all(6),
          child: _CircleIconButton(
            icon: Icons.playlist_add_rounded,
            tooltip: 'Listeye Ekle',
            onTap: () {
              final isAuth = ref.read(isAuthenticatedProvider);
              if (!isAuth) {
                context.push('/sign-in');
                return;
              }
              showAddToListSheet(context, ref, perfume);
            },
          ),
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            perfume.imageUrl != null
                ? CachedNetworkImage(
                    imageUrl: perfume.imageUrl!,
                    fit: BoxFit.cover,
                    errorWidget: (_, __, ___) => _imagePlaceholder(),
                  )
                : _imagePlaceholder(),
            // Top gradient — keeps icons readable over any image
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.center,
                  colors: [Color(0x66000000), Colors.transparent],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _imagePlaceholder() => Container(
        color: AppColors.darkSurface,
        child: const Center(
          child: Icon(
            Icons.water_drop_outlined,
            size: 64,
            color: AppColors.textSecondary,
          ),
        ),
      );
}

/// Translucent circular button that stays readable over hero images.
class _CircleIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;
  const _CircleIconButton({
    required this.icon,
    required this.onTap,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final btn = Material(
      color: Colors.black.withValues(alpha: 0.45),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 36,
          height: 36,
          child: Icon(icon, color: Colors.white, size: 20),
        ),
      ),
    );
    return tooltip != null
        ? Tooltip(message: tooltip!, child: btn)
        : btn;
  }
}

// ─── Rating Row ────────────────────────────────────────────────────────────────

class _RatingRow extends StatelessWidget {
  final PerfumeModel perfume;
  const _RatingRow({required this.perfume});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.star_rounded, color: AppColors.accent, size: 20),
        const SizedBox(width: 4),
        Text(
          perfume.avgRating > 0
              ? perfume.avgRating.toStringAsFixed(1)
              : '—',
          style: AppTextStyles.headlineMedium,
        ),
        const SizedBox(width: 6),
        Text(
          perfume.ratingCount > 0
              ? '(${perfume.ratingCount} değerlendirme)'
              : 'Henüz değerlendirilmedi',
          style: AppTextStyles.bodySmall,
        ),
        const Spacer(),
        Text(
          '${perfume.logCount} log',
          style: AppTextStyles.bodySmall,
        ),
      ],
    );
  }
}

// ─── Badge ─────────────────────────────────────────────────────────────────────

class _Badge extends StatelessWidget {
  final String label;
  const _Badge({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.border,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(label, style: AppTextStyles.labelSmall),
    );
  }
}

// ─── Notes Pyramid ─────────────────────────────────────────────────────────────

class _NotesPyramid extends StatelessWidget {
  final List<PerfumeNoteModel> notes;
  const _NotesPyramid({required this.notes});

  @override
  Widget build(BuildContext context) {
    final top = notes.where((n) => n.layer == 'top').toList();
    final middle = notes.where((n) => n.layer == 'middle').toList();
    final base = notes.where((n) => n.layer == 'base').toList();

    return Column(
      children: [
        if (top.isNotEmpty) _NoteLayer(label: 'Üst Notalar', notes: top),
        if (middle.isNotEmpty) _NoteLayer(label: 'Orta Notalar', notes: middle),
        if (base.isNotEmpty) _NoteLayer(label: 'Alt Notalar', notes: base),
      ],
    );
  }
}

class _NoteLayer extends StatelessWidget {
  final String label;
  final List<PerfumeNoteModel> notes;
  const _NoteLayer({required this.label, required this.notes});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: AppTextStyles.labelMedium
                  .copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: notes
                .map((n) => Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Text(n.name, style: AppTextStyles.labelSmall),
                    ))
                .toList(),
          ),
        ],
      ),
    );
  }
}

// ─── Reviews Section ───────────────────────────────────────────────────────────

class _ReviewsSection extends ConsumerWidget {
  final String perfumeId;
  const _ReviewsSection({required this.perfumeId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(perfumeReviewsProvider(perfumeId));

    return state.when(
      loading: () => const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: CircularProgressIndicator(),
        ),
      ),
      error: (_, __) => const SizedBox.shrink(),
      data: (reviews) {
        if (reviews.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Henüz yorum yok. İlk yorumu sen yaz!',
              style: AppTextStyles.bodySmall
                  .copyWith(color: AppColors.textSecondary),
            ),
          );
        }
        return Column(
          children: reviews
              .map((r) => _ReviewTile(review: r, perfumeId: perfumeId))
              .toList(),
        );
      },
    );
  }
}

class _ReviewTile extends ConsumerStatefulWidget {
  final ReviewModel review;
  final String perfumeId;
  const _ReviewTile({required this.review, required this.perfumeId});

  @override
  ConsumerState<_ReviewTile> createState() => _ReviewTileState();
}

class _ReviewTileState extends ConsumerState<_ReviewTile> {
  bool? _likedOverride;
  int? _countOverride;
  bool _loading = false;

  Future<void> _toggleLike(bool currentlyLiked) async {
    if (_loading) return;
    final isAuth = ref.read(isAuthenticatedProvider);
    if (!isAuth) {
      context.push('/sign-in');
      return;
    }

    setState(() {
      _likedOverride = !currentlyLiked;
      _countOverride =
          (_countOverride ?? widget.review.likeCount) + (currentlyLiked ? -1 : 1);
      _loading = true;
    });

    final repo = ref.read(reviewRepositoryProvider);
    try {
      if (currentlyLiked) {
        await repo.unlikeReview(widget.review.id);
      } else {
        await repo.likeReview(widget.review.id);
      }
      ref.invalidate(myLikedReviewIdsProvider(widget.perfumeId));
      ref.invalidate(activityFeedProvider);
    } catch (_) {
      // Revert
      setState(() {
        _likedOverride = currentlyLiked;
        _countOverride =
            (_countOverride ?? widget.review.likeCount) + (currentlyLiked ? 1 : -1);
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final review = widget.review;
    final likedIds =
        ref.watch(myLikedReviewIdsProvider(widget.perfumeId)).valueOrNull;
    final isLiked = _likedOverride ?? (likedIds?.contains(review.id) ?? false);
    final count = _countOverride ?? review.likeCount;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: avatar + username + rating
          Row(
            children: [
              GestureDetector(
                onTap: review.profile != null
                    ? () => context.push('/profile/${review.profile!.username}')
                    : null,
                child: CircleAvatar(
                  radius: 16,
                  backgroundColor: AppColors.border,
                  backgroundImage: review.profile?.avatarUrl != null
                      ? NetworkImage(review.profile!.avatarUrl!)
                      : null,
                  child: review.profile?.avatarUrl == null
                      ? const Icon(Icons.person_rounded,
                          size: 16, color: AppColors.textSecondary)
                      : null,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  review.profile?.displayName ?? 'Kullanıcı',
                  style: AppTextStyles.labelMedium
                      .copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              if (review.rating != null) ...[
                const Icon(Icons.star_rounded,
                    size: 14, color: AppColors.accent),
                const SizedBox(width: 2),
                Text(
                  review.rating!.toStringAsFixed(1),
                  style: AppTextStyles.labelSmall,
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          // Review text
          if (review.title != null && review.title!.isNotEmpty) ...[
            Text(review.title!,
                style: AppTextStyles.labelLarge
                    .copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
          ],
          Text(review.bodyPreview, style: AppTextStyles.bodySmall),
          const SizedBox(height: 10),
          // Footer: like button
          InkWell(
            onTap: () => _toggleLike(isLiked),
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Row(
                children: [
                  Icon(
                    isLiked
                        ? Icons.favorite_rounded
                        : Icons.favorite_outline_rounded,
                    size: 16,
                    color: isLiked
                        ? AppColors.secondary
                        : AppColors.textSecondary,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '$count beğeni',
                    style: AppTextStyles.labelSmall.copyWith(
                      color: isLiked
                          ? AppColors.secondary
                          : AppColors.textSecondary,
                      fontWeight: isLiked ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Aggregate Stats Section (longevity / sillage / season / gender) ────────

class _AggregateStatsSection extends ConsumerWidget {
  final String perfumeId;
  const _AggregateStatsSection({required this.perfumeId});

  static const _seasonLabels = {
    'spring': 'İlkbahar',
    'summer': 'Yaz',
    'fall': 'Sonbahar',
    'winter': 'Kış',
  };
  static const _genderLabels = {
    'feminine': 'Feminen',
    'unisex': 'Unisex',
    'masculine': 'Maskulen',
  };
  static const _longevityLabels = ['Çok zayıf', 'Zayıf', 'Orta', 'Uzun', 'Çok uzun'];
  static const _sillageLabels = ['Cilde yakın', 'Hafif', 'Orta', 'Güçlü', 'Çok güçlü'];
  static const _valueLabels = ['Çok kötü', 'Kötü', 'Orta', 'İyi', 'Mükemmel'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(perfumeAggregateStatsProvider(perfumeId));
    return state.when(
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
      data: (stats) {
        if (stats.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Kullanıcı Puanları',
                  style: AppTextStyles.headlineSmall),
              const SizedBox(height: 4),
              Text(
                '${stats.ratingsCount} kullanıcının ortalaması',
                style: AppTextStyles.bodySmall
                    .copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              if (stats.longevityAvg != null)
                _StatBar(
                  label: 'Kalıcılık',
                  value: stats.longevityAvg!,
                  endLabel: _longevityLabels[
                      (stats.longevityAvg! - 1).round().clamp(0, 4)],
                ),
              if (stats.sillageAvg != null)
                _StatBar(
                  label: 'Yayılım',
                  value: stats.sillageAvg!,
                  endLabel: _sillageLabels[
                      (stats.sillageAvg! - 1).round().clamp(0, 4)],
                ),
              if (stats.valueAvg != null)
                _StatBar(
                  label: 'Fiyat/Perf.',
                  value: stats.valueAvg!,
                  endLabel: _valueLabels[
                      (stats.valueAvg! - 1).round().clamp(0, 4)],
                ),
              if (stats.seasonVotes.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text('Mevsim',
                    style: AppTextStyles.labelLarge
                        .copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                _VoteRow(
                  votes: stats.seasonVotes,
                  labels: _seasonLabels,
                ),
              ],
              if (stats.genderVotes.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text('Cinsiyet izlenimi',
                    style: AppTextStyles.labelLarge
                        .copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                _VoteRow(
                  votes: stats.genderVotes,
                  labels: _genderLabels,
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _StatBar extends StatelessWidget {
  final String label;
  final double value; // 1-5
  final String endLabel;
  const _StatBar({
    required this.label,
    required this.value,
    required this.endLabel,
  });

  @override
  Widget build(BuildContext context) {
    final pct = (value - 1) / 4; // 0..1
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: 100,
            child: Text(label, style: AppTextStyles.labelSmall),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: pct.clamp(0, 1),
                minHeight: 8,
                backgroundColor: AppColors.border,
                valueColor:
                    const AlwaysStoppedAnimation(AppColors.secondary),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 90,
            child: Text(
              endLabel,
              style: AppTextStyles.labelSmall
                  .copyWith(color: AppColors.textSecondary),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }
}

class _VoteRow extends StatelessWidget {
  final Map<String, int> votes;
  final Map<String, String> labels;
  const _VoteRow({required this.votes, required this.labels});

  @override
  Widget build(BuildContext context) {
    final total = votes.values.fold(0, (a, b) => a + b);
    if (total == 0) return const SizedBox.shrink();

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: labels.entries.map((e) {
        final count = votes[e.key] ?? 0;
        final pct = count == 0 ? 0 : ((count / total) * 100).round();
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: count > 0
                ? AppColors.secondary.withValues(alpha: 0.12)
                : AppColors.border,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                e.value,
                style: AppTextStyles.labelSmall.copyWith(
                  fontWeight: FontWeight.w600,
                  color: count > 0
                      ? AppColors.secondary
                      : AppColors.textSecondary,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '$pct%',
                style: AppTextStyles.labelSmall.copyWith(
                  color: count > 0
                      ? AppColors.secondary
                      : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

// ─── Accord Bars ───────────────────────────────────────────────────────────────

class _AccordBars extends StatelessWidget {
  final List<dynamic> accords;
  const _AccordBars({required this.accords});

  @override
  Widget build(BuildContext context) {
    final sorted = [...accords]
      ..sort((a, b) => b.strength.compareTo(a.strength));
    final top = sorted.take(6).toList();

    return Column(
      children: top.map((a) {
        Color barColor = AppColors.secondary;
        if (a.color != null && a.color!.startsWith('#')) {
          final hex = a.color!.replaceFirst('#', '');
          if (hex.length == 6) {
            barColor = Color(int.parse('FF$hex', radix: 16));
          }
        }
        final pct = (a.strength as double).clamp(0.0, 100.0) / 100.0;
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              SizedBox(
                width: 110,
                child: Text(a.name, style: AppTextStyles.labelSmall),
              ),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: pct,
                    minHeight: 8,
                    backgroundColor: AppColors.border,
                    valueColor: AlwaysStoppedAnimation(barColor),
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}
