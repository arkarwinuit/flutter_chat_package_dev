import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_chat_package_dev/flutter_chat_package_dev.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

class ChatDatabase {
  static Database? _db;
  static bool _useExternalDb = false;
  static String? _externalDbName;

  /// Initialize the database with optional external database configuration
  /// [externalDb] - Existing database instance to use
  /// [useExternalDb] - Whether to use an external database
  /// [externalDbName] - Name of the external database (required if useExternalDb is true)
  static Future<Database> init({
    Database? externalDb,
    bool useExternalDb = false,
    String? externalDbName,
  }) async {
    _useExternalDb = useExternalDb;
    _externalDbName = externalDbName;
    if (_db != null) return _db!;
    if (useExternalDb && externalDb != null) {
      _db = externalDb;
      await _initTables(_db!);
      return _db!;
    }
    _db = await _createDB();
    return _db!;
  }

  static Future<Database> get db async {
    if (_db != null) return _db!;
    throw Exception('Database not initialized. Call ChatDatabase.init() first');
  }

  static Future<Database> _createDB() async {
    if (_useExternalDb && _externalDbName != null) {
      // Use external database with specified name
      final databasesPath = await getDatabasesPath();
      final path = join(databasesPath, _externalDbName!);
      
      _db = await openDatabase(
        path,
        version: 2,
        onCreate: _initTables,
        onUpgrade: _upgradeDB,
      );
    } else {
      // Use default standalone database
      final dir = await getApplicationDocumentsDirectory();
      final path = join(dir.path, 'chat_package.db');
      
      _db = await openDatabase(
        path,
        version: 2,
        onCreate: _initTables,
        onUpgrade: _upgradeDB,
      );
    }
    
    return _db!;
  }

