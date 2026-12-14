<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\StoreProgramRequest;
use App\Http\Requests\UpdateProgramRequest;
use App\Models\Member;
use App\Models\Program;
use App\Models\ProgramAssignment;
use Carbon\Carbon;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\Rule;

class ProgramController extends Controller
{
    // Helper untuk memeriksa kewenangan pengguna terhadap program kerja
    private function checkPermission($user, ?int $divisionId): ?array
    {
        $isAdmin = $user->roles->contains('name', 'admin');
        if ($isAdmin) {
            return null; // Admin memiliki akses penuh ke seluruh divisi
        }

        $isPengurus = $user->roles->contains('name', 'pengurus');
        if ($isPengurus) {
            $userDivisionId = $user->member?->division_id;
            if (!$userDivisionId || (int)$userDivisionId !== (int)$divisionId) {
                return [
                    'code'    => 403,
                    'message' => 'Pengurus hanya memiliki kewenangan pada program kerja divisi yang menjadi tanggung jawabnya.',
                ];
            }
            return null;
        }

        return [
            'code'    => 403,
            'message' => 'Anggota tidak memiliki kewenangan untuk mengubah atau menghapus data program kerja.',
        ];
    }

    // Helper untuk scope peserta terdaftar aktif (tidak dibatalkan / ditolak / withdrawn)
    private function activeMembersCountScope()
    {
        return function ($query) {
            $query->whereNull('program_members.withdrawn_at')
                  ->whereNotIn('program_members.status', [
                      'Ditolak',
                      'Dibatalkan',
                      'Rejected',
                      'Cancelled',
                      'Withdrawn',
                  ]);
        };
    }

    // Helper untuk menghitung jumlah kepanitiaan unik (SC otomatis + PIC + Assignments)
    private function attachCommitteeCounts($programs): void
    {
        $programList = collect($programs instanceof Program ? [$programs] : $programs);
        if ($programList->isEmpty()) {
            return;
        }

        $divisionIds = $programList->pluck('division_id')->filter()->unique()->values();
        $programIds = $programList->pluck('id')->filter()->unique()->values();

        $scByDivision = Member::with('division:id,name')
            ->whereIn('division_id', $divisionIds)
            ->whereIn('position', [
                'Bendahara Umum',
                'Sekretaris Umum',
                'Kepala Divisi',
                'Wakil Kepala Divisi',
                'Ketua Divisi',
                'Wakil Ketua Divisi',
            ])
            ->where('status', 'Active')
            ->get(['id', 'division_id', 'position'])
            ->filter(function ($member) {
                $isBph = strtoupper(trim($member->division?->name ?? '')) === 'BPH';
                if ($isBph) {
                    return in_array($member->position, ['Bendahara Umum', 'Sekretaris Umum'], true);
                }
                return in_array($member->position, [
                    'Kepala Divisi',
                    'Wakil Kepala Divisi',
                    'Ketua Divisi',
                    'Wakil Ketua Divisi',
                ], true);
            })
            ->groupBy('division_id')
            ->map(fn($group) => $group->pluck('id'));

        $assignmentsByProgram = ProgramAssignment::whereIn('program_id', $programIds)
            ->get(['program_id', 'member_id'])
            ->groupBy('program_id')
            ->map(fn($group) => $group->pluck('member_id'));

        foreach ($programList as $program) {
            $uniqueIds = collect();
            if ($program->division_id && isset($scByDivision[$program->division_id])) {
                $uniqueIds = $uniqueIds->merge($scByDivision[$program->division_id]);
            }
            if ($program->pic_id) {
                $uniqueIds->push($program->pic_id);
            }
            if (isset($assignmentsByProgram[$program->id])) {
                $uniqueIds = $uniqueIds->merge($assignmentsByProgram[$program->id]);
            }
            $program->setAttribute('committee_count', $uniqueIds->unique()->count());
        }
    }

