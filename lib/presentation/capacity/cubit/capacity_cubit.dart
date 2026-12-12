import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/utils/capacity_calculator_engine.dart';
import '../../../data/models/capacity_scenario_model.dart';
import '../../../data/repositories/capacity_repository.dart';
import 'capacity_state.dart';

/// Manages interactive system design workload estimation and scenario storage.
class CapacityCubit extends Cubit<CapacityState> {
  final CapacityRepository repository;

  CapacityCubit({required this.repository}) : super(CapacityState.initial()) {
    loadScenarios();
  }

  Future<void> loadScenarios() async {
    emit(state.copyWith(isLoading: true, errorMessage: null));
    try {
      final loaded = await repository.getScenarios();
      if (loaded.isEmpty) {
        emit(state.copyWith(isLoading: false));
        return;
      }

      final first = loaded.first;
      emit(
        state.copyWith(
          isLoading: false,
          scenarios: loaded,
          activeScenario: first,
          selectedPresetId: first.id,
          estimation: CapacityCalculatorEngine.estimate(first),
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          isLoading: false,
          errorMessage: 'Failed to load capacity scenarios: $e',
        ),
      );
    }
  }

  void selectScenario(CapacityScenarioModel scenario) {
    emit(
      state.copyWith(
        activeScenario: scenario,
        selectedPresetId: scenario.id,
        estimation: CapacityCalculatorEngine.estimate(scenario),
        errorMessage: null,
      ),
    );
  }

  void updateDauMillions(double dauMillions) {
    final updated = state.activeScenario.copyWith(
      dauMillions: dauMillions.clamp(0.1, 1000.0),
    );
    _emitRecalculated(updated);
  }

  void updateWritesPerUserPerDay(double writes) {
    final updated = state.activeScenario.copyWith(
      writesPerUserPerDay: writes.clamp(0.5, 200.0),
    );
    _emitRecalculated(updated);
  }

  void updateReadWriteRatio(int ratio) {
    final updated = state.activeScenario.copyWith(
      readWriteRatio: ratio.clamp(1, 500),
    );
    _emitRecalculated(updated);
  }

  void updatePayloadSizeKb(double payloadKb) {
    final updated = state.activeScenario.copyWith(
      payloadSizeKb: payloadKb.clamp(0.5, 512.0),
    );
    _emitRecalculated(updated);
  }

  void updatePeakMultiplier(double peakMultiplier) {
    final updated = state.activeScenario.copyWith(
      peakMultiplier: peakMultiplier.clamp(1.0, 10.0),
    );
    _emitRecalculated(updated);
  }

  void updateRetentionYears(int years) {
    final updated = state.activeScenario.copyWith(
      retentionYears: years.clamp(1, 20),
    );
    _emitRecalculated(updated);
  }

  void updateReplicationFactor(int factor) {
    final updated = state.activeScenario.copyWith(
      replicationFactor: factor.clamp(1, 7),
    );
    _emitRecalculated(updated);
  }

  void updateNodeRpsCapacity(int rpsCapacity) {
    final updated = state.activeScenario.copyWith(
      nodeRpsCapacity: rpsCapacity.clamp(1000, 100000),
    );
    _emitRecalculated(updated);
  }

  void resetToSelectedPreset() {
    final match = state.scenarios.firstWhere(
      (s) => s.id == state.selectedPresetId,
      orElse: () => state.scenarios.isNotEmpty
          ? state.scenarios.first
          : state.activeScenario,
    );
    emit(
      state.copyWith(
        activeScenario: match,
        estimation: CapacityCalculatorEngine.estimate(match),
        errorMessage: null,
      ),
    );
  }

  Future<void> saveCustomScenario({
    required String title,
    String category = 'Custom Architecture',
  }) async {
    try {
      final saved = state.activeScenario.copyWith(
        id: 'cap_${DateTime.now().millisecondsSinceEpoch}',
        title: title.trim(),
        category: category.trim(),
        isPreset: false,
        createdAt: DateTime.now(),
      );

      await repository.saveScenario(saved);
      final updatedScenarios = [saved, ...state.scenarios];
      emit(
        state.copyWith(
          scenarios: updatedScenarios,
          activeScenario: saved,
          selectedPresetId: saved.id,
          estimation: CapacityCalculatorEngine.estimate(saved),
          errorMessage: null,
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          errorMessage: 'Failed to save custom capacity scenario: $e',
        ),
      );
    }
  }

  Future<void> deleteCustomScenario(String id) async {
    try {
      await repository.deleteScenario(id);
      final remaining = state.scenarios.where((s) => s.id != id).toList();
      final nextActive = state.activeScenario.id == id
          ? (remaining.isNotEmpty ? remaining.first : state.activeScenario)
          : state.activeScenario;

      emit(
        state.copyWith(
          scenarios: remaining,
          activeScenario: nextActive,
          selectedPresetId: nextActive.id,
          estimation: CapacityCalculatorEngine.estimate(nextActive),
          errorMessage: null,
        ),
      );
    } catch (e) {
      emit(state.copyWith(errorMessage: 'Failed to delete scenario: $e'));
    }
  }

  void _emitRecalculated(CapacityScenarioModel updatedScenario) {
    emit(
      state.copyWith(
        activeScenario: updatedScenario,
        estimation: CapacityCalculatorEngine.estimate(updatedScenario),
        errorMessage: null,
      ),
    );
  }
}
