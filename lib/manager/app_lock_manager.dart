import 'dart:async';

import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import 'package:prism_ui/prism_ui.dart';

class AppLockManager extends ConsumerStatefulWidget {
  final Widget child;

  const AppLockManager({super.key, required this.child});

  @override
  ConsumerState<AppLockManager> createState() => _AppLockManagerState();
}

class _AppLockManagerState extends ConsumerState<AppLockManager>
    with WidgetsBindingObserver {
  final LocalAuthentication _localAuth = LocalAuthentication();
  bool _locked = false;
  bool _authenticating = false;
  bool _wasBackgrounded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final enabled = ref.read(appSettingProvider.select((s) => s.appLock));
    if (enabled) {
      _locked = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_authenticate());
        }
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final enabled = ref.read(appSettingProvider.select((s) => s.appLock));
    if (!enabled) {
      return;
    }
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _wasBackgrounded = true;
      if (!_locked) {
        setState(() {
          _locked = true;
        });
      }
      return;
    }
    if (state == AppLifecycleState.resumed && _wasBackgrounded) {
      _wasBackgrounded = false;
      if (!_locked) {
        setState(() {
          _locked = true;
        });
      }
      unawaited(_authenticate());
    }
  }

  Future<void> _authenticate() async {
    if (_authenticating) {
      return;
    }
    final enabled = ref.read(appSettingProvider.select((s) => s.appLock));
    if (!enabled) {
      if (_locked && mounted) {
        setState(() {
          _locked = false;
        });
      }
      return;
    }
    _authenticating = true;
    try {
      final supported = await _localAuth.isDeviceSupported();
      if (!supported) {
        return;
      }
      final authenticated = await _localAuth.authenticate(
        localizedReason: 'Unlock FlClash to continue',
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
        ),
      );
      if (authenticated && mounted) {
        setState(() {
          _locked = false;
        });
      }
    } on PlatformException {
      // Keep the lock screen visible so the user can retry.
    } finally {
      _authenticating = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = ref.watch(
      appSettingProvider.select((state) => state.appLock),
    );
    final showLock = enabled && _locked;
    return Stack(
      children: [
        IgnorePointer(ignoring: showLock, child: widget.child),
        if (showLock)
          Positioned.fill(
            child: _AppLockOverlay(onUnlock: () => unawaited(_authenticate())),
          ),
      ],
    );
  }
}

class _AppLockOverlay extends StatelessWidget {
  final VoidCallback onUnlock;

  const _AppLockOverlay({required this.onUnlock});

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return ColoredBox(
      color: colorScheme.surface,
      child: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'App Locked',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Authenticate with biometrics or your device screen lock to continue.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: onUnlock,
                  child: const Text('Coba lagi / Unlock'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