    // ----------------------------------------------------------------
    // GET /api/programs
    // Menampilkan daftar program kerja dengan filter divisi dan status
    // Akses: Semua role terautentikasi (Admin, Pengurus, Anggota)
    // ----------------------------------------------------------------
    public function index(Request $request)
    {
        $query = Program::with([
            'division',
            'pic.user',
        ])->withCount([
            'members' => $this->activeMembersCountScope(),
            'schedules',
        ]);

        // Filter pencarian berdasarkan nama, deskripsi, atau lokasi
        if ($request->filled('search')) {
            $search = $request->search;
            $query->where(function ($q) use ($search) {
                $q->where('name', 'ilike', "%{$search}%")
                  ->orWhere('description', 'ilike', "%{$search}%")
                  ->orWhere('location', 'ilike', "%{$search}%");
            });
        }

        // Filter berdasarkan divisi
        if ($request->filled('division_id')) {
            $query->where('division_id', $request->division_id);
        }

        // Filter berdasarkan status
        if ($request->filled('status')) {
            $query->where('status', $request->status);
        }

        $programs = $query->orderBy('start_date', 'desc')
                          ->orderBy('id', 'desc')
                          ->get();

        $this->attachCommitteeCounts($programs);

        return response()->json([
            'success' => true,
            'message' => 'Daftar program kerja berhasil diambil.',
            'data'    => $programs,
        ]);
    }

    // ----------------------------------------------------------------
    // GET /api/programs/{program}
    // Menampilkan detail program kerja beserta relasi terkait
    // Akses: Semua role terautentikasi (Admin, Pengurus, Anggota)
    // ----------------------------------------------------------------
    public function show(Program $program)
    {
        $program->load([
            'division',
            'pic.user',
            'members' => function ($q) {
                $q->whereNull('program_members.withdrawn_at')
                  ->whereNotIn('program_members.status', [
                      'Ditolak',
                      'Dibatalkan',
                      'Rejected',
                      'Cancelled',
                      'Withdrawn',
                  ])
                  ->with(['user', 'division']);
            },
            'schedules',
            'materials',
            'documents',
        ])->loadCount([
            'members' => $this->activeMembersCountScope(),
            'schedules',
        ]);

        $this->attachCommitteeCounts($program);

        return response()->json([
            'success' => true,
            'message' => 'Detail program kerja berhasil diambil.',
            'data'    => $program,
        ]);
    }

    // ----------------------------------------------------------------
    // POST /api/programs
    // Menambahkan program kerja baru
    // Akses: Admin (semua divisi) dan Pengurus (divisi sendiri)
    // ----------------------------------------------------------------
    public function store(StoreProgramRequest $request)
    {
        $user = $request->user()->load(['roles', 'member']);
        $denial = $this->checkPermission($user, (int)$request->division_id);

        if ($denial) {
            return response()->json([
                'success' => false,
                'message' => $denial['message'],
            ], $denial['code']);
        }

        $data = $request->validated();
        if (empty($data['registration_type'])) {
            $data['registration_type'] = 'Internal';
        }
        if (empty($data['status'])) {
            $data['status'] = 'Planned';
        }

        $program = Program::create($data);
        $program->load(['division', 'pic.user'])->loadCount([
            'members' => $this->activeMembersCountScope(),
            'schedules',
        ]);

        return response()->json([
            'success' => true,
            'message' => 'Program kerja berhasil ditambahkan.',
            'data'    => $program,
        ], 201);
    }

