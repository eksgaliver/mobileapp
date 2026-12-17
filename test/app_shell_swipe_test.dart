import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stars/core/app_role.dart';
import 'package:stars/core/app_scope.dart';
import 'package:stars/core/app_state.dart';
import 'package:stars/screens/app_shell.dart';
import 'package:stars/screens/employees_directory_screen.dart';
import 'package:stars/screens/home_screen.dart';

/// Arah sapuan shell: geser ke KIRI dari Beranda membuka direktori karyawan;
/// geser ke kanan tidak membuka apa pun (hanya kembali dari direktori).
void main() {
  testWidgets('swipe kiri dari Beranda membuka direktori karyawan', (
    WidgetTester tester,
  ) async {
    final AppState state = AppState()
      ..signIn('tester', role: AppRole.karyawan, displayName: 'Tester')
      ..setHasTeamMembers(true);

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: const MaterialApp(home: AppShell()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.byType(HomeScreen), findsOneWidget);

    // Pointer bergerak ke kiri (dx negatif).
    await tester.drag(find.byType(PageView), const Offset(-320, 0));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(EmployeesDirectoryScreen), findsOneWidget);
  });

  testWidgets('tanpa anggota, swipe kiri tidak membuka direktori', (
    WidgetTester tester,
  ) async {
    final AppState state = AppState()
      ..signIn('tester', role: AppRole.karyawan, displayName: 'Tester');

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: const MaterialApp(home: AppShell()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 60));

    await tester.drag(find.byType(PageView), const Offset(-320, 0));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(EmployeesDirectoryScreen), findsNothing);
  });

  testWidgets('swipe kanan dari Beranda tidak membuka direktori', (
    WidgetTester tester,
  ) async {
    final AppState state = AppState()
      ..signIn('tester', role: AppRole.karyawan, displayName: 'Tester');

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: const MaterialApp(home: AppShell()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 60));

    await tester.drag(find.byType(PageView), const Offset(320, 0));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(EmployeesDirectoryScreen), findsNothing);
    expect(find.byType(HomeScreen), findsOneWidget);
  });
}
