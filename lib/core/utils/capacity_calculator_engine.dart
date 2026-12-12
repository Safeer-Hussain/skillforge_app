import 'dart:math';

import '../../data/models/capacity_scenario_model.dart';

/// Deterministic back-of-the-envelope capacity sizing engine.
class CapacityCalculatorEngine {
  static const double secondsPerDay = 86400.0;
  static const double hotCacheRatio8020 = 0.20;
  static const double cacheNodeMemoryGb = 64.0;
  static const double storageShardCapacityTb = 10.0;

  /// Estimates QPS, network ingress/egress (GB/s), 80/20 cache storage,
  /// retention footprint, and server fleet node counts for a scenario.
  static CapacityEstimationResult estimate(CapacityScenarioModel scenario) {
    final safeDauMillions = scenario.dauMillions.clamp(0.01, 5000.0);
    final safeWritesPerDay = scenario.writesPerUserPerDay.clamp(0.1, 10000.0);
    final safeRatio = scenario.readWriteRatio.clamp(1, 10000);
    final safePayloadKb = scenario.payloadSizeKb.clamp(0.1, 100000.0);
    final safePeak = scenario.peakMultiplier.clamp(1.0, 20.0);
    final safeRetention = scenario.retentionYears.clamp(1, 30);
    final safeReplication = scenario.replicationFactor.clamp(1, 10);
    final safeNodeRps = scenario.nodeRpsCapacity.clamp(100, 1000000);

    final totalDau = safeDauMillions * 1000000.0;
    final dailyWrites = totalDau * safeWritesPerDay;
    final dailyReads = dailyWrites * safeRatio;

    // 1. QPS Estimations
    final avgWriteQps = dailyWrites / secondsPerDay;
    final peakWriteQps = avgWriteQps * safePeak;
    final avgReadQps = dailyReads / secondsPerDay;
    final peakReadQps = avgReadQps * safePeak;
    final totalPeakQps = peakWriteQps + peakReadQps;

    // 2. Network Bandwidth Estimation (GB/s using decimal 1 GB = 10^6 KB)
    final ingressBandwidthGBps = (peakWriteQps * safePayloadKb) / 1000000.0;
    final egressBandwidthGBps = (peakReadQps * safePayloadKb) / 1000000.0;
    final totalBandwidthGBps = ingressBandwidthGBps + egressBandwidthGBps;

    // 3. Storage & 80/20 Hot Cache Sizing
    final dailyStorageGb = (dailyWrites * safePayloadKb) / 1000000.0;
    final totalRetentionStorageTb =
        (dailyStorageGb * 365.0 * safeRetention * safeReplication) / 1000.0;

    final dailyReadVolumeGb = (dailyReads * safePayloadKb) / 1000000.0;
    final cacheStorageGb = dailyReadVolumeGb * hotCacheRatio8020;

    // 4. Fleet Node Count Estimations (includes N+1 / 25% failover headroom)
    final minimumComputeNodes = max(1, (totalPeakQps / safeNodeRps).ceil());
    final recommendedComputeNodes = max(2, (minimumComputeNodes * 1.25).ceil());
    final recommendedCacheNodes = max(
      1,
      (cacheStorageGb / cacheNodeMemoryGb).ceil(),
    );
    final recommendedStorageShards = max(
      1,
      (totalRetentionStorageTb / storageShardCapacityTb).ceil(),
    );

    final tier = _classifyTier(
      totalPeakQps: totalPeakQps,
      totalBandwidthGBps: totalBandwidthGBps,
    );

    final curve = _buildScalingCurve(scenario);

    return CapacityEstimationResult(
      averageWriteQps: avgWriteQps,
      peakWriteQps: peakWriteQps,
      averageReadQps: avgReadQps,
      peakReadQps: peakReadQps,
      totalPeakQps: totalPeakQps,
      ingressBandwidthGBps: ingressBandwidthGBps,
      egressBandwidthGBps: egressBandwidthGBps,
      totalBandwidthGBps: totalBandwidthGBps,
      dailyStorageGb: dailyStorageGb,
      totalRetentionStorageTb: totalRetentionStorageTb,
      cacheStorageGb: cacheStorageGb,
      minimumComputeNodes: minimumComputeNodes,
      recommendedComputeNodes: recommendedComputeNodes,
      recommendedCacheNodes: recommendedCacheNodes,
      recommendedStorageShards: recommendedStorageShards,
      tierClassification: tier,
      scalingCurve: curve,
    );
  }

  static String _classifyTier({
    required double totalPeakQps,
    required double totalBandwidthGBps,
  }) {
    if (totalPeakQps < 25000 && totalBandwidthGBps < 0.2) {
      return 'Single-Region Modular Cluster';
    }
    if (totalPeakQps < 500000 && totalBandwidthGBps < 5.0) {
      return 'Multi-AZ Sharded Architecture';
    }
    return 'Hyperscale Global Edge Mesh';
  }