    // ----------------------------------------------------------------
    // PUT /api/programs/{program}
    // Memperbarui informasi program kerja
    // Akses: Admin (semua divisi) dan Pengurus (divisi sendiri)
    // ----------------------------------------------------------------
    public function update(UpdateProgramRequest $request, Program $program)
    {
        $user = $request->user()->load(['roles', 'member']);

        // Periksa izin untuk divisi asal
        $denial = $this->checkPermission($user, $program->division_id);
        if ($denial) {
            return response()->json([
                'success' => false,
                'message' => $denial['message'],
            ], $denial['code']);
        }

        // Jika pengurus mencoba memindahkan program ke divisi lain, tolak
        if ($request->filled('division_id') && (int)$request->division_id !== (int)$program->division_id) {
            $isAdmin = $user->roles->contains('name', 'admin');
            if (!$isAdmin) {
                return response()->json([
                    'success' => false,
                    'message' => 'Pengurus tidak dapat memindahkan program kerja ke divisi lain.',
                ], 403);
            }
        }

        $program->update($request->validated());
        $program->load(['division', 'pic.user'])->loadCount([
            'members' => $this->activeMembersCountScope(),
            'schedules',
        ]);
        $this->attachCommitteeCounts($program);

        return response()->json([
            'success' => true,
            'message' => 'Program kerja berhasil diperbarui.',
            'data'    => $program,
        ]);
    }

    // ----------------------------------------------------------------
    // PATCH /api/programs/{program}/status
    // Mengubah status pelaksanaan program kerja
    // Akses: Admin dan Pengurus divisi terkait
    // ----------------------------------------------------------------
    public function updateStatus(Request $request, Program $program)
    {
        $request->validate([
            'status' => [
                'required',
                'string',
                Rule::in(['Planned', 'Preparation', 'Ongoing', 'Completed', 'Cancelled']),
            ],
        ], [
            'status.required' => 'Status program kerja wajib dipilih.',
            'status.in'       => 'Status harus salah satu dari: Planned, Preparation, Ongoing, Completed, Cancelled.',
        ]);

        $user = $request->user()->load(['roles', 'member']);
        $denial = $this->checkPermission($user, $program->division_id);
        if ($denial) {
            return response()->json([
                'success' => false,
                'message' => $denial['message'],
            ], $denial['code']);
        }

        $program->update(['status' => $request->status]);

        return response()->json([
            'success' => true,
            'message' => 'Status program kerja berhasil diubah.',
            'data'    => [
                'id'     => $program->id,
                'status' => $program->status,
            ],
        ]);
    }

    // ----------------------------------------------------------------
    // DELETE /api/programs/{program}
    // Menghapus program kerja dengan proteksi relasi
    // Akses: Admin dan Pengurus divisi terkait
    // ----------------------------------------------------------------
    public function destroy(Request $request, Program $program)
    {
        $user = $request->user()->load(['roles', 'member']);
        $denial = $this->checkPermission($user, $program->division_id);
        if ($denial) {
            return response()->json([
                'success' => false,
                'message' => $denial['message'],
            ], $denial['code']);
        }

        // Proteksi 1: Kepanitiaan atau peserta terdaftar
        if ($program->members()->exists()) {
            return response()->json([
                'success' => false,
                'message' => 'Program kerja tidak dapat dihapus karena sudah memiliki susunan panitia atau anggota yang terdaftar. Silakan ubah status menjadi Dibatalkan jika kegiatan tidak dilanjutkan.',
            ], 422);
        }

        // Proteksi 2: Data jadwal, materi, atau dokumen
        if ($program->schedules()->exists() || $program->materials()->exists() || $program->documents()->exists()) {
            return response()->json([
                'success' => false,
                'message' => 'Program kerja tidak dapat dihapus karena sudah memiliki jadwal kegiatan, materi, atau dokumen terkait.',
            ], 422);
        }

        $program->delete();

        return response()->json([
            'success' => true,
            'message' => 'Program kerja berhasil dihapus.',
        ]);
    }

