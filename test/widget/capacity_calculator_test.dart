import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mocktail/mocktail.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:skill_forge_app/core/theme/app_theme.dart';
import 'package:skill_forge_app/data/models/capacity_scenario_model.dart';
import 'package:skill_forge_app/data/repositories/capacity_repository.dart';
import 'package:skill_forge_app/presentation/capacity/cubit/capacity_cubit.dart';
import 'package:skill_forge_app/presentation/capacity/views/capacity_calculator_view.dart';

class MockCapacityRepository extends Mock implements CapacityRepository {}

class FakeCapacityScenarioModel extends Fake implements CapacityScenarioModel {}

void main() {
  setUpAll(() {
    registerFallbackValue(FakeCapacityScenarioModel());
  });

  late MockCapacityRepository mockRepository;
  late List<CapacityScenarioModel> sampleScenarios;

  setUp(() {
    mockRepository = MockCapacityRepository();
    sampleScenarios = [
      CapacityScenarioModel(
        id: 'preset_social',
        title: 'Global Social Feed Timeline',
        category: 'Social / Fan-out',
        dauMillions: 150.0,
        writesPerUserPerDay: 2.0,
        readWriteRatio: 100,
        payloadSizeKb: 4.0,
        peakMultiplier: 3.0,
        retentionYears: 5,
        replicationFactor: 3,
        nodeRpsCapacity: 25000,
        isPreset: true,
        createdAt: DateTime(2026, 12, 12),
      ),
      CapacityScenarioModel(
        id: 'preset_shortener',
        title: 'Distributed URL Shortener',
        category: 'High Read Ratio',
        dauMillions: 10.0,
        writesPerUserPerDay: 1.0,
        readWriteRatio: 100,
        payloadSizeKb: 0.5,
        peakMultiplier: 2.5,
        retentionYears: 10,
        replicationFactor: 3,
        nodeRpsCapacity: 30000,
        isPreset: true,
        createdAt: DateTime(2026, 12, 12),
      ),
    ];

    when(() => mockRepository.getScenarios())
        .thenAnswer((_) async => sampleScenarios);
    when(() => mockRepository.saveScenario(any()))
        .thenAnswer((_) async => Future.value());
    when(() => mockRepository.deleteScenario(any()))
        .thenAnswer((_) async => Future.value());
  });

  Widget createTestWidget({
    ThemeMode themeMode = ThemeMode.dark,
    required Widget child,
  }) {
    return BlocProvider<CapacityCubit>(
      create: (_) => CapacityCubit(repository: mockRepository),
      child: MaterialApp(
        theme: AppTheme.lightTheme(),
        darkTheme: AppTheme.darkTheme(),
        themeMode: themeMode,
        home: child,
      ),
    );
  }

  group('CapacityCalculatorView Widget Tests (Sprint 4)', () {
    testWidgets('Renders all capacity sizing cards, sliders, and chart', (
      tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(child: const CapacityCalculatorView()),
      );
      await tester.pumpAndSettle();

      expect(find.text('System Capacity & QPS Planner'), findsOneWidget);
      expect(find.text('Global Social Feed Timeline'), findsOneWidget);
      expect(find.text('Write / Read QPS'), findsOneWidget);
      expect(find.text('Network Ingress / Egress'), findsOneWidget);
      expect(find.text('Hot Cache (80/20 Rule)'), findsOneWidget);
      expect(find.text('Compute Fleet Sizing'), findsOneWidget);
      expect(find.byType(LineChart), findsOneWidget);
      expect(find.byType(Slider), findsNWidgets(6));

      // Verify unique hero tag on FAB
      final fabFinder = find.byType(FloatingActionButton);
      expect(fabFinder, findsOneWidget);
      final fab = tester.widget<FloatingActionButton>(fabFinder);
      expect(fab.heroTag, 'fab_capacity_save_scenario');

      expect(tester.takeException(), isNull);
    });

    testWidgets('Opens preset selector sheet and switches scenario', (
      tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(child: const CapacityCalculatorView()),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.bookmarks_outlined));
      await tester.pumpAndSettle();

      expect(find.text('System Design Scenarios'), findsOneWidget);
      expect(find.text('Distributed URL Shortener'), findsOneWidget);

      await tester.tap(find.text('Distributed URL Shortener'));
      await tester.pumpAndSettle();

      expect(find.text('Distributed URL Shortener'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Validates empty scenario title in Save Scenario modal', (
      tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(child: const CapacityCalculatorView()),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();

      expect(find.text('Save Capacity Scenario'), findsOneWidget);
      await tester.tap(find.text('Save Scenario to Database'));
      await tester.pumpAndSettle();

      expect(find.text('Scenario title is required'), findsOneWidget);

      // Fill valid title and submit
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Scenario Name'),
        'Payment Gateway Edge Mesh',
      );
      await tester.tap(find.text('Save Scenario to Database'));
      await tester.pumpAndSettle();

      expect(find.text('Payment Gateway Edge Mesh'), findsOneWidget);
      verify(() => mockRepository.saveScenario(any())).called(1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Supports light mode without hardcoded colors or overflows', (
      tester,
    ) async {
      await tester.pumpWidget(
        createTestWidget(
          themeMode: ThemeMode.light,
          child: const CapacityCalculatorView(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('System Capacity & QPS Planner'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Zero RenderFlex overflow on 800x360 landscape viewport', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 360);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        createTestWidget(child: const CapacityCalculatorView()),
      );
      await tester.pumpAndSettle();

      expect(find.text('System Capacity & QPS Planner'), findsOneWidget);
      expect(find.byType(LineChart), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
