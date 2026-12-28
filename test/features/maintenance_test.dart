import 'package:flutter_test/flutter_test.dart';
import 'package:usync/app/providers.dart';
import 'package:usync/features/maintenance/data/in_memory_maintenance_service.dart';
import 'package:usync/features/maintenance/domain/maintenance_service.dart';

import '../helpers/test_app.dart';

void main() {
  testWidgets('the switch closes the app and opens it again', (tester) async {
    useTallScreen(tester);
    final service = InMemoryMaintenanceService();
    await tester.pumpWidget(buildTestApp(
      overrides: [maintenanceServiceProvider.overrideWithValue(service)],
    ));
    await signIn(tester);

    service.set(const MaintenanceStatus(isOn: true, message: 'Back at 9.'));
    await tester.pumpAndSettle();
    expect(find.text('Down for maintenance'), findsOneWidget);
    expect(find.textContaining('Back at 9.'), findsOneWidget);
    expect(find.text('Create'), findsNothing);
    expect(find.text('Rooms'), findsNothing);

    service.set(const MaintenanceStatus());
    await tester.pumpAndSettle();
    expect(find.text('Down for maintenance'), findsNothing);
    expect(find.text('Create'), findsOneWidget);
  });

  testWidgets('a closed app does not offer sign-in', (tester) async {
    useTallScreen(tester);
    final service = InMemoryMaintenanceService()
      ..set(const MaintenanceStatus(isOn: true));
    await tester.pumpWidget(buildTestApp(
      overrides: [maintenanceServiceProvider.overrideWithValue(service)],
    ));
    await tester.pumpAndSettle();

    expect(find.text('Down for maintenance'), findsOneWidget);
    expect(find.byTooltip('Continue with Google'), findsNothing);
  });
}