  static List<CapacityScalingPoint> _buildScalingCurve(
    CapacityScenarioModel scenario,
  ) {
    const factors = [0.25, 0.5, 1.0, 2.0, 4.0, 8.0];
    return factors.map((factor) {
      final scaledDau = (scenario.dauMillions * factor).clamp(0.01, 5000.0);
      final scaledTotalDau = scaledDau * 1000000.0;
      final dailyWrites = scaledTotalDau * scenario.writesPerUserPerDay;
      final dailyReads = dailyWrites * scenario.readWriteRatio;

      final peakWriteQps =
          (dailyWrites / secondsPerDay) * scenario.peakMultiplier;
      final peakReadQps =
          (dailyReads / secondsPerDay) * scenario.peakMultiplier;
      final bwGBps =
          ((peakWriteQps + peakReadQps) * scenario.payloadSizeKb) / 1000000.0;

      return CapacityScalingPoint(
        multiplier: factor,
        dauMillions: scaledDau,
        peakWriteQps: peakWriteQps,
        peakReadQps: peakReadQps,
        totalBandwidthGBps: bwGBps,
      );
    }).toList();
  }

  /// Formats throughput rates into compact QPS strings.
  static String formatQps(double qps) {
    if (qps >= 1000000) {
      return '${(qps / 1000000).toStringAsFixed(2)}M QPS';
    }
    if (qps >= 1000) {
      return '${(qps / 1000).toStringAsFixed(1)}K QPS';
    }
    return '${qps.toStringAsFixed(0)} QPS';
  }

  /// Formats bandwidth in GB/s or MB/s cleanly for display.
  static String formatBandwidthGBps(double gbps) {
    if (gbps < 0.001) {
      return '${(gbps * 1000000).toStringAsFixed(1)} KB/s';
    }
    if (gbps < 1.0) {
      return '${(gbps * 1000).toStringAsFixed(1)} MB/s (${gbps.toStringAsFixed(4)} GB/s)';
    }
    return '${gbps.toStringAsFixed(2)} GB/s';
  }

  /// Formats compact bandwidth value suitable for tight KPI tiles.
  static String formatCompactBandwidthGBps(double gbps) {
    if (gbps < 0.01) {
      return '${(gbps * 1000).toStringAsFixed(2)} MB/s';
    }
    return '${gbps.toStringAsFixed(3)} GB/s';
  }

  /// Formats storage sizes dynamically across MB, GB, TB, and PB.
  static String formatStorageFromGb(double gb) {
    if (gb < 1.0) {
      return '${(gb * 1000).toStringAsFixed(1)} MB';
    }
    if (gb >= 1000000.0) {
      return '${(gb / 1000000.0).toStringAsFixed(2)} PB';
    }
    if (gb >= 1000.0) {
      return '${(gb / 1000.0).toStringAsFixed(2)} TB';
    }
    return '${gb.toStringAsFixed(1)} GB';
  }

  /// Formats TB storage quantities cleanly across TB and PB.
  static String formatStorageFromTb(double tb) {
    if (tb < 1.0) {
      return '${(tb * 1000).toStringAsFixed(1)} GB';
    }
    if (tb >= 1000.0) {
      return '${(tb / 1000.0).toStringAsFixed(2)} PB';
    }
    return '${tb.toStringAsFixed(2)} TB';
  }

  /// Exports a structured Markdown sizing report suitable for RFCs.
  static String generateMarkdownBrief(
    CapacityScenarioModel scenario,
    CapacityEstimationResult result,
  ) {
    return '''
# System Design Capacity Brief: ${scenario.title}
- Category: ${scenario.category}
- Architecture Tier: ${result.tierClassification}

## Workload Assumptions
- Daily Active Users: ${scenario.dauMillions.toStringAsFixed(1)}M DAU
- Writes per User/Day: ${scenario.writesPerUserPerDay.toStringAsFixed(1)}
- Read:Write Ratio: ${scenario.readWriteRatio}:1
- Average Payload Size: ${scenario.payloadSizeKb.toStringAsFixed(1)} KB
- Peak Burst Multiplier: ${scenario.peakMultiplier.toStringAsFixed(1)}x
- Retention Horizon: ${scenario.retentionYears} Years (${scenario.replicationFactor}x Replication)

## Throughput & Network Sizing
- Avg Write / Read QPS: ${formatQps(result.averageWriteQps)} / ${formatQps(result.averageReadQps)}
- Peak Write / Read QPS: ${formatQps(result.peakWriteQps)} / ${formatQps(result.peakReadQps)}
- Combined Peak Load: ${formatQps(result.totalPeakQps)}
- Network Ingress Bandwidth: ${formatBandwidthGBps(result.ingressBandwidthGBps)}
- Network Egress Bandwidth: ${formatBandwidthGBps(result.egressBandwidthGBps)}

## Storage & 80/20 Hot Cache Sizing
- Daily Ingestion Storage: ${formatStorageFromGb(result.dailyStorageGb)}/day
- Replicated ${scenario.retentionYears}-Year Storage: ${formatStorageFromTb(result.totalRetentionStorageTb)}
- Hot Cache Footprint (20% Rule): ${formatStorageFromGb(result.cacheStorageGb)}

## Fleet Topology Recommendation
- Compute Nodes (${scenario.nodeRpsCapacity} RPS/node, incl. 25% failover headroom): ${result.recommendedComputeNodes} nodes (min ${result.minimumComputeNodes})
- In-Memory Cache Shards (64 GB/node): ${result.recommendedCacheNodes} nodes
- Persistent Storage Shards (10 TB/shard): ${result.recommendedStorageShards} shards
''';
  }
}
