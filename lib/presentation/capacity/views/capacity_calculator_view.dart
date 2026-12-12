import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fl_chart/fl_chart.dart';

import '../../../core/utils/app_feedback.dart';
import '../../../core/utils/capacity_calculator_engine.dart';
import '../cubit/capacity_cubit.dart';
import '../cubit/capacity_state.dart';

/// Interactive System Design Capacity & QPS Back-of-the-Envelope Calculator.
class CapacityCalculatorView extends StatelessWidget {
  const CapacityCalculatorView({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;

    return BlocConsumer<CapacityCubit, CapacityState>(
      listener: (context, state) {
        if (state.errorMessage != null) {
          AppFeedback.showError(context, state.errorMessage!);
        }
      },
      builder: (context, state) {
        return Scaffold(
          backgroundColor: cs.surface,
          appBar: AppBar(
            toolbarHeight: isLandscape ? 36 : 48,
            title: Text(
              'System Capacity & QPS Planner',
              style: TextStyle(
                fontSize: isLandscape ? 13 : 16,
                fontWeight: FontWeight.bold,
                color: cs.onSurface,
              ),
            ),
            actions: [
              IconButton(
                tooltip: 'Load Preset Scenario',
                icon: Icon(
                  Icons.bookmarks_outlined,
                  size: isLandscape ? 18 : 20,
                  color: cs.primary,
                ),
                onPressed: () => _showScenarioPickerModal(context, state),
              ),
              IconButton(
                tooltip: 'Copy Sizing Brief',
                icon: Icon(
                  Icons.content_copy_outlined,
                  size: isLandscape ? 18 : 20,
                  color: cs.secondary,
                ),
                onPressed: () {
                  final brief = CapacityCalculatorEngine.generateMarkdownBrief(
                    state.activeScenario,
                    state.estimation,
                  );
                  Clipboard.setData(ClipboardData(text: brief));
                  AppFeedback.showSuccess(
                    context,
                    'Copied System Design sizing brief to clipboard.',
                  );
                },
              ),
              IconButton(
                tooltip: 'Reset Preset Parameters',
                icon: Icon(
                  Icons.refresh,
                  size: isLandscape ? 18 : 20,
                  color: cs.onSurfaceVariant,
                ),
                onPressed: () {
                  context.read<CapacityCubit>().resetToSelectedPreset();
                  AppFeedback.showInfo(
                    context,
                    'Reset workload parameters to preset baseline.',
                  );
                },
              ),
              const SizedBox(width: 4),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            heroTag: 'fab_capacity_save_scenario',
            backgroundColor: cs.primary,
            foregroundColor: cs.onPrimary,
            elevation: 4,
            icon: const Icon(Icons.bookmark_add_outlined, size: 20),
            label: Text(
              'Save Scenario',
              style: TextStyle(
                fontSize: isLandscape ? 11 : 13,
                fontWeight: FontWeight.bold,
              ),
            ),
            onPressed: () => _showSaveScenarioModal(context),
          ),
          body: state.isLoading
              ? Center(child: CircularProgressIndicator(color: cs.primary))
              : isLandscape
              ? _buildLandscapeLayout(context, state)
              : _buildPortraitLayout(context, state),
        );
      },
    );
  }

  Widget _buildPortraitLayout(BuildContext context, CapacityState state) {
    return SingleChildScrollView(
      physics: const ClampingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildScenarioHeaderCard(context, state),
          const SizedBox(height: 12),
          _buildEstimationGrid(context, state),
          const SizedBox(height: 14),
          _buildScalingChartCard(context, state, isLandscape: false),
          const SizedBox(height: 14),
          _buildWorkloadSlidersCard(context, state),
          const SizedBox(height: 14),
          _buildFleetArchitectureCard(context, state),
          const SizedBox(height: 80),
        ],
      ),
    );
  }

