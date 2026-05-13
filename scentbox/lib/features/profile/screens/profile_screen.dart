import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/services/supabase_service.dart';
import '../../../features/auth/providers/auth_provider.dart';
import '../../../shared/models/log_model.dart';
import '../../../shared/models/profile_model.dart';
import '../../../shared/models/review_model.dart';
import '../../../shared/models/user_list_model.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../log/providers/log_provider.dart';
import '../providers/profile_provider.dart';

class ProfileScreen extends ConsumerWidget {
  final String? username;
  const ProfileScreen({super.key, this.username});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAuth = ref.watch(isAuthenticatedProvider);

    if (!isAuth && username == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Profil')),
        body: EmptyState(
          icon: Icons.person_outline_rounded,
          message: 'Profilini görmek için giriş yap',
          actionLabel: 'Giriş Yap',
          onAction: () => context.push('/sign-in'),
        ),
      );
    }

    final state = username != null
        ? ref.watch(profileByUsernameProvider(username!))
        : ref.watch(currentProfileProvider);

    return state.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text('Hata: $e')),
      ),
      data: (profile) => profile == null
          ? Scaffold(
              appBar: AppBar(),
              body: const EmptyState(
                icon: Icons.person_off_outlined,
                message: 'Kullanıcı bulunamadı',
              ),
            )
          : _ProfileBody(profile: profile),
    );
  }
}

// ─── Body ──────────────────────────────────────────────────────────────────────

class _ProfileBody extends ConsumerStatefulWidget {
  final ProfileModel profile;
  const _ProfileBody({required this.profile});

  @override
  ConsumerState<_ProfileBody> createState() => _ProfileBodyState();
}

