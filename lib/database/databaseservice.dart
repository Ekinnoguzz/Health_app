import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseService {
  
  static final dbname = "data.db";
  static final dbversion = 1;
  static final tableName = "activites";

  static final columnid = "columnid";
  static final type = "type";
  static final data = "data";
  static final date = "date";

  // singleton
  DatabaseService._privateConstructor();
  static final DatabaseService instance = DatabaseService._privateConstructor();

  //initialize
  static Database? database;
  Future<Database> get db async {
    if (database != null) {
      return database!;
    }

    database = await initializeDatabase();
    return database!;
  }

  Future<Database> initializeDatabase() async{
    Directory directory = await getApplicationDocumentsDirectory();
    String path = join(directory.path, dbname);
    return await openDatabase(path, version: dbversion, onCreate: createTable);
  }
  createTable(Database db, int version){
    db.execute(
      '''
      CREATE TABLE $tableName(
        $columnid INTEGER PRIMARY KEY,
        $type TEXT NOT NULL,
        $data REAL NOT NULL, 
        $date TEXT NOT NULL
      )
      '''
    );
    print("Table Created");
  }

  Future<int> addActivity(Map<String, dynamic> row) async {
    // normalize type to lower-case to keep data consistent
    if (row.containsKey(type) && row[type] is String) {
      row[type] = (row[type] as String).toLowerCase();
    }
    Database db = await instance.db;
    return await db.insert(tableName, row);
  }

  Future<List<Map<String, dynamic>>> getActivities(String category) async {
    Database db = await instance.db;
    if (category.toLowerCase() == "all") {
      return await db.rawQuery('SELECT * FROM $tableName ORDER BY $date DESC');
    } else {
      // case-insensitive match (type stored lower-case above)
      return await db.rawQuery(
          'SELECT * FROM $tableName WHERE LOWER($type) = ? ORDER BY $date DESC', [category.toLowerCase()]);
    }
  }

  Future<int> deleteActivity(int id) async {
    Database db = await instance.db;
    return await db.delete(tableName, where: '$columnid = ?', whereArgs: [id]);
  }
}