  Widget _buildLandscapeLayout(BuildContext context, CapacityState state) {
    final cs = Theme.of(context).colorScheme;

    return Row(
      children: [
        // Left Pane: Scenario Selector + Interactive Workload Controls
        Expanded(
          flex: 5,
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildScenarioHeaderCard(context, state),
                const SizedBox(height: 10),
                _buildWorkloadSlidersCard(context, state),
                const SizedBox(height: 68),
              ],
            ),
          ),
        ),
        Container(width: 1, color: cs.outlineVariant),
        // Right Pane: Throughput KPIs, Scaling Chart & Fleet Topology
        Expanded(
          flex: 6,
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildEstimationGrid(context, state),
                const SizedBox(height: 12),
                _buildScalingChartCard(context, state, isLandscape: true),
                const SizedBox(height: 12),
                _buildFleetArchitectureCard(context, state),
                const SizedBox(height: 68),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildScenarioHeaderCard(BuildContext context, CapacityState state) {
    final cs = Theme.of(context).colorScheme;
    final scenario = state.activeScenario;
    final est = state.estimation;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.primary.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  scenario.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: cs.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: cs.primaryContainer,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  scenario.category,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: cs.onPrimaryContainer,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(Icons.hub_outlined, size: 14, color: cs.secondary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Topology: ${est.tierClassification}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: cs.secondary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEstimationGrid(BuildContext context, CapacityState state) {
    final cs = Theme.of(context).colorScheme;
    final est = state.estimation;

    final cards = [
      _CapacityKpiData(
        title: 'Write / Read QPS',
        primaryValue: CapacityCalculatorEngine.formatQps(est.peakReadQps),
        secondaryValue:
            'Write Peak: ${CapacityCalculatorEngine.formatQps(est.peakWriteQps)}',
        caption:
            'Avg W/R: ${CapacityCalculatorEngine.formatQps(est.averageWriteQps)} / ${CapacityCalculatorEngine.formatQps(est.averageReadQps)}',
        icon: Icons.speed,
        color: cs.primary,
      ),
      _CapacityKpiData(
        title: 'Network Ingress / Egress',
        primaryValue: CapacityCalculatorEngine.formatCompactBandwidthGBps(
          est.egressBandwidthGBps,
        ),
        secondaryValue:
            'Ingress: ${CapacityCalculatorEngine.formatCompactBandwidthGBps(est.ingressBandwidthGBps)}',
        caption:
            'Total Peak Pipe: ${CapacityCalculatorEngine.formatCompactBandwidthGBps(est.totalBandwidthGBps)}',
        icon: Icons.network_check_outlined,
        color: cs.tertiary,
      ),
      _CapacityKpiData(
        title: 'Hot Cache (80/20 Rule)',
        primaryValue: CapacityCalculatorEngine.formatStorageFromGb(
          est.cacheStorageGb,
        ),
        secondaryValue: '20% daily read working set',
        caption: '${est.recommendedCacheNodes} Redis shards (64 GB each)',
        icon: Icons.memory_outlined,
        color: cs.secondary,
      ),
      _CapacityKpiData(
        title: 'Compute Fleet Sizing',
        primaryValue: '${est.recommendedComputeNodes} Nodes',
        secondaryValue: 'Baseline Min: ${est.minimumComputeNodes} nodes',
        caption:
            'Storage (${state.activeScenario.retentionYears}y ${state.activeScenario.replicationFactor}x): ${CapacityCalculatorEngine.formatStorageFromTb(est.totalRetentionStorageTb)}',
        icon: Icons.dns_outlined,
        color: cs.primary,
      ),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        mainAxisExtent: 145,
      ),
      itemCount: cards.length,
      itemBuilder: (context, index) {
        final item = cards[index];
        return Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: cs.surfaceContainer,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: cs.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(item.icon, size: 17, color: item.color),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                item.primaryValue,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: cs.onSurface,
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.secondaryValue,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: item.color,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.caption,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 9.5, color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildScalingChartCard(
    BuildContext context,
    CapacityState state, {
    required bool isLandscape,
  }) {
    final cs = Theme.of(context).colorScheme;
    final curve = state.estimation.scalingCurve;

    final readSpots = <FlSpot>[];
    final writeSpots = <FlSpot>[];
    double maxQps = 10;

    for (int i = 0; i < curve.length; i++) {
      final point = curve[i];
      readSpots.add(FlSpot(i.toDouble(), point.peakReadQps));
      writeSpots.add(FlSpot(i.toDouble(), point.peakWriteQps));
      if (point.peakReadQps > maxQps) maxQps = point.peakReadQps;
      if (point.peakWriteQps > maxQps) maxQps = point.peakWriteQps;
    }

    final yInterval = (maxQps / 3).clamp(1.0, double.infinity);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'TRAFFIC GROWTH PROJECTION (0.25X TO 8X DAU)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.0,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Peak Read vs Write',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: cs.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: isLandscape ? 170 : 190,
            width: double.infinity,
            child: LineChart(
              LineChartData(
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: yInterval,
                  getDrawingHorizontalLine: (val) => FlLine(
                    color: cs.outlineVariant.withValues(alpha: 0.45),
                    strokeWidth: 1,
                  ),
                ),
                titlesData: FlTitlesData(
                  show: true,
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false, reservedSize: 0),
                  ),
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false, reservedSize: 0),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 22,
                      interval: 1,
                      getTitlesWidget: (val, meta) {
                        final idx = val.toInt();
                        if (idx < 0 || idx >= curve.length) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            '${curve[idx].multiplier}x',
                            style: TextStyle(
                              fontSize: 9.5,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 44,
                      interval: yInterval,
                      getTitlesWidget: (val, meta) {
                        return Text(
                          _compactAxisRate(val),
                          style: TextStyle(
                            fontSize: 9,
                            color: cs.onSurfaceVariant,
                          ),
                        );
                      },
                    ),
                  ),
                ),
                borderData: FlBorderData(show: false),
                minX: 0,
                maxX: (curve.length - 1).toDouble(),
                minY: 0,
                maxY: maxQps * 1.15,
                lineBarsData: [
                  LineChartBarData(
                    spots: readSpots,
                    isCurved: true,
                    color: cs.primary,
                    barWidth: 3,
                    isStrokeCapRound: true,
                    dotData: const FlDotData(show: true),
                    belowBarData: BarAreaData(
                      show: true,
                      color: cs.primary.withValues(alpha: 0.14),
                    ),
                  ),
                  LineChartBarData(
                    spots: writeSpots,
                    isCurved: true,
                    color: cs.secondary,
                    barWidth: 2.5,
                    isStrokeCapRound: true,
                    dotData: const FlDotData(show: false),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              _legendChip(context, 'Peak Read QPS', cs.primary),
              const SizedBox(width: 12),
              _legendChip(context, 'Peak Write QPS', cs.secondary),
            ],
          ),
        ],
      ),
    );
  }

