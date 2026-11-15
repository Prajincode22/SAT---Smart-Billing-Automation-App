import 'dart:async';
import 'dart:io';
import 'dart:ui';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'catalog_storage.dart';
import 'dataset_extractor.dart';
import 'exporters.dart';
import 'models.dart';

void main() {
  runApp(const SatBillApp());
}

class AppCustomScrollBehavior extends MaterialScrollBehavior {
  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };
}

class SatBillApp extends StatelessWidget {
  const SatBillApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sri Angalamman Traders - Billing',
      debugShowCheckedModeBanner: false,
      scrollBehavior: AppCustomScrollBehavior(),
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blueGrey),
        useMaterial3: true,
      ),
      home: const LoginScreen(),
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _userCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmPassCtrl = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = true;
  bool _isFirstTimeSetup = false;
  String? _errorText;
  int _failedAttempts = 0;
  int _lockoutSecondsRemaining = 0;
  Timer? _lockoutTimer;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _lockoutTimer?.cancel();
    _userCtrl.dispose();
    _passCtrl.dispose();
    _confirmPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    await CatalogStorage.loadAppSettings();
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _isFirstTimeSetup = CatalogStorage.users.isEmpty;
    });
  }

  void _startLockout() {
    setState(() {
      _lockoutSecondsRemaining = 30;
      _errorText = 'Too many failed attempts. Locked for 30s.';
    });
    _lockoutTimer?.cancel();
    _lockoutTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        _lockoutSecondsRemaining--;
        if (_lockoutSecondsRemaining <= 0) {
          _failedAttempts = 0;
          _errorText = null;
          timer.cancel();
        } else {
          _errorText = 'Too many failed attempts. Locked for ${_lockoutSecondsRemaining}s.';
        }
      });
    });
  }

  Future<void> _handlePrimaryAction() async {
    if (_isFirstTimeSetup) {
      final username = _userCtrl.text.trim();
      final password = _passCtrl.text.trim();
      final confirmPassword = _confirmPassCtrl.text.trim();

      if (username.isEmpty) {
        setState(() {
          _errorText = 'Please enter a new username.';
        });
        return;
      }
      if (password.length < 4) {
        setState(() {
          _errorText = 'Password must be at least 4 characters.';
        });
        return;
      }
      if (password != confirmPassword) {
        setState(() {
          _errorText = 'Passwords do not match.';
        });
        return;
      }

      await CatalogStorage.upsertUserAccount(
        username: username,
        plainPassword: password,
        role: 'owner',
      );

      if (!mounted) return;

      final newlyCreatedAccount = CatalogStorage.authenticateUser(username, password);
      if (newlyCreatedAccount != null) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => InvoiceSheetScreen(currentUser: newlyCreatedAccount),
          ),
        );
      }
      return;
    }

    if (_lockoutSecondsRemaining > 0) return;

    final username = _userCtrl.text.trim();
    final password = _passCtrl.text;

    if (username.isEmpty || password.isEmpty) {
      setState(() {
        _errorText = 'Please enter both username and password.';
      });
      return;
    }

    final authenticatedAccount = CatalogStorage.authenticateUser(username, password);
    if (authenticatedAccount != null) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => InvoiceSheetScreen(currentUser: authenticatedAccount),
        ),
      );
    } else {
      _failedAttempts++;
      if (_failedAttempts >= 5) {
        _startLockout();
      } else {
        setState(() {
          _errorText = 'Invalid credentials (${5 - _failedAttempts} attempts remaining).';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.blueGrey[900],
      body: Center(
        child: _isLoading
            ? const CircularProgressIndicator(color: Colors.white)
            : SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Container(
                  width: 430,
                  padding: const EdgeInsets.all(32),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: const [
                      BoxShadow(color: Colors.black38, blurRadius: 18, offset: Offset(0, 8)),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      CircleAvatar(
                        radius: 30,
                        backgroundColor: _isFirstTimeSetup ? Colors.amber[100] : Colors.blueGrey[50],
                        child: Icon(
                          _isFirstTimeSetup ? Icons.admin_panel_settings : Icons.verified_user,
                          size: 34,
                          color: _isFirstTimeSetup ? Colors.amber[900] : Colors.blueGrey[800],
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'SRI ANGALAMMAN TRADERS',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _isFirstTimeSetup
                            ? 'First-Time Setup: Set New Username & Password'
                            : 'Sign In to Billing System',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: _isFirstTimeSetup ? Colors.amber[900] : Colors.grey[700],
                          fontWeight: _isFirstTimeSetup ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                      const SizedBox(height: 24),
                      TextField(
                        controller: _userCtrl,
                        autofocus: true,
                        enabled: _lockoutSecondsRemaining == 0,
                        onChanged: (_) {
                          if (_errorText != null) setState(() => _errorText = null);
                        },
                        onSubmitted: (_) => _handlePrimaryAction(),
                        decoration: InputDecoration(
                          labelText: _isFirstTimeSetup ? 'Create Owner Username' : 'Username',
                          prefixIcon: const Icon(Icons.person_outline),
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _passCtrl,
                        obscureText: _obscurePassword,
                        enabled: _lockoutSecondsRemaining == 0,
                        onChanged: (_) {
                          if (_errorText != null) setState(() => _errorText = null);
                        },
                        onSubmitted: (_) => _handlePrimaryAction(),
                        decoration: InputDecoration(
                          labelText: _isFirstTimeSetup ? 'Create New Password' : 'Password',
                          errorText: _isFirstTimeSetup ? null : _errorText,
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
                            tooltip: _obscurePassword ? 'Show Password' : 'Hide Password',
                            onPressed: () {
                              setState(() => _obscurePassword = !_obscurePassword);
                            },
                          ),
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      if (_isFirstTimeSetup) ...[
                        const SizedBox(height: 14),
                        TextField(
                          controller: _confirmPassCtrl,
                          obscureText: _obscureConfirmPassword,
                          onChanged: (_) {
                            if (_errorText != null) setState(() => _errorText = null);
                          },
                          onSubmitted: (_) => _handlePrimaryAction(),
                          decoration: InputDecoration(
                            labelText: 'Confirm New Password',
                            errorText: _errorText,
                            prefixIcon: const Icon(Icons.verified_outlined),
                            suffixIcon: IconButton(
                              icon: Icon(_obscureConfirmPassword ? Icons.visibility_off : Icons.visibility),
                              tooltip: _obscureConfirmPassword ? 'Show Password' : 'Hide Password',
                              onPressed: () {
                                setState(() => _obscureConfirmPassword = !_obscureConfirmPassword);
                              },
                            ),
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ],
                      const SizedBox(height: 22),
                      ElevatedButton.icon(
                        onPressed: _lockoutSecondsRemaining > 0 ? null : _handlePrimaryAction,
                        icon: Icon(
                          _isFirstTimeSetup ? Icons.person_add : Icons.login,
                          color: Colors.white,
                          size: 18,
                        ),
                        label: Text(
                          _lockoutSecondsRemaining > 0
                              ? 'Locked (${_lockoutSecondsRemaining}s)'
                              : _isFirstTimeSetup
                                  ? 'Save & Complete Setup'
                                  : 'Sign In',
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _isFirstTimeSetup ? Colors.amber[800] : Colors.blueGrey[800],
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

class InvoiceSheetScreen extends StatefulWidget {
  final UserAccount currentUser;

  const InvoiceSheetScreen({super.key, required this.currentUser});

  @override
  State<InvoiceSheetScreen> createState() => _InvoiceSheetScreenState();
}

class _InvoiceSheetScreenState extends State<InvoiceSheetScreen> {
  bool get _isOwner => widget.currentUser.isOwner;

  final ScrollController _appBarActionScrollCtrl = ScrollController();
  final ScrollController _quickAddBarScrollCtrl = ScrollController();
  final ScrollController _sheetVerticalScrollCtrl = ScrollController();
  final ScrollController _sheetHorizontalScrollCtrl = ScrollController();

  final _shopNameCtrl = TextEditingController(text: 'SRI ANGALAMMAN TRADERS');
  final _shopAddr1Ctrl = TextEditingController(text: '19/1 VOC Nagar 3rd Street');
  final _shopAddr2Ctrl = TextEditingController(text: 'Ranganathapuram Extn, Kongu Main Road');
  final _shopAddr3Ctrl = TextEditingController(text: 'Tiruppur - 641607.');
  final _shopGstinCtrl = TextEditingController(text: '33CQUPS2316B1ZW');
  final _shopPhoneCtrl = TextEditingController(text: '9842026812');

  final _sellerStateCtrl = TextEditingController(text: 'Tamilnadu');
  final _sellerCodeCtrl = TextEditingController(text: '33');
  final _invNoCtrl = TextEditingController(text: 'SAT-001');
  final _invDateCtrl = TextEditingController();
  String _reverseCharges = 'No';

  final _billNameCtrl = TextEditingController();
  final _billAddrCtrl = TextEditingController();
  final _billCityCtrl = TextEditingController();
  final _billStateCtrl = TextEditingController(text: 'Tamilnadu');
  final _billCodeCtrl = TextEditingController(text: '33');

  final _delivNameCtrl = TextEditingController();
  final _delivAddrCtrl = TextEditingController();
  final _delivCityCtrl = TextEditingController();
  final _delivStateCtrl = TextEditingController(text: 'Tamilnadu');
  final _delivCodeCtrl = TextEditingController(text: '33');

  bool _isSyncingParty = false;

  List<ProductCatalogItem> _catalog = [];

  final _searchProdCtrl = TextEditingController();
  TextEditingController? _autoCompleteTextCtrl;
  FocusNode? _searchFocusNode;
  final _addHsnCtrl = TextEditingController();
  final _addQtyCtrl = TextEditingController(text: '1');
  final _addRateCtrl = TextEditingController();
  double _addGstPercent = 18.0;

  late List<InvoiceItem> _items;

  @override
  void initState() {
    super.initState();
    _invDateCtrl.text = _formatSystemDate();
    _items = [];

    _billNameCtrl.addListener(_syncBillToDelivery);
    _billAddrCtrl.addListener(_syncBillToDelivery);
    _billCityCtrl.addListener(_syncBillToDelivery);
    _billStateCtrl.addListener(_syncBillToDelivery);
    _billCodeCtrl.addListener(_syncBillToDelivery);

    _initLocalDatabaseAndSettings();
  }

  @override
  void dispose() {
    _appBarActionScrollCtrl.dispose();
    _quickAddBarScrollCtrl.dispose();
    _sheetVerticalScrollCtrl.dispose();
    _sheetHorizontalScrollCtrl.dispose();
    super.dispose();
  }

  void _syncBillToDelivery() {
    if (_isSyncingParty) return;
    _isSyncingParty = true;
    if (_delivNameCtrl.text != _billNameCtrl.text) {
      _delivNameCtrl.text = _billNameCtrl.text;
    }
    if (_delivAddrCtrl.text != _billAddrCtrl.text) {
      _delivAddrCtrl.text = _billAddrCtrl.text;
    }
    if (_delivCityCtrl.text != _billCityCtrl.text) {
      _delivCityCtrl.text = _billCityCtrl.text;
    }
    if (_delivStateCtrl.text != _billStateCtrl.text) {
      _delivStateCtrl.text = _billStateCtrl.text;
    }
    if (_delivCodeCtrl.text != _billCodeCtrl.text) {
      _delivCodeCtrl.text = _billCodeCtrl.text;
    }
    _isSyncingParty = false;
  }

  String _formatSystemDate() {
    final now = DateTime.now();
    final d = now.day.toString().padLeft(2, '0');
    final m = now.month.toString().padLeft(2, '0');
    final y = now.year.toString();
    return '$d/$m/$y';
  }

  Future<void> _initLocalDatabaseAndSettings() async {
    final loadedCatalog = await CatalogStorage.loadCatalog();
    await CatalogStorage.loadAppSettings();
    if (!mounted) return;
    setState(() {
      _catalog = loadedCatalog;
      _invNoCtrl.text = CatalogStorage.nextInvoiceNumber;
      _invDateCtrl.text = _formatSystemDate();
    });

    if (!CatalogStorage.hasAskedSaveDirectory && _isOwner) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _showOneTimeStoragePrompt();
      });
    }
  }

  Future<void> _confirmAndDeleteAccount(
    BuildContext dialogCtx,
    void Function(void Function()) setDialogState,
    UserAccount acc,
    bool isSelf,
  ) async {
    final confirmed = await showDialog<bool>(
      context: dialogCtx,
      builder: (confirmCtx) {
        return AlertDialog(
          title: const Text('Delete Saved Account', style: TextStyle(fontWeight: FontWeight.bold)),
          content: Text(
            isSelf
                ? 'Are you sure you want to delete your own account "${acc.username}"?\n\nYou will be signed out immediately.'
                : 'Are you sure you want to delete the account "${acc.username}"?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(confirmCtx).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(confirmCtx).pop(true),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red[700]),
              child: const Text('Delete', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    await CatalogStorage.deleteUserAccount(acc.username);
    if (!mounted) return;

    if (isSelf || CatalogStorage.users.isEmpty) {
      if (dialogCtx.mounted) {
        Navigator.of(dialogCtx).pop();
      }
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
      return;
    }

    if (dialogCtx.mounted) {
      setDialogState(() {});
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Account "${acc.username}" deleted.'),
        backgroundColor: Colors.orange[800],
      ),
    );
  }

  void _showUserAccountsDialog() {
    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            final users = CatalogStorage.users;
            return Dialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: Container(
                width: 560,
                height: 480,
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.manage_accounts, color: Colors.blueGrey, size: 28),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _isOwner ? 'User Accounts & Role Management' : 'My Account Security',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                              ),
                              Text(
                                'Signed in as: ${widget.currentUser.username} (${widget.currentUser.role.toUpperCase()})',
                                style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                              ),
                            ],
                          ),
                        ),
                        if (_isOwner)
                          ElevatedButton.icon(
                            onPressed: () => _showAddOrResetUserModal(dialogCtx, setDialogState),
                            icon: const Icon(Icons.person_add, size: 16, color: Colors.white),
                            label: const Text('Add User', style: TextStyle(color: Colors.white)),
                            style: ElevatedButton.styleFrom(backgroundColor: Colors.blueGrey[800]),
                          ),
                      ],
                    ),
                    const Divider(height: 24),
                    Expanded(
                      child: ListView.separated(
                        itemCount: users.length,
                        separatorBuilder: (context, index) => const Divider(height: 1),
                        itemBuilder: (context, idx) {
                          final acc = users[idx];
                          final isSelf = acc.username.toLowerCase() == widget.currentUser.username.toLowerCase();
                          if (!_isOwner && !isSelf) {
                            return const SizedBox.shrink();
                          }
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: acc.isOwner ? Colors.amber[100] : Colors.blue[50],
                              child: Icon(
                                acc.isOwner ? Icons.admin_panel_settings : Icons.badge,
                                color: acc.isOwner ? Colors.amber[900] : Colors.blue[800],
                              ),
                            ),
                            title: Text(
                              '${acc.username} ${isSelf ? "(You)" : ""}',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            subtitle: Text('Role: ${acc.role.toUpperCase()}  •  BCrypt Salted Hash'),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: () => _showAddOrResetUserModal(
                                    dialogCtx,
                                    setDialogState,
                                    existingUser: acc,
                                  ),
                                  icon: const Icon(Icons.key, size: 16),
                                  label: const Text('Reset Password'),
                                ),
                                const SizedBox(width: 6),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                                  tooltip: 'Delete Account',
                                  onPressed: () => _confirmAndDeleteAccount(
                                    dialogCtx,
                                    setDialogState,
                                    acc,
                                    isSelf,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () => Navigator.of(dialogCtx).pop(),
                        child: const Text('Close'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showAddOrResetUserModal(
    BuildContext parentCtx,
    void Function(void Function()) parentSetState, {
    UserAccount? existingUser,
  }) {
    final isEditing = existingUser != null;
    final userCtrl = TextEditingController(text: existingUser?.username ?? '');
    final passCtrl = TextEditingController();
    String selectedRole = existingUser?.role ?? 'cashier';
    String? err;

    showDialog(
      context: parentCtx,
      builder: (modalCtx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return AlertDialog(
              title: Text(isEditing ? 'Reset Password (${existingUser.username})' : 'Create User Account'),
              content: SizedBox(
                width: 360,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: userCtrl,
                      enabled: !isEditing,
                      decoration: const InputDecoration(
                        labelText: 'Username',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (_isOwner)
                      InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Role',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: selectedRole,
                            isDense: true,
                            items: const [
                              DropdownMenuItem(value: 'owner', child: Text('Owner (Full Admin Access)')),
                              DropdownMenuItem(value: 'cashier', child: Text('Cashier (Billing & Export Only)')),
                            ],
                            onChanged: (v) => setModalState(() => selectedRole = v ?? 'cashier'),
                          ),
                        ),
                      ),
                    if (_isOwner) const SizedBox(height: 12),
                    TextField(
                      controller: passCtrl,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: isEditing ? 'New Password' : 'Password',
                        errorText: err,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(modalCtx).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    if (userCtrl.text.trim().isEmpty) {
                      setModalState(() => err = 'Username is required.');
                      return;
                    }
                    if (passCtrl.text.trim().length < 4) {
                      setModalState(() => err = 'Password must be at least 4 characters.');
                      return;
                    }
                    await CatalogStorage.upsertUserAccount(
                      username: userCtrl.text.trim(),
                      plainPassword: passCtrl.text.trim(),
                      role: selectedRole,
                    );
                    parentSetState(() {});
                    if (modalCtx.mounted) Navigator.of(modalCtx).pop();
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Account "${userCtrl.text.trim()}" saved with BCrypt hash!'),
                        backgroundColor: Colors.green[700],
                      ),
                    );
                  },
                  child: const Text('Save Account'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _lockApp() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  void _showOneTimeStoragePrompt() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        return AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.folder_special, color: Colors.blueGrey),
              SizedBox(width: 8),
              Text('Select Bill Storage Folder', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            ],
          ),
          content: const SizedBox(
            width: 420,
            child: Text(
              'Choose where exported bills (PDF, Excel, and Word Docs) should be stored on your device.\n\n'
              'This is asked only once, and you can change the download folder anytime inside "Past Bills".',
              style: TextStyle(fontSize: 14),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () async {
                await CatalogStorage.markDirectoryPromptShown();
                if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
              },
              child: const Text('Use Default Folder'),
            ),
            ElevatedButton.icon(
              onPressed: () async {
                final chosen = await FilePicker.getDirectoryPath(
                  dialogTitle: 'Select Folder to Store Bills',
                );
                if (chosen != null && chosen.trim().isNotEmpty) {
                  await CatalogStorage.setBillSaveDirectory(chosen);
                } else {
                  await CatalogStorage.markDirectoryPromptShown();
                }
                if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
                if (!mounted) return;
                if (chosen != null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Bill storage location set to: $chosen'),
                      backgroundColor: Colors.green[700],
                    ),
                  );
                }
              },
              icon: const Icon(Icons.folder_open, color: Colors.white, size: 18),
              label: const Text('Choose Folder', style: TextStyle(color: Colors.white)),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.blueGrey[800]),
            ),
          ],
        );
      },
    );
  }

  Future<void> _changeStorageDirectory({void Function(void Function())? dialogSetState}) async {
    final chosen = await FilePicker.getDirectoryPath(
      dialogTitle: 'Select Folder to Store Bills',
      initialDirectory: CatalogStorage.billSaveDirectory,
    );
    if (chosen != null && chosen.trim().isNotEmpty) {
      await CatalogStorage.setBillSaveDirectory(chosen);
      if (dialogSetState != null) {
        dialogSetState(() {});
      }
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Bill download folder updated to: $chosen'),
          backgroundColor: Colors.green[700],
        ),
      );
    }
  }

  void _resetSheetFields({required String nextInvNo}) {
    setState(() {
      _isSyncingParty = true;
      _invNoCtrl.text = nextInvNo;
      _invDateCtrl.text = _formatSystemDate();
      _reverseCharges = 'No';
      _billNameCtrl.clear();
      _billAddrCtrl.clear();
      _billCityCtrl.clear();
      _billStateCtrl.text = 'Tamilnadu';
      _billCodeCtrl.text = '33';
      _delivNameCtrl.clear();
      _delivAddrCtrl.clear();
      _delivCityCtrl.clear();
      _delivStateCtrl.text = 'Tamilnadu';
      _delivCodeCtrl.text = '33';
      _isSyncingParty = false;
      _items.clear();
      _searchProdCtrl.clear();
      _autoCompleteTextCtrl?.clear();
      _addHsnCtrl.clear();
      _addQtyCtrl.text = '1';
      _addRateCtrl.clear();
      _addGstPercent = 18.0;
    });
  }

  void _showNewBillDialog() {
    showDialog(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.receipt_long, color: Colors.blueGrey),
              SizedBox(width: 8),
              Text('Bill Options', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            ],
          ),
          content: SizedBox(
            width: 440,
            child: Text(
              'What would you like to do with current bill (${_invNoCtrl.text})?\n\n'
              '• Keep & New Bill: Saves this bill to Past Bills, advances the Invoice No to ${CatalogStorage.generateNextInvoiceNo(_invNoCtrl.text)}, updates the date to today, and opens a fresh bill.\n'
              '• Keep Only: Saves this bill to Past Bills and stays on this screen.\n'
              '• Discard & Clear: Clears all buyer details and items without advancing the Invoice No.',
              style: const TextStyle(fontSize: 13.5),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: const Text('Cancel'),
            ),
            OutlinedButton.icon(
              onPressed: () {
                final currentNo = _invNoCtrl.text;
                Navigator.of(dialogCtx).pop();
                _resetSheetFields(nextInvNo: currentNo);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Bill discarded and cleared.'), backgroundColor: Colors.orange),
                );
              },
              icon: const Icon(Icons.delete_sweep, size: 18, color: Colors.red),
              label: const Text('Discard & Clear', style: TextStyle(color: Colors.red)),
            ),
            OutlinedButton.icon(
              onPressed: () async {
                final nextNo = await CatalogStorage.keepBillAndAdvanceInvoiceNo(_currentInvoice);
                if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
                if (!mounted) return;
                setState(() {});
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Bill ${_invNoCtrl.text} kept in Past Bills! (Next Invoice No: $nextNo)'),
                    backgroundColor: Colors.blueGrey[800],
                  ),
                );
              },
              icon: const Icon(Icons.bookmark_added, size: 18),
              label: const Text('Keep Only'),
            ),
            ElevatedButton.icon(
              onPressed: () async {
                final savedNo = _invNoCtrl.text;
                final nextNo = await CatalogStorage.keepBillAndAdvanceInvoiceNo(_currentInvoice);
                if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
                if (!mounted) return;
                _resetSheetFields(nextInvNo: nextNo);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Kept $savedNo and started fresh bill $nextNo!'),
                    backgroundColor: Colors.green[700],
                  ),
                );
              },
              icon: const Icon(Icons.note_add, size: 18, color: Colors.white),
              label: const Text('Keep & New Bill', style: TextStyle(color: Colors.white)),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.green[700]),
            ),
          ],
        );
      },
    );
  }

  void _loadSavedBillIntoSheet(InvoiceData bill) {
    setState(() {
      _isSyncingParty = true;
      _shopNameCtrl.text = bill.shopName;
      _shopAddr1Ctrl.text = bill.shopAddr1;
      _shopAddr2Ctrl.text = bill.shopAddr2;
      _shopAddr3Ctrl.text = bill.shopAddr3;
      _shopGstinCtrl.text = bill.shopGstin;
      _shopPhoneCtrl.text = bill.shopPhone;
      _sellerStateCtrl.text = bill.sellerState;
      _sellerCodeCtrl.text = bill.sellerStateCode;
      _reverseCharges = bill.reverseCharges;
      _invNoCtrl.text = bill.invoiceNo;
      _invDateCtrl.text = bill.invoiceDate;
      _billNameCtrl.text = bill.billTo.name;
      _billAddrCtrl.text = bill.billTo.addressLine1;
      _billCityCtrl.text = bill.billTo.city;
      _billStateCtrl.text = bill.billTo.state;
      _billCodeCtrl.text = bill.billTo.stateCode;
      _delivNameCtrl.text = bill.deliveryTo.name;
      _delivAddrCtrl.text = bill.deliveryTo.addressLine1;
      _delivCityCtrl.text = bill.deliveryTo.city;
      _delivStateCtrl.text = bill.deliveryTo.state;
      _delivCodeCtrl.text = bill.deliveryTo.stateCode;
      _isSyncingParty = false;
      _items = bill.items
          .map((e) => InvoiceItem(
                productDescription: e.productDescription,
                hsnSac: e.hsnSac,
                qty: e.qty,
                gstPercent: e.gstPercent,
                rate: e.rate,
              ))
          .toList();
    });
  }

  List<FileSystemEntity> _listExportedFilesInFolder() {
    final dirPath = CatalogStorage.billSaveDirectory;
    if (dirPath == null || dirPath.trim().isEmpty) return [];
    final dir = Directory(dirPath);
    if (!dir.existsSync()) return [];
    try {
      return dir.listSync().where((entity) {
        if (entity is! File) return false;
        final lower = entity.path.toLowerCase();
        return lower.endsWith('.pdf') || lower.endsWith('.xlsx') || lower.endsWith('.doc') || lower.endsWith('.docx');
      }).toList();
    } catch (_) {
      return [];
    }
  }

  void _showPastBillsDialog() {
    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            final savedBills = CatalogStorage.savedBills;
            final exportedFiles = _listExportedFilesInFolder();
            final folderLabel = CatalogStorage.billSaveDirectory ?? 'Default App Downloads Folder (Not customized yet)';

            return Dialog(
              insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820, maxHeight: 620),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.history_edu, color: Colors.blueGrey, size: 26),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  'Past Bills & Storage Location',
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16.5),
                                ),
                              ),
                            ],
                          ),
                          if (_isOwner)
                            OutlinedButton.icon(
                              onPressed: () => _changeStorageDirectory(dialogSetState: setDialogState),
                              icon: const Icon(Icons.folder_open, size: 16),
                              label: const Text('Change Folder', style: TextStyle(fontSize: 13)),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Download Folder: $folderLabel',
                        style: TextStyle(fontSize: 11.5, color: Colors.grey[700]),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const Divider(height: 18),
                      Expanded(
                        child: DefaultTabController(
                          length: 2,
                          child: Column(
                            children: [
                              TabBar(
                                labelColor: Colors.blueGrey[900],
                                labelPadding: const EdgeInsets.symmetric(horizontal: 6),
                                tabs: [
                                  Tab(text: 'Kept Bills (${savedBills.length})'),
                                  Tab(text: 'Storage Files (${exportedFiles.length})'),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Expanded(
                                child: TabBarView(
                                  children: [
                                    savedBills.isEmpty
                                        ? const Center(
                                            child: Padding(
                                              padding: EdgeInsets.all(16),
                                              child: Text(
                                                'No kept bills yet. Click "New Bill -> Keep" or export a bill to store it here.',
                                                textAlign: TextAlign.center,
                                              ),
                                            ),
                                          )
                                        : ListView.separated(
                                            itemCount: savedBills.length,
                                            separatorBuilder: (context, index) => const Divider(height: 1),
                                            itemBuilder: (context, idx) {
                                              final b = savedBills[idx];
                                              final party = b.billTo.name.trim().isEmpty ? 'No Buyer Name' : b.billTo.name;
                                              return Padding(
                                                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Row(
                                                      children: [
                                                        CircleAvatar(
                                                          radius: 16,
                                                          backgroundColor: Colors.blueGrey[100],
                                                          child: const Icon(Icons.receipt, color: Colors.blueGrey, size: 18),
                                                        ),
                                                        const SizedBox(width: 10),
                                                        Expanded(
                                                          child: Column(
                                                            crossAxisAlignment: CrossAxisAlignment.start,
                                                            children: [
                                                              Text(
                                                                '${b.invoiceNo}  •  $party',
                                                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                                              ),
                                                              const SizedBox(height: 3),
                                                              Text(
                                                                'Date: ${b.invoiceDate}  |  Items: ${b.items.length}  |  Total: ₹${b.roundoffValue}',
                                                                style: const TextStyle(fontSize: 12, color: Colors.black87),
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                    const SizedBox(height: 8),
                                                    Row(
                                                      mainAxisAlignment: MainAxisAlignment.end,
                                                      children: [
                                                        ElevatedButton.icon(
                                                          onPressed: () {
                                                            _loadSavedBillIntoSheet(b);
                                                            Navigator.of(dialogCtx).pop();
                                                            ScaffoldMessenger.of(context).showSnackBar(
                                                              SnackBar(
                                                                content: Text('Loaded bill ${b.invoiceNo} onto sheet!'),
                                                                backgroundColor: Colors.blueGrey[800],
                                                              ),
                                                            );
                                                          },
                                                          icon: const Icon(Icons.edit_document, size: 16),
                                                          label: const Text('Open in Bill Editor', style: TextStyle(fontSize: 12.5)),
                                                        ),
                                                        if (_isOwner) ...[
                                                          const SizedBox(width: 6),
                                                          IconButton(
                                                            icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                                                            tooltip: 'Delete Bill',
                                                            onPressed: () async {
                                                              await CatalogStorage.deleteSavedBill(idx);
                                                              setDialogState(() {});
                                                              setState(() {});
                                                            },
                                                          ),
                                                        ],
                                                      ],
                                                    ),
                                                  ],
                                                ),
                                              );
                                            },
                                          ),
                                    exportedFiles.isEmpty
                                        ? const Center(
                                            child: Padding(
                                              padding: EdgeInsets.all(16),
                                              child: Text(
                                                'No exported PDF/Excel/Doc files found in the selected folder yet.',
                                                textAlign: TextAlign.center,
                                              ),
                                            ),
                                          )
                                        : ListView.separated(
                                            itemCount: exportedFiles.length,
                                            separatorBuilder: (context, index) => const Divider(height: 1),
                                            itemBuilder: (context, idx) {
                                              final file = exportedFiles[idx] as File;
                                              final fileName = file.path.split(Platform.pathSeparator).last;
                                              final stat = file.statSync();
                                              final mod =
                                                  '${stat.modified.day.toString().padLeft(2, '0')}/${stat.modified.month.toString().padLeft(2, '0')}/${stat.modified.year}';
                                              return ListTile(
                                                contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                leading: const Icon(Icons.insert_drive_file, color: Colors.blueGrey),
                                                title: Text(fileName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                                subtitle: Text(
                                                  'Path: ${file.path}\nModified: $mod',
                                                  style: const TextStyle(fontSize: 11.5),
                                                ),
                                                trailing: _isOwner
                                                    ? IconButton(
                                                        icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                                                        tooltip: 'Delete File from Disk',
                                                        onPressed: () async {
                                                          try {
                                                            await file.delete();
                                                            setDialogState(() {});
                                                          } catch (_) {}
                                                        },
                                                      )
                                                    : null,
                                              );
                                            },
                                          ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () => Navigator.of(dialogCtx).pop(),
                          child: const Text('Close'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _pickAndExtractDataset({BuildContext? dialogContext}) async {
    try {
      final pickedFile = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'xlsx', 'xls', 'docx', 'doc'],
      );

      if (pickedFile == null) return;

      final bytes = await pickedFile.readAsBytes();
      final ext = pickedFile.extension ?? pickedFile.name.split('.').last;

      if (bytes.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not read file bytes.'), backgroundColor: Colors.red),
        );
        return;
      }

      final extractedItems = await DatasetExtractor.extractFromFile(ext, bytes);

      if (!mounted) return;

      if (extractedItems.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No valid product names found in the uploaded file.'), backgroundColor: Colors.orange),
        );
        return;
      }

      final added = await CatalogStorage.importProducts(extractedItems);

      if (!mounted) return;
      setState(() {
        _catalog = List.from(CatalogStorage.items);
      });

      if (dialogContext != null && dialogContext.mounted) {
        Navigator.of(dialogContext).pop();
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Imported $added new products (Total database: ${_catalog.length}) from "${pickedFile.name}"!'),
          backgroundColor: Colors.green[700],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to extract dataset: $e'), backgroundColor: Colors.red[700]),
      );
    }
  }

  Future<void> _showDatasetManagerDialog() async {
    final dbPath = await CatalogStorage.getDatabasePath();
    if (!mounted) return;

    showDialog(
      context: context,
      builder: (ctx) {
        String filterQuery = '';
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            final displayed = _catalog.where((item) {
              if (filterQuery.trim().isEmpty) return true;
              final q = filterQuery.toLowerCase();
              return item.name.toLowerCase().contains(q) || item.hsnSac.contains(q);
            }).toList();

            return Dialog(
              insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820, maxHeight: 640),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 2),
                            child: Icon(Icons.storage, color: Colors.blueGrey, size: 26),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Product Catalog Database', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
                                Text('Stored locally at: $dbPath', style: TextStyle(fontSize: 11, color: Colors.grey[700]), overflow: TextOverflow.ellipsis),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(color: Colors.blueGrey[100], borderRadius: BorderRadius.circular(20)),
                            child: Text('${_catalog.length} Products', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                          ),
                        ],
                      ),
                      const Divider(height: 20),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final searchBox = TextField(
                            decoration: const InputDecoration(
                              hintText: 'Search products by name or HSN...',
                              prefixIcon: Icon(Icons.search),
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                            onChanged: (val) => setDialogState(() => filterQuery = val),
                          );
                          if (!_isOwner) return searchBox;
                          if (constraints.maxWidth >= 560) {
                            return Row(
                              children: [
                                Expanded(child: searchBox),
                                const SizedBox(width: 8),
                                ElevatedButton.icon(
                                  onPressed: () => _showAddOrEditProductDialog(dialogCtx, setDialogState),
                                  icon: const Icon(Icons.add, size: 18),
                                  label: const Text('Add Product'),
                                  style: ElevatedButton.styleFrom(backgroundColor: Colors.blueGrey[900], foregroundColor: Colors.white),
                                ),
                                const SizedBox(width: 8),
                                OutlinedButton.icon(
                                  onPressed: () => _pickAndExtractDataset(dialogContext: dialogCtx),
                                  icon: const Icon(Icons.file_upload, size: 18),
                                  label: const Text('Import File'),
                                ),
                              ],
                            );
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              searchBox,
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  ElevatedButton.icon(
                                    onPressed: () => _showAddOrEditProductDialog(dialogCtx, setDialogState),
                                    icon: const Icon(Icons.add, size: 18),
                                    label: const Text('Add Product'),
                                    style: ElevatedButton.styleFrom(backgroundColor: Colors.blueGrey[900], foregroundColor: Colors.white),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: () => _pickAndExtractDataset(dialogContext: dialogCtx),
                                    icon: const Icon(Icons.file_upload, size: 18),
                                    label: const Text('Import File'),
                                  ),
                                ],
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(border: Border.all(color: Colors.grey[300]!), borderRadius: BorderRadius.circular(8)),
                          child: displayed.isEmpty
                              ? const Center(child: Text('No products match your search.'))
                              : ListView.separated(
                                  itemCount: displayed.length,
                                  separatorBuilder: (context, index) => const Divider(height: 1),
                                  itemBuilder: (context, idx) {
                                    final item = displayed[idx];
                                    final masterIndex = _catalog.indexOf(item);

                                    return ListTile(
                                      dense: true,
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                                      title: Text(item.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                      subtitle: Padding(
                                        padding: const EdgeInsets.only(top: 4),
                                        child: Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(color: Colors.grey[200], borderRadius: BorderRadius.circular(4)),
                                              child: Text('HSN: ${item.hsnSac.isEmpty ? "N/A" : item.hsnSac}', style: const TextStyle(fontSize: 11)),
                                            ),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(color: Colors.blue[50], borderRadius: BorderRadius.circular(4)),
                                              child: Text('GST: ${item.gstPercent.toInt()}%', style: TextStyle(fontSize: 11, color: Colors.blue[900])),
                                            ),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(color: Colors.green[50], borderRadius: BorderRadius.circular(4)),
                                              child: Text('Rate: ₹${item.defaultRate.toStringAsFixed(2)}', style: TextStyle(fontSize: 11, color: Colors.green[900], fontWeight: FontWeight.bold)),
                                            ),
                                          ],
                                        ),
                                      ),
                                      trailing: _isOwner
                                          ? Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                IconButton(
                                                  visualDensity: VisualDensity.compact,
                                                  icon: const Icon(Icons.edit, size: 18, color: Colors.blueGrey),
                                                  tooltip: 'Modify Product',
                                                  onPressed: () => _showAddOrEditProductDialog(dialogCtx, setDialogState, item: item, index: masterIndex),
                                                ),
                                                IconButton(
                                                  visualDensity: VisualDensity.compact,
                                                  icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                                                  tooltip: 'Delete Product',
                                                  onPressed: () async {
                                                    await CatalogStorage.deleteProduct(masterIndex);
                                                    setDialogState(() {
                                                      _catalog = List.from(CatalogStorage.items);
                                                    });
                                                    setState(() {});
                                                  },
                                                ),
                                              ],
                                            )
                                          : null,
                                    );
                                  },
                                ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () => Navigator.of(dialogCtx).pop(),
                          child: const Text('Close'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showAddOrEditProductDialog(
    BuildContext parentCtx,
    void Function(void Function()) parentSetState, {
    ProductCatalogItem? item,
    int? index,
  }) {
    final isEditing = item != null && index != null;
    final nameCtrl = TextEditingController(text: item?.name ?? '');
    final hsnCtrl = TextEditingController(text: item?.hsnSac ?? '');
    final rateCtrl = TextEditingController(text: item != null ? item.defaultRate.toStringAsFixed(2) : '');
    double gstPercent = item?.gstPercent ?? 18.0;

    showDialog(
      context: parentCtx,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (dCtx, dSetState) {
            return AlertDialog(
              title: Text(isEditing ? 'Modify Product' : 'Insert New Product', style: const TextStyle(fontWeight: FontWeight.bold)),
              content: SizedBox(
                width: 380,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Product Name', border: OutlineInputBorder())),
                    const SizedBox(height: 10),
                    TextField(controller: hsnCtrl, decoration: const InputDecoration(labelText: 'HSN / SAC', border: OutlineInputBorder())),
                    const SizedBox(height: 10),
                    InputDecorator(
                      decoration: const InputDecoration(labelText: 'GST %', border: OutlineInputBorder(), isDense: true),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<double>(
                          value: gstPercent,
                          isDense: true,
                          items: const [
                            DropdownMenuItem(value: 5.0, child: Text('5%')),
                            DropdownMenuItem(value: 12.0, child: Text('12%')),
                            DropdownMenuItem(value: 18.0, child: Text('18%')),
                          ],
                          onChanged: (v) => dSetState(() => gstPercent = v ?? 18.0),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: rateCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Default Rate (₹)', border: OutlineInputBorder()),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.of(dCtx).pop(), child: const Text('Cancel')),
                ElevatedButton(
                  onPressed: () async {
                    final name = nameCtrl.text.trim();
                    if (name.isEmpty) return;
                    final hsn = hsnCtrl.text.trim();
                    final rate = double.tryParse(rateCtrl.text.trim()) ?? 0.0;

                    final newItem = ProductCatalogItem(
                      name: name,
                      hsnSac: hsn,
                      gstPercent: gstPercent,
                      defaultRate: rate,
                    );

                    if (isEditing) {
                      await CatalogStorage.updateProduct(index, newItem);
                    } else {
                      await CatalogStorage.insertProduct(newItem);
                    }

                    parentSetState(() {
                      _catalog = List.from(CatalogStorage.items);
                    });
                    setState(() {});
                    if (dCtx.mounted) Navigator.of(dCtx).pop();
                  },
                  child: Text(isEditing ? 'Save Changes' : 'Insert Product'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  InvoiceData get _currentInvoice => InvoiceData(
        shopName: _shopNameCtrl.text,
        shopAddr1: _shopAddr1Ctrl.text,
        shopAddr2: _shopAddr2Ctrl.text,
        shopAddr3: _shopAddr3Ctrl.text,
        shopGstin: _shopGstinCtrl.text,
        shopPhone: _shopPhoneCtrl.text,
        sellerState: _sellerStateCtrl.text,
        sellerStateCode: _sellerCodeCtrl.text,
        reverseCharges: _reverseCharges,
        invoiceNo: _invNoCtrl.text,
        invoiceDate: _invDateCtrl.text,
        billTo: PartyDetail(
          name: _billNameCtrl.text,
          addressLine1: _billAddrCtrl.text,
          city: _billCityCtrl.text,
          state: _billStateCtrl.text,
          stateCode: _billCodeCtrl.text,
        ),
        deliveryTo: PartyDetail(
          name: _delivNameCtrl.text,
          addressLine1: _delivAddrCtrl.text,
          city: _delivCityCtrl.text,
          state: _delivStateCtrl.text,
          stateCode: _delivCodeCtrl.text,
        ),
        items: _items,
      );

  void _selectCatalogProduct(ProductCatalogItem item) {
    setState(() {
      _searchProdCtrl.text = item.name;
      _addHsnCtrl.text = item.hsnSac;
      _addGstPercent = item.gstPercent;
      _addRateCtrl.text = item.defaultRate.toStringAsFixed(2);
    });
  }

  void _addProductToBill() {
    final name = _searchProdCtrl.text.trim();
    if (name.isEmpty) return;

    final hsn = _addHsnCtrl.text.trim();
    final qty = int.tryParse(_addQtyCtrl.text.trim()) ?? 1;
    final rate = double.tryParse(_addRateCtrl.text.trim()) ?? 0.0;

    setState(() {
      _items.add(InvoiceItem(
        productDescription: name,
        hsnSac: hsn,
        qty: qty,
        gstPercent: _addGstPercent,
        rate: rate,
      ));

      _searchProdCtrl.clear();
      _autoCompleteTextCtrl?.clear();
      _addQtyCtrl.text = '1';
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _autoCompleteTextCtrl?.clear();
      _searchProdCtrl.clear();
      _searchFocusNode?.requestFocus();
    });
  }

  Future<void> _handleExport(String type) async {
    try {
      String path = '';
      final targetDir = CatalogStorage.billSaveDirectory;
      if (type == 'PDF') {
        path = await BillExporter.exportPdf(_currentInvoice, targetDirectory: targetDir);
      } else if (type == 'EXCEL') {
        path = await BillExporter.exportExcel(_currentInvoice, targetDirectory: targetDir);
      } else if (type == 'DOC') {
        path = await BillExporter.exportWordDoc(_currentInvoice, targetDirectory: targetDir);
      }
      await CatalogStorage.keepBillAndAdvanceInvoiceNo(_currentInvoice);
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$type saved & kept in Past Bills! ($path)'),
          backgroundColor: Colors.green[700],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Export error: $e'), backgroundColor: Colors.red[700]),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final inv = _currentInvoice;

    return Scaffold(
      backgroundColor: Colors.grey[300],
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(60),
        child: Material(
          color: Colors.white,
          elevation: 2,
          surfaceTintColor: Colors.white,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: LayoutBuilder(
                builder: (context, appBarConstraints) {
                  final bool isWideAppBar = appBarConstraints.maxWidth >= 1180;
                  final actionButtonsRow = Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ElevatedButton.icon(
                        onPressed: _showNewBillDialog,
                        icon: const Icon(Icons.note_add, size: 18, color: Colors.white),
                        label: const Text('New / Keep Bill', style: TextStyle(color: Colors.white)),
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.teal[800]),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: _showPastBillsDialog,
                        icon: const Icon(Icons.history, size: 18),
                        label: Text('Past Bills (${CatalogStorage.savedBills.length})'),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        onPressed: _showDatasetManagerDialog,
                        icon: const Icon(Icons.dataset, size: 18, color: Colors.white),
                        label: Text(
                          _isOwner ? 'Manage Dataset (${_catalog.length})' : 'View Dataset (${_catalog.length})',
                          style: const TextStyle(color: Colors.white),
                        ),
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.blueGrey[800]),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        onPressed: () => _handleExport('PDF'),
                        icon: const Icon(Icons.picture_as_pdf, color: Colors.white, size: 18),
                        label: const Text('Save PDF', style: TextStyle(color: Colors.white)),
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.red[700]),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        onPressed: () => _handleExport('EXCEL'),
                        icon: const Icon(Icons.table_view, color: Colors.white, size: 18),
                        label: const Text('Save Excel', style: TextStyle(color: Colors.white)),
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.green[700]),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        onPressed: () => _handleExport('DOC'),
                        icon: const Icon(Icons.description, color: Colors.white, size: 18),
                        label: const Text('Save Docs', style: TextStyle(color: Colors.white)),
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.blue[800]),
                      ),
                      const SizedBox(width: 6),
                      IconButton(
                        onPressed: _showUserAccountsDialog,
                        icon: Icon(_isOwner ? Icons.manage_accounts : Icons.key, color: Colors.blueGrey[800]),
                        tooltip: _isOwner ? 'Manage Owner & Cashier Accounts' : 'Change My Password',
                      ),
                      IconButton(
                        onPressed: _lockApp,
                        icon: const Icon(Icons.logout, color: Colors.redAccent),
                        tooltip: 'Switch User / Logout',
                      ),
                    ],
                  );

                  final titleRow = Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          '${_shopNameCtrl.text} - Bill Automation',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: _isOwner ? Colors.amber[100] : Colors.blue[50],
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: _isOwner ? Colors.amber[800]! : Colors.blue[700]!),
                        ),
                        child: Text(
                          '${widget.currentUser.username} (${widget.currentUser.role.toUpperCase()})',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: _isOwner ? Colors.amber[900] : Colors.blue[900],
                          ),
                        ),
                      ),
                    ],
                  );

                  if (isWideAppBar) {
                    return Row(
                      children: [
                        Expanded(child: titleRow),
                        const SizedBox(width: 12),
                        actionButtonsRow,
                      ],
                    );
                  }

                  return SingleChildScrollView(
                    controller: _appBarActionScrollCtrl,
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        titleRow,
                        const SizedBox(width: 20),
                        actionButtonsRow,
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          Container(
            color: Colors.blueGrey[50],
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: LayoutBuilder(
              builder: (context, barConstraints) {
                final bool isWideBar = barConstraints.maxWidth >= 860;
                final searchFieldWidget = Autocomplete<ProductCatalogItem>(
                  displayStringForOption: (opt) => opt.name,
                  optionsBuilder: (TextEditingValue textValue) {
                    if (textValue.text.isEmpty) {
                      return _catalog;
                    }
                    final q = textValue.text.toLowerCase();
                    return _catalog.where((item) =>
                        item.name.toLowerCase().contains(q) ||
                        item.hsnSac.contains(q));
                  },
                  optionsViewBuilder: (context, onSelected, options) {
                    return Align(
                      alignment: Alignment.topLeft,
                      child: Material(
                        elevation: 4.0,
                        borderRadius: BorderRadius.circular(8),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 280, maxWidth: 520),
                          child: ListView.builder(
                            padding: EdgeInsets.zero,
                            shrinkWrap: true,
                            itemCount: options.length,
                            itemBuilder: (context, idx) {
                              final opt = options.elementAt(idx);
                              final bool isHighlighted = AutocompleteHighlightedOption.of(context) == idx;
                              if (isHighlighted) {
                                SchedulerBinding.instance.addPostFrameCallback((_) {
                                  Scrollable.ensureVisible(context, alignment: 0.5);
                                });
                              }
                              return ListTile(
                                dense: true,
                                tileColor: isHighlighted ? Colors.blueGrey[100] : null,
                                title: Text(opt.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                subtitle: Text('Rate: ₹${opt.defaultRate.toStringAsFixed(2)} | HSN: ${opt.hsnSac.isEmpty ? "N/A" : opt.hsnSac} | GST: ${opt.gstPercent.toInt()}%', style: const TextStyle(fontSize: 11)),
                                onTap: () => onSelected(opt),
                              );
                            },
                          ),
                        ),
                      ),
                    );
                  },
                  onSelected: _selectCatalogProduct,
                  fieldViewBuilder: (context, textCtrl, focusNode, onFieldSubmitted) {
                    _autoCompleteTextCtrl = textCtrl;
                    _searchFocusNode = focusNode;
                    return TextField(
                      controller: textCtrl,
                      focusNode: focusNode,
                      onChanged: (val) {
                        _searchProdCtrl.text = val;
                      },
                      onSubmitted: (_) {
                        onFieldSubmitted();
                        if (_searchProdCtrl.text.trim().isEmpty && textCtrl.text.trim().isNotEmpty) {
                          _searchProdCtrl.text = textCtrl.text.trim();
                        }
                        _addProductToBill();
                      },
                      decoration: InputDecoration(
                        labelText: 'Search Product (${_catalog.length} items loaded)',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.edit_note),
                          tooltip: 'Product Catalog',
                          onPressed: _showDatasetManagerDialog,
                        ),
                        filled: true,
                        fillColor: Colors.white,
                        isDense: true,
                        border: const OutlineInputBorder(),
                      ),
                    );
                  },
                );

                final trailingInputs = [
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 90,
                    child: TextField(
                      controller: _addHsnCtrl,
                      onSubmitted: (_) => _addProductToBill(),
                      decoration: const InputDecoration(labelText: 'HSN/SAC', filled: true, fillColor: Colors.white, isDense: true, border: OutlineInputBorder()),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 70,
                    child: TextField(
                      controller: _addQtyCtrl,
                      keyboardType: TextInputType.number,
                      onSubmitted: (_) => _addProductToBill(),
                      decoration: const InputDecoration(labelText: 'Qty', filled: true, fillColor: Colors.white, isDense: true, border: OutlineInputBorder()),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 95,
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'GST %',
                        filled: true,
                        fillColor: Colors.white,
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        border: OutlineInputBorder(),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<double>(
                          value: _addGstPercent,
                          isDense: true,
                          items: const [
                            DropdownMenuItem(value: 5.0, child: Text('5%')),
                            DropdownMenuItem(value: 12.0, child: Text('12%')),
                            DropdownMenuItem(value: 18.0, child: Text('18%')),
                          ],
                          onChanged: (v) => setState(() => _addGstPercent = v ?? 18.0),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 100,
                    child: TextField(
                      controller: _addRateCtrl,
                      keyboardType: TextInputType.number,
                      onSubmitted: (_) => _addProductToBill(),
                      decoration: const InputDecoration(labelText: 'Rate (₹)', filled: true, fillColor: Colors.white, isDense: true, border: OutlineInputBorder()),
                    ),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton.icon(
                    onPressed: _addProductToBill,
                    icon: const Icon(Icons.add),
                    label: const Text('Add Row'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.black87,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                    ),
                  ),
                ];

                if (isWideBar) {
                  return Row(
                    children: [
                      Expanded(flex: 3, child: searchFieldWidget),
                      ...trailingInputs,
                    ],
                  );
                }

                return SingleChildScrollView(
                  controller: _quickAddBarScrollCtrl,
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(width: 340, child: searchFieldWidget),
                      ...trailingInputs,
                    ],
                  ),
                );
              },
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, viewportConstraints) {
                return Scrollbar(
                  controller: _sheetVerticalScrollCtrl,
                  thumbVisibility: true,
                  child: SingleChildScrollView(
                    controller: _sheetVerticalScrollCtrl,
                    scrollDirection: Axis.vertical,
                    child: Scrollbar(
                      controller: _sheetHorizontalScrollCtrl,
                      thumbVisibility: true,
                      notificationPredicate: (notif) => notif.depth == 1,
                      child: SingleChildScrollView(
                        controller: _sheetHorizontalScrollCtrl,
                        scrollDirection: Axis.horizontal,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minWidth: viewportConstraints.maxWidth),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                            child: Center(
                              child: Container(
                                width: 920,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  border: Border.all(color: Colors.black, width: 2),
                                  boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 4))],
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    const SizedBox(height: 6),
                                    _centeredHeaderField(_shopNameCtrl, fontSize: 22, isBold: true, letterSpacing: 0.5),
                                    _centeredHeaderField(_shopAddr1Ctrl, fontSize: 13),
                                    _centeredHeaderField(_shopAddr2Ctrl, fontSize: 13),
                                    _centeredHeaderField(_shopAddr3Ctrl, fontSize: 13),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Text('GSTIN : ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                              _inlineAutoField(_shopGstinCtrl, isBold: true, fontSize: 14, minWidth: 140, maxWidth: 320),
                                            ],
                                          ),
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Text('PH.NO:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                              _inlineAutoField(_shopPhoneCtrl, isBold: true, fontSize: 14, minWidth: 95, maxWidth: 240),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    Table(
                                      border: const TableBorder(
                                        top: BorderSide(color: Colors.black, width: 1),
                                        bottom: BorderSide(color: Colors.black, width: 1),
                                        horizontalInside: BorderSide(color: Colors.black, width: 1),
                                        verticalInside: BorderSide(color: Colors.black, width: 1),
                                      ),
                                      columnWidths: const {
                                        0: FlexColumnWidth(1),
                                        1: FlexColumnWidth(1),
                                      },
                                      children: [
                                        TableRow(
                                          children: [
                                            Padding(
                                              padding: const EdgeInsets.all(6),
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      const Text('Reverse Charges (Y/N) : ', style: TextStyle(fontSize: 13)),
                                                      DropdownButton<String>(
                                                        value: _reverseCharges,
                                                        isDense: true,
                                                        underline: const SizedBox(),
                                                        style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black, fontSize: 13),
                                                        items: const [
                                                          DropdownMenuItem(value: 'No', child: Text('No')),
                                                          DropdownMenuItem(value: 'Yes', child: Text('Yes')),
                                                        ],
                                                        onChanged: (v) => setState(() => _reverseCharges = v ?? 'No'),
                                                      ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 10),
                                                  _stateCodeRow(_sellerStateCtrl, _sellerCodeCtrl),
                                                ],
                                              ),
                                            ),
                                            Padding(
                                              padding: const EdgeInsets.all(6),
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      const SizedBox(width: 95, child: Padding(padding: EdgeInsets.only(top: 2), child: Text('Invoice No :', style: TextStyle(fontSize: 13)))),
                                                      Expanded(child: _inlineSheetField(_invNoCtrl, isBold: true)),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 8),
                                                  Row(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      const SizedBox(width: 95, child: Padding(padding: EdgeInsets.only(top: 2), child: Text('Invoice Date :', style: TextStyle(fontSize: 13)))),
                                                      Expanded(child: _inlineSheetField(_invDateCtrl, isBold: true)),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                        TableRow(
                                          children: [
                                            const Padding(
                                              padding: EdgeInsets.symmetric(vertical: 4),
                                              child: Text('Bill to Party', textAlign: TextAlign.center, style: TextStyle(fontSize: 13)),
                                            ),
                                            Padding(
                                              padding: const EdgeInsets.symmetric(vertical: 4),
                                              child: Row(
                                                mainAxisAlignment: MainAxisAlignment.center,
                                                children: [
                                                  const Text('Delivery to Party', style: TextStyle(fontSize: 13)),
                                                  const SizedBox(width: 8),
                                                  InkWell(
                                                    onTap: () {
                                                      setState(() {
                                                        _delivNameCtrl.text = _billNameCtrl.text;
                                                        _delivAddrCtrl.text = _billAddrCtrl.text;
                                                        _delivCityCtrl.text = _billCityCtrl.text;
                                                        _delivStateCtrl.text = _billStateCtrl.text;
                                                        _delivCodeCtrl.text = _billCodeCtrl.text;
                                                      });
                                                    },
                                                    child: const Text('[Copy Bill To]', style: TextStyle(fontSize: 11, color: Colors.blue)),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                        TableRow(
                                          children: [
                                            Padding(
                                              padding: const EdgeInsets.all(6),
                                              child: _partyBlock(_billNameCtrl, _billAddrCtrl, _billCityCtrl, _billStateCtrl, _billCodeCtrl),
                                            ),
                                            Padding(
                                              padding: const EdgeInsets.all(6),
                                              child: _partyBlock(_delivNameCtrl, _delivAddrCtrl, _delivCityCtrl, _delivStateCtrl, _delivCodeCtrl),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    Table(
                                      border: const TableBorder(
                                        verticalInside: BorderSide(color: Colors.black, width: 1),
                                        bottom: BorderSide(color: Colors.black, width: 1),
                                      ),
                                      columnWidths: const {
                                        0: FixedColumnWidth(40),
                                        1: FlexColumnWidth(3.2),
                                        2: FixedColumnWidth(65),
                                        3: FixedColumnWidth(55),
                                        4: FixedColumnWidth(55),
                                        5: FixedColumnWidth(80),
                                        6: FixedColumnWidth(90),
                                        7: FixedColumnWidth(85),
                                        8: FixedColumnWidth(95),
                                        9: FixedColumnWidth(32),
                                      },
                                      children: [
                                        TableRow(
                                          decoration: const BoxDecoration(
                                            border: Border(bottom: BorderSide(color: Colors.black, width: 1)),
                                          ),
                                          children: [
                                            _th('Sl.\nNo.'),
                                            _th('Product\nDescription'),
                                            _th('HSN /\nSAC'),
                                            _th('Qty'),
                                            _th('GST'),
                                            _th('Rate'),
                                            _th('Gross\nAmount'),
                                            _th('Tax\nAmount'),
                                            _th('Total\nValue'),
                                            _th(''),
                                          ],
                                        ),
                                        ...List.generate(_items.length, (index) {
                                          final item = _items[index];
                                          return TableRow(
                                            key: ObjectKey(item),
                                            children: [
                                              _td('${index + 1}', align: TextAlign.center),
                                              _tdEditableText(item.productDescription, (val) {
                                                setState(() => item.productDescription = val);
                                              }),
                                              _tdEditableText(item.hsnSac, (val) {
                                                setState(() => item.hsnSac = val);
                                              }, align: TextAlign.center),
                                              _tdEditableText('${item.qty}', (val) {
                                                setState(() => item.qty = int.tryParse(val) ?? 0);
                                              }, align: TextAlign.center),
                                              _td('${item.gstPercent.toInt()}%', align: TextAlign.center),
                                              _tdEditableText(item.rate.toStringAsFixed(2), (val) {
                                                setState(() => item.rate = double.tryParse(val) ?? 0.0);
                                              }, align: TextAlign.right),
                                              _td(item.grossAmount.toStringAsFixed(2), align: TextAlign.right),
                                              _td(item.taxAmount.toStringAsFixed(2), align: TextAlign.right),
                                              _td(item.totalValue.toStringAsFixed(2), align: TextAlign.right),
                                              InkWell(
                                                onTap: () => setState(() => _items.removeAt(index)),
                                                child: const Padding(
                                                  padding: EdgeInsets.symmetric(vertical: 4),
                                                  child: Icon(Icons.close, size: 15, color: Colors.red),
                                                ),
                                              ),
                                            ],
                                          );
                                        }),
                                        TableRow(
                                          decoration: const BoxDecoration(
                                            border: Border(top: BorderSide(color: Colors.black, width: 1)),
                                          ),
                                          children: [
                                            const SizedBox(),
                                            _td('Total', align: TextAlign.center, isBold: true),
                                            const SizedBox(),
                                            _td('${inv.totalQty}', align: TextAlign.center, isBold: true),
                                            const SizedBox(),
                                            const SizedBox(),
                                            const SizedBox(),
                                            const SizedBox(),
                                            _td(inv.totalInvoiceValue.toStringAsFixed(2), align: TextAlign.right, isBold: true),
                                            const SizedBox(),
                                          ],
                                        ),
                                      ],
                                    ),
                                    Table(
                                      border: TableBorder.all(color: Colors.black, width: 1),
                                      columnWidths: const {
                                        0: FixedColumnWidth(80),
                                        1: FlexColumnWidth(1),
                                        2: FixedColumnWidth(75),
                                        3: FlexColumnWidth(1),
                                        4: FixedColumnWidth(75),
                                        5: FlexColumnWidth(1),
                                        6: FixedColumnWidth(85),
                                      },
                                      children: [
                                        TableRow(children: [
                                          const SizedBox(height: 22),
                                          _td('CGST 2.5%', align: TextAlign.center),
                                          _td(inv.cgst2_5.toStringAsFixed(2), align: TextAlign.right),
                                          _td('CGST 6%', align: TextAlign.center),
                                          _td(inv.cgst6.toStringAsFixed(2), align: TextAlign.right),
                                          _td('CGST 9%', align: TextAlign.center),
                                          _td(inv.cgst9.toStringAsFixed(2), align: TextAlign.right),
                                        ]),
                                        TableRow(children: [
                                          const SizedBox(height: 22),
                                          _td('SGST 2.5%', align: TextAlign.center),
                                          _td(inv.sgst2_5.toStringAsFixed(2), align: TextAlign.right),
                                          _td('SGST 6%', align: TextAlign.center),
                                          _td(inv.sgst6.toStringAsFixed(2), align: TextAlign.right),
                                          _td('SGST 9%', align: TextAlign.center),
                                          _td(inv.sgst9.toStringAsFixed(2), align: TextAlign.right),
                                        ]),
                                      ],
                                    ),
                                    Table(
                                      border: const TableBorder(
                                        verticalInside: BorderSide(color: Colors.black, width: 1),
                                      ),
                                      columnWidths: const {
                                        0: FlexColumnWidth(5),
                                        1: FlexColumnWidth(5),
                                      },
                                      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                                      children: [
                                        TableRow(
                                          children: [
                                            Padding(
                                              padding: const EdgeInsets.all(10),
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                                mainAxisAlignment: MainAxisAlignment.center,
                                                children: [
                                                  const Text(
                                                    'Total Invoice Amount in Words :',
                                                    textAlign: TextAlign.center,
                                                    style: TextStyle(fontSize: 13),
                                                  ),
                                                  const SizedBox(height: 6),
                                                  Text(
                                                    inv.amountInWords,
                                                    textAlign: TextAlign.center,
                                                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                                                  ),
                                                  const SizedBox(height: 12),
                                                  const Divider(color: Colors.black, thickness: 1, height: 1),
                                                  const SizedBox(height: 8),
                                                  const Text(
                                                    'Account Number - 7891041521\n'
                                                    'Account Name - SRI ANGALAMMAN TRADERS\n'
                                                    'Bank IFSC - IDIB000T041\n'
                                                    'Branch Name - TIRUPPUR',
                                                    textAlign: TextAlign.left,
                                                    style: TextStyle(
                                                      fontSize: 12.5,
                                                      fontWeight: FontWeight.bold,
                                                      height: 1.4,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Column(
                                              children: [
                                                _summaryRow('Total Tax Amount', inv.totalTaxAmount.toStringAsFixed(2)),
                                                _summaryRow('Total Gross Amount', inv.totalGrossAmount.toStringAsFixed(2)),
                                                _summaryRow('Total Invoice Value', inv.totalInvoiceValue.toStringAsFixed(2), isBold: true),
                                                _summaryRow('Roundoff Value', '${inv.roundoffValue}', isBold: true),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                                                  child: Column(
                                                    children: [
                                                      Text('For ${_shopNameCtrl.text}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                                      const SizedBox(height: 32),
                                                      const Text('Authorised Signatory', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _centeredHeaderField(
    TextEditingController ctrl, {
    double fontSize = 13,
    bool isBold = false,
    double letterSpacing = 0.0,
  }) {
    return TextField(
      controller: ctrl,
      textAlign: TextAlign.center,
      maxLines: null,
      minLines: 1,
      onChanged: (_) => setState(() {}),
      style: TextStyle(
        fontSize: fontSize,
        fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
        letterSpacing: letterSpacing,
        color: Colors.black,
      ),
      decoration: const InputDecoration(
        isDense: true,
        contentPadding: EdgeInsets.symmetric(vertical: 1, horizontal: 8),
        border: InputBorder.none,
      ),
    );
  }

  Widget _inlineAutoField(
    TextEditingController ctrl, {
    bool isBold = false,
    double fontSize = 13,
    double minWidth = 30,
    double maxWidth = 220,
  }) {
    final style = TextStyle(
      fontSize: fontSize,
      fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
      color: Colors.black,
    );
    final display = ctrl.text.isEmpty ? '   ' : ctrl.text;
    final tp = TextPainter(
      text: TextSpan(text: display, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    final width = (tp.width + 10).clamp(minWidth, maxWidth);

    return SizedBox(
      width: width,
      child: TextField(
        controller: ctrl,
        onChanged: (_) => setState(() {}),
        style: style,
        decoration: const InputDecoration(
          isDense: true,
          contentPadding: EdgeInsets.symmetric(vertical: 2, horizontal: 1),
          border: InputBorder.none,
        ),
      ),
    );
  }

  Widget _stateCodeRow(TextEditingController stateCtrl, TextEditingController codeCtrl) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('State : ', style: TextStyle(fontSize: 13)),
        _inlineAutoField(stateCtrl, isBold: true, fontSize: 13, minWidth: 45, maxWidth: 180),
        const SizedBox(width: 6),
        const Text('Code : ', style: TextStyle(fontSize: 13)),
        _inlineAutoField(codeCtrl, isBold: true, fontSize: 13, minWidth: 26, maxWidth: 70),
      ],
    );
  }

  Widget _partyBlock(
    TextEditingController nameCtrl,
    TextEditingController addrCtrl,
    TextEditingController cityCtrl,
    TextEditingController stateCtrl,
    TextEditingController codeCtrl,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(
              width: 65,
              child: Padding(
                padding: EdgeInsets.only(top: 2),
                child: Text('Name :', style: TextStyle(fontSize: 13)),
              ),
            ),
            Expanded(child: _inlineSheetField(nameCtrl, isBold: true)),
          ],
        ),
        const SizedBox(height: 2),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(
              width: 65,
              child: Padding(
                padding: EdgeInsets.only(top: 2),
                child: Text('Address :', style: TextStyle(fontSize: 13)),
              ),
            ),
            Expanded(child: _inlineSheetField(addrCtrl, isBold: true)),
          ],
        ),
        const SizedBox(height: 2),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(width: 65),
            Expanded(child: _inlineSheetField(cityCtrl, isBold: true)),
          ],
        ),
        const SizedBox(height: 6),
        _stateCodeRow(stateCtrl, codeCtrl),
      ],
    );
  }

  Widget _inlineSheetField(TextEditingController ctrl, {bool isBold = false}) {
    return TextField(
      controller: ctrl,
      maxLines: null,
      minLines: 1,
      keyboardType: TextInputType.multiline,
      onChanged: (_) => setState(() {}),
      style: TextStyle(
        fontSize: 13,
        fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
        color: Colors.black,
      ),
      decoration: const InputDecoration(
        isDense: true,
        contentPadding: EdgeInsets.symmetric(vertical: 2, horizontal: 4),
        border: InputBorder.none,
      ),
    );
  }

  Widget _th(String label) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
      ),
    );
  }

  Widget _td(String text, {TextAlign align = TextAlign.left, bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 6),
      child: Text(
        text,
        textAlign: align,
        style: TextStyle(fontSize: 13, fontWeight: isBold ? FontWeight.bold : FontWeight.normal),
      ),
    );
  }

  Widget _tdEditableText(String initialVal, ValueChanged<String> onChanged, {TextAlign align = TextAlign.left}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: TextFormField(
        initialValue: initialVal,
        maxLines: null,
        minLines: 1,
        textAlign: align,
        style: const TextStyle(fontSize: 13),
        decoration: const InputDecoration(
          isDense: true,
          contentPadding: EdgeInsets.symmetric(vertical: 3),
          border: InputBorder.none,
        ),
        onChanged: onChanged,
      ),
    );
  }

  Widget _summaryRow(String label, String value, {bool isBold = false}) {
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Colors.black, width: 1)),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 6),
              decoration: const BoxDecoration(
                border: Border(right: BorderSide(color: Colors.black, width: 1)),
              ),
              child: Text(label, style: TextStyle(fontSize: 13, fontWeight: isBold ? FontWeight.bold : FontWeight.normal)),
            ),
          ),
          Expanded(
            flex: 2,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 6),
              child: Text(
                value,
                textAlign: TextAlign.right,
                style: TextStyle(fontSize: 13, fontWeight: isBold ? FontWeight.bold : FontWeight.normal),
              ),
            ),
          ),
        ],
      ),
    );
  }
}