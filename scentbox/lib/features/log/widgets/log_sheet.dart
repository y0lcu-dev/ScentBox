import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../shared/models/log_model.dart';
import '../../../shared/models/perfume_model.dart';
import '../../perfume_detail/providers/perfume_detail_provider.dart';
import '../providers/log_provider.dart';

/// Call this to open the log sheet for a given perfume.
Future<void> showLogSheet(
  BuildContext context,
  WidgetRef ref,
  PerfumeModel perfume,
) async {
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _LogSheet(perfume: perfume),
  );
  // Refresh the log + perfume aggregate stats after sheet closes
  ref.invalidate(userLogProvider(perfume.id));
  ref.invalidate(perfumeAggregateStatsProvider(perfume.id));
  ref.invalidate(perfumeDetailProvider(perfume.slug));
}

class _LogSheet extends ConsumerStatefulWidget {
  final PerfumeModel perfume;
  const _LogSheet({required this.perfume});

  @override
  ConsumerState<_LogSheet> createState() => _LogSheetState();
}

class _LogSheetState extends ConsumerState<_LogSheet> {
  LogStatus _status = LogStatus.tried;
  double? _rating;
  int? _longevity;
  int? _sillage;
  int? _valueForMoney;
  final Set<LogSeason> _seasons = {};
  GenderImpression? _genderImpression;
  final _reviewController = TextEditingController();
  bool _isLoading = false;
  bool _isInitialized = false;
  String? _existingPerfumeId;

  @override
  void initState() {
    super.initState();
    _loadExisting();
  }

  @override
  void dispose() {
    _reviewController.dispose();
    super.dispose();
  }

  Future<void> _loadExisting() async {
    final repo = ref.read(logRepositoryProvider);
    final existing = await repo.getUserLog(widget.perfume.id);
    if (!mounted) return;
    if (existing != null) {
      setState(() {
        _status = existing.status;
        _rating = existing.rating;
        _longevity = existing.longevity;
        _sillage = existing.sillage;
        _valueForMoney = existing.valueForMoney;
        _seasons
          ..clear()
          ..addAll(existing.season);
        _genderImpression = existing.genderImpression;
        _reviewController.text = existing.reviewText ?? '';
        _existingPerfumeId = existing.perfumeId;
      });
    }
    setState(() => _isInitialized = true);
  }