  Widget _legendChip(BuildContext context, String label, Color color) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 5),
        Text(label, style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant)),
      ],
    );
  }

  Widget _buildWorkloadSlidersCard(BuildContext context, CapacityState state) {
    final cs = Theme.of(context).colorScheme;
    final cubit = context.read<CapacityCubit>();
    final s = state.activeScenario;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'WORKLOAD & SLA PARAMETERS',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.1,
              color: cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          _buildSliderControl(
            context,
            label: 'Daily Active Users (DAU)',
            valueText: '${s.dauMillions.toStringAsFixed(1)}M users',
            value: s.dauMillions.clamp(1.0, 500.0),
            min: 1.0,
            max: 500.0,
            divisions: 100,
            onChanged: (v) => cubit.updateDauMillions(v),
          ),
          _buildSliderControl(
            context,
            label: 'Writes per User / Day',
            valueText: '${s.writesPerUserPerDay.toStringAsFixed(1)} writes/d',
            value: s.writesPerUserPerDay.clamp(1.0, 100.0),
            min: 1.0,
            max: 100.0,
            divisions: 99,
            onChanged: (v) => cubit.updateWritesPerUserPerDay(v),
          ),
          _buildSliderControl(
            context,
            label: 'Read : Write Ratio',
            valueText: '${s.readWriteRatio}:1',
            value: s.readWriteRatio.toDouble().clamp(1.0, 250.0),
            min: 1.0,
            max: 250.0,
            divisions: 249,
            onChanged: (v) => cubit.updateReadWriteRatio(v.round()),
          ),
          _buildSliderControl(
            context,
            label: 'Average Object Payload Size',
            valueText: '${s.payloadSizeKb.toStringAsFixed(1)} KB',
            value: s.payloadSizeKb.clamp(0.5, 128.0),
            min: 0.5,
            max: 128.0,
            divisions: 255,
            onChanged: (v) => cubit.updatePayloadSizeKb(v),
          ),
          _buildSliderControl(
            context,
            label: 'Peak Traffic Multiplier',
            valueText: '${s.peakMultiplier.toStringAsFixed(1)}x peak',
            value: s.peakMultiplier.clamp(1.0, 6.0),
            min: 1.0,
            max: 6.0,
            divisions: 20,
            onChanged: (v) => cubit.updatePeakMultiplier(v),
          ),
          _buildSliderControl(
            context,
            label: 'Single Node RPS Ceiling',
            valueText: '${s.nodeRpsCapacity} RPS/node',
            value: s.nodeRpsCapacity.toDouble().clamp(1000.0, 60000.0),
            min: 1000.0,
            max: 60000.0,
            divisions: 59,
            onChanged: (v) => cubit.updateNodeRpsCapacity(v.round()),
          ),
        ],
      ),
    );
  }

  Widget _buildSliderControl(
    BuildContext context, {
    required String label,
    required String valueText,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required ValueChanged<double> onChanged,
  }) {
    final cs = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: cs.onSurface),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              valueText,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: cs.primary,
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 3,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
          ),
          child: Slider(
            value: value,
            min: min,
            max: max,
            divisions: divisions,
            activeColor: cs.primary,
            inactiveColor: cs.surfaceContainerHighest,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }

  Widget _buildFleetArchitectureCard(
    BuildContext context,
    CapacityState state,
  ) {
    final cs = Theme.of(context).colorScheme;
    final est = state.estimation;
    final s = state.activeScenario;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'BACK-OF-THE-ENVELOPE INFRASTRUCTURE BREAKDOWN',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.0,
              color: cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          _breakdownRow(
            context,
            icon: Icons.upload_outlined,
            label: 'Peak Write Ingress Bandwidth',
            value: CapacityCalculatorEngine.formatBandwidthGBps(
              est.ingressBandwidthGBps,
            ),
            color: cs.secondary,
          ),
          const Divider(height: 16),
          _breakdownRow(
            context,
            icon: Icons.download_outlined,
            label: 'Peak Read Egress Bandwidth',
            value: CapacityCalculatorEngine.formatBandwidthGBps(
              est.egressBandwidthGBps,
            ),
            color: cs.primary,
          ),
          const Divider(height: 16),
          _breakdownRow(
            context,
            icon: Icons.storage_outlined,
            label:
                'Persistent Storage (${s.retentionYears}y, ${s.replicationFactor}x replicas)',
            value: CapacityCalculatorEngine.formatStorageFromTb(
              est.totalRetentionStorageTb,
            ),
            color: cs.tertiary,
          ),
          const Divider(height: 16),
          _breakdownRow(
            context,
            icon: Icons.dns_outlined,
            label: 'Provisioned Fleet Topology',
            value:
                '${est.recommendedComputeNodes} App / ${est.recommendedCacheNodes} Cache / ${est.recommendedStorageShards} DB',
            color: cs.primary,
          ),
        ],
      ),
    );
  }

  Widget _breakdownRow(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 17, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11.5, color: cs.onSurface),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }

  String _compactAxisRate(double val) {
    if (val >= 1000000) return '${(val / 1000000).toStringAsFixed(1)}M';
    if (val >= 1000) return '${(val / 1000).toStringAsFixed(0)}K';
    return val.toStringAsFixed(0);
  }

  void _showScenarioPickerModal(BuildContext context, CapacityState state) {
    final cs = Theme.of(context).colorScheme;
    final cubit = context.read<CapacityCubit>();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: cs.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'System Design Scenarios',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: cs.onSurface,
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close, color: cs.onSurfaceVariant),
                        onPressed: () => Navigator.of(sheetContext).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ...state.scenarios.map((scenario) {
                    final isCurrent = state.selectedPresetId == scenario.id;
                    return ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 6),
                      leading: Icon(
                        Icons.architecture_outlined,
                        color: isCurrent ? cs.primary : cs.onSurfaceVariant,
                      ),
                      title: Text(
                        scenario.title,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: isCurrent
                              ? FontWeight.bold
                              : FontWeight.normal,
                          color: isCurrent ? cs.primary : cs.onSurface,
                        ),
                      ),
                      subtitle: Text(
                        '${scenario.dauMillions.toStringAsFixed(0)}M DAU | ${scenario.readWriteRatio}:1 R/W | ${scenario.payloadSizeKb.toStringAsFixed(1)} KB',
                        style: TextStyle(
                          fontSize: 10,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                      trailing: !scenario.isPreset
                          ? IconButton(
                              icon: Icon(
                                Icons.delete_outline,
                                size: 18,
                                color: cs.error,
                              ),
                              onPressed: () {
                                cubit.deleteCustomScenario(scenario.id);
                                Navigator.of(sheetContext).pop();
                                AppFeedback.showInfo(
                                  context,
                                  'Deleted custom capacity scenario.',
                                );
                              },
                            )
                          : null,
                      onTap: () {
                        cubit.selectScenario(scenario);
                        Navigator.of(sheetContext).pop();
                        AppFeedback.showSuccess(
                          context,
                          'Loaded ${scenario.title}',
                        );
                      },
                    );
                  }),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showSaveScenarioModal(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cubit = context.read<CapacityCubit>();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: cs.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        return _SaveCapacityScenarioForm(
          onSave: (title, category) {
            cubit.saveCustomScenario(title: title, category: category);
            Navigator.of(sheetContext).pop();
            AppFeedback.showSuccess(
              context,
              'Saved custom scenario "$title" to SQLite.',
            );
          },
        );
      },
    );
  }
}