    // ----------------------------------------------------------------
    // POST /api/programs/{program}/register
    // Mendaftar sebagai peserta program kerja
    // Akses: Semua role terautentikasi yang memiliki profil anggota aktif
    // ----------------------------------------------------------------
    public function register(Request $request, Program $program)
    {
        $user = $request->user()->load('member');
        if (!$user->member) {
            return response()->json([
                'success' => false,
                'message' => 'Profil anggota tidak ditemukan untuk akun ini.',
            ], 422);
        }

        $memberId = $user->member->id;

        // 1. Validasi status program kerja
        if (in_array($program->status, ['Completed', 'Cancelled'])) {
            return response()->json([
                'success' => false,
                'message' => 'Pendaftaran ditutup karena program kerja sudah selesai atau dibatalkan.',
            ], 422);
        }

        // 2. Validasi tipe pendaftaran
        if ($program->registration_type === 'Closed') {
            return response()->json([
                'success' => false,
                'message' => 'Pendaftaran untuk program kerja ini sedang ditutup.',
            ], 422);
        }

        $now = Carbon::now();

        // 3. Validasi periode pendaftaran
        if ($program->registration_start && $now->lt(Carbon::parse($program->registration_start))) {
            return response()->json([
                'success' => false,
                'message' => 'Periode pendaftaran program kerja ini belum dibuka.',
            ], 422);
        }

        if ($program->registration_end && $now->gt(Carbon::parse($program->registration_end))) {
            return response()->json([
                'success' => false,
                'message' => 'Periode pendaftaran program kerja ini telah berakhir.',
            ], 422);
        }

        // 4. Cegah pendaftaran ganda & periksa kuota di dalam transaksi
        return DB::transaction(function () use ($program, $memberId) {
            // Cek data pendaftaran yang sudah ada
            $existing = DB::table('program_members')
                ->where('program_id', $program->id)
                ->where('member_id', $memberId)
                ->lockForUpdate()
                ->first();

            if ($existing) {
                // Jika sudah terdaftar dan aktif (tidak withdrawn atau ditolak)
                if ($existing->withdrawn_at === null && !in_array($existing->status, ['Ditolak', 'Dibatalkan', 'Rejected', 'Cancelled', 'Withdrawn'])) {
                    return response()->json([
                        'success' => false,
                        'message' => 'Anda sudah terdaftar pada program kerja ini.',
                    ], 422);
                }
            }

            // 5. Validasi kuota jika ditentukan
            if ($program->quota !== null && $program->quota > 0) {
                $currentCount = DB::table('program_members')
                    ->where('program_id', $program->id)
                    ->whereNull('withdrawn_at')
                    ->whereNotIn('status', ['Ditolak', 'Dibatalkan', 'Rejected', 'Cancelled', 'Withdrawn'])
                    ->where('member_id', '!=', $memberId)
                    ->count();

                if ($currentCount >= $program->quota) {
                    return response()->json([
                        'success' => false,
                        'message' => 'Kuota pendaftaran untuk program kerja ini sudah penuh.',
                    ], 422);
                }
            }

            if ($existing) {
                // Re-aktifkan pendaftaran
                DB::table('program_members')
                    ->where('id', $existing->id)
                    ->update([
                        'status'            => 'Accepted',
                        'registration_type' => $program->registration_type ?: 'Internal',
                        'registered_at'     => Carbon::now(),
                        'withdrawn_at'      => null,
                        'withdrawal_reason' => null,
                        'updated_at'        => Carbon::now(),
                    ]);
            } else {
                DB::table('program_members')->insert([
                    'program_id'        => $program->id,
                    'member_id'         => $memberId,
                    'status'            => 'Accepted',
                    'registration_type' => $program->registration_type ?: 'Internal',
                    'registered_at'     => Carbon::now(),
                    'created_at'        => Carbon::now(),
                    'updated_at'        => Carbon::now(),
                ]);
            }

            $program->load([
                'division',
                'pic.user',
                'members' => function ($q) {
                    $q->whereNull('program_members.withdrawn_at')
                      ->whereNotIn('program_members.status', ['Ditolak', 'Dibatalkan', 'Rejected', 'Cancelled', 'Withdrawn'])
                      ->with(['user', 'division']);
                },
            ])->loadCount([
                'members' => $this->activeMembersCountScope(),
                'schedules',
            ]);
            $this->attachCommitteeCounts($program);

            return response()->json([
                'success' => true,
                'message' => 'Berhasil mendaftar pada program kerja ini.',
                'data'    => $program,
            ]);
        });
    }

