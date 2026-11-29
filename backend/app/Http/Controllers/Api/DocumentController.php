<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Document;
use App\Models\DocumentAccess;
use App\Models\Program;
use App\Models\Section;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\Rule;

class DocumentController extends Controller
{
    // Helper otorisasi kelola dokumen (upload / delete):
    // Admin: semua proker
    // Pengurus: proker divisi kewenangannya
    // PIC: proker yang dipimpinnya
    private function checkManagePermission($user, Program $program): ?array
    {
        $isAdmin = $user->roles->contains('name', 'admin');
        if ($isAdmin) return null;

        $memberId = $user->member?->id;
        if ($memberId && (int)$program->pic_id === $memberId) {
            return null;
        }

        $isPengurus = $user->roles->contains('name', 'pengurus');
        if ($isPengurus) {
            $userDivisionId = $user->member?->division_id;
            if (!$userDivisionId || (int)$userDivisionId !== (int)$program->division_id) {
                return [
                    'code'    => 403,
                    'message' => 'Pengurus hanya dapat mengelola dokumen pada program kerja divisi kewenangannya.',
                ];
            }
            return null;
        }

        return [
            'code'    => 403,
            'message' => 'Anda tidak memiliki hak akses untuk mengelola dokumen program kerja ini.',
        ];
    }

    // Helper: cek apakah anggota memiliki hak baca dokumen tertentu sesuai visibilitas
    private function canViewDocument($user, Document $document): bool
    {
        $isAdmin = $user->roles->contains('name', 'admin');
        if ($isAdmin) return true;

        $program = $document->program;
        $memberId = $user->member?->id;
        if (!$memberId) return false;

        // PIC memiliki akses penuh dokumen prokernya
        if ((int)$program->pic_id === $memberId) return true;

        // Pengurus divisi penyelenggara memiliki akses penuh
        $isPengurus = $user->roles->contains('name', 'pengurus');
        if ($isPengurus && $user->member?->division_id && (int)$user->member->division_id === (int)$program->division_id) {
            return true;
        }

        // Visibilitas Public: semua yang terlibat proker (peserta aktif & panitia)
        if ($document->visibility === 'Public') {
            $isParticipant = $program->members()
                ->where('program_members.member_id', $memberId)
                ->whereNull('program_members.withdrawn_at')
                ->whereNotIn('program_members.status', ['Ditolak', 'Dibatalkan', 'Rejected', 'Cancelled', 'Withdrawn'])
                ->exists();
            if ($isParticipant) return true;

            return $program->sections()
                ->whereHas('assignments', fn($q) => $q->where('member_id', $memberId))
                ->exists();
        }

        // Visibilitas Panitia: seluruh panitia yang ditugaskan di seksi manapun
        if ($document->visibility === 'Panitia') {
            return $program->sections()
                ->whereHas('assignments', fn($q) => $q->where('member_id', $memberId))
                ->exists();
        }

        // Visibilitas Section: hanya panitia pada seksi tersebut
        if ($document->visibility === 'Section' && $document->section_id) {
            return Section::where('id', $document->section_id)
                ->whereHas('assignments', fn($q) => $q->where('member_id', $memberId))
                ->exists();
        }

        // Visibilitas Restricted: hanya anggota yang terdaftar di document_access
        if ($document->visibility === 'Restricted') {
            return DocumentAccess::where('document_id', $document->id)
                ->where('member_id', $memberId)
                ->exists();
        }

        return false;
    }

