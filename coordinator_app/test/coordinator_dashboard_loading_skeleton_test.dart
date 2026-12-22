import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paramount_app/app/modules/coordinator_dashboard/widgets/coordinator_loading_skeleton.dart';

void main() {
  testWidgets('fits the dashboard skeleton on a compact screen', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(270, 564));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: CoordinatorDashboardLoadingSkeleton()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));

    expect(tester.takeException(), isNull);
  });

  testWidgets('fits the profile skeleton within the profile layout', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(270, 564));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            padding: EdgeInsets.fromLTRB(14, 10, 14, 18),
            children: const [CoordinatorProfileLoadingSkeleton()],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));

    expect(tester.takeException(), isNull);
  });
}
