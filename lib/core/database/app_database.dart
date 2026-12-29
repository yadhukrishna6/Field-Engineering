import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'database_tables.dart';

class AppDatabase {
  static final AppDatabase instance = AppDatabase._internal();
  static Database? _db;

  AppDatabase._internal();

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;
    _db = await _initDatabase();
    return _db!;
  }

  Future<Database> _initDatabase() async {
    String dbPath;
    if (kIsWeb) {
      dbPath = 'field_drawing_markup.db';
    } else {
      final docsDir = await getApplicationDocumentsDirectory();
      dbPath = p.join(docsDir.path, 'field_drawing_markup.db');
    }

    return await openDatabase(
      dbPath,
      version: 3,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    // 1. Drawings Metadata Table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DatabaseTables.drawings} (
        ${DatabaseTables.colId} TEXT PRIMARY KEY,
        ${DatabaseTables.colName} TEXT NOT NULL,
        ${DatabaseTables.colFileType} TEXT NOT NULL,
        ${DatabaseTables.colPageCount} INTEGER NOT NULL DEFAULT 1,
        ${DatabaseTables.colLocalPath} TEXT NOT NULL,
        ${DatabaseTables.colFileUrl} TEXT,
        ${DatabaseTables.colCreatedAt} TEXT NOT NULL
      )
    ''');

    // 2. Page Markups Table (Vector Strokes & Text Labels JSON payload with optimistic version)
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DatabaseTables.pageMarkups} (
        ${DatabaseTables.colDrawingId} TEXT NOT NULL,
        ${DatabaseTables.colPageNumber} INTEGER NOT NULL DEFAULT 1,
        ${DatabaseTables.colPayload} TEXT NOT NULL,
        ${DatabaseTables.colVersion} INTEGER NOT NULL DEFAULT 1,
        ${DatabaseTables.colUpdatedAt} TEXT NOT NULL,
        PRIMARY KEY (${DatabaseTables.colDrawingId}, ${DatabaseTables.colPageNumber})
      )
    ''');

    await _createV2Tables(db);
    await _createV3Tables(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _createV2Tables(db);
    }
    if (oldVersion < 3) {
      await _createV3Tables(db);
    }
  }

  Future<void> _createV3Tables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DatabaseTables.projects} (
        ${DatabaseTables.colId} TEXT PRIMARY KEY,
        ${DatabaseTables.colPayload} TEXT NOT NULL,
        ${DatabaseTables.colUpdatedAt} TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DatabaseTables.fieldSessions} (
        ${DatabaseTables.colId} TEXT PRIMARY KEY,
        ${DatabaseTables.colPayload} TEXT NOT NULL,
        ${DatabaseTables.colUpdatedAt} TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DatabaseTables.auditLogs} (
        ${DatabaseTables.colId} TEXT PRIMARY KEY,
        ${DatabaseTables.colDrawingId} TEXT NOT NULL,
        ${DatabaseTables.colPayload} TEXT NOT NULL,
        ${DatabaseTables.colCreatedAt} TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DatabaseTables.drawingRevisions} (
        ${DatabaseTables.colId} TEXT PRIMARY KEY,
        ${DatabaseTables.colDrawingId} TEXT NOT NULL,
        ${DatabaseTables.colPayload} TEXT NOT NULL,
        ${DatabaseTables.colCreatedAt} TEXT NOT NULL
      )
    ''');
  }

  Future<void> _createV2Tables(Database db) async {
    // 3. Drawing Calibrations Table (per drawing & sheet)
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DatabaseTables.drawingCalibrations} (
        ${DatabaseTables.colDrawingId} TEXT NOT NULL,
        ${DatabaseTables.colPageNumber} INTEGER NOT NULL DEFAULT 1,
        ${DatabaseTables.colPayload} TEXT NOT NULL,
        ${DatabaseTables.colUpdatedAt} TEXT NOT NULL,
        PRIMARY KEY (${DatabaseTables.colDrawingId}, ${DatabaseTables.colPageNumber})
      )
    ''');

    // 4. Field Issues Table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ${DatabaseTables.fieldIssues} (
        ${DatabaseTables.colId} TEXT PRIMARY KEY,
        ${DatabaseTables.colIssueNumber} TEXT NOT NULL,
        ${DatabaseTables.colDrawingId} TEXT NOT NULL,
        ${DatabaseTables.colStatus} TEXT NOT NULL,
        ${DatabaseTables.colPriority} TEXT NOT NULL,
        ${DatabaseTables.colPayload} TEXT NOT NULL,
        ${DatabaseTables.colUpdatedAt} TEXT NOT NULL
      )
    ''');
  }

  Future<void> close() async {
    if (_db != null && _db!.isOpen) {
      await _db!.close();
      _db = null;
    }
  }
}