    // ----------------------------------------------------------------
    // GET /api/documents (dengan filter opsional program_id, category, search)
    // atau GET /api/programs/{program}/documents
    // ----------------------------------------------------------------
    public function index(Request $request, ?Program $program = null)
    {
        $user       = $request->user()->load(['roles', 'member']);
        $isAdmin    = $user->roles->contains('name', 'admin');
        $isPengurus = $user->roles->contains('name', 'pengurus');
        $memberId   = $user->member?->id;

        $query = Document::with(['program.division', 'uploader', 'section', 'documentAccesses.member.user']);

        if ($program && $program->exists) {
            $query->where('program_id', $program->id);
        } else {
            if ($request->filled('program_id')) {
                $query->where('program_id', $request->program_id);
            }
        }

        if ($request->filled('category')) {
            $query->where('category', $request->category);
        }

        if ($request->filled('search')) {
            $search = $request->search;
            $query->where(function ($q) use ($search) {
                $q->where('title', 'ilike', "%{$search}%")
                  ->orWhere('description', 'ilike', "%{$search}%")
                  ->orWhere('category', 'ilike', "%{$search}%")
                  ->orWhereHas('program', fn($pq) => $pq->where('name', 'ilike', "%{$search}%"));
            });
        }

        $allDocs = $query->orderBy('created_at', 'desc')->get();

        // Filter berdasarkan hak akses visibility
        $accessible = $allDocs->filter(fn($doc) => $this->canViewDocument($user, $doc))->values();

        return response()->json([
            'success' => true,
            'message' => 'Daftar dokumen berhasil diambil.',
            'data'    => $accessible->map(fn($d) => $this->formatDocument($d)),
        ]);
    }

    // ----------------------------------------------------------------
    // POST /api/programs/{program}/documents
    // Upload dokumen administrasi baru
    // ----------------------------------------------------------------
    public function store(Request $request, Program $program)
    {
        $user = $request->user()->load(['roles', 'member']);
        $denial = $this->checkManagePermission($user, $program);
        if ($denial) {
            return response()->json([
                'success' => false,
                'message' => $denial['message'],
            ], $denial['code']);
        }

        $categories = ['Proposal', 'LPJ', 'Surat', 'Anggaran', 'Notulensi', 'Lainnya'];
        $visibilities = ['Public', 'Panitia', 'Section', 'Restricted'];

        $validated = $request->validate([
            'title'              => 'required|string|max:150',
            'description'        => 'nullable|string',
            'category'           => ['required', 'string', Rule::in($categories)],
            'visibility'         => ['required', 'string', Rule::in($visibilities)],
            'section_id'         => 'nullable|integer|exists:sections,id',
            'access_member_ids'  => 'nullable|array',
            'access_member_ids.*'=> 'integer|exists:members,id',
            'file'               => 'required|file|max:10240', // max 10MB
        ], [
            'title.required'      => 'Judul dokumen wajib diisi.',
            'category.required'   => 'Kategori dokumen wajib dipilih.',
            'visibility.required' => 'Tingkat visibilitas dokumen wajib ditentukan.',
            'file.required'       => 'Berkas file dokumen wajib diunggah.',
            'file.max'            => 'Ukuran file dokumen maksimal 25 MB.',
        ]);

        $file = $request->file('file');
        $fileName = time() . '_' . preg_replace('/[^a-zA-Z0-9._-]/', '_', $file->getClientOriginalName());
        $filePath = $file->storeAs("documents/{$program->id}", $fileName, 'public');

        $document = Document::create([
            'program_id'  => $program->id,
            'title'       => $validated['title'],
            'description' => $validated['description'] ?? null,
            'category'    => $validated['category'],
            'file_path'   => $filePath,
            'uploaded_by' => $user->id,
            'visibility'  => $validated['visibility'],
            'section_id'  => $validated['visibility'] === 'Section' ? ($validated['section_id'] ?? null) : null,
        ]);

        // Simpan hak akses khusus jika visibilitas Restricted
        if ($validated['visibility'] === 'Restricted' && !empty($validated['access_member_ids'])) {
            foreach ($validated['access_member_ids'] as $mId) {
                DocumentAccess::firstOrCreate([
                    'document_id' => $document->id,
                    'member_id'   => $mId,
                ]);
            }
        }

        $document->load(['program.division', 'uploader', 'section', 'documentAccesses.member.user']);

        return response()->json([
            'success' => true,
            'message' => 'Dokumen proker berhasil diunggah.',
            'data'    => $this->formatDocument($document),
        ], 201);
    }

