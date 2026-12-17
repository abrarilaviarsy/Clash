import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

/// Ganti konstanta atau sambungkan ke provider pengaturan password Anda
/// jika sudah ada di proyek Clash custom-mod.
const String _configuredDomainRevealPassword = '';

Future<bool> verifyDomainRevealAuth(
  BuildContext context,
  WidgetRef ref,
) async {
  final auth = LocalAuthentication();

  try {
    final canCheck = await auth.canCheckBiometrics;
    final isSupported = await auth.isDeviceSupported();

    if (canCheck || isSupported) {
      final biometricOk = await auth.authenticate(
        localizedReason: 'Verifikasi fingerprint untuk membuka nama domain',
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
        ),
      );
      if (biometricOk) {
        return true;
      }
    }
  } on PlatformException {
    // Jika biometrik tidak tersedia atau dibatalkan, lanjut ke opsi password di bawah.
  }

  if (!context.mounted) return false;
  return _showPasswordFallbackDialog(context);
}

Future<bool> _showPasswordFallbackDialog(BuildContext context) async {
  final controller = TextEditingController();
  String? errorText;

  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (context, setDialogState) {
          void submit() {
            final input = controller.text.trim();
            final expected = _configuredDomainRevealPassword.trim();

            // Jika password belum diatur, izinkan konfirmasi sederhana;
            // jika sudah diisi, cocokkan dengan password yang dikonfigurasi.
            final valid = expected.isEmpty ? input.isNotEmpty : input == expected;
            if (valid) {
              Navigator.of(dialogContext).pop(true);
            } else {
              setDialogState(() {
                errorText = 'Password salah';
              });
            }
          }

          return AlertDialog(
            title: const Text('Verifikasi Akses Domain'),
            content: TextField(
              controller: controller,
              obscureText: true,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Masukkan password',
                errorText: errorText,
              ),
              onSubmitted: (_) => submit(),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: submit,
                child: const Text('Buka'),
              ),
            ],
          );
        },
      );
    },
  );

  controller.dispose();
  return result ?? false;
}