class _CapacityKpiData {
  final String title;
  final String primaryValue;
  final String secondaryValue;
  final String caption;
  final IconData icon;
  final Color color;

  const _CapacityKpiData({
    required this.title,
    required this.primaryValue,
    required this.secondaryValue,
    required this.caption,
    required this.icon,
    required this.color,
  });
}

class _SaveCapacityScenarioForm extends StatefulWidget {
  final void Function(String title, String category) onSave;

  const _SaveCapacityScenarioForm({required this.onSave});

  @override
  State<_SaveCapacityScenarioForm> createState() =>
      _SaveCapacityScenarioFormState();
}

class _SaveCapacityScenarioFormState extends State<_SaveCapacityScenarioForm> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _categoryController = TextEditingController(
    text: 'Custom Architecture',
  );

  @override
  void dispose() {
    _titleController.dispose();
    _categoryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Save Capacity Scenario',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: cs.onSurface,
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.close, color: cs.onSurfaceVariant),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _titleController,
                  decoration: InputDecoration(
                    labelText: 'Scenario Name',
                    hintText: 'e.g., Global Telemetry Ingestion Mesh',
                    labelStyle: TextStyle(
                      fontSize: 12,
                      color: cs.onSurfaceVariant,
                    ),
                    filled: true,
                    fillColor: cs.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: cs.outlineVariant),
                    ),
                    errorStyle: TextStyle(color: cs.error),
                  ),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'Scenario title is required';
                    }
                    if (val.trim().length < 3) {
                      return 'Title must be at least 3 characters';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _categoryController,
                  decoration: InputDecoration(
                    labelText: 'Architecture Domain',
                    labelStyle: TextStyle(
                      fontSize: 12,
                      color: cs.onSurfaceVariant,
                    ),
                    filled: true,
                    fillColor: cs.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: cs.outlineVariant),
                    ),
                    errorStyle: TextStyle(color: cs.error),
                  ),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'Architecture domain is required';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  icon: const Icon(Icons.check),
                  label: const Text('Save Scenario to Database'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: cs.primary,
                    foregroundColor: cs.onPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: () {
                    if (_formKey.currentState?.validate() ?? false) {
                      widget.onSave(
                        _titleController.text.trim(),
                        _categoryController.text.trim(),
                      );
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
