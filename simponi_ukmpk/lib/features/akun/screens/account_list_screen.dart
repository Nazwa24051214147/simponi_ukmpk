import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_state.dart';
import '../../../core/widgets/loading_indicator.dart';
import '../../../core/widgets/responsive_center.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../../data/services/account_service.dart';
import '../../auth/providers/auth_provider.dart';
import 'account_detail_screen.dart';
import 'account_form_screen.dart';

class AccountListScreen extends StatefulWidget {
  const AccountListScreen({super.key});

  @override
  State<AccountListScreen> createState() => _AccountListScreenState();
}

class _AccountListScreenState extends State<AccountListScreen> {
  final AccountService _accountService = AccountService();
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  static const int _perPage = 20;

  bool _isLoading = true;
  bool _isLoadingMore = false;
  String? _errorMessage;
  List<dynamic> _accounts = [];
  int _currentPage = 1;
  int _lastPage = 1;
  int _totalAccounts = 0;

  bool get _hasMore => _currentPage < _lastPage;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _fetchAccounts();
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 200) {
      _loadMoreAccounts();
    }
  }

  Future<void> _fetchAccounts([String? search]) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _currentPage = 1;
      _lastPage = 1;
    });

    try {
      final data = await _accountService.getAccounts(
        search: search,
        page: 1,
        perPage: _perPage,
      );
      final list = data['data'] as List<dynamic>? ?? [];
      final currentPage = data['current_page'] is int
          ? data['current_page'] as int
          : int.tryParse(data['current_page']?.toString() ?? '') ?? 1;
      final lastPage = data['last_page'] is int
          ? data['last_page'] as int
          : int.tryParse(data['last_page']?.toString() ?? '') ?? 1;
      final total = data['total'] is int
          ? data['total'] as int
          : int.tryParse(data['total']?.toString() ?? '') ?? list.length;

      if (mounted) {
        setState(() {
          _accounts = list;
          _currentPage = currentPage;
          _lastPage = lastPage;
          _totalAccounts = total;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString().replaceFirst('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loadMoreAccounts() async {
    if (_isLoading || _isLoadingMore || !_hasMore) return;

    setState(() => _isLoadingMore = true);

    try {
      final nextPage = _currentPage + 1;
      final data = await _accountService.getAccounts(
        search: _searchController.text,
        page: nextPage,
        perPage: _perPage,
      );
      final newItems = data['data'] as List<dynamic>? ?? [];
      final currentPage = data['current_page'] is int
          ? data['current_page'] as int
          : int.tryParse(data['current_page']?.toString() ?? '') ?? nextPage;
      final lastPage = data['last_page'] is int
          ? data['last_page'] as int
          : int.tryParse(data['last_page']?.toString() ?? '') ?? _lastPage;
      final total = data['total'] is int
          ? data['total'] as int
          : int.tryParse(data['total']?.toString() ?? '') ?? _totalAccounts;

      if (mounted) {
        final existingIds = _accounts
            .whereType<Map<String, dynamic>>()
            .map((a) => a['id'])
            .toSet();
        final filteredNew = newItems.where((item) {
          if (item is Map<String, dynamic>) {
            return !existingIds.contains(item['id']);
          }
          return true;
        }).toList();

        setState(() {
          _accounts = [..._accounts, ...filteredNew];
          _currentPage = currentPage;
          _lastPage = lastPage;
          _totalAccounts = total;
          _isLoadingMore = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingMore = false);
      }
    }
  }

  Future<void> _showImportCsvDialog() async {
    PlatformFile? pickedFile;
    bool isUploading = false;
    bool isDownloadingTemplate = false;
    String? errorMsg;
    Map<String, dynamic>? importResult;

    const csvTemplate =
        'name,email,nim,role,division,position,generation,phone,status,is_active,password';

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final importedList =
                (importResult?['imported'] as List<dynamic>?) ?? [];
            final errorList =
                (importResult?['errors'] as List<dynamic>?) ?? [];
            final importedCount = importResult?['imported_count'] ?? 0;
            final skippedCount = importResult?['skipped_count'] ?? 0;

            return AlertDialog(
              title: const Row(
                children: [
                  Icon(Icons.upload_file_outlined, color: AppTheme.teal),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Import Akun Anggota (CSV)',
                      style: TextStyle(fontSize: 17),
                    ),
                  ),
                ],
              ),
              content: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3F8FF),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: AppTheme.teal.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Format Kolom CSV:',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.deepNavy,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const SelectableText(
                              csvTemplate,
                              style: TextStyle(
                                fontSize: 11,
                                fontFamily: 'monospace',
                                color: AppTheme.deepNavy,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Wajib: name, email, nim, role (admin/pengurus/anggota), '
                              'division (nama/ID divisi), position, generation.\n'
                              'Opsional: phone, status (Active/Inactive), is_active (1/0), password.',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppTheme.deepNavy,
                                height: 1.35,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              alignment: WrapAlignment.end,
                              spacing: 4,
                              runSpacing: 4,
                              children: [
                                TextButton.icon(
                                  icon: isDownloadingTemplate
                                      ? const SizedBox(
                                          width: 14,
                                          height: 14,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.download_outlined,
                                          size: 15,
                                        ),
                                  label: Text(
                                    isDownloadingTemplate
                                        ? 'Mengunduh...'
                                        : 'Unduh Template CSV',
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                  style: TextButton.styleFrom(
                                    foregroundColor: AppTheme.teal,
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  onPressed: isDownloadingTemplate || isUploading
                                      ? null
                                      : () async {
                                          setDialogState(() {
                                            isDownloadingTemplate = true;
                                            errorMsg = null;
                                          });
                                          try {
                                            final bytes = await _accountService
                                                .downloadCsvTemplate();
                                            final savedPath =
                                                await FilePicker.saveFile(
                                              dialogTitle:
                                                  'Simpan Template CSV Anggota',
                                              fileName:
                                                  'template_import_anggota_ukmpk.csv',
                                              type: FileType.custom,
                                              allowedExtensions: ['csv'],
                                              bytes: Uint8List.fromList(bytes),
                                            );
                                            if (!mounted) return;
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  savedPath != null &&
                                                          savedPath.isNotEmpty
                                                      ? 'Template CSV disimpan ke $savedPath'
                                                      : 'Template CSV berhasil diunduh.',
                                                ),
                                                backgroundColor: AppTheme.teal,
                                              ),
                                            );
                                          } catch (e) {
                                            setDialogState(() {
                                              errorMsg = e
                                                  .toString()
                                                  .replaceFirst(
                                                    'Exception: ',
                                                    '',
                                                  );
                                            });
                                          } finally {
                                            setDialogState(() {
                                              isDownloadingTemplate = false;
                                            });
                                          }
                                        },
                                ),
                                TextButton.icon(
                                  icon: const Icon(Icons.copy, size: 14),
                                  label: const Text(
                                    'Salin Header CSV',
                                    style: TextStyle(fontSize: 11),
                                  ),
                                  style: TextButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  onPressed: () {
                                    Clipboard.setData(
                                      const ClipboardData(text: csvTemplate),
                                    );
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Header CSV disalin ke clipboard.',
                                        ),
                                        duration: Duration(seconds: 2),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.attach_file),
                        label: Text(
                          pickedFile != null
                              ? pickedFile!.name
                              : 'Pilih Berkas CSV (.csv)',
                          overflow: TextOverflow.ellipsis,
                        ),
                        onPressed: isUploading
                            ? null
                            : () async {
                                final result = await FilePicker.pickFiles(
                                  type: FileType.custom,
                                  allowedExtensions: ['csv', 'txt'],
                                  withData: true,
                                );
                                if (result != null && result.files.isNotEmpty) {
                                  setDialogState(() {
                                    pickedFile = result.files.first;
                                    errorMsg = null;
                                    importResult = null;
                                  });
                                }
                              },
                      ),
                      if (errorMsg != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          errorMsg!,
                          style: const TextStyle(
                            color: Colors.red,
                            fontSize: 12,
                          ),
                        ),
                      ],
                      if (importResult != null) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.green.shade50,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.green.shade200),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Hasil Import: $importedCount berhasil, $skippedCount dilewati',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  color: Colors.green.shade900,
                                ),
                              ),
                              if (importedList.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                const Text(
                                  'Akun baru & password sementara:',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.deepNavy,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                ...importedList.take(15).map((item) {
                                  final m = item as Map<String, dynamic>;
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 3),
                                    child: SelectableText(
                                      '• ${m['name']} (${m['role']}) | ${m['email']} | Pass: ${m['temporary_password']}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppTheme.deepNavy,
                                      ),
                                    ),
                                  );
                                }),
                                if (importedList.length > 15)
                                  Text(
                                    '... dan ${importedList.length - 15} akun lainnya.',
                                    style: const TextStyle(fontSize: 11),
                                  ),
                              ],
                              if (errorList.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  'Baris dilewati / duplikat:',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.red.shade800,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                ...errorList.take(15).map((err) {
                                  final e = err as Map<String, dynamic>;
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 3),
                                    child: Text(
                                      '• Baris ${e['row']}: ${e['message']}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.red.shade800,
                                      ),
                                    ),
                                  );
                                }),
                                if (errorList.length > 15)
                                  Text(
                                    '... dan ${errorList.length - 15} baris error lainnya.',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.red.shade800,
                                    ),
                                  ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isUploading
                      ? null
                      : () => Navigator.of(dialogCtx).pop(),
                  child: Text(importResult != null ? 'Tutup' : 'Batal'),
                ),
                if (importResult == null)
                  ElevatedButton.icon(
                    icon: isUploading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.cloud_upload_outlined, size: 18),
                    label: Text(isUploading ? 'Mengimpor...' : 'Import CSV'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.teal,
                    ),
                    onPressed: isUploading
                        ? null
                        : () async {
                            if (pickedFile == null) {
                              setDialogState(() {
                                errorMsg = 'Pilih berkas CSV terlebih dahulu.';
                              });
                              return;
                            }
                            setDialogState(() {
                              isUploading = true;
                              errorMsg = null;
                            });
                            try {
                              final data =
                                  await _accountService.importAccountsCsv(
                                filePath: pickedFile!.path,
                                fileBytes: pickedFile!.bytes,
                                fileName: pickedFile!.name,
                              );
                              setDialogState(() {
                                isUploading = false;
                                importResult = data;
                              });
                              if ((data['imported_count'] as int? ?? 0) > 0 &&
                                  mounted) {
                                _fetchAccounts(_searchController.text);
                              }
                            } catch (e) {
                              setDialogState(() {
                                isUploading = false;
                                errorMsg = e
                                    .toString()
                                    .replaceFirst('Exception: ', '');
                              });
                            }
                          },
                  ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final isAdmin = auth.user?.isAdmin ?? false;

    return Scaffold(
      appBar: AppBar(
        title: Text(isAdmin ? 'Kelola Akun Anggota' : 'Direktori Anggota UKMPK'),
        actions: [
          if (isAdmin)
            IconButton(
              icon: const Icon(Icons.upload_file_outlined),
              tooltip: 'Import CSV Anggota',
              onPressed: _showImportCsvDialog,
            ),
        ],
      ),
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(
              onPressed: () async {
                final created = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(builder: (_) => const AccountFormScreen()),
                );
                if (created == true && mounted) {
                  _fetchAccounts(_searchController.text);
                }
              },
              backgroundColor: AppTheme.deepNavy,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text('Tambah Akun'),
            )
          : null,
      body: ResponsiveCenter(
        maxWidth: 1000,
        child: Column(
          children: [
            // Search Bar
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: TextField(
                controller: _searchController,
                textInputAction: TextInputAction.search,
                onSubmitted: (val) => _fetchAccounts(val),
                decoration: InputDecoration(
                  hintText: 'Cari nama, email, atau NIM...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _searchController.clear();
                            _fetchAccounts();
                          },
                        )
                      : null,
                ),
              ),
            ),

            // Content
            Expanded(
              child: _buildContent(isAdmin),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(bool isAdmin) {
    if (_isLoading) {
      return const LoadingIndicator(message: 'Memuat data akun...');
    }

    if (_errorMessage != null) {
      return ErrorStateWidget(
        message: _errorMessage!,
        onRetry: () => _fetchAccounts(_searchController.text),
      );
    }

    if (_accounts.isEmpty) {
      return const EmptyStateWidget(
        message: 'Tidak ada data akun yang ditemukan.',
        icon: Icons.people_outline,
      );
    }

    return RefreshIndicator(
      onRefresh: () => _fetchAccounts(_searchController.text),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16.0, 0, 16.0, 8.0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Menampilkan ${_accounts.length} dari $_totalAccounts akun',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.deepNavy,
                ),
              ),
            ),
          ),
          Expanded(
            child: ListView.separated(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(
                left: 16.0,
                right: 16.0,
                top: 4.0,
                bottom: 80.0,
              ),
              itemCount: _accounts.length + ((_hasMore || _isLoadingMore) ? 1 : 0),
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                if (index >= _accounts.length) {
                  if (_isLoadingMore) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Center(
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    );
                  }
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Center(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.expand_more, size: 18),
                        label: Text(
                          'Muat Lebih Banyak (${_accounts.length}/$_totalAccounts)',
                        ),
                        onPressed: _loadMoreAccounts,
                      ),
                    ),
                  );
                }

                final account = _accounts[index] as Map<String, dynamic>;
          final name = account['name']?.toString() ?? '-';
          final email = account['email']?.toString() ?? '-';
          final isActive = account['is_active'] == true || account['is_active'] == 1;
          final member = account['member'] as Map<String, dynamic>?;
          final nim = member?['nim']?.toString() ?? '';
          final position = member?['position']?.toString() ?? '';
          final roles = (account['roles'] as List<dynamic>?)
                  ?.map((r) => r is Map ? r['name'] : r.toString())
                  .join(', ') ??
              'anggota';

          return Card(
            elevation: 1,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () async {
                final id = account['id'] is int
                    ? account['id'] as int
                    : int.parse(account['id'].toString());
                final result = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) => AccountDetailScreen(
                      accountId: id,
                      initialData: account,
                    ),
                  ),
                );
                if (result == true && mounted) {
                  _fetchAccounts(_searchController.text);
                }
              },
              child: Padding(
                padding: const EdgeInsets.all(14.0),
                child: Row(
                  children: [
                    UserAvatar(
                      size: 42,
                      isCurrentUser: context.read<AuthProvider>().user?.id !=
                              null &&
                          context.read<AuthProvider>().user!.id ==
                              (account['id'] is int
                                  ? account['id'] as int
                                  : int.tryParse(
                                      account['id']?.toString() ?? '',
                                    )),
                      userId: account['id'] is int
                          ? account['id'] as int
                          : int.tryParse(account['id']?.toString() ?? ''),
                      profilePhotoPath: account['profile_photo']?.toString(),
                      backgroundColor: isActive ? AppTheme.teal : Colors.grey,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  name,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.deepNavy,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: isActive
                                      ? Colors.green.shade50
                                      : Colors.red.shade50,
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(
                                    color: isActive ? Colors.green : Colors.red,
                                    width: 0.8,
                                  ),
                                ),
                                child: Text(
                                  isActive ? 'Aktif' : 'Nonaktif',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: isActive
                                        ? Colors.green.shade800
                                        : Colors.red.shade800,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            email,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.deepNavy,
                            ),
                          ),
                          if (nim.isNotEmpty || position.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              [
                                if (nim.isNotEmpty) 'NIM: $nim',
                                if (position.isNotEmpty) position,
                                'Role: $roles',
                              ].join('  '),
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppTheme.teal,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right,
                      size: 20,
                      color: AppTheme.deepNavy,
                    ),
                  ],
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
}