  Future<void> _save() async {
    setState(() => _isLoading = true);
    try {
      await ref.read(logRepositoryProvider).upsertLog(
            perfumeId: widget.perfume.id,
            status: _status,
            rating: _rating,
            reviewText: _reviewController.text.trim().isEmpty
                ? null
                : _reviewController.text.trim(),
            longevity: _longevity,
            sillage: _sillage,
            valueForMoney: _valueForMoney,
            season: _seasons.toList(),
            genderImpression: _genderImpression,
          );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Hata: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _delete() async {
    setState(() => _isLoading = true);
    try {
      await ref.read(logRepositoryProvider).deleteLog(widget.perfume.id);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Hata: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    final maxH = MediaQuery.of(context).size.height * 0.92;

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      constraints: BoxConstraints(maxHeight: maxH),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(24),
      ),
      child: !_isInitialized
          ? const SizedBox(
              height: 120,
              child: Center(child: CircularProgressIndicator()),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // ── Header (fixed) ────────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 16),
                          decoration: BoxDecoration(
                            color: AppColors.border,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      Text(widget.perfume.name,
                          style: AppTextStyles.headlineMedium),
                      Text(widget.perfume.brandName,
                          style: AppTextStyles.labelMedium),
                    ],
                  ),
                ),

                // ── Scrollable body ───────────────────────────────────────
                Flexible(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottom),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Status
                        _SectionLabel('Durum'),
                        const SizedBox(height: 10),
                        _StatusPicker(
                          selected: _status,
                          onChanged: (s) => setState(() => _status = s),
                        ),
                        const SizedBox(height: 24),

                        // Rating
                        _SectionLabel('Puan'),
                        const SizedBox(height: 10),
                        _StarRating(
                          value: _rating,
                          onChanged: (v) => setState(() => _rating = v),
                        ),
                        const SizedBox(height: 24),

                        // Longevity
                        _SectionLabel('Kalıcılık'),
                        const SizedBox(height: 10),
                        _ScalePicker(
                          value: _longevity,
                          labels: const [
                            'Çok Kısa',
                            'Kısa',
                            'Orta',
                            'Uzun',
                            'Çok Uzun',
                          ],
                          onChanged: (v) => setState(() => _longevity = v),
                        ),
                        const SizedBox(height: 24),

                        // Sillage
                        _SectionLabel('Yayılım'),
                        const SizedBox(height: 10),
                        _ScalePicker(
                          value: _sillage,
                          labels: const [
                            'Yakın',
                            'Hafif',
                            'Orta',
                            'Güçlü',
                            'Çok Güçlü',
                          ],
                          onChanged: (v) => setState(() => _sillage = v),
                        ),
                        const SizedBox(height: 24),

                        // Value for money
                        _SectionLabel('Fiyatına Değer mi?'),
                        const SizedBox(height: 10),
                        _ScalePicker(
                          value: _valueForMoney,
                          labels: const [
                            'Değmez',
                            'Az Değer',
                            'Orta',
                            'İyi',
                            'Mükemmel',
                          ],
                          onChanged: (v) => setState(() => _valueForMoney = v),
                        ),
                        const SizedBox(height: 24),

                        // Season
                        _SectionLabel('Sezon'),
                        const SizedBox(height: 10),
                        _SeasonPicker(
                          selected: _seasons,
                          onToggle: (s) => setState(() {
                            if (_seasons.contains(s)) {
                              _seasons.remove(s);
                            } else {
                              _seasons.add(s);
                            }
                          }),
                        ),
                        const SizedBox(height: 24),

                        // Gender impression
                        _SectionLabel('Cinsiyet İzlenimi'),
                        const SizedBox(height: 10),
                        _GenderPicker(
                          value: _genderImpression,
                          onChanged: (v) =>
                              setState(() => _genderImpression = v),
                        ),
                        const SizedBox(height: 24),

                        // Review text
                        _SectionLabel('Yorum (opsiyonel)'),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _reviewController,
                          maxLines: 3,
                          maxLength: 500,
                          style: AppTextStyles.bodyMedium,
                          decoration: InputDecoration(
                            hintText: 'Ne düşünüyorsun?',
                            hintStyle: AppTextStyles.bodyMedium
                                .copyWith(color: AppColors.textSecondary),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide:
                                  const BorderSide(color: AppColors.border),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide:
                                  const BorderSide(color: AppColors.border),
                            ),
                            contentPadding: const EdgeInsets.all(12),
                            counterStyle: AppTextStyles.labelSmall,
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Action buttons
                        Row(
                          children: [
                            if (_existingPerfumeId != null)
                              TextButton.icon(
                                onPressed: _isLoading ? null : _delete,
                                icon: const Icon(Icons.delete_outline_rounded,
                                    size: 18, color: AppColors.secondary),
                                label: Text(
                                  'Sil',
                                  style: AppTextStyles.labelMedium
                                      .copyWith(color: AppColors.secondary),
                                ),
                              ),
                            const Spacer(),
                            FilledButton(
                              onPressed: _isLoading ? null : _save,
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.secondary,
                                minimumSize: const Size(120, 44),
                              ),
                              child: _isLoading
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Text(
                                      _existingPerfumeId != null
                                          ? 'Güncelle'
                                          : 'Kaydet',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w600),
                                    ),
                            ),
                          ],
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

// ─── Section Label ────────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) =>
      Text(text, style: AppTextStyles.headlineSmall);
}

// ─── Status Picker ────────────────────────────────────────────────────────────

class _StatusPicker extends StatelessWidget {
  final LogStatus selected;
  final ValueChanged<LogStatus> onChanged;
  const _StatusPicker({required this.selected, required this.onChanged});

