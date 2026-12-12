import 'package:sqflite/sqflite.dart';

import '../datasources/local_database.dart';
import '../models/capacity_scenario_model.dart';

/// Repository managing offline-first persistence for capacity planning scenarios.
class CapacityRepository {
  final AppDatabase database;

  CapacityRepository({required this.database});

  Future<Database> _getDb() async {
    final db = await database.database;
    await db.execute('''
      CREATE TABLE IF NOT EXISTS capacity_scenarios (
        id TEXT PRIMARY KEY,
        title TEXT,
        category TEXT,
        dauMillions REAL,
        writesPerUserPerDay REAL,
        readWriteRatio INTEGER,
        payloadSizeKb REAL,
        peakMultiplier REAL,
        retentionYears INTEGER,
        replicationFactor INTEGER,
        nodeRpsCapacity INTEGER,
        isPreset INTEGER,
        createdAt TEXT
      )
    ''');
    return db;
  }

  /// Loads curated system design presets and user-saved scenarios from SQLite.
  Future<List<CapacityScenarioModel>> getScenarios() async {
    final db = await _getDb();
    final rows = await db.query(
      'capacity_scenarios',
      orderBy: 'isPreset DESC, createdAt DESC',
    );

    if (rows.isEmpty) {
      final presets = getCuratedPresets();
      final batch = db.batch();
      for (final preset in presets) {
        batch.insert(
          'capacity_scenarios',
          preset.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
      return presets;
    }

    return rows.map((r) => CapacityScenarioModel.fromMap(r)).toList();
  }

  /// Saves or updates a custom scenario into local SQLite storage.
  Future<void> saveScenario(CapacityScenarioModel scenario) async {
    final db = await _getDb();
    await db.insert(
      'capacity_scenarios',
      scenario.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Deletes a user-created scenario while protecting built-in presets.
  Future<void> deleteScenario(String id) async {
    final db = await _getDb();
    await db.delete(
      'capacity_scenarios',
      where: 'id = ? AND isPreset = 0',
      whereArgs: [id],
    );
  }

  /// Built-in canonical system design workloads.
  List<CapacityScenarioModel> getCuratedPresets() {
    final seededAt = DateTime(2026, 12, 12);
    return [
      CapacityScenarioModel(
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
        createdAt: seededAt,
      ),
      CapacityScenarioModel(
        id: 'preset_url_shortener',
        title: 'Distributed URL Shortener (TinyURL)',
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
        createdAt: seededAt,
      ),
      CapacityScenarioModel(
        id: 'preset_realtime_chat',
        title: 'E2EE Realtime Messaging Broker (WhatsApp Scale)',
        category: 'Real-Time Streaming',
        dauMillions: 200.0,
        writesPerUserPerDay: 40.0,
        readWriteRatio: 2,
        payloadSizeKb: 1.5,
        peakMultiplier: 2.5,
        retentionYears: 3,
        replicationFactor: 3,
        nodeRpsCapacity: 40000,
        isPreset: true,
        createdAt: seededAt,
      ),
      CapacityScenarioModel(
        id: 'preset_vector_rag',
        title: 'Enterprise Vector Search & LLM RAG Gateway',
        category: 'AI Infrastructure',
        dauMillions: 5.0,
        writesPerUserPerDay: 8.0,
        readWriteRatio: 20,
        payloadSizeKb: 24.0,
        peakMultiplier: 2.0,
        retentionYears: 2,
        replicationFactor: 2,
        nodeRpsCapacity: 5000,
        isPreset: true,
        createdAt: seededAt,
      ),
      CapacityScenarioModel(
        id: 'preset_video_cdn',
        title: 'Adaptive Video Streaming Control Plane & Manifests',
        category: 'Media Delivery',
        dauMillions: 120.0,
        writesPerUserPerDay: 0.5,
        readWriteRatio: 80,
        payloadSizeKb: 64.0,
        peakMultiplier: 3.0,
        retentionYears: 5,
        replicationFactor: 3,
        nodeRpsCapacity: 20000,
        isPreset: true,
        createdAt: seededAt,
      ),
    ];
  }
}
