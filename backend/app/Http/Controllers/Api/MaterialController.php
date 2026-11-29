<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Material;
use App\Models\Program;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Storage;

class MaterialController extends Controller
{
    // Helper otorisasi kelola materi:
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
                    'message' => 'Pengurus hanya dapat mengelola materi pada program kerja divisi kewenangannya.',
                ];
            }
            return null;
        }

        return [
            'code'    => 403,
            'message' => 'Anda tidak memiliki hak akses untuk mengelola materi program kerja ini.',
        ];
    }

    // Helper: cek apakah anggota terlibat dalam Proker
    private function isMemberInvolved(Program $program, int $memberId): bool
    {
        if ((int)$program->pic_id === $memberId) return true;

        $isParticipant = $program->members()
            ->where('program_members.member_id', $memberId)
            ->whereNull('program_members.withdrawn_at')
            ->whereNotIn('program_members.status', [
                'Ditolak', 'Dibatalkan', 'Rejected', 'Cancelled', 'Withdrawn',
            ])
            ->exists();
        if ($isParticipant) return true;

        return $program->sections()
            ->whereHas('assignments', fn($q) => $q->where('member_id', $memberId))
            ->exists();
    }

    // ----------------------------------------------------------------
    // GET /api/materials (dengan filter opsional program_id, search)
    // atau GET /api/programs/{program}/materials
    // ----------------------------------------------------------------
    public function index(Request $request, ?Program $program = null)
    {
        $user       = $request->user()->load(['roles', 'member']);
        $isAdmin    = $user->roles->contains('name', 'admin');
        $isPengurus = $user->roles->contains('name', 'pengurus');
        $memberId   = $user->member?->id;

        $query = Material::with(['program.division', 'uploader']);

        if ($program && $program->exists) {
            $query->where('program_id', $program->id);

            // Cek akses program jika role anggota
            if (!$isAdmin && !$isPengurus) {
                if (!$memberId || !$this->isMemberInvolved($program, $memberId)) {
                    return response()->json([
                        'success' => false,
                        'message' => 'Anda hanya dapat melihat materi dari program kerja yang Anda ikuti.',
                    ], 403);
                }
            }
        } else {
            // General index across programs
            if ($isAdmin) {
                // Admin can see all
            } elseif ($isPengurus) {
                if ($request->boolean('my_division_only') && $user->member?->division_id) {
                    $query->whereHas('program', fn($q) => $q->where('division_id', $user->member->division_id));
                }
            } else {
                if (!$memberId) {
                    return response()->json([
                        'success' => true,
                        'message' => 'Daftar materi berhasil diambil.',
                        'data'    => [],
                    ]);
                }
                $query->whereHas('program', function ($q) use ($memberId) {
                    $q->where('pic_id', $memberId)
                      ->orWhereHas('members', fn($mq) => $mq->where('program_members.member_id', $memberId))
                      ->orWhereHas('sections.assignments', fn($sq) => $sq->where('member_id', $memberId));
                });
            }

            if ($request->filled('program_id')) {
                $query->where('program_id', $request->program_id);
            }
        }

        if ($request->filled('search')) {
            $search = $request->search;
            $query->where(function ($q) use ($search) {
                $q->where('title', 'ilike', "%{$search}%")
                  ->orWhere('description', 'ilike', "%{$search}%")
                  ->orWhereHas('program', fn($pq) => $pq->where('name', 'ilike', "%{$search}%"));
            });
        }

        $materials = $query->orderBy('created_at', 'desc')->get()->map(fn($m) => $this->formatMaterial($m));

        return response()->json([
            'success' => true,
            'message' => 'Daftar materi berhasil diambil.',
            'data'    => $materials,
        ]);
    }

    // ----------------------------------------------------------------
    // POST /api/programs/{program}/materials
    // Upload materi baru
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

        $request->validate([
            'title'       => 'required|string|max:150',
            'description' => 'nullable|string',
            'file'        => 'required|file|max:10240', // max 10MB
        ], [
            'title.required' => 'Judul materi wajib diisi.',
            'file.required'  => 'Berkas file materi wajib diunggah.',
            'file.max'       => 'Ukuran file materi maksimal 25 MB.',
        ]);

        $file = $request->file('file');
        $fileName = time() . '_' . preg_replace('/[^a-zA-Z0-9._-]/', '_', $file->getClientOriginalName());
        $filePath = $file->storeAs("materials/{$program->id}", $fileName, 'public');

        $material = Material::create([
            'program_id'  => $program->id,
            'title'       => $request->title,
            'description' => $request->description,
            'file_path'   => $filePath,
            'uploaded_by' => $user->id,
        ]);

        $material->load(['program.division', 'uploader']);

        return response()->json([
            'success' => true,
            'message' => 'Materi kegiatan berhasil diunggah.',
            'data'    => $this->formatMaterial($material),
        ], 201);
    }

    // ----------------------------------------------------------------
    // GET /api/programs/{program}/materials/{material}
    // ----------------------------------------------------------------
    public function show(Request $request, Program $program, Material $material)
    {
        if ((int)$material->program_id !== (int)$program->id) {
            return response()->json(['success' => false, 'message' => 'Materi tidak ditemukan pada program kerja ini.'], 404);
        }

        $user       = $request->user()->load(['roles', 'member']);
        $isAdmin    = $user->roles->contains('name', 'admin');
        $isPengurus = $user->roles->contains('name', 'pengurus');
        $memberId   = $user->member?->id;

        if (!$isAdmin && !$isPengurus) {
            if (!$memberId || !$this->isMemberInvolved($program, $memberId)) {
                return response()->json(['success' => false, 'message' => 'Anda tidak memiliki hak akses melihat materi ini.'], 403);
            }
        }

        $material->load(['program.division', 'uploader']);

        return response()->json([
            'success' => true,
            'message' => 'Detail materi berhasil diambil.',
            'data'    => $this->formatMaterial($material),
        ]);
    }

    // ----------------------------------------------------------------
    // GET /api/programs/{program}/materials/{material}/download
    // ----------------------------------------------------------------
    public function download(Request $request, Program $program, Material $material)
    {
        if ((int)$material->program_id !== (int)$program->id) {
            return response()->json(['success' => false, 'message' => 'Materi tidak ditemukan pada program kerja ini.'], 404);
        }

        $user       = $request->user()->load(['roles', 'member']);
        $isAdmin    = $user->roles->contains('name', 'admin');
        $isPengurus = $user->roles->contains('name', 'pengurus');
        $memberId   = $user->member?->id;

        if (!$isAdmin && !$isPengurus) {
            if (!$memberId || !$this->isMemberInvolved($program, $memberId)) {
                return response()->json(['success' => false, 'message' => 'Anda tidak memiliki hak akses mengunduh materi ini.'], 403);
            }
        }

        if (!Storage::disk('public')->exists($material->file_path)) {
            return response()->json(['success' => false, 'message' => 'Berkas file materi fisik tidak ditemukan di server.'], 404);
        }

        $fullPath = Storage::disk('public')->path($material->file_path);
        $originalName = basename($material->file_path);

        return response()->download($fullPath, $originalName);
    }

    // ----------------------------------------------------------------
    // DELETE /api/programs/{program}/materials/{material}
    // ----------------------------------------------------------------
    public function destroy(Request $request, Program $program, Material $material)
    {
        if ((int)$material->program_id !== (int)$program->id) {
            return response()->json(['success' => false, 'message' => 'Materi tidak ditemukan pada program kerja ini.'], 404);
        }

        $user = $request->user()->load(['roles', 'member']);
        $denial = $this->checkManagePermission($user, $program);

        // Jika bukan pengurus/admin/PIC, cek apakah dia uploader-nya
        if ($denial && (int)$material->uploaded_by !== (int)$user->id) {
            return response()->json([
                'success' => false,
                'message' => 'Anda tidak memiliki hak akses menghapus materi ini.',
            ], 403);
        }

        // Hapus file fisik jika ada
        if (Storage::disk('public')->exists($material->file_path)) {
            Storage::disk('public')->delete($material->file_path);
        }

        $material->delete();

        return response()->json([
            'success' => true,
            'message' => 'Materi kegiatan berhasil dihapus.',
        ]);
    }

    private function formatMaterial(Material $m): array
    {
        $hasFile = Storage::disk('public')->exists($m->file_path);
        $fileSize = $hasFile ? Storage::disk('public')->size($m->file_path) : 0;
        $extension = pathinfo($m->file_path, PATHINFO_EXTENSION);

        return [
            'id'            => $m->id,
            'program_id'    => $m->program_id,
            'program_name'  => $m->program?->name,
            'division_name' => $m->program?->division?->name,
            'title'         => $m->title,
            'description'   => $m->description,
            'file_path'     => $m->file_path,
            'file_name'     => basename($m->file_path),
            'file_extension'=> strtolower($extension),
            'file_size'     => $fileSize,
            'file_url'      => asset('storage/' . $m->file_path),
            'uploaded_by'   => $m->uploaded_by,
            'uploader_name' => $m->uploader?->name ?? 'Pengguna',
            'created_at'    => $m->created_at?->toISOString(),
            'updated_at'    => $m->updated_at?->toISOString(),
        ];
    }
}