    // ----------------------------------------------------------------
    // POST /api/programs/{program}/cancel-registration
    // Membatalkan pendaftaran diri dari program kerja
    // Akses: Anggota yang sudah terdaftar
    // ----------------------------------------------------------------
    public function cancelRegistration(Request $request, Program $program)
    {
        $user = $request->user()->load('member');
        if (!$user->member) {
            return response()->json([
                'success' => false,
                'message' => 'Profil anggota tidak ditemukan untuk akun ini.',
            ], 422);
        }

        $memberId = $user->member->id;

        // Cek pendaftaran aktif
        $existing = DB::table('program_members')
            ->where('program_id', $program->id)
            ->where('member_id', $memberId)
            ->whereNull('withdrawn_at')
            ->whereNotIn('status', ['Ditolak', 'Dibatalkan', 'Rejected', 'Cancelled', 'Withdrawn'])
            ->first();

        if (!$existing) {
            return response()->json([
                'success' => false,
                'message' => 'Anda tidak memiliki pendaftaran aktif pada program kerja ini.',
            ], 422);
        }

        // Pembatalan tidak diizinkan jika program kerja sudah selesai
        if (in_array($program->status, ['Completed', 'Cancelled'])) {
            return response()->json([
                'success' => false,
                'message' => 'Pendaftaran tidak dapat dibatalkan karena program kerja sudah selesai atau dibatalkan.',
            ], 422);
        }

        $reason = $request->input('reason', 'Dibatalkan oleh pengguna.');

        DB::table('program_members')
            ->where('id', $existing->id)
            ->update([
                'status'            => 'Withdrawn',
                'withdrawn_at'      => Carbon::now(),
                'withdrawal_reason' => $reason,
                'updated_at'        => Carbon::now(),
            ]);

        $program->load([
            'division',
            'pic.user',
            'members' => function ($q) {
                $q->whereNull('program_members.withdrawn_at')
                  ->whereNotIn('program_members.status', ['Ditolak', 'Dibatalkan', 'Rejected', 'Cancelled', 'Withdrawn'])
                  ->with(['user', 'division']);
            },
        ])->loadCount([
            'members' => $this->activeMembersCountScope(),
            'schedules',
        ]);
        $this->attachCommitteeCounts($program);

        return response()->json([
            'success' => true,
            'message' => 'Pendaftaran berhasil dibatalkan.',
            'data'    => $program,
        ]);
    }

    // ----------------------------------------------------------------
    // GET /api/programs/{program}/participants
    // Menampilkan daftar seluruh pendaftar program kerja
    // Akses: Admin (semua divisi) dan Pengurus (divisi sendiri)
    // ----------------------------------------------------------------
    public function participants(Request $request, Program $program)
    {
        $user = $request->user()->load(['roles', 'member']);
        $denial = $this->checkPermission($user, $program->division_id);
        if ($denial) {
            return response()->json([
                'success' => false,
                'message' => $denial['message'],
            ], $denial['code']);
        }

        $participants = DB::table('program_members')
            ->join('members', 'program_members.member_id', '=', 'members.id')
            ->join('users', 'members.user_id', '=', 'users.id')
            ->leftJoin('divisions', 'members.division_id', '=', 'divisions.id')
            ->where('program_members.program_id', $program->id)
            ->select([
                'program_members.id as registration_id',
                'program_members.program_id',
                'program_members.member_id',
                'program_members.status',
                'program_members.registration_type',
                'program_members.registered_at',
                'program_members.withdrawn_at',
                'program_members.withdrawal_reason',
                'users.name as user_name',
                'users.email as user_email',
                'members.nim as member_nim',
                'members.phone as member_phone',
                'divisions.name as division_name',
            ])
            ->orderBy('program_members.registered_at', 'asc')
            ->get();

        return response()->json([
            'success' => true,
            'message' => 'Daftar pendaftar program kerja berhasil diambil.',
            'data'    => $participants,
        ]);
    }