class _ProfileBodyState extends ConsumerState<_ProfileBody>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  // 0=Günlük 1=Yorumlar 2=Listeler 3=İstek
  static const _tabLabels = ['Günlük', 'Yorumlar', 'Listeler', 'İstek'];

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  bool get _isOwn =>
      SupabaseService.client.auth.currentUser?.id == widget.profile.id;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: NestedScrollView(
        headerSliverBuilder: (context, _) => [
          SliverAppBar(
            pinned: true,
            title: Text(widget.profile.username),
            actions: [
              if (_isOwn)
                IconButton(
                  icon: const Icon(Icons.logout_rounded),
                  onPressed: () => ref.read(signInProvider.notifier).signOut(),
                ),
            ],
          ),
          SliverToBoxAdapter(
            child: _ProfileHeader(profile: widget.profile, isOwn: _isOwn),
          ),
          SliverPersistentHeader(
            pinned: true,
            delegate: _TabBarDelegate(
              TabBar(
                controller: _tabs,
                tabs: _tabLabels.map((l) => Tab(text: l)).toList(),
                isScrollable: false,
                indicatorColor: AppColors.secondary,
                labelColor: AppColors.secondary,
                unselectedLabelColor: AppColors.textSecondary,
                labelStyle: AppTextStyles.labelMedium
                    .copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
        body: TabBarView(
          controller: _tabs,
          children: [
            _LogGrid(userId: widget.profile.id, statusFilter: null, excludeWishlist: true),
            _ReviewList(userId: widget.profile.id),
            _ListsGrid(userId: widget.profile.id, isOwn: _isOwn),
            _LogGrid(userId: widget.profile.id, statusFilter: LogStatus.wishlist, excludeWishlist: false),
          ],
        ),
      ),
    );
  }
}

// ─── Profile Header ────────────────────────────────────────────────────────────

class _ProfileHeader extends ConsumerWidget {
  final ProfileModel profile;
  final bool isOwn;
  const _ProfileHeader({required this.profile, required this.isOwn});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 38,
                backgroundColor: AppColors.border,
                backgroundImage: profile.avatarUrl != null
                    ? CachedNetworkImageProvider(profile.avatarUrl!)
                    : null,
                child: profile.avatarUrl == null
                    ? Text(
                        profile.name[0].toUpperCase(),
                        style: AppTextStyles.displayMedium,
                      )
                    : null,
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _Stat(label: 'Log', value: '${profile.logCount}'),
                    _Stat(
                        label: 'Takip',
                        value: '${profile.followingCount}'),
                    _Stat(
                        label: 'Takipçi',
                        value: '${profile.followersCount}'),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(profile.name, style: AppTextStyles.headlineMedium),
          if (profile.bio != null && profile.bio!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(profile.bio!, style: AppTextStyles.bodySmall),
          ],
          if (profile.contactEmail != null &&
              profile.contactEmail!.isNotEmpty) ...[
            const SizedBox(height: 6),
            GestureDetector(
              onTap: () => launchUrl(
                Uri(scheme: 'mailto', path: profile.contactEmail!),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.mail_outline_rounded,
                      size: 14, color: AppColors.secondary),
                  const SizedBox(width: 5),
                  Text(
                    profile.contactEmail!,
                    style: AppTextStyles.labelSmall.copyWith(
                      color: AppColors.secondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (!isOwn)
            _FollowButton(targetUserId: profile.id)
          else
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => context.push('/profile/edit'),
                icon: const Icon(Icons.edit_rounded, size: 16),
                label: const Text('Profili Düzenle'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.textPrimary,
                  side: const BorderSide(color: AppColors.border),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  const _Stat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Text(value, style: AppTextStyles.headlineMedium),
          Text(label, style: AppTextStyles.labelSmall),
        ],
      );
}

// ─── Follow Button ─────────────────────────────────────────────────────────────

class _FollowButton extends ConsumerWidget {
  final String targetUserId;
  const _FollowButton({required this.targetUserId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(followNotifierProvider(targetUserId));
    final isFollowing = state.valueOrNull ?? false;

    return SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        onPressed: state.isLoading
            ? null
            : () => ref
                .read(followNotifierProvider(targetUserId).notifier)
                .toggle(),
        style: OutlinedButton.styleFrom(
          foregroundColor:
              isFollowing ? AppColors.textSecondary : AppColors.secondary,
          side: BorderSide(
              color: isFollowing ? AppColors.border : AppColors.secondary),
        ),
        child: Text(isFollowing ? 'Takip Ediliyor' : 'Takip Et'),
      ),
    );
  }
}

// ─── Tab 0 & 3: Log Grid ───────────────────────────────────────────────────────

class _LogGrid extends ConsumerWidget {
  final String userId;
  final LogStatus? statusFilter;
  final bool excludeWishlist; // Tab 0: tümü ama wishlist hariç

  const _LogGrid({
    required this.userId,
    required this.statusFilter,
    required this.excludeWishlist,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(userLogsProvider((userId, statusFilter)));

    return state.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, __) =>
          const Center(child: Text('Yüklenemedi')),
      data: (all) {
        final logs = excludeWishlist
            ? all.where((l) => l.status != LogStatus.wishlist).toList()
            : all;

        if (logs.isEmpty) {
          return EmptyState(
            icon: Icons.water_drop_outlined,
            message: excludeWishlist
                ? 'Henüz parfüm loglanmamış'
                : 'İstek listesi boş',
          );
        }

        return GridView.builder(
          padding: const EdgeInsets.all(12),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 6,
            mainAxisSpacing: 6,
            childAspectRatio: 0.72,
          ),
          itemCount: logs.length,
          itemBuilder: (context, i) => _LogThumbnail(log: logs[i]),
        );
      },
    );
  }
}

class _LogThumbnail extends StatelessWidget {
  final LogModel log;
  const _LogThumbnail({required this.log});

  static Color _statusColor(LogStatus s) => switch (s) {
        LogStatus.owned => AppColors.owned,
        LogStatus.tried => AppColors.tried,
        LogStatus.sampled => AppColors.sampled,
        LogStatus.wishlist => AppColors.wishlist,
      };

  @override
  Widget build(BuildContext context) {
    final perfume = log.perfume;
    final thumb = perfume?.thumbnailUrl;

    return GestureDetector(
      onTap: perfume != null
          ? () => context.push('/perfume/${perfume.slug}')
          : null,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Stack(
          fit: StackFit.expand,
          children: [
            thumb != null
                ? CachedNetworkImage(
                    imageUrl: thumb,
                    fit: BoxFit.cover,
                    errorWidget: (_, __, ___) => _placeholder(),
                  )
                : _placeholder(),
            // Status dot — green=owned, blue=tried, purple=sampled, pink=wishlist
            Positioned(
              top: 6,
              left: 6,
              child: Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  color: _statusColor(log.status),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                  boxShadow: const [
                    BoxShadow(color: Colors.black38, blurRadius: 3),
                  ],
                ),
              ),
            ),
            // Rating badge
            if (log.rating != null)
              Positioned(
                bottom: 4,
                right: 4,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.star_rounded,
                          size: 10, color: AppColors.accent),
                      const SizedBox(width: 2),
                      Text(
                        log.rating!.toStringAsFixed(1),
                        style: const TextStyle(
                          fontSize: 9,
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _placeholder() => Container(
        color: AppColors.border,
        child: const Center(
          child: Icon(Icons.water_drop_outlined,
              color: AppColors.textSecondary, size: 24),
        ),
      );
}

// ─── Tab 1: Review List ────────────────────────────────────────────────────────

class _ReviewList extends ConsumerWidget {
  final String userId;
  const _ReviewList({required this.userId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(userReviewsProvider(userId));

    return state.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, __) => const Center(child: Text('Yüklenemedi')),
      data: (reviews) {
        if (reviews.isEmpty) {
          return const EmptyState(
            icon: Icons.rate_review_outlined,
            message: 'Henüz yorum yazılmamış',
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: reviews.length,
          separatorBuilder: (_, __) =>
              const Divider(height: 24),
          itemBuilder: (_, i) => _ReviewCard(review: reviews[i]),
        );
      },
    );
  }
}

class _ReviewCard extends StatelessWidget {
  final ReviewModel review;
  const _ReviewCard({required this.review});

  @override
  Widget build(BuildContext context) {
    final perfume = review.perfume;
    return GestureDetector(
      onTap: perfume != null
          ? () => context.push('/perfume/${perfume.slug}')
          : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Perfume thumbnail
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: perfume?.thumbnailUrl != null
                ? CachedNetworkImage(
                    imageUrl: perfume!.thumbnailUrl!,
                    width: 56,
                    height: 72,
                    fit: BoxFit.cover,
                    errorWidget: (_, __, ___) => _imgPlaceholder(),
                  )
                : _imgPlaceholder(),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Perfume name + brand
                Text(
                  perfume?.name ?? '—',
                  style: AppTextStyles.labelLarge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  perfume?.brandName ?? '',
                  style: AppTextStyles.labelSmall,
                ),
                const SizedBox(height: 6),
                // Rating row
                if (review.rating != null)
                  Row(
                    children: List.generate(5, (i) {
                      final filled = review.rating! >= (i + 1);
                      final half = review.rating! >= (i + 0.5) && !filled;
                      return Icon(
                        filled
                            ? Icons.star_rounded
                            : half
                                ? Icons.star_half_rounded
                                : Icons.star_outline_rounded,
                        size: 14,
                        color: AppColors.accent,
                      );
                    }),
                  ),
                const SizedBox(height: 4),
                // Review body
                if (review.title != null)
                  Text(review.title!,
                      style: AppTextStyles.labelLarge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                Text(
                  review.bodyPreview,
                  style: AppTextStyles.bodySmall,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _imgPlaceholder() => Container(
        width: 56,
        height: 72,
        color: AppColors.border,
        child: const Icon(Icons.water_drop_outlined,
            color: AppColors.textSecondary, size: 20),
      );
}

// ─── Tab 2: Lists Grid ────────────────────────────────────────────────────────

class _ListsGrid extends ConsumerWidget {
  final String userId;
  final bool isOwn;
  const _ListsGrid({required this.userId, required this.isOwn});

  Future<void> _createList(BuildContext context, WidgetRef ref) async {
    final title = await showDialog<String>(
      context: context,
      builder: (_) => const _NewListDialog(),
    );
    if (title == null || title.isEmpty) return;
    try {
      await ref.read(userListsRepositoryProvider).createList(title: title);
      ref.invalidate(userListsProvider(userId));
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Liste oluşturulamadı: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(userListsProvider(userId));

    return state.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, __) => const Center(child: Text('Yüklenemedi')),
      data: (lists) {
        if (lists.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.list_alt_outlined,
                    size: 56, color: AppColors.textSecondary),
                const SizedBox(height: 12),
                Text(
                  isOwn
                      ? 'Henüz liste oluşturmadın'
                      : 'Henüz liste oluşturulmamış',
                  style: AppTextStyles.bodyMedium,
                ),
                if (isOwn) ...[
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: () => _createList(context, ref),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('İlk Listeni Oluştur'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.secondary,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ],
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: lists.length + (isOwn ? 1 : 0),
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (_, i) {
            if (isOwn && i == 0) {
              return OutlinedButton.icon(
                onPressed: () => _createList(context, ref),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Yeni Liste Oluştur'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.secondary,
                  side: const BorderSide(color: AppColors.secondary),
                  minimumSize: const Size.fromHeight(48),
                ),
              );
            }
            return _ListCard(list: lists[isOwn ? i - 1 : i]);
          },
        );
      },
    );
  }
}

class _NewListDialog extends StatefulWidget {
  const _NewListDialog();

  @override
  State<_NewListDialog> createState() => _NewListDialogState();
}

class _NewListDialogState extends State<_NewListDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() => Navigator.pop(context, _controller.text.trim());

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

class _ListCard extends StatelessWidget {
  final UserListModel list;
  const _ListCard({required this.list});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => context.push('/list/${list.slug}'),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Theme.of(context).cardTheme.color,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.list_alt_outlined,
                  color: AppColors.primary, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(list.title, style: AppTextStyles.labelLarge),
                  const SizedBox(height: 2),
                  Text(
                    '${list.perfumeCount} parfüm${list.isRanked ? ' • Sıralı' : ''}',
                    style: AppTextStyles.labelSmall,
                  ),
                ],
              ),
            ),
            if (!list.isPublic)
              const Icon(Icons.lock_outline_rounded,
                  size: 16, color: AppColors.textSecondary),
            const Icon(Icons.chevron_right_rounded,
                color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }
}

// ─── Tab Bar Delegate ──────────────────────────────────────────────────────────

class _TabBarDelegate extends SliverPersistentHeaderDelegate {
  final TabBar tabBar;
  const _TabBarDelegate(this.tabBar);

  @override
  double get minExtent => tabBar.preferredSize.height;
  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) =>
      Container(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: tabBar,
      );

  @override
  bool shouldRebuild(_TabBarDelegate old) => false;
}
