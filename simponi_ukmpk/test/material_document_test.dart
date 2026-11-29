import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:simponi_ukmpk/data/models/material_document_model.dart';

void main() {
  group('Material and Document Models Test', () {
    test('MaterialModel parses correctly from json', () {
      final json = {
        'id': 1,
        'program_id': 10,
        'program_name': 'Donor Darah Akbar',
        'division_name': 'Pengabdian Masyarakat',
        'title': 'Slide Presentasi Sosialisasi',
        'description': 'Materi pengantar untuk relawan',
        'file_path': 'materials/10/slide_sosialisasi.pdf',
        'file_name': 'slide_sosialisasi.pdf',
        'file_extension': 'pdf',
        'file_size': 1572864, // 1.5 MB
        'file_url': 'http://localhost/storage/materials/10/slide_sosialisasi.pdf',
        'uploaded_by': 2,
        'uploader_name': 'Admin SIMPONI',
        'created_at': '2026-11-29T10:00:00Z',
      };

      final m = MaterialModel.fromJson(json);

      expect(m.id, 1);
      expect(m.programId, 10);
      expect(m.programName, 'Donor Darah Akbar');
      expect(m.divisionName, 'Pengabdian Masyarakat');
      expect(m.title, 'Slide Presentasi Sosialisasi');
      expect(m.description, 'Materi pengantar untuk relawan');
      expect(m.fileExtension, 'pdf');
      expect(m.fileIcon, Icons.picture_as_pdf);
      expect(m.fileIconColor, Colors.red);
      expect(m.formattedFileSize, '1.5 MB');
      expect(m.uploaderName, 'Admin SIMPONI');
    });

    test('DocumentModel parses correctly from json with category and visibility', () {
      final json = {
        'id': 5,
        'program_id': 10,
        'program_name': 'Donor Darah Akbar',
        'division_name': 'Pengabdian Masyarakat',
        'title': 'Proposal Kegiatan Final',
        'description': 'Proposal yang sudah di-ACC pembina',
        'category': 'Proposal',
        'visibility': 'Panitia',
        'section_id': 3,
        'section_name': 'Kestari',
        'file_path': 'documents/10/proposal_final.docx',
        'file_name': 'proposal_final.docx',
        'file_extension': 'docx',
        'file_size': 512000, // ~500 KB
        'file_url': 'http://localhost/storage/documents/10/proposal_final.docx',
        'uploaded_by': 4,
        'uploader_name': 'Ketua Pelaksana',
        'created_at': '2026-11-29T11:00:00Z',
        'accessible_members': [
          {'member_id': 10, 'name': 'Anggota Panitia 1'},
        ],
      };

      final d = DocumentModel.fromJson(json);

      expect(d.id, 5);
      expect(d.programId, 10);
      expect(d.title, 'Proposal Kegiatan Final');
      expect(d.category, 'Proposal');
      expect(d.visibility, 'Panitia');
      expect(d.sectionId, 3);
      expect(d.sectionName, 'Kestari');
      expect(d.fileExtension, 'docx');
      expect(d.fileIcon, Icons.description);
      expect(d.fileIconColor, Colors.blue);
      expect(d.formattedFileSize, '500.0 KB');
      expect(d.categoryColor, Colors.blue);
      expect(d.visibilityColor, Colors.blue);
      expect(d.accessibleMembers.length, 1);
    });

    test('DocumentModel visibility and category colors fallback', () {
      final lpj = DocumentModel(
        id: 1,
        programId: 1,
        title: 'LPJ',
        category: 'LPJ',
        visibility: 'Public',
        filePath: 'lpj.pdf',
        fileName: 'lpj.pdf',
        fileExtension: 'pdf',
        fileSize: 1024,
        fileUrl: '',
        uploadedBy: 1,
        uploaderName: 'Admin',
      );
      expect(lpj.categoryColor, Colors.green);
      expect(lpj.visibilityColor, Colors.green);

      final restricted = DocumentModel(
        id: 2,
        programId: 1,
        title: 'RAB',
        category: 'Anggaran',
        visibility: 'Restricted',
        filePath: 'rab.xlsx',
        fileName: 'rab.xlsx',
        fileExtension: 'xlsx',
        fileSize: 2048,
        fileUrl: '',
        uploadedBy: 1,
        uploaderName: 'Bendahara',
      );
      expect(restricted.categoryColor, Colors.amber.shade800);
      expect(restricted.visibilityColor, Colors.red);
      expect(restricted.fileIcon, Icons.table_chart);
      expect(restricted.fileIconColor, Colors.green);
    });
  });
}
