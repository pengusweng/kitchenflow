import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:mobile/app/theme/tokens.dart';
import 'package:mobile/core/auth/token_store.dart';
import 'package:mobile/core/models/user_role.dart';
import 'package:mobile/features/auth/data/models/login_status.dart';
import 'package:mobile/features/auth/data/repository/auth_repository.dart';
import 'package:mobile/features/auth/presentation/widgets/brand_panel.dart';
import 'package:mobile/features/auth/presentation/widgets/login_form_card.dart';
import 'package:mobile/features/auth/presentation/widgets/login_layout.dart';
import 'package:mobile/features/auth/presentation/widgets/session_expired/session_expired_dialog.dart';
import 'package:mobile/features/auth/providers/session_provider.dart';
import 'package:mobile/shared/widgets/kkfc_curved_header_shell.dart';
import 'package:mobile/shared/widgets/kkfc_scaffold.dart';
import 'package:mobile/shared/widgets/pin_confirmation/pin_confirmation.dart';
import 'package:mobile/shared/widgets/wave_accents.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  LoginStatus _status = LoginStatus.idle;
  bool _expiredDialogShown = false;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  void _clearNotice() {
    if (_status.hasNotice) setState(() => _status = LoginStatus.idle);
  }

  /// The 401 interceptor flags the expiry before the router lands here, so
  /// this runs from build (initial check) and from the listener (later flips).
  void _maybeShowSessionExpired() {
    if (_expiredDialogShown || !ref.read(sessionExpiredProvider)) return;
    _expiredDialogShown = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showSessionExpiredDialog(
        context,
        preservedItemCount: 0,
        onSignIn: () {
          Navigator.of(context).pop();
          ref.read(sessionExpiredProvider.notifier).set(false);
        },
      );
    });
  }

  Future<void> _submit() async {
    if (_status.isSubmitting) return;
    FocusScope.of(context).unfocus();

    if (_username.text.trim().isEmpty || _password.text.isEmpty) {
      setState(() => _status = LoginStatus.missingFields);
      return;
    }

    setState(() => _status = LoginStatus.submitting);

    try {
      final token = await ref
          .read(authRepositoryProvider)
          .login(username: _username.text.trim(), password: _password.text);

      if (!mounted) return;
      final role = ref.read(authRepositoryProvider).cachedRole;

      if (role != null && !role.canAccessApp) {
        await ref.read(authRepositoryProvider).logout(token);
        if (!mounted) return;
        setState(() => _status = LoginStatus.unauthorizedRole);
        return;
      }

      // When superadmin is logging in, require PIN confirmation popup
      if (role == UserRole.superadmin) {
        setState(() => _status = LoginStatus.idle);
        final confirmed = await showSuperadminPinConfirmationDialog(
          context,
          userRole: role,
          title: 'Superadmin Security PIN',
          subtitle:
              'Enter your 4-digit security PIN to complete superadmin sign-in.',
          actionLabel: 'Sign in',
        );

        if (!confirmed) {
          await ref.read(tokenStoreProvider).clear();
          if (!mounted) return;
          return;
        }
      }

      if (!mounted) return;
      if (role != null) {
        ref.read(userRoleProvider.notifier).setRole(role);
      }
      ref.read(sessionTokenProvider.notifier).setToken(token);
    } on AuthException catch (e) {
      if (!mounted) return;

      if (e.kind == AuthFailure.pinRequired) {
        // Backend returned PIN_REQUIRED for superadmin login
        setState(() => _status = LoginStatus.idle);
        String? superadminToken;
        final confirmed = await showSuperadminPinConfirmationDialog(
          context,
          userRole: UserRole.superadmin,
          title: 'Superadmin Security PIN',
          subtitle:
              'Enter your 4-digit security PIN to complete superadmin sign-in.',
          actionLabel: 'Sign in',
          onVerifyPin: (pin) async {
            try {
              final verifiedToken = await ref
                  .read(authRepositoryProvider)
                  .login(
                    username: _username.text.trim(),
                    password: _password.text,
                    pin: pin,
                  );
              superadminToken = verifiedToken;
              return true;
            } on AuthException catch (err) {
              if (err.kind == AuthFailure.invalidPin) {
                return false;
              }
              rethrow;
            }
          },
        );

        if (!mounted) return;
        if (confirmed && superadminToken != null) {
          final role =
              ref.read(authRepositoryProvider).cachedRole ??
              UserRole.superadmin;
          ref.read(userRoleProvider.notifier).setRole(role);
          ref.read(sessionTokenProvider.notifier).setToken(superadminToken);
          return;
        }

        setState(() => _status = LoginStatus.idle);
        return;
      }

      setState(() {
        _status = switch (e.kind) {
          AuthFailure.invalidCredentials ||
          AuthFailure.invalidPin ||
          AuthFailure.pinRequired => LoginStatus.invalidCredentials,
          AuthFailure.network ||
          AuthFailure.unexpected => LoginStatus.networkError,
          AuthFailure.pinSetupRequired => LoginStatus.pinSetupRequired,
          AuthFailure.unauthorizedRole => LoginStatus.unauthorizedRole,
        };
      });
    } catch (_) {
      // Never leave the form stuck on the spinner.
      if (!mounted) return;
      setState(() => _status = LoginStatus.networkError);
    }
  }

  Widget _form() => LoginFormCard(
    usernameController: _username,
    passwordController: _password,
    status: _status,
    onSubmit: _submit,
    onEdited: _clearNotice,
  );

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(sessionExpiredProvider, (_, expired) {
      if (expired) _maybeShowSessionExpired();
    });
    _maybeShowSessionExpired();

    final compact = LoginLayout.isCompact(context);
    final mediaPadding = MediaQuery.paddingOf(context);

    return KkfcScaffold(
      topSafeArea: false,
      bottomSafeArea: false,
      statusBarIconBrightness: Brightness.light,
      body: ColoredBox(
        color: KkfcColors.shell,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top Navy Shell Header (KKFC / Multi-brand POS / Brands)
            BrandPanel(compact: compact, topPadding: mediaPadding.top),

            // Rounded-top warm sand sheet matching the shared curved header
            Expanded(
              child: ClipRRect(
                key: const ValueKey('login-curved-sheet'),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(
                    KkfcCurvedHeaderMetrics.sheetExpandedRadius,
                  ),
                ),
                child: ColoredBox(
                  color: KkfcColors.canvas, // Warm sand ground #F7F3EC
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      const Positioned.fill(
                        child: CustomPaint(painter: _LoginCanvasWavesPainter()),
                      ),
                      Center(
                        child: SingleChildScrollView(
                          padding: EdgeInsets.fromLTRB(
                            compact ? KkfcSpace.space4 : KkfcSpace.space8,
                            KkfcSpace.space6,
                            compact ? KkfcSpace.space4 : KkfcSpace.space8,
                            KkfcSpace.space6 + mediaPadding.bottom,
                          ),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 440.0),
                            child: _form(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Backward compatibility alias for [CanvasWavesPainter].
typedef _LoginCanvasWavesPainter = CanvasWavesPainter;
