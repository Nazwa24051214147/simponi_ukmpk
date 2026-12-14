<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Member;
use App\Models\Program;
use App\Models\ProgramAssignment;
use App\Models\Section;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\Rule;

class CommitteeController extends Controller
{
    // Helper otorisasi: mengecek apakah pengguna memiliki hak kelola kepanitiaan
    // Admin memiliki hak di semua proker, Pengurus hanya di proker divisinya
    private function checkManagePermission($user, Program $program): ?array
    {
        $isAdmin = $user->roles->contains('name', 'admin');
        if ($isAdmin) {
            return null;
        }

        $isPengurus = $user->roles->contains('name', 'pengurus');
        if ($isPengurus) {
            $userDivisionId = $user->member?->division_id;
            if (!$userDivisionId || (int)$userDivisionId !== (int)$program->division_id) {
                return [
                    'code'    => 403,
                    'message' => 'Pengurus hanya dapat mengelola kepanitiaan pada program kerja divisi yang menjadi tanggung jawabnya.',
                ];
            }
            return null;
        }

        return [
            'code'    => 403,
            'message' => 'Anda tidak memiliki kewenangan untuk mengelola kepanitiaan pada program kerja ini.',
        ];
    }

    // ----------------------------------------------------------------
    // GET /api/programs/{program}/committee
    // Mendapatkan struktur kepanitiaan lengkap (SC otomatis, PIC, Sie & Anggota Panitia)
    // Akses: Semua pengguna terautentikasi (Admin, Pengurus, Anggota)
    // ----------------------------------------------------------------
    public function index(Request $request, Program $program)
    {
        $program->load(['division', 'pic.user']);

        // 1. Steering Committee (SC) otomatis:
        //    - Proker BPH: Bendahara Umum & Sekretaris Umum aktif
        //    - Proker divisi lain: Kadiv & Wakadiv aktif
        $isBph = strtoupper(trim($program->division?->name ?? '')) === 'BPH';
        $scPositions = $isBph
            ? ['Bendahara Umum', 'Sekretaris Umum']
            : [
                'Kepala Divisi',
                'Wakil Kepala Divisi',
                'Ketua Divisi',
                'Wakil Ketua Divisi',
            ];

        $scMembers = Member::with(['user', 'division'])
            ->where('division_id', $program->division_id)
            ->whereIn('position', $scPositions)
            ->where('status', 'Active')
            ->get()
            ->map(function ($m) {
                return [
                    'member_id'   => $m->id,
                    'name'        => $m->user?->name ?? 'Pengurus Divisi',
                    'nim'         => $m->nim,
                    'role_title'  => 'Steering Committee (SC)',
                    'position'    => $m->position,
                    'phone'       => $m->phone,
                    'division'    => $m->division?->name,
                    'is_automatic'=> true,
                ];
            });

        // 2. Organizing Committee (OC) - Ketua Pelaksana (PIC)
        $picData = null;
        if ($program->pic) {
            $picData = [
                'member_id'   => $program->pic->id,
                'name'        => $program->pic->user?->name ?? 'Ketua Pelaksana',
                'nim'         => $program->pic->nim,
                'role_title'  => 'Ketua Pelaksana (PIC)',
                'position'    => $program->pic->position,
                'phone'       => $program->pic->phone,
                'division'    => $program->pic->division?->name,
            ];
        }

        // 3. Seksi-seksi (Sections) beserta Koordinator dan Anggota Panitia
        $sections = Section::where('program_id', $program->id)
            ->with(['assignments.member.user', 'assignments.member.division'])
            ->orderBy('id', 'asc')
            ->get()
            ->map(function ($s) {
                $assignments = $s->assignments->map(function ($a) {
                    $isCoordinator = strtolower($a->assignment_name) === 'koordinator' ||
                                     str_contains(strtolower($a->assignment_name), 'koordinator') ||
                                     str_contains(strtolower($a->assignment_name), 'ketua sie') ||
                                     str_contains(strtolower($a->assignment_name), 'kord');

                    return [
                        'id'             => $a->id,
                        'member_id'      => $a->member_id,
                        'assignment_name'=> $a->assignment_name,
                        'is_coordinator' => $isCoordinator,
                        'name'           => $a->member?->user?->name ?? 'Anggota Panitia',
                        'nim'            => $a->member?->nim,
                        'phone'          => $a->member?->phone,
                        'division'       => $a->member?->division?->name,
                    ];
                });

                $coordinators = $assignments->filter(fn($a) => $a['is_coordinator'])->values();
                $members = $assignments->filter(fn($a) => !$a['is_coordinator'])->values();

                return [
                    'id'           => $s->id,
                    'program_id'   => $s->program_id,
                    'name'         => $s->name,
                    'description'  => $s->description,
                    'assignments'  => $assignments->values(),
                    'coordinators' => $coordinators,
                    'members'      => $members,
                    'total_members'=> $assignments->count(),
                ];
            });

        // 4. Panitia Umum / Tanpa Sie (misal Sekretaris / Bendahara / Staff Khusus)
        $unassignedPanitia = ProgramAssignment::where('program_id', $program->id)
            ->whereNull('section_id')
            ->with(['member.user', 'member.division'])
            ->get()
            ->map(function ($a) {
                return [
                    'id'             => $a->id,
                    'member_id'      => $a->member_id,
                    'assignment_name'=> $a->assignment_name,
                    'is_coordinator' => false,
                    'name'           => $a->member?->user?->name ?? 'Panitia',
                    'nim'            => $a->member?->nim,
                    'phone'          => $a->member?->phone,
                    'division'       => $a->member?->division?->name,
                ];
            });

        // Hitung total kepanitiaan unik (SC + PIC + Assignments)
        $uniqueMemberIds = collect();
        foreach ($scMembers as $sc) {
            $uniqueMemberIds->push($sc['member_id']);
        }
        if ($picData) {
            $uniqueMemberIds->push($picData['member_id']);
        }
        $assignedMemberIds = ProgramAssignment::where('program_id', $program->id)->pluck('member_id');
        $allUniqueCount = $uniqueMemberIds->merge($assignedMemberIds)->unique()->count();

        return response()->json([
            'success' => true,
            'message' => 'Struktur kepanitiaan berhasil diambil.',
            'data'    => [
                'program_id'       => $program->id,
                'program_name'     => $program->name,
                'division_name'    => $program->division?->name,
                'steering_committee'=> $scMembers,
                'person_in_charge' => $picData,
                'sections'         => $sections,
                'general_assignments' => $unassignedPanitia,
                'total_committee_count' => $allUniqueCount,
            ],
        ]);
    }

