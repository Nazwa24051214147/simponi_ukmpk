import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/loading_indicator.dart';
import '../../../core/widgets/responsive_center.dart';
import '../../../data/models/material_document_model.dart';
import '../../../data/models/program_model.dart';
import '../../../data/services/material_document_service.dart';
import '../../../data/services/program_service.dart';
import '../../auth/providers/auth_provider.dart';

String _formatBytes(int bytes) {
  if (bytes <= 0) return '0 B';
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).toStringAsFixed(1)} KB';
  }
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

String _fmtDate(String? d) {
  if (d == null || d.isEmpty) return '-';
  try {
    final dt = DateTime.parse(d);
    const months = [
      '', 'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agt', 'Sep', 'Okt', 'Nov', 'Des'
    ];
    return '${dt.day} ${months[dt.month]} ${dt.year}';
  } catch (_) {
    return d;
  }
}

class MateriScreen extends StatefulWidget {
  final int? initialProgramId;
  final String? initialProgramName;

  const MateriScreen({
    super.key,
    this.initialProgramId,
    this.initialProgramName,
  });

  @override
  State<MateriScreen> createState() => _MateriScreenState();
}

class _MateriScreenState extends State<MateriScreen>
    with SingleTickerProviderStateMixin {
  final MaterialDocumentService _service = MaterialDocumentService();
  final ProgramService _programService = ProgramService();

  late TabController _tabController;

  List<ProgramModel> _programs = [];
  int? _selectedProgramId;

  // Materi state
  List<MaterialModel> _materials = [];
  bool _loadingMaterials = true;
  String? _errorMaterials;

  // Dokumen state
  List<DocumentModel> _documents = [];
  bool _loadingDocuments = true;
  String? _errorDocuments;

  final TextEditingController _searchCtrl = TextEditingController();
  String _selectedCategory = 'Semua';

  final List<String> _categories = [
    'Semua',
    'Proposal',
    'LPJ',
    'Surat',
    'Anggaran',
    'Notulensi',
    'Lainnya',
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _selectedProgramId = widget.initialProgramId;
    _initData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _initData() async {
    try {
      final prokers = await _programService.getPrograms();
      if (mounted) setState(() => _programs = prokers);
    } catch (_) {}
    _fetchMaterials();
    _fetchDocuments();
  }

  Future<void> _fetchMaterials() async {
    setState(() {
      _loadingMaterials = true;
      _errorMaterials = null;
    });

    try {
      final list = await _service.getMaterials(
        programId: _selectedProgramId,
        search: _searchCtrl.text.trim().isNotEmpty ? _searchCtrl.text.trim() : null,
      );
      if (mounted) {
        setState(() {
          _materials = list;
          _loadingMaterials = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loadingMaterials = false;
          _errorMaterials = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  Future<void> _fetchDocuments() async {
    setState(() {
      _loadingDocuments = true;
      _errorDocuments = null;
    });

    try {
      final list = await _service.getDocuments(
        programId: _selectedProgramId,
        category: _selectedCategory,
        search: _searchCtrl.text.trim().isNotEmpty ? _searchCtrl.text.trim() : null,
      );
      if (mounted) {
        setState(() {
          _documents = list;
          _loadingDocuments = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loadingDocuments = false;
          _errorDocuments = e.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  bool _canManageProgram(int programId, AuthProvider auth) {
    final user = auth.user;
    if (user == null) return false;
    if (user.isAdmin) return true;

    ProgramModel? program;
    try {
      program = _programs.firstWhere((p) => p.id == programId);
    } catch (_) {
      program = null;
    }

    if (user.isPengurus && program != null) {
      return user.member?.divisionId != null &&
          user.member?.divisionId == program.divisionId;
    }

    return false;
  }

  // --------------------------------------------------------------------------
  // DIALOG UPLOAD MATERI
  // --------------------------------------------------------------------------
  Future<void> _showUploadMaterialDialog() async {
    final auth = context.read<AuthProvider>();
    int? targetProgramId = _selectedProgramId;

    if (targetProgramId == null) {
      final manageable = _programs.where((p) => _canManageProgram(p.id, auth)).toList();
      targetProgramId = manageable.isNotEmpty ? manageable.first.id : (_programs.isNotEmpty ? _programs.first.id : null);
    }

    if (targetProgramId == null) {
      _snack('Belum ada program kerja yang tersedia untuk upload.', isError: true);
      return;
    }

    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    PlatformFile? pickedFile;
    bool isSubmitting = false;
    String? formError;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: const Text('Unggah Materi Kegiatan'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Program picker jika belum terpilih
                  if (widget.initialProgramId == null) ...[
                    DropdownButtonFormField<int>(
                      initialValue: targetProgramId,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Program Kerja *'),
                      items: _programs
                          .where((p) => _canManageProgram(p.id, auth))
                          .map((p) => DropdownMenuItem(
                                value: p.id,
                                child: Text(p.name, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                              ))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) setDialogState(() => targetProgramId = val);
                      },
                    ),
                    const SizedBox(height: 12),
                  ],

                  // Tombol pilih file
                  OutlinedButton.icon(
                    icon: Icon(pickedFile != null ? Icons.check_circle : Icons.upload_file,
                        color: pickedFile != null ? Colors.green : AppTheme.deepNavy),
                    label: Text(
                      pickedFile != null ? pickedFile!.name : 'Pilih Berkas File *',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: pickedFile != null ? Colors.green[800] : AppTheme.deepNavy),
                    ),
                    onPressed: isSubmitting
                        ? null
                        : () async {
                            final result = await FilePicker.pickFiles(
                              type: FileType.custom,
                              allowedExtensions: ['pdf', 'doc', 'docx', 'ppt', 'pptx', 'xls', 'xlsx', 'zip', 'png', 'jpg'],
                            );
                            if (result != null && result.files.isNotEmpty) {
                              final file = result.files.first;
                              if (file.size > 10 * 1024 * 1024) {
                                setDialogState(() => formError = 'Berkas melebihi batas maksimum 10 MB.');
                                return;
                              }
                              setDialogState(() {
                                pickedFile = file;
                                if (titleCtrl.text.trim().isEmpty) {
                                  titleCtrl.text = pickedFile!.name.split('.').first;
                                }
                              });
                              setDialogState(() {
                                pickedFile = result.files.first;
                                if (titleCtrl.text.trim().isEmpty) {
                                  titleCtrl.text = pickedFile!.name.split('.').first;
                                }
                              });
                            }
                          },
                  ),
                  if (pickedFile != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Ukuran: ${_formatBytes(pickedFile!.size)}',
                      style: TextStyle(fontSize: 11, color: Colors.white70),
                    ),
                  ],
                  const SizedBox(height: 12),

                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(labelText: 'Judul Materi *', hintText: 'Misal: Modul Pertolongan Pertama'),
                  ),
                  const SizedBox(height: 12),

                  TextField(
                    controller: descCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'Deskripsi / Catatan (Opsional)'),
                  ),

                  if (formError != null) ...[
                    const SizedBox(height: 10),
                    Text(formError!, style: const TextStyle(color: Colors.red, fontSize: 12)),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: isSubmitting ? null : () => Navigator.of(dialogCtx).pop(),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                onPressed: isSubmitting
                    ? null
                    : () async {
                        if (pickedFile == null) {
                          setDialogState(() => formError = 'Pilih berkas file terlebih dahulu.');
                          return;
                        }
                        if (titleCtrl.text.trim().isEmpty) {
                          setDialogState(() => formError = 'Judul materi wajib diisi.');
                          return;
                        }

                        setDialogState(() {
                          isSubmitting = true;
                          formError = null;
                        });

                        try {
                          await _service.uploadMaterial(
                            programId: targetProgramId!,
                            title: titleCtrl.text.trim(),
                            description: descCtrl.text.trim(),
                            filePath: pickedFile!.path,
                            fileBytes: pickedFile!.bytes,
                            fileName: pickedFile!.name,
                          );
                          if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
                          _snack('Materi berhasil diunggah! ✅');
                          _fetchMaterials();
                        } catch (e) {
                          setDialogState(() {
                            isSubmitting = false;
                            formError = e.toString().replaceFirst('Exception: ', '');
                          });
                        }
                      },
                child: isSubmitting
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Unggah'),
              ),
            ],
          );
        },
      ),
    );
  }

  // --------------------------------------------------------------------------
  // DIALOG UPLOAD DOKUMEN PROKER
  // --------------------------------------------------------------------------
  Future<void> _showUploadDocumentDialog() async {
    final auth = context.read<AuthProvider>();
    int? targetProgramId = _selectedProgramId;

    if (targetProgramId == null) {
      final manageable = _programs.where((p) => _canManageProgram(p.id, auth)).toList();
      targetProgramId = manageable.isNotEmpty ? manageable.first.id : (_programs.isNotEmpty ? _programs.first.id : null);
    }

    if (targetProgramId == null) {
      _snack('Belum ada program kerja yang tersedia untuk upload.', isError: true);
      return;
    }

    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String category = 'Proposal';
    String visibility = 'Public';
    PlatformFile? pickedFile;
    bool isSubmitting = false;
    String? formError;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: const Text('Unggah Dokumen Proker'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.initialProgramId == null) ...[
                    DropdownButtonFormField<int>(
                      initialValue: targetProgramId,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Program Kerja *'),
                      items: _programs
                          .where((p) => _canManageProgram(p.id, auth))
                          .map((p) => DropdownMenuItem(
                                value: p.id,
                                child: Text(p.name, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                              ))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) setDialogState(() => targetProgramId = val);
                      },
                    ),
                    const SizedBox(height: 12),
                  ],

                  // Tombol pilih file
                  OutlinedButton.icon(
                    icon: Icon(pickedFile != null ? Icons.check_circle : Icons.upload_file,
                        color: pickedFile != null ? Colors.green : AppTheme.deepNavy),
                    label: Text(
                      pickedFile != null ? pickedFile!.name : 'Pilih Berkas Dokumen *',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: pickedFile != null ? Colors.green[800] : AppTheme.deepNavy),
                    ),
                    onPressed: isSubmitting
                        ? null
                        : () async {
                            final result = await FilePicker.pickFiles(
                              type: FileType.custom,
                              allowedExtensions: ['pdf', 'doc', 'docx', 'xls', 'xlsx', 'zip'],
                            );
                            if (result != null && result.files.isNotEmpty) {
                              final file = result.files.first;
                              if (file.size > 10 * 1024 * 1024) {
                                setDialogState(() => formError = 'Berkas melebihi batas maksimum 10 MB.');
                                return;
                              }
                              setDialogState(() {
                                pickedFile = file;
                                if (titleCtrl.text.trim().isEmpty) {
                                  titleCtrl.text = pickedFile!.name.split('.').first;
                                }
                              });
                              setDialogState(() {
                                pickedFile = result.files.first;
                                if (titleCtrl.text.trim().isEmpty) {
                                  titleCtrl.text = pickedFile!.name.split('.').first;
                                }
                              });
                            }
                          },
                  ),
                  if (pickedFile != null) ...[
                    const SizedBox(height: 4),
                    Text('Ukuran: ${_formatBytes(pickedFile!.size)}', style: TextStyle(fontSize: 11, color: Colors.grey[600])),
                  ],
                  const SizedBox(height: 12),

                  TextField(
                    controller: titleCtrl,
                    decoration: const InputDecoration(labelText: 'Judul Dokumen *', hintText: 'Misal: Proposal Kegiatan Final'),
                  ),
                  const SizedBox(height: 12),

                  // Kategori
                  DropdownButtonFormField<String>(
                    initialValue: category,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Kategori Dokumen *'),
                    items: const [
                      DropdownMenuItem(value: 'Proposal', child: Text('Proposal')),
                      DropdownMenuItem(value: 'LPJ', child: Text('LPJ (Laporan Pertanggungjawaban)')),
                      DropdownMenuItem(value: 'Surat', child: Text('Surat Menyurat')),
                      DropdownMenuItem(value: 'Anggaran', child: Text('RAB / Anggaran')),
                      DropdownMenuItem(value: 'Notulensi', child: Text('Notulensi Rapat')),
                      DropdownMenuItem(value: 'Lainnya', child: Text('Lainnya')),
                    ],
                    onChanged: (val) {
                      if (val != null) setDialogState(() => category = val);
                    },
                  ),
                  const SizedBox(height: 12),

                  // Visibilitas
                  DropdownButtonFormField<String>(
                    initialValue: visibility,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Visibilitas Akses *'),
                    items: const [
                      DropdownMenuItem(value: 'Public', child: Text('Publik (Semua anggota proker)')),
                      DropdownMenuItem(value: 'Panitia', child: Text('Panitia (Seluruh panitia proker)')),
                      DropdownMenuItem(value: 'Restricted', child: Text('Terbatas (Pengurus & PIC saja)')),
                    ],
                    onChanged: (val) {
                      if (val != null) setDialogState(() => visibility = val);
                    },
                  ),
                  const SizedBox(height: 12),

                  TextField(
                    controller: descCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'Keterangan (Opsional)'),
                  ),

                  if (formError != null) ...[
                    const SizedBox(height: 10),
                    Text(formError!, style: const TextStyle(color: Colors.red, fontSize: 12)),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: isSubmitting ? null : () => Navigator.of(dialogCtx).pop(),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                onPressed: isSubmitting
                    ? null
                    : () async {
                        if (pickedFile == null) {
                          setDialogState(() => formError = 'Pilih berkas file terlebih dahulu.');
                          return;
                        }
                        if (titleCtrl.text.trim().isEmpty) {
                          setDialogState(() => formError = 'Judul dokumen wajib diisi.');
                          return;
                        }

                        setDialogState(() {
                          isSubmitting = true;
                          formError = null;
                        });

                        try {
                          await _service.uploadDocument(
                            programId: targetProgramId!,
                            title: titleCtrl.text.trim(),
                            description: descCtrl.text.trim(),
                            category: category,
                            visibility: visibility,
                            filePath: pickedFile!.path,
                            fileBytes: pickedFile!.bytes,
                            fileName: pickedFile!.name,
                          );
                          if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
                          _snack('Dokumen berhasil diunggah! ✅');
                          _fetchDocuments();
                        } catch (e) {
                          setDialogState(() {
                            isSubmitting = false;
                            formError = e.toString().replaceFirst('Exception: ', '');
                          });
                        }
                      },
                child: isSubmitting
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Unggah'),
              ),
            ],
          );
        },
      ),
    );
  }

  // --------------------------------------------------------------------------
  // HAPUS MATERI & DOKUMEN
  // --------------------------------------------------------------------------
  Future<void> _handleDeleteMaterial(MaterialModel m) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Materi Kegiatan'),
        content: Text('Apakah Anda yakin ingin menghapus "${m.title}"? Berkas file fisik juga akan dihapus.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.softTerracotta),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _service.deleteMaterial(programId: m.programId, materialId: m.id);
      _snack('Materi berhasil dihapus.');
      _fetchMaterials();
    } catch (e) {
      _snack(e.toString().replaceFirst('Exception: ', ''), isError: true);
    }
  }

  Future<void> _handleDeleteDocument(DocumentModel d) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Dokumen Proker'),
        content: Text('Apakah Anda yakin ingin menghapus "${d.title}"? Berkas file fisik juga akan dihapus.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Batal')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.softTerracotta),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _service.deleteDocument(programId: d.programId, documentId: d.id);
      _snack('Dokumen berhasil dihapus.');
      _fetchDocuments();
    } catch (e) {
      _snack(e.toString().replaceFirst('Exception: ', ''), isError: true);
    }
  }

  // --------------------------------------------------------------------------
  // UNDUH BERKAS
  // --------------------------------------------------------------------------
  Future<void> _handleDownloadMaterial(MaterialModel m) async {
    _snack('Mengunduh ${m.fileName}...');
    try {
      final bytes = await _service.downloadMaterialBytes(m.programId, m.id);
      _snack('Berkas ${m.fileName} berhasil diunduh (${_formatBytes(bytes.length)})! ✅');
    } catch (e) {
      _snack('Gagal mengunduh: ${e.toString().replaceFirst('Exception: ', '')}', isError: true);
    }
  }

  Future<void> _handleDownloadDocument(DocumentModel d) async {
    _snack('Mengunduh ${d.fileName}...');
    try {
      final bytes = await _service.downloadDocumentBytes(d.programId, d.id);
      _snack('Berkas ${d.fileName} berhasil diunduh (${_formatBytes(bytes.length)})! ✅');
    } catch (e) {
      _snack('Gagal mengunduh: ${e.toString().replaceFirst('Exception: ', '')}', isError: true);
    }
  }

  void _snack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: isError ? Colors.red[700] : Colors.green[700],
    ));
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final canManageAny = auth.user?.isAdmin == true ||
        _programs.any((p) => _canManageProgram(p.id, auth));

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.initialProgramName != null
            ? 'Materi & Dokumen: ${widget.initialProgramName}'
            : 'Materi & Dokumen Proker'),
        actions: [
          if (canManageAny)
            PopupMenuButton<String>(
              icon: const Icon(Icons.add_circle_outline),
              tooltip: 'Unggah Berkas Baru',
              onSelected: (val) {
                if (val == 'materi') {
                  _showUploadMaterialDialog();
                } else {
                  _showUploadDocumentDialog();
                }
              },
              itemBuilder: (ctx) => [
                const PopupMenuItem(
                  value: 'materi',
                  child: Row(
                    children: [
                      Icon(Icons.slideshow, size: 20, color: AppTheme.teal),
                      SizedBox(width: 8),
                      Text('Unggah Materi Kegiatan'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'dokumen',
                  child: Row(
                    children: [
                      Icon(Icons.description, size: 20, color: AppTheme.deepNavy),
                      SizedBox(width: 8),
                      Text('Unggah Dokumen Administrasi'),
                    ],
                  ),
                ),
              ],
            ),
        ],
        bottom: TabBar(
          controller: _tabController,

          // Warna teks dan ikon
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,

          // Garis indikator tab aktif
          indicatorColor: Colors.white,
          indicatorWeight: 3,
          indicatorSize: TabBarIndicatorSize.tab,

          tabs: [
            Tab(
              icon: const Icon(Icons.slideshow_outlined),
              text: 'Materi (${_materials.length})',
            ),
            Tab(
              icon: const Icon(Icons.folder_outlined),
              text: 'Dokumen (${_documents.length})',
            ),
          ],
        ),
      ),
      body: ResponsiveCenter(
        maxWidth: 1000,
        child: Column(
          children: [
            // Filter Bar
            _buildFilterBar(),

            // Konten Tabs
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildMaterialsTab(auth),
                  _buildDocumentsTab(auth),
                ],
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: canManageAny
          ? FloatingActionButton.extended(
              backgroundColor: AppTheme.deepNavy,
              icon: const Icon(Icons.upload_file, color: Colors.white),
              label: Text(
                _tabController.index == 0 ? 'Upload Materi' : 'Upload Dokumen',
                style: const TextStyle(color: Colors.white),
              ),
              onPressed: () {
                if (_tabController.index == 0) {
                  _showUploadMaterialDialog();
                } else {
                  _showUploadDocumentDialog();
                }
              },
            )
          : null,
    );
  }

  Widget _buildFilterBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          // Filter Proker jika tidak diinisiasi dari detail proker tertentu
          if (widget.initialProgramId == null && _programs.isNotEmpty) ...[
            DropdownButtonFormField<int?>(
              key: ValueKey('filter_program_materi_${_programs.length}'),
              initialValue: _selectedProgramId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Filter Program Kerja',
                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
              items: [
                const DropdownMenuItem<int?>(
                  value: null,
                  child: Text('Seluruh Program Kerja (Sesuai Akses)'),
                ),
                ..._programs.map(
                  (p) => DropdownMenuItem<int?>(
                    value: p.id,
                    child: Text('${p.name} (${p.divisionName})', overflow: TextOverflow.ellipsis),
                  ),
                ),
              ],
              onChanged: (val) {
                setState(() => _selectedProgramId = val);
                _fetchMaterials();
                _fetchDocuments();
              },
            ),
            const SizedBox(height: 8),
          ],

          // Search Field
          TextField(
            controller: _searchCtrl,
            decoration: InputDecoration(
              hintText: 'Cari judul file / program kerja...',
              prefixIcon: const Icon(Icons.search, size: 20),
              suffixIcon: _searchCtrl.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear, size: 18),
                      onPressed: () {
                        _searchCtrl.clear();
                        _fetchMaterials();
                        _fetchDocuments();
                      },
                    )
                  : null,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
            onSubmitted: (_) {
              _fetchMaterials();
              _fetchDocuments();
            },
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------------------------------
  // TAB MATERI
  // --------------------------------------------------------------------------
  Widget _buildMaterialsTab(AuthProvider auth) {
    if (_loadingMaterials) {
      return const Center(child: LoadingIndicator());
    }

    if (_errorMaterials != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(_errorMaterials!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              ElevatedButton(onPressed: _fetchMaterials, child: const Text('Coba Lagi')),
            ],
          ),
        ),
      );
    }

    if (_materials.isEmpty) {
      return RefreshIndicator(
        onRefresh: _fetchMaterials,
        child: ListView(
          children: const [
            SizedBox(height: 60),
            EmptyStateWidget(
              message: 'Belum ada materi kegiatan yang diunggah.',
              icon: Icons.slideshow_outlined,
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _fetchMaterials,
      child: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: _materials.length,
        itemBuilder: (ctx, i) => _buildMaterialCard(_materials[i], auth),
      ),
    );
  }

  Widget _buildMaterialCard(MaterialModel m, AuthProvider auth) {
    final canManage = _canManageProgram(m.programId, auth) || (auth.user?.id == m.uploadedBy);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Ikon ekstensi file
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: m.fileIconColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(m.fileIcon, color: m.fileIconColor, size: 28),
            ),
            const SizedBox(width: 12),

            // Detail teks
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    m.title,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppTheme.deepNavy),
                  ),
                  if (m.description?.isNotEmpty == true) ...[
                    const SizedBox(height: 3),
                    Text(m.description!, style: TextStyle(fontSize: 12, color: Colors.grey[700])),
                  ],
                  const SizedBox(height: 6),

                  // Info proker & ukuran
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${m.programName ?? '-'} · ${m.formattedFileSize}',
                          style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Diunggah oleh ${m.uploaderName} · ${_fmtDate(m.createdAt)}',
                    style: TextStyle(fontSize: 10, color: Colors.grey[500]),
                  ),
                  const SizedBox(height: 8),

                  // Tombol Unduh & Hapus
                  Row(
                    children: [
                      OutlinedButton.icon(
                        icon: const Icon(Icons.download, size: 14),
                        label: const Text('Unduh Berkas', style: TextStyle(fontSize: 11)),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.deepNavy,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () => _handleDownloadMaterial(m),
                      ),
                      if (canManage) ...[
                        const SizedBox(width: 8),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, size: 18, color: AppTheme.softTerracotta),
                          tooltip: 'Hapus Materi',
                          onPressed: () => _handleDeleteMaterial(m),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------------------------------
  // TAB DOKUMEN PROKER
  // --------------------------------------------------------------------------
  Widget _buildDocumentsTab(AuthProvider auth) {
    return Column(
      children: [
        // Horizontal category chips
        Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _categories.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (ctx, i) {
              final cat = _categories[i];
              final isSel = _selectedCategory == cat;
              return ChoiceChip(
                label: Text(cat, style: TextStyle(fontSize: 12, color: isSel ? Colors.white : Colors.black87)),
                selected: isSel,
                selectedColor: AppTheme.deepNavy,
                onSelected: (val) {
                  if (val) {
                    setState(() => _selectedCategory = cat);
                    _fetchDocuments();
                  }
                },
              );
            },
          ),
        ),
        const Divider(height: 1),

        // List Dokumen
        Expanded(
          child: _loadingDocuments
              ? const Center(child: LoadingIndicator())
              : _errorDocuments != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(_errorDocuments!, textAlign: TextAlign.center),
                            const SizedBox(height: 12),
                            ElevatedButton(onPressed: _fetchDocuments, child: const Text('Coba Lagi')),
                          ],
                        ),
                      ),
                    )
                  : _documents.isEmpty
                      ? RefreshIndicator(
                          onRefresh: _fetchDocuments,
                          child: ListView(
                            children: const [
                              SizedBox(height: 60),
                              EmptyStateWidget(
                                message: 'Belum ada dokumen yang sesuai.',
                                icon: Icons.folder_open_outlined,
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _fetchDocuments,
                          child: ListView.builder(
                            padding: const EdgeInsets.all(12),
                            itemCount: _documents.length,
                            itemBuilder: (ctx, i) => _buildDocumentCard(_documents[i], auth),
                          ),
                        ),
        ),
      ],
    );
  }

  Widget _buildDocumentCard(DocumentModel d, AuthProvider auth) {
    final canManage = _canManageProgram(d.programId, auth) || (auth.user?.id == d.uploadedBy);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: d.fileIconColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(d.fileIcon, color: d.fileIconColor, size: 28),
            ),
            const SizedBox(width: 12),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      // Badge Kategori
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: d.categoryColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: d.categoryColor.withValues(alpha: 0.4)),
                        ),
                        child: Text(
                          d.category,
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: d.categoryColor),
                        ),
                      ),
                      const SizedBox(width: 6),
                      // Badge Visibilitas
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: d.visibilityColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          d.visibility,
                          style: TextStyle(fontSize: 10, color: d.visibilityColor, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),

                  Text(
                    d.title,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppTheme.deepNavy),
                  ),
                  if (d.description?.isNotEmpty == true) ...[
                    const SizedBox(height: 3),
                    Text(d.description!, style: TextStyle(fontSize: 12, color: Colors.grey[700])),
                  ],
                  const SizedBox(height: 6),

                  Text(
                    '${d.programName ?? '-'} · ${d.formattedFileSize}',
                    style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Diunggah oleh ${d.uploaderName} · ${_fmtDate(d.createdAt)}',
                    style: TextStyle(fontSize: 10, color: Colors.grey[500]),
                  ),
                  const SizedBox(height: 8),

                  Row(
                    children: [
                      OutlinedButton.icon(
                        icon: const Icon(Icons.download, size: 14),
                        label: const Text('Unduh Dokumen', style: TextStyle(fontSize: 11)),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.deepNavy,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () => _handleDownloadDocument(d),
                      ),
                      if (canManage) ...[
                        const SizedBox(width: 8),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, size: 18, color: AppTheme.softTerracotta),
                          tooltip: 'Hapus Dokumen',
                          onPressed: () => _handleDeleteDocument(d),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
