import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:skill_forge_app/core/utils/capacity_calculator_engine.dart';
import 'package:skill_forge_app/data/models/capacity_scenario_model.dart';
import 'package:skill_forge_app/data/repositories/capacity_repository.dart';
import 'package:skill_forge_app/presentation/capacity/cubit/capacity_cubit.dart';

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
        title: 'Social Feed Platform',
        category: 'Social',
        dauMillions: 86.4, // Makes dailyWrites / 86400 clean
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
        title: 'URL Shortener',
        category: 'High Read Ratio',
        dauMillions: 10.0,
        writesPerUserPerDay: 1.0,
        readWriteRatio: 50,
        payloadSizeKb: 1.0,
        peakMultiplier: 2.0,
        retentionYears: 10,
        replicationFactor: 3,
        nodeRpsCapacity: 10000,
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

  group('CapacityCalculatorEngine Back-of-the-Envelope Math Tests', () {
    test(
      'Accurately calculates QPS, bandwidth (GB/s), 80/20 cache & nodes',
      () {
        // 86.4M DAU * 1 write/day = 86,400,000 writes/day = 1,000 avg write QPS
        final scenario = CapacityScenarioModel(
          id: 'math_test',
          title: 'Deterministic Benchmark',
          category: 'Benchmark',
          dauMillions: 86.4,
          writesPerUserPerDay: 1.0,
          readWriteRatio: 100,
          payloadSizeKb: 10.0,
          peakMultiplier: 2.0,
          retentionYears: 5,
          replicationFactor: 3,
          nodeRpsCapacity: 10000,
          createdAt: DateTime(2026, 12, 12),
        );

        final res = CapacityCalculatorEngine.estimate(scenario);

        expect(res.averageWriteQps, closeTo(1000.0, 0.01));
        expect(res.peakWriteQps, closeTo(2000.0, 0.01));
        expect(res.averageReadQps, closeTo(100000.0, 0.1));
        expect(res.peakReadQps, closeTo(200000.0, 0.1));
        expect(res.totalPeakQps, closeTo(202000.0, 0.1));

        // Bandwidth: peakWriteQps (2000) * 10 KB = 20,000 KB/s = 0.02 GB/s
        expect(res.ingressBandwidthGBps, closeTo(0.02, 0.0001));
        // Egress: peakReadQps (200,000) * 10 KB = 2,000,000 KB/s = 2.0 GB/s
        expect(res.egressBandwidthGBps, closeTo(2.0, 0.001));
        expect(res.totalBandwidthGBps, closeTo(2.02, 0.001));

        // Daily writes: 86.4M * 10 KB = 864 GB/day
        expect(res.dailyStorageGb, closeTo(864.0, 0.1));
        // Daily read volume = 864 * 100 = 86,400 GB -> 80/20 cache (20%) = 17,280 GB
        expect(res.cacheStorageGb, closeTo(17280.0, 0.5));

        // Nodes: 202,000 / 10,000 = 20.2 -> ceil = 21 minimum nodes
        expect(res.minimumComputeNodes, 21);
        // Recommended with 25% headroom: (21 * 1.25).ceil() = 27 nodes
        expect(res.recommendedComputeNodes, 27);
        // Cache nodes: (17280 / 64).ceil() = 270 nodes
        expect(res.recommendedCacheNodes, 270);
        expect(res.scalingCurve.length, 6);
      },
    );

    test('Formats QPS, bandwidth, and storage scales cleanly', () {
      expect(CapacityCalculatorEngine.formatQps(450), '450 QPS');
      expect(CapacityCalculatorEngine.formatQps(12500), '12.5K QPS');
      expect(CapacityCalculatorEngine.formatQps(2500000), '2.50M QPS');

      expect(CapacityCalculatorEngine.formatStorageFromGb(0.5), '500.0 MB');
      expect(CapacityCalculatorEngine.formatStorageFromGb(120.4), '120.4 GB');
      expect(CapacityCalculatorEngine.formatStorageFromGb(2500.0), '2.50 TB');
      expect(CapacityCalculatorEngine.formatStorageFromTb(1500.0), '1.50 PB');
    });

    test('Exports Markdown RFC brief containing scenario title and totals', () {
      final scenario = sampleScenarios.first;
      final result = CapacityCalculatorEngine.estimate(scenario);
      final brief = CapacityCalculatorEngine.generateMarkdownBrief(
        scenario,
        result,
      );

      expect(brief.contains('Social Feed Platform'), true);
      expect(brief.contains('Hot Cache Footprint (20% Rule)'), true);
      expect(brief.contains('Compute Nodes'), true);
    });
  });

  group('CapacityScenarioModel Serialization Tests', () {
    test('Serializes toMap and restores via fromMap identically', () {
      final original = sampleScenarios.first;
      final map = original.toMap();
      final restored = CapacityScenarioModel.fromMap(map);

      expect(restored, equals(original));
      expect(restored.isPreset, true);
    });
  });

  group('CapacityCubit State Machine Tests', () {
    test('Initializes scenarios from repository and runs estimation', () async {
      final cubit = CapacityCubit(repository: mockRepository);
      await Future.delayed(Duration.zero);

      expect(cubit.state.isLoading, false);
      expect(cubit.state.scenarios.length, 2);
      expect(cubit.state.selectedPresetId, 'preset_social');
      expect(cubit.state.estimation.totalPeakQps, greaterThan(0));

      await cubit.close();
    });

    test(
      'Recalculates QPS and nodes immediately on slider parameter edits',
      () async {
        final cubit = CapacityCubit(repository: mockRepository);
        await Future.delayed(Duration.zero);

        final initialPeak = cubit.state.estimation.totalPeakQps;

        cubit.updateDauMillions(250.0);
        expect(cubit.state.activeScenario.dauMillions, 250.0);
        expect(cubit.state.estimation.totalPeakQps, greaterThan(initialPeak));

        cubit.updateReadWriteRatio(200);
        expect(cubit.state.activeScenario.readWriteRatio, 200);

        cubit.updatePayloadSizeKb(32.0);
        expect(cubit.state.activeScenario.payloadSizeKb, 32.0);

        cubit.updatePeakMultiplier(4.0);
        expect(cubit.state.activeScenario.peakMultiplier, 4.0);

        cubit.updateNodeRpsCapacity(5000);
        expect(cubit.state.activeScenario.nodeRpsCapacity, 5000);

        await cubit.close();
      },
    );

    test('Switches scenario and resets back to preset baseline', () async {
      final cubit = CapacityCubit(repository: mockRepository);
      await Future.delayed(Duration.zero);

      cubit.selectScenario(sampleScenarios[1]);
      expect(cubit.state.selectedPresetId, 'preset_shortener');
      expect(cubit.state.activeScenario.dauMillions, 10.0);

      cubit.updateDauMillions(99.0);
      expect(cubit.state.activeScenario.dauMillions, 99.0);

      cubit.resetToSelectedPreset();
      expect(cubit.state.activeScenario.dauMillions, 10.0);

      await cubit.close();
    });

    test('Saves custom scenario to SQLite and deletes it cleanly', () async {
      final cubit = CapacityCubit(repository: mockRepository);
      await Future.delayed(Duration.zero);

      await cubit.saveCustomScenario(
        title: 'Distributed Metrics Pipeline',
        category: 'Observability',
      );

      expect(cubit.state.scenarios.length, 3);
      final savedId = cubit.state.scenarios.first.id;
      expect(cubit.state.scenarios.first.title, 'Distributed Metrics Pipeline');
      expect(cubit.state.scenarios.first.isPreset, false);
      verify(() => mockRepository.saveScenario(any())).called(1);

      await cubit.deleteCustomScenario(savedId);
      expect(cubit.state.scenarios.length, 2);
      verify(() => mockRepository.deleteScenario(savedId)).called(1);

      await cubit.close();
    });
  });
}
