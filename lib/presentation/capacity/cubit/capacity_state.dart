import '../../../core/utils/capacity_calculator_engine.dart';
import '../../../data/models/capacity_scenario_model.dart';

/// State for the System Design Capacity & QPS Back-of-the-Envelope Calculator.
class CapacityState {
  final bool isLoading;
  final List<CapacityScenarioModel> scenarios;
  final CapacityScenarioModel activeScenario;
  final CapacityEstimationResult estimation;
  final String? selectedPresetId;
  final String? errorMessage;

  const CapacityState({
    this.isLoading = false,
    this.scenarios = const [],
    required this.activeScenario,
    required this.estimation,
    this.selectedPresetId,
    this.errorMessage,
  });

  factory CapacityState.initial() {
    final defaultScenario = CapacityScenarioModel(
      id: 'preset_social_feed',
      title: 'Global Social Feed Timeline (X/Threads Scale)',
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
    );

    return CapacityState(
      isLoading: false,
      scenarios: [defaultScenario],
      activeScenario: defaultScenario,
      estimation: CapacityCalculatorEngine.estimate(defaultScenario),
      selectedPresetId: defaultScenario.id,
    );
  }

  CapacityState copyWith({
    bool? isLoading,
    List<CapacityScenarioModel>? scenarios,
    CapacityScenarioModel? activeScenario,
    CapacityEstimationResult? estimation,
    String? selectedPresetId,
    bool clearSelectedPresetId = false,
    String? errorMessage,
  }) {
    return CapacityState(
      isLoading: isLoading ?? this.isLoading,
      scenarios: scenarios ?? this.scenarios,
      activeScenario: activeScenario ?? this.activeScenario,
      estimation: estimation ?? this.estimation,
      selectedPresetId: clearSelectedPresetId
          ? null
          : (selectedPresetId ?? this.selectedPresetId),
      errorMessage: errorMessage,
    );
  }
}
