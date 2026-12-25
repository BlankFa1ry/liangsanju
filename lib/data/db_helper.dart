import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../core/constants.dart';
import '../domain/entities.dart';

/// 本地 SQLite 数据访问层（V2：Plutchik 情绪、二维坐标、周报、加密备份导入）。
class DbHelper {
  DbHelper._();
  static final DbHelper instance = DbHelper._();

  Database? _db;

  Future<Database> get database async {
    final db = _db;
    if (db != null && db.isOpen) return db;
    final dir = await getDatabasesPath();
    final path = p.join(dir, XgConstants.dbName);
    _db = await openDatabase(
      path,
      version: XgConstants.dbVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE diaries (
            id TEXT PRIMARY KEY,
            content TEXT NOT NULL,
            mood_score INTEGER NOT NULL,
            tags TEXT NOT NULL DEFAULT '[]',
            emotions TEXT NOT NULL DEFAULT '[]',
            valence INTEGER,
            arousal INTEGER,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_diaries_created_at ON diaries(created_at DESC)',
        );
        await db.execute('''
          CREATE TABLE ai_analyses (
            id TEXT PRIMARY KEY,
            diary_id TEXT NOT NULL,
            source TEXT NOT NULL,
            provider TEXT NOT NULL DEFAULT '',
            model TEXT NOT NULL DEFAULT '',
            emotion_label TEXT NOT NULL,
            emotions TEXT NOT NULL DEFAULT '[]',
            valence INTEGER,
            arousal INTEGER,
            intensity INTEGER NOT NULL,
            empathy_text TEXT NOT NULL,
            suggestion_text TEXT NOT NULL,
            risk_flag INTEGER NOT NULL DEFAULT 0,
            created_at INTEGER NOT NULL,
            FOREIGN KEY (diary_id) REFERENCES diaries(id) ON DELETE CASCADE
          )
        ''');
        await db.execute(
          'CREATE INDEX idx_analyses_diary_id ON ai_analyses(diary_id)',
        );
        await db.execute('''
          CREATE TABLE app_settings (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE weekly_reports (
            id TEXT PRIMARY KEY,
            week_start INTEGER NOT NULL,
            summary TEXT NOT NULL,
            highlight TEXT NOT NULL DEFAULT '',
            suggestion TEXT NOT NULL DEFAULT '',
            diary_count INTEGER NOT NULL DEFAULT 0,
            average_mood REAL NOT NULL DEFAULT 0,
            created_at INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE personal_quotes (
            id TEXT PRIMARY KEY,
            diary_id TEXT NOT NULL,
            text TEXT NOT NULL,
            created_at INTEGER NOT NULL,
            FOREIGN KEY (diary_id) REFERENCES diaries(id) ON DELETE CASCADE
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            "ALTER TABLE diaries ADD COLUMN emotions TEXT NOT NULL DEFAULT '[]'",
          );
          await db.execute('ALTER TABLE diaries ADD COLUMN valence INTEGER');
          await db.execute('ALTER TABLE diaries ADD COLUMN arousal INTEGER');
          await db.execute(
            "ALTER TABLE ai_analyses ADD COLUMN emotions TEXT NOT NULL DEFAULT '[]'",
          );
          await db.execute('ALTER TABLE ai_analyses ADD COLUMN valence INTEGER');
          await db.execute('ALTER TABLE ai_analyses ADD COLUMN arousal INTEGER');
          await db.execute('''
            CREATE TABLE IF NOT EXISTS weekly_reports (
              id TEXT PRIMARY KEY,
              week_start INTEGER NOT NULL,
              summary TEXT NOT NULL,
              highlight TEXT NOT NULL DEFAULT '',
              suggestion TEXT NOT NULL DEFAULT '',
              diary_count INTEGER NOT NULL DEFAULT 0,
              average_mood REAL NOT NULL DEFAULT 0,
              created_at INTEGER NOT NULL
            )
          ''');
          // 为 V1 旧日记回填二维效价，保证升级后统计可用。
          final oldRows = await db.query('diaries', columns: ['id', 'mood_score']);
          for (final row in oldRows) {
            final mood = (row['mood_score'] as num).toInt();
            final valence = (((mood - 1) / 4) * 80 + 10).round();
            await db.update(
              'diaries',
              {'valence': valence, 'arousal': 45},
              where: 'id = ?',
              whereArgs: [row['id']],
            );
          }
        }
        if (oldVersion < 3) {
          // V3.4：用户从笔记设为心语的句子，随备份一起迁移。
          await db.execute('''
            CREATE TABLE IF NOT EXISTS personal_quotes (
              id TEXT PRIMARY KEY,
              diary_id TEXT NOT NULL,
              text TEXT NOT NULL,
              created_at INTEGER NOT NULL,
              FOREIGN KEY (diary_id) REFERENCES diaries(id) ON DELETE CASCADE
            )
          ''');
        }
      },
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
    );
    return _db!;
  }

  Future<void> insertDiary(Diary diary) async {
    final db = await database;
    await db.insert('diaries', diary.toMap());
  }

  Future<void> updateDiary(Diary diary) async {
    final db = await database;
    await db.update(
      'diaries',
      diary.toMap(),
      where: 'id = ?',
      whereArgs: [diary.id],
    );
  }

  Future<void> deleteDiary(String id) async {
    final db = await database;
    await db.delete('diaries', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<Diary>> queryDiaries({int? moodScore, String? tag}) async {
    final db = await database;
    final clauses = <String>[];
    final args = <Object?>[];
    if (moodScore != null) {
      clauses.add('mood_score = ?');
      args.add(moodScore);
    }
    final rows = await db.query(
      'diaries',
      where: clauses.isEmpty ? null : clauses.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'created_at DESC',
    );
    var list = rows.map(Diary.fromMap).toList();
    if (tag != null && tag.isNotEmpty) {
      list = list.where((d) => d.tags.contains(tag)).toList();
    }
    return list;
  }

  Future<void> saveAnalysis(AiAnalysis analysis) async {
    final db = await database;
    await db.delete(
      'ai_analyses',
      where: 'diary_id = ?',
      whereArgs: [analysis.diaryId],
    );
    await db.insert('ai_analyses', analysis.toMap());
  }

  /// V3.8.1：保留同一篇日记的最近 [keep] 版解读，便于「重新解读」后回看旧版本。
  /// ai_analyses 表无 diary_id 唯一约束，因此无需升级数据库版本。
  Future<void> saveAnalysisVersioned(AiAnalysis analysis, {int keep = 5}) async {
    final db = await database;
    await db.insert('ai_analyses', analysis.toMap());
    final rows = await db.query(
      'ai_analyses',
      columns: ['id'],
      where: 'diary_id = ?',
      whereArgs: [analysis.diaryId],
      orderBy: 'created_at DESC',
    );
    final stale = rows.skip(keep).map((r) => r['id'] as String).toList();
    for (final id in stale) {
      await db.delete('ai_analyses', where: 'id = ?', whereArgs: [id]);
    }
  }

  Future<AiAnalysis?> getAnalysisForDiary(String diaryId) async {
    final db = await database;
    final rows = await db.query(
      'ai_analyses',
      where: 'diary_id = ?',
      whereArgs: [diaryId],
      orderBy: 'created_at DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return AiAnalysis.fromMap(rows.first);
  }

  Future<List<Map<String, Object?>>> queryAnalysesWithDiary() async {
    final db = await database;
    return db.rawQuery('''
      SELECT a.*, d.content AS diary_content, d.mood_score AS diary_mood
      FROM ai_analyses a
      INNER JOIN diaries d ON d.id = a.diary_id
      ORDER BY a.created_at DESC
    ''');
  }

  Future<List<DailyMood>> dailyMoodStats({int limit = 30}) async {
    final db = await database;
    final end = DateTime.now();
    final start = DateTime(end.year, end.month, end.day)
        .subtract(Duration(days: limit - 1));
    final rows = await db.rawQuery('''
      SELECT created_at, mood_score, valence
      FROM diaries
      WHERE created_at >= ?
      ORDER BY created_at ASC
    ''', [start.millisecondsSinceEpoch]);

    final buckets = <String, List<Map<String, num>>>{};
    for (final row in rows) {
      final dt = DateTime.fromMillisecondsSinceEpoch(
        (row['created_at'] as num).toInt(),
      );
      final key = '${dt.year}-${dt.month.toString().padLeft(2, '0')}-'
          '${dt.day.toString().padLeft(2, '0')}';
      buckets.putIfAbsent(key, () => []).add({
        'mood': (row['mood_score'] as num).toInt(),
        'valence': (row['valence'] as num?) ?? 50,
      });
    }
    return buckets.entries
        .map((e) {
          final moods = e.value.map((m) => m['mood']!).toList();
          final valences = e.value.map((m) => m['valence']!).toList();
          return DailyMood(
            day: DateTime.parse(e.key),
            average: moods.reduce((a, b) => a + b) / moods.length,
            averageValence:
                valences.reduce((a, b) => a + b) / valences.length,
            count: moods.length,
          );
        })
        .toList();
  }

  Future<Map<int, int>> moodDistribution() async {
    final db = await database;
    final rows = await db.rawQuery(
      'SELECT mood_score, COUNT(*) AS cnt FROM diaries GROUP BY mood_score',
    );
    return {
      for (final r in rows)
        (r['mood_score'] as num).toInt(): (r['cnt'] as num).toInt(),
    };
  }

  /// 情绪标签频次（用于关键词云与情绪分布）。
  Future<Map<String, int>> emotionDistribution() async {
    final db = await database;
    final rows = await db.query('diaries', columns: ['emotions']);
    final counts = <String, int>{};
    for (final row in rows) {
      final raw = row['emotions'];
      if (raw == null) continue;
      try {
        for (final e in jsonDecode(raw.toString()) as List) {
          final key = e.toString();
          counts[key] = (counts[key] ?? 0) + 1;
        }
      } catch (_) {}
    }
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return {for (final e in sorted) e.key: e.value};
  }

  /// 最近 7 天日记（供 AI 周报使用）。
  Future<List<Diary>> recentDiaries({int days = 7}) async {
    final db = await database;
    final start = DateTime.now().subtract(Duration(days: days));
    final rows = await db.query(
      'diaries',
      where: 'created_at >= ?',
      whereArgs: [start.millisecondsSinceEpoch],
      orderBy: 'created_at ASC',
    );
    return rows.map(Diary.fromMap).toList();
  }

  /// 自然周日记（weekStart 周一 00:00，weekEnd 周日 23:59:59.999，含端点）。
  Future<List<Diary>> weekDiaries({
    required int weekStart,
    required int weekEnd,
  }) async {
    final db = await database;
    final rows = await db.query(
      'diaries',
      where: 'created_at >= ? AND created_at <= ?',
      whereArgs: [weekStart, weekEnd],
      orderBy: 'created_at ASC',
    );
    return rows.map(Diary.fromMap).toList();
  }

  /// 同一自然周只保留一份周报，重复生成时覆盖旧版。
  Future<void> saveWeeklyReport(WeeklyReport report) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(
        'weekly_reports',
        where: 'week_start = ?',
        whereArgs: [report.weekStart],
      );
      await txn.insert('weekly_reports', report.toMap());
    });
  }

  Future<void> deleteWeeklyReport(String id) async {
    final db = await database;
    await db.delete('weekly_reports', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<WeeklyReport>> queryWeeklyReports() async {
    final db = await database;
    final rows = await db.query(
      'weekly_reports',
      orderBy: 'week_start DESC',
    );
    return rows.map(WeeklyReport.fromMap).toList();
  }

  /// 用户自有心语列表（按创建时间倒序）。
  Future<List<PersonalQuote>> queryPersonalQuotes() async {
    final db = await database;
    final rows = await db.query(
      'personal_quotes',
      orderBy: 'created_at DESC',
    );
    return rows.map(PersonalQuote.fromMap).toList();
  }

  Future<void> insertPersonalQuote(PersonalQuote quote) async {
    final db = await database;
    await db.insert('personal_quotes', quote.toMap());
  }

  Future<void> updatePersonalQuote(PersonalQuote quote) async {
    final db = await database;
    await db.update(
      'personal_quotes',
      quote.toMap(),
      where: 'id = ?',
      whereArgs: [quote.id],
    );
  }

  Future<void> deletePersonalQuote(String id) async {
    final db = await database;
    await db.delete('personal_quotes', where: 'id = ?', whereArgs: [id]);
  }

  /// 导出全部数据为 JSON（用于本地备份）。
  Future<Map<String, Object?>> exportAll() async {
    final db = await database;
    return {
      'app': XgConstants.appName,
      'version': XgConstants.dbVersion,
      'exported_at': DateTime.now().toIso8601String(),
      'diaries': await db.query('diaries', orderBy: 'created_at ASC'),
      'ai_analyses': await db.query('ai_analyses', orderBy: 'created_at ASC'),
      'weekly_reports': await db.query(
        'weekly_reports',
        orderBy: 'week_start ASC',
      ),
      'personal_quotes': await db.query(
        'personal_quotes',
        orderBy: 'created_at ASC',
      ),
    };
  }

  /// 导入备份：支持 merge（按 id 去重合并）与 replace（先清空后写入）。
  Future<int> importBackup(
    Map<String, Object?> data, {
    bool replace = false,
  }) async {
    final db = await database;
    final diaries = (data['diaries'] as List?) ?? const [];
    final analyses = (data['ai_analyses'] as List?) ?? const [];
    final reports = (data['weekly_reports'] as List?) ?? const [];
    final personalQuotes = (data['personal_quotes'] as List?) ?? const [];
    var imported = 0;

    await db.transaction((txn) async {
      if (replace) {
        await txn.delete('ai_analyses');
        await txn.delete('diaries');
        await txn.delete('weekly_reports');
        await txn.delete('personal_quotes');
      }
      for (final raw in diaries) {
        if (raw is! Map) continue;
        final map = Map<String, Object?>.from(raw);
        final count = await txn.insert(
          'diaries',
          map,
          conflictAlgorithm: replace
              ? ConflictAlgorithm.replace
              : ConflictAlgorithm.ignore,
        );
        imported += count;
      }
      for (final raw in analyses) {
        if (raw is! Map) continue;
        final map = Map<String, Object?>.from(raw);
        // 仅导入对应日记存在的分析，避免外键失败。
        final diaryId = map['diary_id'];
        final exists = await txn.query(
          'diaries',
          columns: ['id'],
          where: 'id = ?',
          whereArgs: [diaryId],
          limit: 1,
        );
        if (exists.isEmpty) continue;
        await txn.insert(
          'ai_analyses',
          map,
          conflictAlgorithm: replace
              ? ConflictAlgorithm.replace
              : ConflictAlgorithm.ignore,
        );
      }
      for (final raw in reports) {
        if (raw is! Map) continue;
        await txn.insert(
          'weekly_reports',
          Map<String, Object?>.from(raw),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      for (final raw in personalQuotes) {
        if (raw is! Map) continue;
        final map = Map<String, Object?>.from(raw);
        final diaryId = map['diary_id'];
        final exists = await txn.query(
          'diaries',
          columns: ['id'],
          where: 'id = ?',
          whereArgs: [diaryId],
          limit: 1,
        );
        if (exists.isEmpty) continue;
        await txn.insert(
          'personal_quotes',
          map,
          conflictAlgorithm: replace
              ? ConflictAlgorithm.replace
              : ConflictAlgorithm.ignore,
        );
      }
    });
    return imported;
  }

  Future<void> clearAllData() async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('ai_analyses');
      await txn.delete('diaries');
      await txn.delete('weekly_reports');
      await txn.delete('personal_quotes');
    });
  }
}