    // ----------------------------------------------------------------
    // POST /api/programs/{program}/sections
    // Menambahkan Sie baru pada Program Kerja
    // Akses: Admin & Pengurus divisi terkait
    // ----------------------------------------------------------------
    public function storeSection(Request $request, Program $program)
    {
        $user = $request->user()->load(['roles', 'member']);
        $denial = $this->checkManagePermission($user, $program);
        if ($denial) {
            return response()->json([
                'success' => false,
                'message' => $denial['message'],
            ], $denial['code']);
        }

        $validated = $request->validate([
            'name'        => [
                'required',
                'string',
                'max:100',
                Rule::unique('sections')->where(fn($q) => $q->where('program_id', $program->id)),
            ],
            'description' => 'nullable|string|max:500',
        ], [
            'name.required' => 'Nama seksi wajib diisi.',
            'name.unique'   => 'Seksi dengan nama tersebut sudah ada pada program kerja ini.',
        ]);

        $section = Section::create([
            'program_id'  => $program->id,
            'name'        => $validated['name'],
            'description' => $validated['description'] ?? null,
        ]);

        return response()->json([
            'success' => true,
            'message' => "Seksi {$section->name} berhasil ditambahkan.",
            'data'    => $section,
        ], 201);
    }

    // ----------------------------------------------------------------
    // PUT /api/programs/{program}/sections/{section}
    // Memperbarui nama/deskripsi Sie
    // Akses: Admin & Pengurus divisi terkait
    // ----------------------------------------------------------------
    public function updateSection(Request $request, Program $program, Section $section)
    {
        $user = $request->user()->load(['roles', 'member']);
        $denial = $this->checkManagePermission($user, $program);
        if ($denial) {
            return response()->json([
                'success' => false,
                'message' => $denial['message'],
            ], $denial['code']);
        }

        if ((int)$section->program_id !== (int)$program->id) {
            return response()->json([
                'success' => false,
                'message' => 'Seksi tidak ditemukan pada program kerja ini.',
            ], 404);
        }

        $validated = $request->validate([
            'name'        => [
                'required',
                'string',
                'max:100',
                Rule::unique('sections')
                    ->where(fn($q) => $q->where('program_id', $program->id))
                    ->ignore($section->id),
            ],
            'description' => 'nullable|string|max:500',
        ], [
            'name.required' => 'Nama seksi wajib diisi.',
            'name.unique'   => 'Seksi dengan nama tersebut sudah ada pada program kerja ini.',
        ]);

        $section->update($validated);

        return response()->json([
            'success' => true,
            'message' => "Seksi {$section->name} berhasil diperbarui.",
            'data'    => $section,
        ]);
    }

