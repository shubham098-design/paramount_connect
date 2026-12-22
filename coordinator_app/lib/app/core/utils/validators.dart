class Validators {
  static String? requiredText(
    String? value, [
    String label = 'This field',
    int minimumLength = 1,
  ]) {
    if (value == null || value.trim().isEmpty) {
      return '$label is required';
    }
    if (value.trim().length < minimumLength) {
      return '$label must be at least $minimumLength characters';
    }
    return null;
  }

  static String? mobile(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Mobile number is required';
    }
    if (!RegExp(r'^\d{10}$').hasMatch(value.trim())) return 'Enter 10 digits';
    return null;
  }

  static String? requiredMobile(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Mobile number is required';
    }
    return optionalMobile(value);
  }

  static String? optionalMobile(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final digits = value.replaceAll(RegExp(r'\D'), '');
    final national = digits.startsWith('91') && digits.length == 12
        ? digits.substring(2)
        : digits.startsWith('0') && digits.length == 11
        ? digits.substring(1)
        : digits;
    if (!RegExp(r'^\d{10}$').hasMatch(national)) {
      return 'Enter a valid 10-digit mobile number';
    }
    return null;
  }

  static String? email(String? value) {
    if (value == null || value.trim().isEmpty) return 'Email is required';
    return optionalEmail(value);
  }

  static String? optionalEmail(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    if (!RegExp(r'^[^@]+@[^@]+\.[^@]+$').hasMatch(value.trim())) {
      return 'Enter a valid email address';
    }
    return null;
  }

  static String? password(String? value) {
    if (value == null || value.isEmpty) return 'Password is required';
    if (value.length < 8) return 'Minimum 8 characters';
    if (value.length > 128) return 'Maximum 128 characters';
    return null;
  }
}
