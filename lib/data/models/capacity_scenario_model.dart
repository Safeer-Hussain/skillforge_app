/// Domain model representing an interactive System Design capacity scenario.
class CapacityScenarioModel {
  final String id;
  final String title;
  final String category;
  final double dauMillions;
  final double writesPerUserPerDay;
  final int readWriteRatio;
  final double payloadSizeKb;
  final double peakMultiplier;
  final int retentionYears;
  final int replicationFactor;
  final int nodeRpsCapacity;
  final bool isPreset;
  final DateTime createdAt;

  const CapacityScenarioModel({
    required this.id,
    required this.title,
    required this.category,
    required this.dauMillions,
    required this.writesPerUserPerDay,
    required this.readWriteRatio,
    required this.payloadSizeKb,
    this.peakMultiplier = 2.5,
    this.retentionYears = 5,
    this.replicationFactor = 3,
    this.nodeRpsCapacity = 15000,
    this.isPreset = false,
    required this.createdAt,
  });

  CapacityScenarioModel copyWith({
    String? id,
    String? title,
    String? category,
    double? dauMillions,
    double? writesPerUserPerDay,
    int? readWriteRatio,
    double? payloadSizeKb,
    double? peakMultiplier,
    int? retentionYears,
    int? replicationFactor,
    int? nodeRpsCapacity,
    bool? isPreset,
    DateTime? createdAt,
  }) {
    return CapacityScenarioModel(
      id: id ?? this.id,
      title: title ?? this.title,
      category: category ?? this.category,
      dauMillions: dauMillions ?? this.dauMillions,
      writesPerUserPerDay: writesPerUserPerDay ?? this.writesPerUserPerDay,
      readWriteRatio: readWriteRatio ?? this.readWriteRatio,
      payloadSizeKb: payloadSizeKb ?? this.payloadSizeKb,
      peakMultiplier: peakMultiplier ?? this.peakMultiplier,
      retentionYears: retentionYears ?? this.retentionYears,
      replicationFactor: replicationFactor ?? this.replicationFactor,
      nodeRpsCapacity: nodeRpsCapacity ?? this.nodeRpsCapacity,
      isPreset: isPreset ?? this.isPreset,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'category': category,
      'dauMillions': dauMillions,
      'writesPerUserPerDay': writesPerUserPerDay,
      'readWriteRatio': readWriteRatio,
      'payloadSizeKb': payloadSizeKb,
      'peakMultiplier': peakMultiplier,
      'retentionYears': retentionYears,
      'replicationFactor': replicationFactor,
      'nodeRpsCapacity': nodeRpsCapacity,
      'isPreset': isPreset ? 1 : 0,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory CapacityScenarioModel.fromMap(Map<String, dynamic> map) {
    return CapacityScenarioModel(
      id: map['id'] as String,
      title: map['title'] as String,
      category: map['category'] as String? ?? 'Custom',
      dauMillions: (map['dauMillions'] as num).toDouble(),
      writesPerUserPerDay: (map['writesPerUserPerDay'] as num).toDouble(),
      readWriteRatio: (map['readWriteRatio'] as num).toInt(),
      payloadSizeKb: (map['payloadSizeKb'] as num).toDouble(),
      peakMultiplier: (map['peakMultiplier'] as num?)?.toDouble() ?? 2.5,
      retentionYears: (map['retentionYears'] as num?)?.toInt() ?? 5,
      replicationFactor: (map['replicationFactor'] as num?)?.toInt() ?? 3,
      nodeRpsCapacity: (map['nodeRpsCapacity'] as num?)?.toInt() ?? 15000,
      isPreset: (map['isPreset'] as int?) == 1,
      createdAt: DateTime.parse(map['createdAt'] as String),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CapacityScenarioModel &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          title == other.title &&
          category == other.category &&
          dauMillions == other.dauMillions &&
          writesPerUserPerDay == other.writesPerUserPerDay &&
          readWriteRatio == other.readWriteRatio &&
          payloadSizeKb == other.payloadSizeKb &&
          peakMultiplier == other.peakMultiplier &&
          retentionYears == other.retentionYears &&
          replicationFactor == other.replicationFactor &&
          nodeRpsCapacity == other.nodeRpsCapacity;

  @override
  int get hashCode =>
      id.hashCode ^
      title.hashCode ^
      dauMillions.hashCode ^
      writesPerUserPerDay.hashCode ^
      readWriteRatio.hashCode ^
      payloadSizeKb.hashCode;
}

/// Scaling projection point used to render throughput curves vs DAU growth.
class CapacityScalingPoint {
  final double multiplier;
  final double dauMillions;
  final double peakWriteQps;
  final double peakReadQps;
  final double totalBandwidthGBps;

  const CapacityScalingPoint({
    required this.multiplier,
    required this.dauMillions,
    required this.peakWriteQps,
    required this.peakReadQps,
    required this.totalBandwidthGBps,
  });
}

/// Immutable back-of-the-envelope calculation summary.
class CapacityEstimationResult {
  final double averageWriteQps;
  final double peakWriteQps;
  final double averageReadQps;
  final double peakReadQps;
  final double totalPeakQps;
  final double ingressBandwidthGBps;
  final double egressBandwidthGBps;
  final double totalBandwidthGBps;
  final double dailyStorageGb;
  final double totalRetentionStorageTb;
  final double cacheStorageGb;
  final int minimumComputeNodes;
  final int recommendedComputeNodes;
  final int recommendedCacheNodes;
  final int recommendedStorageShards;
  final String tierClassification;
  final List<CapacityScalingPoint> scalingCurve;

  const CapacityEstimationResult({
    required this.averageWriteQps,
    required this.peakWriteQps,
    required this.averageReadQps,
    required this.peakReadQps,
    required this.totalPeakQps,
    required this.ingressBandwidthGBps,
    required this.egressBandwidthGBps,
    required this.totalBandwidthGBps,
    required this.dailyStorageGb,
    required this.totalRetentionStorageTb,
    required this.cacheStorageGb,
    required this.minimumComputeNodes,
    required this.recommendedComputeNodes,
    required this.recommendedCacheNodes,
    required this.recommendedStorageShards,
    required this.tierClassification,
    required this.scalingCurve,
  });
}
