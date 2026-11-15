import 'dart:convert';
import 'dart:io';
import 'package:bcrypt/bcrypt.dart';
import 'package:path_provider/path_provider.dart';
import 'models.dart';

class CatalogStorage {
  static const String _fileName = 'sat_products_catalog.json';
  static const String _settingsFileName = 'sat_app_settings.json';

  static List<ProductCatalogItem> _cachedCatalog = [];
  static String? _billSaveDirectory;
  static bool _hasAskedSaveDirectory = false;
  static bool _firstTimeSetupCompleted = false;
  static String _nextInvoiceNumber = 'SAT-001';
  static List<UserAccount> _users = [];
  static List<InvoiceData> _savedBills = [];

  static List<ProductCatalogItem> get items => List.unmodifiable(_cachedCatalog);
  static String? get billSaveDirectory => _billSaveDirectory;
  static bool get hasAskedSaveDirectory => _hasAskedSaveDirectory;
  static bool get firstTimeSetupCompleted => _firstTimeSetupCompleted;
  static String get nextInvoiceNumber => _nextInvoiceNumber;
  static List<UserAccount> get users => List.unmodifiable(_users);
  static List<InvoiceData> get savedBills => List.unmodifiable(_savedBills);

  static Future<File> _getFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$_fileName');
  }

  static Future<File> _getSettingsFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$_settingsFileName');
  }

  static Future<String> getDatabasePath() async {
    final file = await _getFile();
    return file.path;
  }

  static Future<List<ProductCatalogItem>> loadCatalog() async {
    try {
      final file = await _getFile();
      if (await file.exists()) {
        final content = await file.readAsString();
        if (content.trim().isNotEmpty) {
          final List<dynamic> decoded = jsonDecode(content);
          _cachedCatalog = decoded
              .map((e) => ProductCatalogItem.fromJson(e as Map<String, dynamic>))
              .toList();
          return _cachedCatalog;
        }
      }
    } catch (_) {}

    _cachedCatalog = [];
    return _cachedCatalog;
  }

  static Future<void> loadAppSettings() async {
    try {
      final file = await _getSettingsFile();
      if (await file.exists()) {
        final content = await file.readAsString();
        if (content.trim().isNotEmpty) {
          final Map<String, dynamic> data = jsonDecode(content);
          _billSaveDirectory = data['billSaveDirectory'] as String?;
          _hasAskedSaveDirectory = data['hasAskedSaveDirectory'] as bool? ?? false;
          _firstTimeSetupCompleted = data['firstTimeSetupCompleted'] as bool? ?? false;
          _nextInvoiceNumber = data['nextInvoiceNumber'] as String? ?? 'SAT-001';

          final usersList = data['userAccounts'] as List<dynamic>? ?? [];
          _users = usersList
              .map((e) => UserAccount.fromJson(e as Map<String, dynamic>))
              .toList();

          final billsList = data['savedBills'] as List<dynamic>? ?? [];
          _savedBills = billsList
              .map((e) => InvoiceData.fromJson(e as Map<String, dynamic>))
              .toList();
        }
      }
    } catch (_) {}

    if (_users.isEmpty) {
      _firstTimeSetupCompleted = false;
      await _saveAppSettings();
    }
  }

  static Future<void> _saveAppSettings() async {
    try {
      final file = await _getSettingsFile();
      final data = jsonEncode({
        'billSaveDirectory': _billSaveDirectory,
        'hasAskedSaveDirectory': _hasAskedSaveDirectory,
        'firstTimeSetupCompleted': _firstTimeSetupCompleted,
        'nextInvoiceNumber': _nextInvoiceNumber,
        'userAccounts': _users.map((e) => e.toJson()).toList(),
        'savedBills': _savedBills.map((e) => e.toJson()).toList(),
      });
      await file.writeAsString(data);
    } catch (_) {}
  }

  static UserAccount? authenticateUser(String username, String plainPassword) {
    final cleanUser = username.trim().toLowerCase();
    for (final account in _users) {
      if (account.username.trim().toLowerCase() == cleanUser) {
        final matched = BCrypt.checkpw(plainPassword, account.passwordHash);
        if (matched) return account;
        return null;
      }
    }
    return null;
  }

  static Future<void> upsertUserAccount({
    required String username,
    required String plainPassword,
    required String role,
  }) async {
    final cleanUser = username.trim();
    final hash = BCrypt.hashpw(plainPassword, BCrypt.gensalt());
    final existingIdx = _users.indexWhere(
      (u) => u.username.toLowerCase() == cleanUser.toLowerCase(),
    );
    final updatedAccount = UserAccount(
      username: cleanUser,
      passwordHash: hash,
      role: role.toLowerCase(),
    );

    if (existingIdx >= 0) {
      _users[existingIdx] = updatedAccount;
    } else {
      _users.add(updatedAccount);
    }
    _firstTimeSetupCompleted = true;
    await _saveAppSettings();
  }

  static Future<bool> deleteUserAccount(String username) async {
    final target = username.trim().toLowerCase();
    final initialLength = _users.length;
    _users.removeWhere((u) => u.username.toLowerCase() == target);
    if (_users.length == initialLength) return false;

    if (_users.isEmpty) {
      _firstTimeSetupCompleted = false;
    }
    await _saveAppSettings();
    return true;
  }

  static Future<void> setBillSaveDirectory(String? path) async {
    _billSaveDirectory = path;
    _hasAskedSaveDirectory = true;
    await _saveAppSettings();
  }

  static Future<void> markDirectoryPromptShown() async {
    _hasAskedSaveDirectory = true;
    await _saveAppSettings();
  }

  static String generateNextInvoiceNo(String currentInvNo) {
    final trimmed = currentInvNo.trim();
    final match = RegExp(r'^(.*?)(\d+)$').firstMatch(trimmed);
    if (match != null) {
      final prefix = match.group(1)!;
      final numStr = match.group(2)!;
      final currentVal = int.tryParse(numStr) ?? 0;
      final nextVal = currentVal + 1;
      final padded = nextVal.toString().padLeft(numStr.length, '0');
      return '$prefix$padded';
    }
    return '${trimmed}_1';
  }

  static Future<String> keepBillAndAdvanceInvoiceNo(InvoiceData bill) async {
    final existingIdx = _savedBills.indexWhere(
      (b) => b.invoiceNo.trim().toLowerCase() == bill.invoiceNo.trim().toLowerCase(),
    );
    final copy = InvoiceData.fromJson(bill.toJson());
    if (existingIdx >= 0) {
      _savedBills[existingIdx] = copy;
    } else {
      _savedBills.insert(0, copy);
    }
    _nextInvoiceNumber = generateNextInvoiceNo(bill.invoiceNo);
    await _saveAppSettings();
    return _nextInvoiceNumber;
  }

  static Future<void> deleteSavedBill(int index) async {
    if (index >= 0 && index < _savedBills.length) {
      _savedBills.removeAt(index);
      await _saveAppSettings();
    }
  }

  static Future<void> saveCatalog(List<ProductCatalogItem> list) async {
    _cachedCatalog = List.from(list);
    try {
      final file = await _getFile();
      final data = jsonEncode(_cachedCatalog.map((e) => e.toJson()).toList());
      await file.writeAsString(data);
    } catch (_) {}
  }

  static Future<void> insertProduct(ProductCatalogItem item) async {
    _cachedCatalog.insert(0, item);
    await saveCatalog(_cachedCatalog);
  }

  static Future<void> updateProduct(int index, ProductCatalogItem updated) async {
    if (index >= 0 && index < _cachedCatalog.length) {
      _cachedCatalog[index] = updated;
      await saveCatalog(_cachedCatalog);
    }
  }

  static Future<void> deleteProduct(int index) async {
    if (index >= 0 && index < _cachedCatalog.length) {
      _cachedCatalog.removeAt(index);
      await saveCatalog(_cachedCatalog);
    }
  }

  static Future<int> importProducts(List<ProductCatalogItem> imported) async {
    final existingKeys = _cachedCatalog.map((e) => e.uniqueKey).toSet();
    int addedCount = 0;
    for (final item in imported) {
      if (!existingKeys.contains(item.uniqueKey)) {
        _cachedCatalog.add(item);
        existingKeys.add(item.uniqueKey);
        addedCount++;
      }
    }
    await saveCatalog(_cachedCatalog);
    return addedCount;
  }
}