    // ----------------------------------------------------------------
    // GET /api/programs/{program}/documents/{document}
    // ----------------------------------------------------------------
    public function show(Request $request, Program $program, Document $document)
    {
        if ((int)$document->program_id !== (int)$program->id) {
            return response()->json(['success' => false, 'message' => 'Dokumen tidak ditemukan pada program kerja ini.'], 404);
        }

        $user = $request->user()->load(['roles', 'member']);
        if (!$this->canViewDocument($user, $document)) {
            return response()->json(['success' => false, 'message' => 'Anda tidak memiliki hak akses melihat dokumen ini.'], 403);
        }

        $document->load(['program.division', 'uploader', 'section', 'documentAccesses.member.user']);

        return response()->json([
            'success' => true,
            'message' => 'Detail dokumen berhasil diambil.',
            'data'    => $this->formatDocument($document),
        ]);
    }

    // ----------------------------------------------------------------
    // GET /api/programs/{program}/documents/{document}/download
    // ----------------------------------------------------------------
    public function download(Request $request, Program $program, Document $document)
    {
        if ((int)$document->program_id !== (int)$program->id) {
            return response()->json(['success' => false, 'message' => 'Dokumen tidak ditemukan pada program kerja ini.'], 404);
        }

        $user = $request->user()->load(['roles', 'member']);
        if (!$this->canViewDocument($user, $document)) {
            return response()->json(['success' => false, 'message' => 'Anda tidak memiliki hak akses mengunduh dokumen ini.'], 403);
        }

        if (!Storage::disk('public')->exists($document->file_path)) {
            return response()->json(['success' => false, 'message' => 'Berkas file fisik dokumen tidak ditemukan di server.'], 404);
        }

        $fullPath = Storage::disk('public')->path($document->file_path);
        $originalName = basename($document->file_path);

        return response()->download($fullPath, $originalName);
    }

    // ----------------------------------------------------------------
    // DELETE /api/programs/{program}/documents/{document}
    // ----------------------------------------------------------------
    public function destroy(Request $request, Program $program, Document $document)
    {
        if ((int)$document->program_id !== (int)$program->id) {
            return response()->json(['success' => false, 'message' => 'Dokumen tidak ditemukan pada program kerja ini.'], 404);
        }

        $user = $request->user()->load(['roles', 'member']);
        $denial = $this->checkManagePermission($user, $program);

        if ($denial && (int)$document->uploaded_by !== (int)$user->id) {
            return response()->json([
                'success' => false,
                'message' => 'Anda tidak memiliki hak akses menghapus dokumen ini.',
            ], 403);
        }

        if (Storage::disk('public')->exists($document->file_path)) {
            Storage::disk('public')->delete($document->file_path);
        }

        $document->delete();

        return response()->json([
            'success' => true,
            'message' => 'Dokumen proker berhasil dihapus.',
        ]);
    }

    private function formatDocument(Document $d): array
    {
        $hasFile = Storage::disk('public')->exists($d->file_path);
        $fileSize = $hasFile ? Storage::disk('public')->size($d->file_path) : 0;
        $extension = pathinfo($d->file_path, PATHINFO_EXTENSION);

        return [
            'id'             => $d->id,
            'program_id'     => $d->program_id,
            'program_name'   => $d->program?->name,
            'division_name'  => $d->program?->division?->name,
            'title'          => $d->title,
            'description'    => $d->description,
            'category'       => $d->category,
            'visibility'     => $d->visibility,
            'section_id'     => $d->section_id,
            'section_name'   => $d->section?->name,
            'file_path'      => $d->file_path,
            'file_name'      => basename($d->file_path),
            'file_extension' => strtolower($extension),
            'file_size'      => $fileSize,
            'file_url'       => asset('storage/' . $d->file_path),
            'uploaded_by'    => $d->uploaded_by,
            'uploader_name'  => $d->uploader?->name ?? 'Pengguna',
            'created_at'     => $d->created_at?->toISOString(),
            'updated_at'     => $d->updated_at?->toISOString(),
            'accessible_members' => $d->documentAccesses->map(fn($da) => [
                'member_id' => $da->member_id,
                'name'      => $da->member?->user?->name,
                'nim'       => $da->member?->nim,
            ]),
        ];
    }
}
