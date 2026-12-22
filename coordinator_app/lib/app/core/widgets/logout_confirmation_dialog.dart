import 'package:flutter/material.dart';
import 'package:get/get.dart';

class LogoutConfirmationDialog extends StatelessWidget {
  final String message;
  final RxBool isLoggingOut;
  final Future<void> Function() onLogout;

  const LogoutConfirmationDialog({
    super.key,
    required this.message,
    required this.isLoggingOut,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final loggingOut = isLoggingOut.value;
      return PopScope(
        canPop: !loggingOut,
        child: AlertDialog(
          title: const Text('Log out?'),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: loggingOut ? null : () => Get.back(),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              onPressed: loggingOut
                  ? null
                  : () async {
                      await onLogout();
                    },
              icon: loggingOut
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.logout),
              label: Text(loggingOut ? 'Logging out...' : 'Log out'),
            ),
          ],
        ),
      );
    });
  }
}