  static Color _colorFor(LogStatus s) => switch (s) {
        LogStatus.owned => AppColors.owned,
        LogStatus.tried => AppColors.tried,
        LogStatus.sampled => AppColors.sampled,
        LogStatus.wishlist => AppColors.wishlist,
      };

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: LogStatus.values.map((s) {
        final isSelected = s == selected;
        final color = _colorFor(s);
        return GestureDetector(
          onTap: () => onChanged(s),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: isSelected
                  ? color.withValues(alpha: 0.15)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isSelected ? color : AppColors.border,
                width: isSelected ? 1.5 : 1,
              ),
            ),
            child: Text(
              '${s.emoji}  ${s.label}',
              style: AppTextStyles.labelMedium.copyWith(
                color: isSelected ? color : AppColors.textSecondary,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

// ─── Scale Picker (1–5 with labels) ──────────────────────────────────────────

class _ScalePicker extends StatelessWidget {
  final int? value;
  final List<String> labels; // must be length 5
  final ValueChanged<int?> onChanged;
  const _ScalePicker({
    required this.value,
    required this.labels,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: List.generate(5, (i) {
            final score = i + 1;
            final isSelected = value == score;
            return Expanded(
              child: GestureDetector(
                onTap: () => onChanged(isSelected ? null : score),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  margin: EdgeInsets.only(right: i < 4 ? 6 : 0),
                  height: 36,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.secondary
                        : AppColors.secondary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isSelected
                          ? AppColors.secondary
                          : AppColors.border,
                    ),
                  ),
                  child: Center(
                    child: Text(
                      '$score',
                      style: AppTextStyles.labelMedium.copyWith(
                        color: isSelected
                            ? Colors.white
                            : AppColors.textSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 5),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(labels.first,
                style: AppTextStyles.labelSmall
                    .copyWith(color: AppColors.textSecondary)),
            Text(labels.last,
                style: AppTextStyles.labelSmall
                    .copyWith(color: AppColors.textSecondary)),
          ],
        ),
      ],
    );
  }
}

// ─── Season Picker ────────────────────────────────────────────────────────────

class _SeasonPicker extends StatelessWidget {
  final Set<LogSeason> selected;
  final ValueChanged<LogSeason> onToggle;
  const _SeasonPicker({required this.selected, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: LogSeason.values.map((s) {
        final isSelected = selected.contains(s);
        return Expanded(
          child: GestureDetector(
            onTap: () => onToggle(s),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              margin: EdgeInsets.only(
                  right: s != LogSeason.values.last ? 6 : 0),
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.accent.withValues(alpha: 0.15)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isSelected ? AppColors.accent : AppColors.border,
                  width: isSelected ? 1.5 : 1,
                ),
              ),
              child: Column(
                children: [
                  Text(s.emoji,
                      style: const TextStyle(fontSize: 18)),
                  const SizedBox(height: 3),
                  Text(
                    s.label,
                    style: AppTextStyles.labelSmall.copyWith(
                      color: isSelected
                          ? AppColors.accent
                          : AppColors.textSecondary,
                      fontWeight: isSelected
                          ? FontWeight.w600
                          : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

// ─── Gender Impression Picker ─────────────────────────────────────────────────

class _GenderPicker extends StatelessWidget {
  final GenderImpression? value;
  final ValueChanged<GenderImpression?> onChanged;
  const _GenderPicker({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: GenderImpression.values.map((g) {
        final isSelected = value == g;
        return Expanded(
          child: GestureDetector(
            onTap: () => onChanged(isSelected ? null : g),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              margin: EdgeInsets.only(
                  right: g != GenderImpression.values.last ? 8 : 0),
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.secondary.withValues(alpha: 0.12)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isSelected ? AppColors.secondary : AppColors.border,
                  width: isSelected ? 1.5 : 1,
                ),
              ),
              child: Center(
                child: Text(
                  g.label,
                  style: AppTextStyles.labelMedium.copyWith(
                    color: isSelected
                        ? AppColors.secondary
                        : AppColors.textSecondary,
                    fontWeight:
                        isSelected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

// ─── Star Rating ──────────────────────────────────────────────────────────────

class _StarRating extends StatelessWidget {
  final double? value;
  final ValueChanged<double?> onChanged;
  const _StarRating({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        ...List.generate(5, (i) {
          final full = i + 1;
          final half = i + 0.5;
          final isFull = value != null && value! >= full;
          final isHalf = value != null && value! >= half && value! < full;

          return GestureDetector(
            onTapDown: (d) {
              final box = context.findRenderObject() as RenderBox?;
              if (box == null) return;
              final starWidth = box.size.width / 5;
              final localX = d.localPosition.dx - (i * starWidth);
              onChanged(localX < starWidth / 2 ? half : full.toDouble());
            },
            child: Icon(
              isFull
                  ? Icons.star_rounded
                  : isHalf
                      ? Icons.star_half_rounded
                      : Icons.star_outline_rounded,
              color: (isFull || isHalf) ? AppColors.accent : AppColors.border,
              size: 36,
            ),
          );
        }),
        const SizedBox(width: 12),
        if (value != null)
          GestureDetector(
            onTap: () => onChanged(null),
            child: Text(
              value!.toStringAsFixed(1),
              style: AppTextStyles.headlineMedium.copyWith(
                color: AppColors.accent,
              ),
            ),
          )
        else
          Text('Puan ver', style: AppTextStyles.bodySmall),
      ],
    );
  }
}
