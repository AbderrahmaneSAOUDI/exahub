import 'package:ExaHub/app/liquid_glass.dart';
import 'package:ExaHub/app/theme.dart';
import 'package:ExaHub/features/catalog/data/catalog_service.dart';
import 'package:ExaHub/features/catalog/models/catalog.dart';
import 'package:ExaHub/features/catalog/presentation/admin_screen.dart';
import 'package:ExaHub/features/catalog/presentation/browse_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('LiquidGlassSegmentedControl changes selected option', (
    tester,
  ) async {
    final value = ValueNotifier<ThemeMode>(ThemeMode.system);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.light),
        home: Scaffold(
          body: Center(
            child: ValueListenableBuilder<ThemeMode>(
              valueListenable: value,
              builder: (context, selected, _) =>
                  LiquidGlassSegmentedControl<ThemeMode>(
                    values: ThemeMode.values,
                    selected: selected,
                    label: (mode) => switch (mode) {
                      ThemeMode.system => 'System',
                      ThemeMode.light => 'Light',
                      ThemeMode.dark => 'Dark',
                    },
                    onChanged: (mode) => value.value = mode,
                  ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();

    expect(value.value, ThemeMode.dark);
    expect(find.bySemanticsLabel('Dark'), findsOneWidget);
    value.dispose();
  });

  testWidgets('Empty category displays compact text inside ModulePage', (
    tester,
  ) async {
    const module = Module(
      id: 'm-empty',
      name: 'Algebra and Analysis',
      exams: [
        ExamItem(
          id: 'e1',
          title: 'Algebra and Analysis Cours',
          academicYear: '2024-2025',
          category: 'Cours',
          pdfUrl: 'https://example.com/a.pdf',
          sizeKb: 13,
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.dark),
        home: ModulePage(module: module, downloadService: PdfDownloadService()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('TD'));
    await tester.pumpAndSettle();

    expect(find.text('No materials in this category.'), findsOneWidget);
  });

  testWidgets('Admin error state shows Retry and GitHub settings buttons', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.dark),
        home: const AdminScreen(
          initialError: 'Check repository access and token.',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text("Couldn't read catalog.json."), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('GitHub settings'), findsOneWidget);
  });

  testWidgets('LiquidGlassBottomSheet displays title, message, and actions', (
    tester,
  ) async {
    bool? result;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.dark),
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: LiquidGlassButton(
                label: 'Open',
                onPressed: () async {
                  result = await showLiquidGlassBottomSheet<bool>(
                    context: context,
                    builder: (sheetContext) => LiquidGlassBottomSheet(
                      title: 'Delete material?',
                      message: 'Remove this material and its PDF files?',
                      destructiveTint: true,
                      actions: [
                        LiquidGlassButton(
                          label: 'Delete material',
                          style: LiquidGlassButtonStyle.destructive,
                          onPressed: () => Navigator.pop(sheetContext, true),
                        ),
                        LiquidGlassButton(
                          label: 'Cancel',
                          style: LiquidGlassButtonStyle.secondary,
                          onPressed: () => Navigator.pop(sheetContext, false),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.text('Delete material?'), findsOneWidget);
    await tester.tap(find.text('Delete material'));
    await tester.pumpAndSettle();

    expect(result, isTrue);
  });
}
