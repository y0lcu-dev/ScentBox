import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../shared/models/perfume_model.dart';
import '../../../shared/models/user_list_model.dart';
import '../../activity/providers/activity_provider.dart';
import '../../profile/providers/profile_provider.dart';
import '../providers/list_provider.dart';

Future<void> showAddToListSheet(
  BuildContext context,
  WidgetRef ref,
  PerfumeModel perfume,
) async {
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _AddToListSheet(perfume: perfume),
  );
}

class _AddToListSheet extends ConsumerStatefulWidget {
  final PerfumeModel perfume;
  const _AddToListSheet({required this.perfume});

  @override
  ConsumerState<_AddToListSheet> createState() => _AddToListSheetState();
}

class _AddToListSheetState extends ConsumerState<_AddToListSheet> {
  /// listId → pending desired state (in or out). Optimistic.
  final Map<String, bool> _pending = {};
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final listsAsync = ref.watch(myListsProvider);
    final containingAsync =
        ref.watch(myListIdsContainingProvider(widget.perfume.id));

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.8,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Expanded(
                      child: Text('Listene Ekle',
                          style: AppTextStyles.headlineMedium),
                    ),
                    TextButton.icon(
                      onPressed: _busy ? null : _showCreateListDialog,
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Yeni Liste'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.secondary,
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 24),
              Flexible(
                child: listsAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (_, __) => const Center(child: Text('Yüklenemedi')),
                  data: (lists) {
                    if (lists.isEmpty) {
                      return _EmptyLists(onCreate: _showCreateListDialog);
                    }
                    final containing = containingAsync.valueOrNull ?? {};
                    return ListView.separated(
                      shrinkWrap: true,
                      itemCount: lists.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final list = lists[i];
                        final isIn = _pending[list.id] ??
                            containing.contains(list.id);
                        return _ListRow(
                          list: list,
                          isIn: isIn,
                          onToggle: () => _toggle(list, isIn),
                        );
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _toggle(UserListModel list, bool currentlyIn) async {
    if (_busy) return;
    setState(() {
      _pending[list.id] = !currentlyIn;
      _busy = true;
    });

    final repo = ref.read(userListsRepositoryProvider);
    try {
      if (currentlyIn) {
        await repo.removePerfumeFromList(
          listId: list.id,
          perfumeId: widget.perfume.id,
        );
      } else {
        await repo.addPerfumeToList(
          listId: list.id,
          perfumeId: widget.perfume.id,
        );
      }
      ref.invalidate(myListIdsContainingProvider(widget.perfume.id));
      ref.invalidate(listItemsProvider(list.id));
      ref.invalidate(myListsProvider);
    } catch (e) {
      setState(() => _pending[list.id] = currentlyIn);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Hata: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showCreateListDialog() async {
    final result = await showDialog<String>(
      context: context,
      builder: (_) => const _CreateListDialog(),
    );
    if (result == null || result.isEmpty) return;

    setState(() => _busy = true);
    try {
      final repo = ref.read(userListsRepositoryProvider);
      final listId = await repo.createList(title: result);
      await repo.addPerfumeToList(
        listId: listId,
        perfumeId: widget.perfume.id,
      );
      ref.invalidate(myListsProvider);
      ref.invalidate(myListIdsContainingProvider(widget.perfume.id));
      ref.invalidate(activityFeedProvider);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Liste oluşturulamadı: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}

class _ListRow extends StatelessWidget {
  final UserListModel list;
  final bool isIn;
  final VoidCallback onToggle;
  const _ListRow({
    required this.list,
    required this.isIn,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onToggle,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.list_alt_outlined,
                  color: AppColors.primary, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(list.title, style: AppTextStyles.labelLarge),
                  Text('${list.perfumeCount} parfüm',
                      style: AppTextStyles.labelSmall),
                ],
              ),
            ),
            Icon(
              isIn
                  ? Icons.check_circle_rounded
                  : Icons.add_circle_outline_rounded,
              color: isIn ? AppColors.secondary : AppColors.textSecondary,
              size: 26,
            ),
          ],
        ),
      ),
    );
  }
}

class _CreateListDialog extends StatefulWidget {
  const _CreateListDialog();

  @override
  State<_CreateListDialog> createState() => _CreateListDialogState();
}

class _CreateListDialogState extends State<_CreateListDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    Navigator.pop(context, _controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Yeni Liste'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 60,
        decoration: const InputDecoration(
          hintText: 'Liste adı (ör. "Yaz parfümleri")',
          counterText: '',
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('İptal'),
        ),
        TextButton(
          onPressed: _submit,
          child: const Text('Oluştur'),
        ),
      ],
    );
  }
}

class _EmptyLists extends StatelessWidget {
  final VoidCallback onCreate;
  const _EmptyLists({required this.onCreate});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.list_alt_outlined,
              size: 48, color: AppColors.textSecondary),
          const SizedBox(height: 12),
          Text(
            'Henüz listen yok',
            style: AppTextStyles.headlineSmall,
          ),
          const SizedBox(height: 4),
          Text(
            'İlk listeni oluştur ve parfümünü ekle',
            style: AppTextStyles.bodySmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: onCreate,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Liste Oluştur'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.secondary,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