  static Future<void> _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('''
        ALTER TABLE chat_messages 
        ADD COLUMN status INTEGER DEFAULT 0
      ''');
      await db.execute('''
        ALTER TABLE chat_messages 
        ADD COLUMN contentType TEXT
      ''');
      await db.execute('''
        ALTER TABLE chat_messages 
        ADD COLUMN is_read INTEGER DEFAULT 0
      ''');
    }
  }


  static Future<void> _initTables(Database db, [int? version]) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS chat_messages (
        syskey TEXT PRIMARY KEY,
        conversationId TEXT,
        senderId TEXT,
        content TEXT,
        timestamp TEXT,
        role TEXT,
        senderName TEXT,
        senderImage TEXT,
        status INTEGER,
        contentType TEXT,
        is_read INTEGER DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS chats (
        syskey TEXT PRIMARY KEY,
        name TEXT,
        senderId TEXT,
        content TEXT,
        sendAt TEXT,
        userId TEXT,
        role TEXT,
        image TEXT,
        senderName TEXT,
        unreadCount INTEGER,
        status INTEGER
      )
    ''');
  }
  
  /// Initialize tables in an existing database
  /// This is useful when you want to add chat tables to an existing database
  static Future<void> initTables(Database db) async {
    await _initTables(db);
  }

  static Future<void> closeDatabase() async {
    await _db?.close();
    _db = null;
  }

  static Future<void> deleteDatabase() async {
    await closeDatabase();

    try {
      if (_useExternalDb && _externalDbName != null) {
        if (_db != null) {
          clearData(_db!);
        }
      } else {
        final docDir = await getApplicationDocumentsDirectory();
        final path = join(docDir.path, 'chat_package.db');
        await deleteFile(path);
      }

      // delete temp SQLite files
      final dbPath = _useExternalDb && _externalDbName != null 
          ? join(await getDatabasesPath(), _externalDbName!)
          : join((await getApplicationDocumentsDirectory()).path, 'chat_package.db');
          
      await deleteFile('$dbPath-wal');
      await deleteFile('$dbPath-shm');
    } catch (e) {
      debugPrint('Error deleting database: $e');
      rethrow;
    }
  }

  static Future<void> deleteFile(String path) async {
    final file = File(path);
    if (await file.exists()) {
      try {
        await file.delete();
      } catch (e) {
        debugPrint("Failed to delete $path: $e");
      }
    }
  }

  static Future<void> clearData(Database db) async {
    await db.delete('chat_messages');
    await db.delete('chats');
  }

  // Mark as read
  Future<int> markAsRead(String conversationId) async {
    final database = await db;
    return await database.update(
      'chat_messages',
      {'is_read': 1},
      where: 'conversation_id = ? AND is_read = 0',
      whereArgs: [conversationId],
    );
  }

  Future<Set<String>> getExistingSyskeys(String messageId) async {
    final database = await db;
    final result = await database.query(
      'chat_messages',
      columns: ['syskey'],
      where: 'syskey = ?',
      whereArgs: [messageId],
    );

    return result
        .map((row) => row['syskey'])
        .where((syskey) => syskey != null)
        .cast<String>()
        .toSet();
  }

  // ================== 🟢 SECTION: Read / Get from DB ==================
  /*  
    Read / Get from DB
    - getMessagesFromDbConversationId
    - getMessagesFromDbId
    - getChatsFromDb
  */
  // ===========================================================

  Future<List<Message>> getMessagesFromDbConversationId(String conversationId) async {
    final database = await ChatDatabase.db;
    final maps = await database.query(
      'chat_messages',
      where: 'conversationId = ?',
      whereArgs: [conversationId],
      orderBy: 'timestamp DESC',
    );

    return maps.map((map) {
      final mutableMap = Map<String, dynamic>.from(map);
      return Message.fromDbJson(mutableMap);
    }).toList();
  }

  Future<Message> getMessagesFromDbId(String messageId) async {
    final database = await ChatDatabase.db;
    final map = await database.query(
      'chat_messages',
      where: 'syskey = ?',
      whereArgs: [messageId],
      orderBy: 'timestamp DESC',
    );

    final mutableMap = Map<String, dynamic>.from(map.first);
    return Message.fromDbJson(mutableMap);
  }

  Future<List<Chat>> getChatsFromDb() async {
    try {
      final database = await ChatDatabase.db;
      final maps = await database.query('chats', orderBy: 'sendAt DESC');

      return maps.map((m) {
        return Chat(
          conversationId: m['syskey']?.toString() ?? '',
          name: m['name']?.toString() ?? 'Unknown',
          senderId: m['senderId']?.toString() ?? '',
          lastMessage: m['content']?.toString() ?? '',
          sendAt: m['sendAt'] != null ? DateTime.tryParse(m['sendAt'].toString()) : null,
          userId: m['userId']?.toString(),
          role: m['role']?.toString(),
          senderImage: m['image']?.toString() ?? '',
          senderName: m['senderName']?.toString() ?? 'Unknown',
          status: m['status'] != null ? int.tryParse(m['status'].toString()) : null,
          unreadCount: (m['unreadCount'] as int?) ?? 0,
        );
      }).toList();
    } catch (e) {
      debugPrint('Error in getChatsFromDb: $e');
      return [];
    }
  }
  
  /// Fetches all contacts excluding the current user
  static Future<List<Map<String, dynamic>>> getContacts(String currentUserId) async {
    final db = await ChatDatabase.db;
    return await db.query(
      'team_members',
      columns: ['userid', 'userName', 'teamId', 'profile'],
      where: 'userid != ?',
      whereArgs: [currentUserId],
      limit: 30,
    );
  }

  /// Fetches all teams
  static Future<List<Map<String, dynamic>>> getTeams() async {
    final db = await ChatDatabase.db;
    return await db.rawQuery('''
      SELECT DISTINCT syskey, teamName, teamId
      FROM teams 
      LIMIT 30
    ''');
  }

  /// Fetches all team members excluding the current user
  static Future<List<Map<String, dynamic>>> getTeamMembers(String currentUserId) async {
    final db = await ChatDatabase.db;
    return await db.query(
      'team_members', 
      columns: ['userid', 'userName', 'teamId', 'profile'],
      limit: 30,
    );
  }
  
  // ================== 🟠 SECTION: Create / Post to DB ==================
  /*  
    Create / Post to DB
    - saveMessagesToDb
    - saveChatsToDb
  */
  // ===========================================================
  
  Future<void> saveMessagesToDb(List<Message> messages, String conversationId,
      {bool? isSent = false}) async {
    if (messages.isEmpty) return;

    final database = await db;

    final existingSyskeys = await getExistingSyskeys(conversationId);

    final newMessages =
        messages.where((msg) => !existingSyskeys.contains(msg.messageId)).toList();

    final batch = database.batch();
    for (var msg in newMessages) {
      batch.insert(
          'chat_messages',
          {
            'syskey': msg.messageId,
            'conversationId': conversationId,
            'senderId': msg.sender,
            'content': msg.content,
            'timestamp': msg.timestamp.toIso8601String(),
            'senderName': msg.senderName,
            'senderImage': msg.senderImage,
            'status': msg.statusCode,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore);
    }
    await batch.commit(noResult: true);
  }

  Future<void> saveChatsToDb(List<Chat> chats) async {
    final database = await db;
    final batch = database.batch();
    for (final chat in chats) {
      batch.insert(
        'chats',
        {
          'syskey': chat.conversationId,
          'name': chat.name,
          'senderId': chat.senderId,
          'content': chat.lastMessage,
          'sendAt': chat.sendAt!.toIso8601String(),
          'userId': chat.userId,
          'role': chat.role,
          'senderName': chat.senderName,
          'status': chat.status,
          'unreadCount': chat.unreadCount,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  // ================== 🟣 SECTION: Update / PATCH from DB ==================
  /*  
    Update / PATCH from DB
    - updateMessage
    - updateChat
  */
  // ===========================================================

  /// Updates one or more fields of a message in the database
  /// 
  /// [messageId] The unique identifier of the message to update
  /// [updates] A map of column names to new values to update
  /// 
  /// Example:
  /// ```dart
  /// await chatDb.updateMessage(
  ///   'msg123',
  ///   {'status': 'delivered', 'is_read': 1},
  /// );
  /// ```
  Future<int> updateMessage(String messageId, Map<String, dynamic> updates) async {
    if (updates.isEmpty) return 0;
    
    final database = await db;
    return await database.update(
      'chat_messages',
      updates,
      where: 'syskey = ?',
      whereArgs: [messageId],
    );
  }
  
  Future<int> updateChat(String conversationId, Map<String, dynamic> updates) async {
    if (updates.isEmpty) return 0;
    
    final database = await db;
    return await database.update(
      'chats',
      updates,
      where: 'syskey = ?',
      whereArgs: [conversationId],
    );
  }

  // ================== 🔴 SECTION: Delete / Remove from DB ==================
  /*  
    Delete / Remove from DB
    - deleteMessagesForConversation
    - deleteChat
  */
  // ===========================================================

  Future<void> deleteMessagesForConversation(String conversationId) async {
    final database = await db;
    await database.delete(
      'chat_messages',
      where: 'conversationId = ?',
      whereArgs: [conversationId],
    );
  }

  Future<void> deleteChat(String conversationId) async {
    final database = await db;
    await database.delete(
      'chats',
      where: 'syskey = ?',
      whereArgs: [conversationId],
    );
  }
}