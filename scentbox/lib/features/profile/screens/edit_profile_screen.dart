import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/services/storage_service.dart';
import '../../../core/services/supabase_service.dart';
import '../../../shared/models/profile_model.dart';
import '../providers/profile_provider.dart';

class EditProfileScreen extends ConsumerWidget {
  const EditProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(currentProfileProvider);
    return state.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text('Hata: $e')),
      ),
      data: (profile) {
        if (profile == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('Profil bulunamadı')),
          );
        }
        return _EditProfileBody(profile: profile);
      },
    );
  }
}

class _EditProfileBody extends ConsumerStatefulWidget {
  final ProfileModel profile;
  const _EditProfileBody({required this.profile});

  @override
  ConsumerState<_EditProfileBody> createState() => _EditProfileBodyState();
}

class _EditProfileBodyState extends ConsumerState<_EditProfileBody> {
  late final TextEditingController _displayNameController;
  late final TextEditingController _bioController;
  late final TextEditingController _contactEmailController;
  File? _pickedAvatar;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _displayNameController =
        TextEditingController(text: widget.profile.displayName ?? '');
    _bioController = TextEditingController(text: widget.profile.bio ?? '');
    _contactEmailController =
        TextEditingController(text: widget.profile.contactEmail ?? '');
  }

  @override
  void dispose() {
    _displayNameController.dispose();
    _bioController.dispose();
    _contactEmailController.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 85,
    );
    if (picked == null) return;
    setState(() => _pickedAvatar = File(picked.path));
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      String? newAvatarUrl;
      if (_pickedAvatar != null) {
        final uid = SupabaseService.client.auth.currentUser!.id;
        newAvatarUrl = await StorageService.uploadAvatar(
          file: _pickedAvatar!,
          userId: uid,
        );
      }

      await ref.read(profileRepositoryProvider).updateProfile(
            displayName: _displayNameController.text,
            bio: _bioController.text,
            avatarUrl: newAvatarUrl,
            contactEmail: _contactEmailController.text,
          );

      ref.invalidate(currentProfileProvider);
      ref.invalidate(profileByUsernameProvider(widget.profile.username));

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profil güncellendi')),
      );
      context.pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Hata: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Profili Düzenle'),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    'Kaydet',
                    style: TextStyle(
                      color: AppColors.secondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(child: _AvatarPicker(
              currentUrl: widget.profile.avatarUrl,
              picked: _pickedAvatar,
              onTap: _pickAvatar,
              fallbackChar: widget.profile.name.isNotEmpty
                  ? widget.profile.name[0].toUpperCase()
                  : '?',
            )),
            const SizedBox(height: 28),
            _SectionLabel('İsim'),
            const SizedBox(height: 8),
            TextField(
              controller: _displayNameController,
              maxLength: 40,
              decoration: const InputDecoration(
                hintText: 'Görünen ismin',
                border: OutlineInputBorder(),
                counterText: '',
              ),
            ),
            const SizedBox(height: 16),
            _SectionLabel('Kullanıcı Adı'),
            const SizedBox(height: 8),
            TextField(
              enabled: false,
              controller: TextEditingController(
                  text: '@${widget.profile.username}'),
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                helperText: 'Kullanıcı adı şu an değiştirilemiyor',
              ),
            ),
            const SizedBox(height: 16),
            _SectionLabel('Bio'),
            const SizedBox(height: 8),
            TextField(
              controller: _bioController,
              maxLines: 4,
              minLines: 3,
              maxLength: 160,
              decoration: const InputDecoration(
                hintText: 'Kendinden bahset…',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            _SectionLabel('İletişim Maili (opsiyonel)'),
            const SizedBox(height: 8),
            TextField(
              controller: _contactEmailController,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              decoration: const InputDecoration(
                hintText: 'sana ulaşmak için göstermek istediğin email',
                border: OutlineInputBorder(),
                helperText:
                    'Profilini ziyaret edenler bu adresi görebilecek',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String label;
  const _SectionLabel(this.label);

  @override
  Widget build(BuildContext context) => Text(
        label,
        style:
            AppTextStyles.labelLarge.copyWith(fontWeight: FontWeight.w600),
      );
}

class _AvatarPicker extends StatelessWidget {
  final String? currentUrl;
  final File? picked;
  final VoidCallback onTap;
  final String fallbackChar;

  const _AvatarPicker({
    required this.currentUrl,
    required this.picked,
    required this.onTap,
    required this.fallbackChar,
  });

  @override
  Widget build(BuildContext context) {
    Widget image;
    if (picked != null) {
      image = Image.file(picked!, fit: BoxFit.cover);
    } else if (currentUrl != null && currentUrl!.isNotEmpty) {
      image = CachedNetworkImage(
        imageUrl: currentUrl!,
        fit: BoxFit.cover,
        errorWidget: (_, __, ___) => _fallback(),
      );
    } else {
      image = _fallback();
    }

    return GestureDetector(
      onTap: onTap,
      child: Stack(
        children: [
          ClipOval(
            child: SizedBox(width: 110, height: 110, child: image),
          ),
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.secondary,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: const Icon(
                Icons.camera_alt_rounded,
                color: Colors.white,
                size: 18,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _fallback() => Container(
        color: AppColors.border,
        alignment: Alignment.center,
        child: Text(
          fallbackChar,
          style: AppTextStyles.displayMedium,
        ),
      );
}
