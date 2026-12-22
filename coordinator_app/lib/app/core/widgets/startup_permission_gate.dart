import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../modules/coordinator_dashboard/controllers/permission_controller.dart';

class StartupPermissionGate extends StatefulWidget {
  final Widget child;
  final bool enabled;

  const StartupPermissionGate({
    super.key,
    required this.child,
    required this.enabled,
  });

  @override
  State<StartupPermissionGate> createState() => _StartupPermissionGateState();
}

class _StartupPermissionGateState extends State<StartupPermissionGate> {
  bool _checkingStartup = false;

  @override
  void initState() {
    super.initState();
    if (widget.enabled) {
      _checkingStartup = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _checkPermissions();
      });
    }
  }

  Future<void> _checkPermissions() async {
    final controller = Get.find<PermissionController>();
    await controller.refreshStatuses();
    if (!mounted) return;
    if (!controller.allGranted) controller.openPermissionSheet();
    setState(() => _checkingStartup = false);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (_checkingStartup)
          const ModalBarrier(dismissible: false, color: Colors.transparent),
      ],
    );
  }
}