    // ----------------------------------------------------------------
    // DELETE /api/programs/{program}/sections/{section}
    // Menghapus Sie (dan penugasan panitia di dalamnya)
    // Akses: Admin & Pengurus divisi terkait
    // ----------------------------------------------------------------
    public function destroySection(Request $request, Program $program, Section $section)
    {
        $user = $request->user()->load(['roles', 'member']);
        $denial = $this->checkManagePermission($user, $program);
        if ($denial) {
            return response()->json([
                'success' => false,
                'message' => $denial['message'],
            ], $denial['code']);
        }

        if ((int)$section->program_id !== (int)$program->id) {
            return response()->json([
                'success' => false,
                'message' => 'Seksi tidak ditemukan pada program kerja ini.',
            ], 404);
        }

        DB::transaction(function () use ($section) {
            // Hapus assignments di seksi ini terlebih dahulu jika ada restrict
            ProgramAssignment::where('section_id', $section->id)->delete();
            $section->delete();
        });

        return response()->json([
            'success' => true,
            'message' => 'Seksi berhasil dihapus.',
        ]);
    }

    // ----------------------------------------------------------------
    // POST /api/programs/{program}/assignments
    // Menugaskan anggota ke dalam kepanitiaan (Seksi & Peran: Koordinator / Anggota Sie)
    // Akses: Admin & Pengurus divisi terkait
    // ----------------------------------------------------------------
    public function storeAssignment(Request $request, Program $program)
    {
        $user = $request->user()->load(['roles', 'member']);
        $denial = $this->checkManagePermission($user, $program);
        if ($denial) {
            return response()->json([
                'success' => false,
                'message' => $denial['message'],
            ], $denial['code']);
        }

        $validated = $request->validate([
            'member_id'       => 'required|integer|exists:members,id',
            'section_id'      => 'nullable|integer|exists:sections,id',
            'assignment_name' => 'required|string|max:100', // misal: "Koordinator", "Anggota Sie", "Sekretaris Pelaksana", dll.
        ], [
            'member_id.required'       => 'Anggota panitia wajib dipilih.',
            'member_id.exists'         => 'Anggota tidak ditemukan di database.',
            'assignment_name.required' => 'Posisi / jabatan panitia wajib diisi.',
        ]);

        // Verifikasi section milik program terkait jika disediakan
        if (!empty($validated['section_id'])) {
            $validSection = Section::where('id', $validated['section_id'])
                ->where('program_id', $program->id)
                ->exists();
            if (!$validSection) {
                return response()->json([
                    'success' => false,
                    'message' => 'Seksi yang dipilih tidak valid untuk program kerja ini.',
                ], 422);
            }
        }

        // Cek apakah anggota sudah memiliki penugasan di program ini
        $existing = ProgramAssignment::where('program_id', $program->id)
            ->where('member_id', $validated['member_id'])
            ->first();

        if ($existing) {
            return response()->json([
                'success' => false,
                'message' => 'Anggota tersebut sudah terdaftar dalam kepanitiaan program kerja ini.',
            ], 422);
        }

        $assignment = ProgramAssignment::create([
            'program_id'      => $program->id,
            'member_id'       => $validated['member_id'],
            'section_id'      => $validated['section_id'] ?? null,
            'assignment_name' => $validated['assignment_name'],
        ]);

        $assignment->load(['member.user', 'member.division', 'section']);

        return response()->json([
            'success' => true,
            'message' => 'Anggota berhasil ditugaskan ke dalam kepanitiaan.',
            'data'    => $assignment,
        ], 201);
    }

