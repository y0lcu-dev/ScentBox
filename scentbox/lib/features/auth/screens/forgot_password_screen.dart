import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../providers/auth_provider.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState
    extends ConsumerState<ForgotPasswordScreen> {
  final _pageController = PageController();
  final _emailController = TextEditingController();
  final _codeController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  int _page = 0;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _pageController.dispose();
    _emailController.dispose();
    _codeController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    final email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _error = 'Geçerli bir email gir');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref
          .read(authServiceProvider)
          .sendPasswordResetEmail(email);
      if (!mounted) return;
      setState(() => _page = 1);
      _pageController.animateToPage(
        1,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    } catch (e) {
      setState(() => _error = 'Gönderilemedi: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _verifyAndReset() async {
    final code = _codeController.text.trim();
    final newPw = _newPasswordController.text;
    final confirm = _confirmPasswordController.text;

    if (code.length != 6) {
      setState(() => _error = 'Kodu 6 haneli olarak gir');
      return;
    }
    if (newPw.length < 6) {
      setState(() => _error = 'Şifren en az 6 karakter olmalı');
      return;
    }
    if (newPw != confirm) {
      setState(() => _error = 'Şifreler eşleşmiyor');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(authServiceProvider).verifyPasswordResetOtp(
            email: _emailController.text.trim(),
            token: code,
          );
      await ref.read(authServiceProvider).updatePassword(newPw);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Şifren güncellendi, giriş yapabilirsin'),
        ),
      );
      context.go('/');
    } catch (e) {
      setState(() => _error = 'Kod geçersiz veya süresi dolmuş');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (_page > 0) {
              setState(() => _page = 0);
              _pageController.animateToPage(0,
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOut);
            } else {
              context.pop();
            }
          },
        ),
        title: const Text('Şifremi Unuttum'),
      ),
      body: PageView(
        controller: _pageController,
        physics: const NeverScrollableScrollPhysics(),
        children: [_emailStep(), _codeStep()],
      ),
    );
  }

  Widget _emailStep() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Email adresini gir',
              style: AppTextStyles.headlineMedium),
          const SizedBox(height: 8),
          Text(
            'Hesabına ait email adresine 6 haneli bir kod göndereceğiz.',
            style: AppTextStyles.bodyMedium
                .copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: 'Email',
              border: OutlineInputBorder(),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!,
                style: AppTextStyles.bodySmall
                    .copyWith(color: Colors.red)),
          ],
          const Spacer(),
          FilledButton(
            onPressed: _loading ? null : _sendCode,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.secondary,
              minimumSize: const Size.fromHeight(50),
            ),
            child: _loading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Text('Kod Gönder'),
          ),
        ],
      ),
    );
  }

  Widget _codeStep() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Kodu ve yeni şifreyi gir',
              style: AppTextStyles.headlineMedium),
          const SizedBox(height: 8),
          Text(
            '${_emailController.text.trim()} adresine gönderilen 6 haneli kodu gir.',
            style: AppTextStyles.bodyMedium
                .copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _codeController,
            keyboardType: TextInputType.number,
            maxLength: 6,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            textAlign: TextAlign.center,
            style: AppTextStyles.headlineMedium
                .copyWith(letterSpacing: 8),
            decoration: const InputDecoration(
              labelText: 'Kod',
              border: OutlineInputBorder(),
              counterText: '',
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _newPasswordController,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Yeni şifre',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _confirmPasswordController,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Yeni şifre (tekrar)',
              border: OutlineInputBorder(),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!,
                style: AppTextStyles.bodySmall
                    .copyWith(color: Colors.red)),
          ],
          const SizedBox(height: 12),
          TextButton(
            onPressed: _loading ? null : _sendCode,
            child: const Text('Kodu tekrar gönder'),
          ),
          const Spacer(),
          FilledButton(
            onPressed: _loading ? null : _verifyAndReset,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.secondary,
              minimumSize: const Size.fromHeight(50),
            ),
            child: _loading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Text('Şifreyi Güncelle'),
          ),
        ],
      ),
    );
  }
}
