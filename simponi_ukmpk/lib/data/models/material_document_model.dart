import 'package:flutter/material.dart';

int _parseInt(dynamic v) =>
    v is int ? v : int.tryParse(v?.toString() ?? '0') ?? 0;

String _formatBytes(int bytes) {
  if (bytes <= 0) return '0 B';
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).toStringAsFixed(1)} KB';
  }
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

IconData _getFileIcon(String ext) {
  switch (ext.toLowerCase()) {
    case 'pdf':
      return Icons.picture_as_pdf;
    case 'doc':
    case 'docx':
      return Icons.description;
    case 'ppt':
    case 'pptx':
      return Icons.slideshow;
    case 'xls':
    case 'xlsx':
    case 'csv':
      return Icons.table_chart;
    case 'jpg':
    case 'jpeg':
    case 'png':
    case 'gif':
      return Icons.image;
    case 'zip':
    case 'rar':
    case '7z':
      return Icons.folder_zip;
    default:
      return Icons.insert_drive_file;
  }
}

Color _getFileIconColor(String ext) {
  switch (ext.toLowerCase()) {
    case 'pdf':
      return Colors.red;
    case 'doc':
    case 'docx':
      return Colors.blue;
    case 'ppt':
    case 'pptx':
      return Colors.orange;
    case 'xls':
    case 'xlsx':
    case 'csv':
      return Colors.green;
    case 'jpg':
    case 'jpeg':
    case 'png':
      return Colors.purple;
    default:
      return Colors.teal;
  }
}

/// Model Materi Kegiatan Proker (Slides, Modul, Handout)
class MaterialModel {
  final int id;
  final int programId;
  final String? programName;
  final String? divisionName;
  final String title;
  final String? description;
  final String filePath;
  final String fileName;
  final String fileExtension;
  final int fileSize;
  final String fileUrl;
  final int uploadedBy;
  final String uploaderName;
  final String? createdAt;

  const MaterialModel({
    required this.id,
    required this.programId,
    this.programName,
    this.divisionName,
    required this.title,
    this.description,
    required this.filePath,
    required this.fileName,
    required this.fileExtension,
    required this.fileSize,
    required this.fileUrl,
    required this.uploadedBy,
    required this.uploaderName,
    this.createdAt,
  });

  String get formattedFileSize => _formatBytes(fileSize);
  IconData get fileIcon => _getFileIcon(fileExtension);
  Color get fileIconColor => _getFileIconColor(fileExtension);

  factory MaterialModel.fromJson(Map<String, dynamic> json) {
    return MaterialModel(
      id: _parseInt(json['id']),
      programId: _parseInt(json['program_id']),
      programName: json['program_name'] as String?,
      divisionName: json['division_name'] as String?,
      title: json['title'] as String? ?? 'Materi Kegiatan',
      description: json['description'] as String?,
      filePath: json['file_path'] as String? ?? '',
      fileName: json['file_name'] as String? ?? 'berkas',
      fileExtension: json['file_extension'] as String? ?? '',
      fileSize: _parseInt(json['file_size']),
      fileUrl: json['file_url'] as String? ?? '',
      uploadedBy: _parseInt(json['uploaded_by']),
      uploaderName: json['uploader_name'] as String? ?? 'Pengguna',
      createdAt: json['created_at'] as String?,
    );
  }
}

/// Model Dokumen Administrasi Proker (Proposal, LPJ, Surat, Anggaran, Notulensi)
class DocumentModel {
  final int id;
  final int programId;
  final String? programName;
  final String? divisionName;
  final String title;
  final String? description;
  final String category;
  final String visibility;
  final int? sectionId;
  final String? sectionName;
  final String filePath;
  final String fileName;
  final String fileExtension;
  final int fileSize;
  final String fileUrl;
  final int uploadedBy;
  final String uploaderName;
  final String? createdAt;
  final List<dynamic> accessibleMembers;

  const DocumentModel({
    required this.id,
    required this.programId,
    this.programName,
    this.divisionName,
    required this.title,
    this.description,
    required this.category,
    required this.visibility,
    this.sectionId,
    this.sectionName,
    required this.filePath,
    required this.fileName,
    required this.fileExtension,
    required this.fileSize,
    required this.fileUrl,
    required this.uploadedBy,
    required this.uploaderName,
    this.createdAt,
    this.accessibleMembers = const [],
  });

  String get formattedFileSize => _formatBytes(fileSize);
  IconData get fileIcon => _getFileIcon(fileExtension);
  Color get fileIconColor => _getFileIconColor(fileExtension);

  Color get categoryColor {
    switch (category) {
      case 'Proposal':
        return Colors.blue;
      case 'LPJ':
        return Colors.green;
      case 'Surat':
        return Colors.teal;
      case 'Anggaran':
        return Colors.amber.shade800;
      case 'Notulensi':
        return Colors.purple;
      default:
        return Colors.grey.shade700;
    }
  }

  Color get visibilityColor {
    switch (visibility) {
      case 'Public':
        return Colors.green;
      case 'Panitia':
        return Colors.blue;
      case 'Section':
        return Colors.orange;
      case 'Restricted':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  factory DocumentModel.fromJson(Map<String, dynamic> json) {
    return DocumentModel(
      id: _parseInt(json['id']),
      programId: _parseInt(json['program_id']),
      programName: json['program_name'] as String?,
      divisionName: json['division_name'] as String?,
      title: json['title'] as String? ?? 'Dokumen Proker',
      description: json['description'] as String?,
      category: json['category'] as String? ?? 'Lainnya',
      visibility: json['visibility'] as String? ?? 'Public',
      sectionId: json['section_id'] as int?,
      sectionName: json['section_name'] as String?,
      filePath: json['file_path'] as String? ?? '',
      fileName: json['file_name'] as String? ?? 'dokumen',
      fileExtension: json['file_extension'] as String? ?? '',
      fileSize: _parseInt(json['file_size']),
      fileUrl: json['file_url'] as String? ?? '',
      uploadedBy: _parseInt(json['uploaded_by']),
      uploaderName: json['uploader_name'] as String? ?? 'Pengguna',
      createdAt: json['created_at'] as String?,
      accessibleMembers: json['accessible_members'] as List<dynamic>? ?? const [],
    );
  }
}