    // ----------------------------------------------------------------
    // POST /api/programs/{program}/participants
    // Menambahkan peserta program kerja secara manual oleh Admin/Pengurus
    // Akses: Admin (semua divisi) dan Pengurus (divisi sendiri)
    // ----------------------------------------------------------------
    public function addParticipant(Request $request, Program $program)
    {
        $user = $request->user()->load(['roles', 'member']);
        $denial = $this->checkPermission($user, $program->division_id);
        if ($denial) {
            return response()->json([
                'success' => false,
                'message' => $denial['message'],
            ], $denial['code']);
        }

        $validated = $request->validate([
            'member_id' => ['required', 'integer', 'exists:members,id'],
        ], [
            'member_id.required' => 'Anggota wajib dipilih.',
            'member_id.exists'   => 'Data anggota tidak ditemukan.',
        ]);

        if (in_array($program->status, ['Completed', 'Cancelled'])) {
            return response()->json([
                'success' => false,
                'message' => 'Tidak dapat menambahkan peserta karena program kerja sudah selesai atau dibatalkan.',
            ], 422);
        }

        $memberId = (int) $validated['member_id'];
        $member = Member::with('user')->find($memberId);
        if (!$member || !$member->user || !$member->user->is_active) {
            return response()->json([
                'success' => false,
                'message' => 'Akun anggota tidak aktif dan tidak dapat ditambahkan sebagai peserta.',
            ], 422);
        }

        return DB::transaction(function () use ($program, $memberId) {
            $existing = DB::table('program_members')
                ->where('program_id', $program->id)
                ->where('member_id', $memberId)
                ->lockForUpdate()
                ->first();

            if ($existing) {
                if (
                    $existing->withdrawn_at === null &&
                    !in_array($existing->status, ['Ditolak', 'Dibatalkan', 'Rejected', 'Cancelled', 'Withdrawn'])
                ) {
                    return response()->json([
                        'success' => false,
                        'message' => 'Anggota tersebut sudah terdaftar pada program kerja ini.',
                    ], 422);
                }
            }

            if ($program->quota !== null && $program->quota > 0) {
                $currentCount = DB::table('program_members')
                    ->where('program_id', $program->id)
                    ->whereNull('withdrawn_at')
                    ->whereNotIn('status', ['Ditolak', 'Dibatalkan', 'Rejected', 'Cancelled', 'Withdrawn'])
                    ->where('member_id', '!=', $memberId)
                    ->count();

                if ($currentCount >= $program->quota) {
                    return response()->json([
                        'success' => false,
                        'message' => 'Kuota peserta untuk program kerja ini sudah penuh.',
                    ], 422);
                }
            }

            if ($existing) {
                DB::table('program_members')
                    ->where('id', $existing->id)
                    ->update([
                        'status'            => 'Accepted',
                        'registration_type' => $program->registration_type ?: 'Internal',
                        'registered_at'     => Carbon::now(),
                        'withdrawn_at'      => null,
                        'withdrawal_reason' => null,
                        'updated_at'        => Carbon::now(),
                    ]);
            } else {
                DB::table('program_members')->insert([
                    'program_id'        => $program->id,
                    'member_id'         => $memberId,
                    'status'            => 'Accepted',
                    'registration_type' => $program->registration_type ?: 'Internal',
                    'registered_at'     => Carbon::now(),
                    'created_at'        => Carbon::now(),
                    'updated_at'        => Carbon::now(),
                ]);
            }

            $program->load([
                'division',
                'pic.user',
                'members' => function ($q) {
                    $q->whereNull('program_members.withdrawn_at')
                      ->whereNotIn('program_members.status', ['Ditolak', 'Dibatalkan', 'Rejected', 'Cancelled', 'Withdrawn'])
                      ->with(['user', 'division']);
                },
            ])->loadCount([
                'members' => $this->activeMembersCountScope(),
                'schedules',
            ]);
            $this->attachCommitteeCounts($program);

            return response()->json([
                'success' => true,
                'message' => 'Peserta berhasil ditambahkan ke program kerja.',
                'data'    => $program,
            ], 201);
        });
    }
}
