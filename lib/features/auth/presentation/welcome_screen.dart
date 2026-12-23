import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/errors/failure.dart';
import '../../../shared/widgets/widgets.dart';
import 'auth_providers.dart';
import 'email_sign_in_form.dart';

class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final signIn = ref.watch(signInControllerProvider);
    final isDemo = ref.watch(authRepositoryProvider).isDemo;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(Icons.favorite_outline,
                      size: 64, color: theme.colorScheme.primary),
                  const SizedBox(height: AppSpacing.md),
                  Text('USync',
                      style: theme.textTheme.displaySmall,
                      textAlign: TextAlign.center),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Occasions, events and reminders for you and the people '
                    'who matter.',
                    style: theme.textTheme.bodyLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  const EmailSignInForm(),
                  if (signIn.hasError) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      failureMessage(signIn.error!),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  const Row(
                    children: [
                      Expanded(child: Divider()),
                      Padding(
                        padding:
                            EdgeInsets.symmetric(horizontal: AppSpacing.md),
                        child: Text('or continue with'),
                      ),
                      Expanded(child: Divider()),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Center(
                    child: SocialIconButton(
                      letter: 'G',
                      tooltip: 'Continue with Google',
                      onPressed: signIn.isLoading
                          ? null
                          : () => ref
                              .read(signInControllerProvider.notifier)
                              .signInWithGoogle(),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  const InfoBanner(
                    icon: Icons.calendar_month_outlined,
                    message:
                        'Signing in does not give USync access to your Google '
                        'Calendar. You will be asked separately, only if you '
                        'choose to turn on calendar sync.',
                  ),
                  if (isDemo) ...[
                    const SizedBox(height: AppSpacing.md),
                    const InfoBanner(
                      icon: Icons.science_outlined,
                      message: 'Demo mode: sign-in is not connected in this '
                          'build. Your events are saved on this device only.',
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
