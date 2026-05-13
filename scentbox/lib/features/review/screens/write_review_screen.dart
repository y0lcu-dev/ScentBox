import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../shared/models/perfume_model.dart';
import '../../activity/providers/activity_provider.dart';
import '../../perfume_detail/providers/perfume_detail_provider.dart';
import '../../profile/providers/profile_provider.dart';

class WriteReviewScreen extends ConsumerWidget {
  final String slug;
  const WriteReviewScreen({super.key, required this.slug});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(perfumeDetailProvider(slug));
    return state.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Yüklenemedi')),
      ),
      data: (perfume) {
        if (perfume == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('Parfüm bulunamadı')),
          );
        }
        return _WriteReviewBody(perfume: perfume);
      },
    );
  }
}

class _WriteReviewBody extends ConsumerStatefulWidget {
  final PerfumeModel perfume;
  const _WriteReviewBody({required this.perfume});

  @override
  ConsumerState<_WriteReviewBody> createState() => _WriteReviewBodyState();
}

class _WriteReviewBodyState extends ConsumerState<_WriteReviewBody> {
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();
  bool _isSubmitting = false;

  static const _minBodyLength = 30;

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final body = _bodyController.text.trim();
    if (body.length < _minBodyLength) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Yorum en az $_minBodyLength karakter olmalı')),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      await ref.read(reviewRepositoryProvider).createReview(
            perfumeId: widget.perfume.id,
            body: body,
            title: _titleController.text.trim(),
          );

      ref.invalidate(perfumeReviewsProvider(widget.perfume.id));
      ref.invalidate(myLikedReviewIdsProvider(widget.perfume.id));
      ref.invalidate(activityFeedProvider);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Yorumun paylaşıldı')),
      );
      context.pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Hata: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.perfume;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Yorum Yaz'),
        actions: [
          TextButton(
            onPressed: _isSubmitting ? null : _submit,
            child: _isSubmitting
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    'Paylaş',
                    style: TextStyle(
                      color: AppColors.secondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Perfume mini card
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: p.thumbnailUrl != null
                      ? CachedNetworkImage(
                          imageUrl: p.thumbnailUrl!,
                          width: 56,
                          height: 72,
                          fit: BoxFit.cover,
                          errorWidget: (_, __, ___) => _thumbPlaceholder(),
                        )
                      : _thumbPlaceholder(),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.name, style: AppTextStyles.labelLarge),
                      Text(p.brandName, style: AppTextStyles.labelSmall),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            Text(
              'Başlık (opsiyonel)',
              style: AppTextStyles.labelLarge
                  .copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _titleController,
              maxLength: 80,
              decoration: const InputDecoration(
                hintText: 'Yorumuna bir başlık ver…',
                border: OutlineInputBorder(),
                counterText: '',
              ),
            ),
            const SizedBox(height: 16),

            Text(
              'Yorumun',
              style: AppTextStyles.labelLarge
                  .copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _bodyController,
              maxLines: 14,
              minLines: 8,
              decoration: InputDecoration(
                hintText:
                    'Bu parfümü nasıl buldun? Kalıcılığı, kokusu, '
                    'ne zaman/nerede kullandığın…',
                border: const OutlineInputBorder(),
                helperText: 'En az $_minBodyLength karakter',
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Not: Yıldız puanı ve mevsim/ortam seçimi parfümü '
              '"Günlüğe Ekle"den geliyor — buradan tekrar girmene gerek yok.',
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _thumbPlaceholder() => Container(
        width: 56,
        height: 72,
        color: AppColors.border,
        child: const Icon(Icons.water_drop_outlined,
            color: AppColors.textSecondary, size: 20),
      );
}
