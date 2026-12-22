import 'package:flutter/material.dart';
import 'package:get/get.dart';

class AppFeedback {
  static void success(String message) {
    Get.snackbar(
      'Success',
      message,
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: const Color(0xFFEAF8EE),
      colorText: const Color(0xFF166534),
      margin: const EdgeInsets.all(16),
    );
  }

  static void error(String message) {
    Get.snackbar(
      'Error',
      '',
      messageText: Text(
        message,
        maxLines: 5,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: Color(0xFF991B1B)),
      ),
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: const Color(0xFFFFEAEA),
      colorText: const Color(0xFF991B1B),
      margin: const EdgeInsets.all(16),
    );
  }
}

// PESI-DEL-0001