    // ----------------------------------------------------------------
    // PUT /api/programs/{program}/assignments/{assignment}
    // Mengubah penugasan panitia (ganti Sie atau ubah peran: Koordinator / Anggota)
    // Akses: Admin & Pengurus divisi terkait
    // ----------------------------------------------------------------
    public function updateAssignment(Request $request, Program $program, ProgramAssignment $assignment)
    {
        $user = $request->user()->load(['roles', 'member']);
        $denial = $this->checkManagePermission($user, $program);
        if ($denial) {
            return response()->json([
                'success' => false,
                'message' => $denial['message'],
            ], $denial['code']);
        }

        if ((int)$assignment->program_id !== (int)$program->id) {
            return response()->json([
                'success' => false,
                'message' => 'Penugasan kepanitiaan tidak ditemukan pada program kerja ini.',
            ], 404);
        }

        $validated = $request->validate([
            'section_id'      => 'nullable|integer|exists:sections,id',
            'assignment_name' => 'required|string|max:100',
        ], [
            'assignment_name.required' => 'Posisi / jabatan panitia wajib diisi.',
        ]);

        if (!empty($validated['section_id'])) {
            $validSection = Section::where('id', $validated['section_id'])
                ->where('program_id', $program->id)
                ->exists();
            if (!$validSection) {
                return response()->json([
                    'success' => false,
                    'message' => 'Seksi yang dipilih tidak valid untuk program kerja ini.',
                ], 422);
            }
        }

        $assignment->update([
            'section_id'      => $validated['section_id'] ?? null,
            'assignment_name' => $validated['assignment_name'],
        ]);

        $assignment->load(['member.user', 'member.division', 'section']);

        return response()->json([
            'success' => true,
            'message' => 'Penugasan kepanitiaan berhasil diperbarui.',
            'data'    => $assignment,
        ]);
    }

    // ----------------------------------------------------------------
    // DELETE /api/programs/{program}/assignments/{assignment}
    // Menghapus anggota dari penugasan kepanitiaan
    // Akses: Admin & Pengurus divisi terkait
    // ----------------------------------------------------------------
    public function destroyAssignment(Request $request, Program $program, ProgramAssignment $assignment)
    {
        $user = $request->user()->load(['roles', 'member']);
        $denial = $this->checkManagePermission($user, $program);
        if ($denial) {
            return response()->json([
                'success' => false,
                'message' => $denial['message'],
            ], $denial['code']);
        }

        if ((int)$assignment->program_id !== (int)$program->id) {
            return response()->json([
                'success' => false,
                'message' => 'Penugasan kepanitiaan tidak ditemukan pada program kerja ini.',
            ], 404);
        }

        $assignment->delete();

        return response()->json([
            'success' => true,
            'message' => 'Anggota panitia berhasil dihapus dari kepanitiaan.',
        ]);
    }
}
