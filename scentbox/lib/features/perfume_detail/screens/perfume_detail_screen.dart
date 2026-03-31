import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../features/auth/providers/auth_provider.dart';
import '../../../features/log/widgets/log_sheet.dart';
import '../../../shared/models/note_model.dart';
import '../../../shared/models/perfume_model.dart';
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
                ],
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

class _HeroAppBar extends StatelessWidget {
  final PerfumeModel perfume;
  const _HeroAppBar({required this.perfume});

  @override
  Widget build(BuildContext context) {
    return SliverAppBar(
      expandedHeight: 300,
      pinned: true,
      flexibleSpace: FlexibleSpaceBar(
        background: perfume.imageUrl != null
            ? CachedNetworkImage(
                imageUrl: perfume.imageUrl!,
                fit: BoxFit.cover,
                errorWidget: (_, __, ___) => _imagePlaceholder(),
              )
            : _imagePlaceholder(),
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
