import 'package:flutter/material.dart';

class SessionExpiredNotice extends StatelessWidget {
  final VoidCallback onSignInAgain;

  const SessionExpiredNotice({super.key, required this.onSignInAgain});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.lock_clock_outlined, color: colors.onErrorContainer),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Your session has expired',
                  style: TextStyle(
                    color: colors.onErrorContainer,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Sign in again to reload your coordinator profile and continue.',
            style: TextStyle(color: colors.onErrorContainer, fontSize: 13),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: onSignInAgain,
            icon: const Icon(Icons.login_rounded),
            label: const Text('Log out & sign in'),
          ),
        ],
      ),
    );
  }
}
