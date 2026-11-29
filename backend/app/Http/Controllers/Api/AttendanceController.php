<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Attendance;
use App\Models\AttendanceSession;
use App\Models\Member;
use App\Models\Program;
use App\Models\Schedule;
use Illuminate\Http\Request;
use Illuminate\Support\Str;
use Illuminate\Validation\Rule;

class AttendanceController extends Controller
{
    // ----------------------------------------------------------------
    // Helper: cek hak akses kelola sesi presensi
    // Admin: semua proker
    // Pengurus: hanya proker divisi sendiri
    // Anggota: tidak bisa kelola sesi
    // ----------------------------------------------------------------
    private function checkManagePermission($user, Program $program): ?array
    {
        $isAdmin = $user->roles->contains('name', 'admin');
        if ($isAdmin) return null;

        $isPengurus = $user->roles->contains('name', 'pengurus');
        if ($isPengurus) {
            $userDivisionId = $user->member?->division_id;
            if (!$userDivisionId || (int)$userDivisionId !== (int)$program->division_id) {
                return [
                    'code'    => 403,
                    'message' => 'Pengurus hanya dapat mengelola presensi pada program kerja divisi kewenangannya.',
                ];
            }
            return null;
        }

        return [
            'code'    => 403,
            'message' => 'Anggota tidak memiliki hak akses untuk mengelola sesi presensi.',
        ];
    }

    // Helper: cek apakah anggota terlibat dalam Proker (peserta / panitia / PIC)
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
    // GET /api/schedules/{schedule}/attendance-session
    // Ambil sesi presensi + daftar presensi anggota untuk satu jadwal
    // Akses: Admin & Pengurus (semua), Anggota (hanya Proker yang diikuti)
    // ----------------------------------------------------------------
    public function getSession(Request $request, Schedule $schedule)
    {
        $user    = $request->user()->load(['roles', 'member']);
        $isAdmin = $user->roles->contains('name', 'admin');
        $isPengurus = $user->roles->contains('name', 'pengurus');
        $memberId = $user->member?->id;

        $schedule->load(['program.division', 'attendanceSession.attendances.member.user']);

        if (!$isAdmin && !$isPengurus) {
            if (!$memberId || !$this->isMemberInvolved($schedule->program, $memberId)) {
                return response()->json([
                    'success' => false,
                    'message' => 'Anda tidak terlibat pada program kerja ini.',
                ], 403);
            }
        }

        return response()->json([
            'success' => true,
            'message' => 'Detail sesi presensi berhasil diambil.',
            'data'    => $schedule,
        ]);
    }

    // ----------------------------------------------------------------
    // POST /api/schedules/{schedule}/attendance-session
    // Buat sesi presensi baru untuk jadwal (generate kode & QR token)
    // Akses: Admin & Pengurus divisi
    // ----------------------------------------------------------------
    public function openSession(Request $request, Schedule $schedule)
    {
        $user    = $request->user()->load(['roles', 'member']);
        $schedule->load('program');

        $denial = $this->checkManagePermission($user, $schedule->program);
        if ($denial) {
            return response()->json([
                'success' => false,
                'message' => $denial['message'],
            ], $denial['code']);
        }

        // Jadwal sudah punya sesi presensi?
        if ($schedule->attendanceSession()->exists()) {
            return response()->json([
                'success' => false,
                'message' => 'Sesi presensi untuk jadwal ini sudah ada. Gunakan endpoint open/close untuk mengubah statusnya.',
            ], 409);
        }

        // Generate kode unik 8 karakter (huruf besar + angka) dan QR token
        do {
            $code = strtoupper(Str::random(8));
        } while (AttendanceSession::where('code', $code)->exists());

        $qrToken = Str::uuid()->toString();

        $session = AttendanceSession::create([
            'schedule_id' => $schedule->id,
            'code'        => $code,
            'qr_token'    => $qrToken,
            'opened_at'   => now(),
            'closed_at'   => null,
            'status'      => 'Open',
            'created_by'  => $user->id,
        ]);

        // Otomatis pra-isi daftar presensi dengan status Alpha untuk semua peserta + panitia
        $this->prefillAttendances($session, $schedule->program);

        $session->load('attendances.member.user');

        return response()->json([
            'success' => true,
            'message' => 'Sesi presensi berhasil dibuka.',
            'data'    => $session,
        ], 201);
    }

    // ----------------------------------------------------------------
    // PATCH /api/schedules/{schedule}/attendance-session/toggle
    // Buka atau tutup sesi presensi
    // ----------------------------------------------------------------
    public function toggleSession(Request $request, Schedule $schedule)
    {
        $user    = $request->user()->load(['roles', 'member']);
        $schedule->load('program');

        $denial = $this->checkManagePermission($user, $schedule->program);
        if ($denial) {
            return response()->json([
                'success' => false,
                'message' => $denial['message'],
            ], $denial['code']);
        }

        $session = $schedule->attendanceSession;
        if (!$session) {
            return response()->json([
                'success' => false,
                'message' => 'Sesi presensi belum dibuat untuk jadwal ini.',
            ], 404);
        }

        if ($session->status === 'Open') {
            $session->update(['status' => 'Closed', 'closed_at' => now()]);
            $message = 'Sesi presensi berhasil ditutup.';
        } else {
            $session->update(['status' => 'Open', 'closed_at' => null]);
            $message = 'Sesi presensi berhasil dibuka kembali.';
        }

        $session->load('attendances.member.user');

        return response()->json([
            'success' => true,
            'message' => $message,
            'data'    => $session,
        ]);
    }

    // ----------------------------------------------------------------
    // POST /api/attendance-sessions/{session}/check-in
    // Anggota melakukan presensi mandiri dengan kode atau QR token
    // ----------------------------------------------------------------
    public function checkIn(Request $request, AttendanceSession $session)
    {
        $user     = $request->user()->load(['roles', 'member']);
        $memberId = $user->member?->id;

        if (!$memberId) {
            return response()->json([
                'success' => false,
                'message' => 'Profil anggota tidak ditemukan.',
            ], 403);
        }

        if ($session->status !== 'Open') {
            return response()->json([
                'success' => false,
                'message' => 'Sesi presensi sudah ditutup. Hubungi panitia untuk mencatat kehadiran secara manual.',
            ], 403);
        }

        $session->load('schedule.program');
        // Cek apakah anggota terlibat dalam Proker ini
        if (!$this->isMemberInvolved($session->schedule->program, $memberId)) {
            return response()->json([
                'success' => false,
                'message' => 'Anda tidak terdaftar sebagai peserta atau panitia pada program kerja ini.',
            ], 403);
        }

        // Cek presensi sudah ada
        $attendance = Attendance::where('attendance_session_id', $session->id)
            ->where('member_id', $memberId)
            ->first();

        if ($attendance && $attendance->status === 'Hadir') {
            return response()->json([
                'success' => false,
                'message' => 'Anda sudah tercatat hadir pada sesi presensi ini.',
            ], 409);
        }

        $data = [
            'attendance_session_id' => $session->id,
            'member_id'             => $memberId,
            'status'                => 'Hadir',
            'check_in_at'           => now(),
            'method'                => 'QR',
        ];

        if ($attendance) {
            $attendance->update($data);
        } else {
            $attendance = Attendance::create($data);
        }

        return response()->json([
            'success' => true,
            'message' => 'Presensi berhasil dicatat. Selamat datang!',
            'data'    => $attendance->load('member.user'),
        ]);
    }

    // ----------------------------------------------------------------
    // PATCH /api/attendance-sessions/{session}/attendances/{attendance}
    // Panitia/Pengurus/Admin mengubah status presensi satu anggota secara manual
    // Status: Hadir, Izin, Sakit, Alpha
    // ----------------------------------------------------------------
    public function updateAttendance(Request $request, AttendanceSession $session, Attendance $attendance)
    {
        $user    = $request->user()->load(['roles', 'member']);
        $session->load('schedule.program');

        $denial = $this->checkManagePermission($user, $session->schedule->program);

        // Juga izinkan Ketua Pelaksana (PIC) kelola presensi proker-nya
        if ($denial) {
            $memberId = $user->member?->id;
            $isPic = $memberId && (int)$session->schedule->program->pic_id === $memberId;
            if (!$isPic) {
                return response()->json([
                    'success' => false,
                    'message' => $denial['message'],
                ], $denial['code']);
            }
        }

        if ((int)$attendance->attendance_session_id !== (int)$session->id) {
            return response()->json([
                'success' => false,
                'message' => 'Data presensi tidak ditemukan pada sesi ini.',
            ], 404);
        }

        $validated = $request->validate([
            'status' => ['required', 'string', Rule::in(['Hadir', 'Izin', 'Sakit', 'Alpha'])],
            'notes'  => 'nullable|string|max:255',
        ], [
            'status.required' => 'Status kehadiran wajib diisi.',
            'status.in'       => 'Status harus salah satu dari: Hadir, Izin, Sakit, Alpha.',
        ]);

        $attendance->update([
            'status'      => $validated['status'],
            'check_in_at' => $validated['status'] === 'Hadir' ? ($attendance->check_in_at ?? now()) : null,
            'method'      => 'Manual',
        ]);

        return response()->json([
            'success' => true,
            'message' => 'Status presensi berhasil diperbarui.',
            'data'    => $attendance->load('member.user'),
        ]);
    }

    // ----------------------------------------------------------------
    // POST /api/attendance-sessions/{session}/attendances
    // Tambah presensi manual untuk anggota yang belum tercatat
    // Akses: Admin, Pengurus, PIC
    // ----------------------------------------------------------------
    public function storeAttendance(Request $request, AttendanceSession $session)
    {
        $user    = $request->user()->load(['roles', 'member']);
        $session->load('schedule.program');

        $denial = $this->checkManagePermission($user, $session->schedule->program);
        if ($denial) {
            $memberId = $user->member?->id;
            $isPic = $memberId && (int)$session->schedule->program->pic_id === $memberId;
            if (!$isPic) {
                return response()->json([
                    'success' => false,
                    'message' => $denial['message'],
                ], $denial['code']);
            }
        }

        $validated = $request->validate([
            'member_id' => 'required|integer|exists:members,id',
            'status'    => ['required', 'string', Rule::in(['Hadir', 'Izin', 'Sakit', 'Alpha'])],
        ], [
            'member_id.required' => 'Anggota wajib dipilih.',
            'member_id.exists'   => 'Anggota tidak ditemukan.',
            'status.required'    => 'Status kehadiran wajib diisi.',
            'status.in'          => 'Status harus salah satu dari: Hadir, Izin, Sakit, Alpha.',
        ]);

        // Cek duplikat
        $existing = Attendance::where('attendance_session_id', $session->id)
            ->where('member_id', $validated['member_id'])
            ->first();

        if ($existing) {
            $existing->update([
                'status'      => $validated['status'],
                'check_in_at' => $validated['status'] === 'Hadir' ? ($existing->check_in_at ?? now()) : null,
                'method'      => 'Manual',
            ]);
            return response()->json([
                'success' => true,
                'message' => 'Status presensi anggota berhasil diperbarui.',
                'data'    => $existing->load('member.user'),
            ]);
        }

        $attendance = Attendance::create([
            'attendance_session_id' => $session->id,
            'member_id'             => $validated['member_id'],
            'status'                => $validated['status'],
            'check_in_at'           => $validated['status'] === 'Hadir' ? now() : null,
            'method'                => 'Manual',
        ]);

        return response()->json([
            'success' => true,
            'message' => 'Presensi berhasil ditambahkan.',
            'data'    => $attendance->load('member.user'),
        ], 201);
    }

    // ----------------------------------------------------------------
    // GET /api/attendance-sessions/{session}/attendances
    // Daftar presensi lengkap dalam satu sesi
    // ----------------------------------------------------------------
    public function listAttendances(Request $request, AttendanceSession $session)
    {
        $user    = $request->user()->load(['roles', 'member']);
        $isAdmin = $user->roles->contains('name', 'admin');
        $isPengurus = $user->roles->contains('name', 'pengurus');
        $memberId = $user->member?->id;

        $session->load('schedule.program');

        if (!$isAdmin && !$isPengurus) {
            if (!$memberId || !$this->isMemberInvolved($session->schedule->program, $memberId)) {
                return response()->json([
                    'success' => false,
                    'message' => 'Anda tidak terlibat pada program kerja ini.',
                ], 403);
            }
        }

        $attendances = $session->attendances()
            ->with('member.user')
            ->get()
            ->map(fn($a) => $this->formatAttendance($a));

        return response()->json([
            'success' => true,
            'message' => 'Daftar presensi berhasil diambil.',
            'data'    => $attendances,
        ]);
    }

    // ----------------------------------------------------------------
    // POST /api/attendance-sessions/verify-code
    // Verifikasi kode unik presensi (cek kode 8 karakter)
    // ----------------------------------------------------------------
    public function verifyCode(Request $request)
    {
        $validated = $request->validate([
            'code' => 'required|string|max:20',
        ], [
            'code.required' => 'Kode presensi wajib diisi.',
        ]);

        $session = AttendanceSession::where('code', strtoupper(trim($validated['code'])))
            ->with('schedule.program.division')
            ->first();

        if (!$session) {
            return response()->json([
                'success' => false,
                'message' => 'Kode presensi tidak valid atau tidak ditemukan.',
            ], 404);
        }

        if ($session->status !== 'Open') {
            return response()->json([
                'success' => false,
                'message' => 'Sesi presensi dengan kode ini sudah ditutup.',
                'data'    => ['session_id' => $session->id, 'status' => $session->status],
            ], 403);
        }

        return response()->json([
            'success' => true,
            'message' => 'Kode valid. Lanjutkan presensi.',
            'data'    => [
                'session_id'   => $session->id,
                'schedule'     => $session->schedule,
                'status'       => $session->status,
            ],
        ]);
    }

    // ----------------------------------------------------------------
    // Helper: Pra-isi daftar presensi dengan status Alpha untuk seluruh
    // peserta & panitia yang terlibat dalam Proker
    // ----------------------------------------------------------------
    private function prefillAttendances(AttendanceSession $session, Program $program): void
    {
        $program->loadMissing(['members', 'sections.assignments']);

        $memberIds = collect();

        // PIC
        if ($program->pic_id) {
            $memberIds->push($program->pic_id);
        }

        // Peserta aktif
        $program->members
            ->filter(fn($m) => !$m->pivot->withdrawn_at &&
                !in_array($m->pivot->status, ['Ditolak', 'Dibatalkan', 'Rejected', 'Cancelled', 'Withdrawn']))
            ->each(fn($m) => $memberIds->push($m->id));

        // Panitia dari semua seksi
        foreach ($program->sections as $section) {
            foreach ($section->assignments as $assignment) {
                $memberIds->push($assignment->member_id);
            }
        }

        // Insert unik, hindari duplikat
        $memberIds->unique()->each(function ($memberId) use ($session) {
            Attendance::firstOrCreate([
                'attendance_session_id' => $session->id,
                'member_id'             => $memberId,
            ], [
                'status'      => 'Alpha',
                'check_in_at' => null,
                'method'      => null,
            ]);
        });
    }

    private function formatAttendance(Attendance $a): array
    {
        $member = $a->member;
        $user   = $member?->user;
        return [
            'id'                     => $a->id,
            'attendance_session_id'  => $a->attendance_session_id,
            'member_id'              => $a->member_id,
            'status'                 => $a->status,
            'check_in_at'            => $a->check_in_at?->toISOString(),
            'method'                 => $a->method,
            'member_name'            => $user?->name ?? 'Tidak Diketahui',
            'member_nim'             => $member?->nim,
            'member_division'        => $member?->division?->name,
        ];
    }

    // ----------------------------------------------------------------
    // GET /api/programs/{program}/attendance-recap
    // Rekapitulasi presensi seluruh jadwal/sesi per Program Kerja
    // Akses: Admin, Pengurus, atau Anggota yang terlibat pada proker ini
    // ----------------------------------------------------------------
    public function programRecap(Request $request, Program $program)
    {
        $user    = $request->user()->load(['roles', 'member']);
        $isAdmin = $user->roles->contains('name', 'admin');
        $isPengurus = $user->roles->contains('name', 'pengurus');
        $memberId = $user->member?->id;

        if (!$isAdmin && !$isPengurus) {
            if (!$memberId || !$this->isMemberInvolved($program, $memberId)) {
                return response()->json([
                    'success' => false,
                    'message' => 'Anda tidak memiliki hak akses melihat rekap presensi program kerja ini.',
                ], 403);
            }
        }

        $program->load(['division', 'schedules.attendanceSession.attendances.member.user']);

        $schedules = $program->schedules->sortBy('date');

        $sessionsData = [];
        $totalHadir = 0;
        $totalIzin = 0;
        $totalSakit = 0;
        $totalAlpha = 0;
        $totalRecords = 0;

        foreach ($schedules as $schedule) {
            $session = $schedule->attendanceSession;
            $hasSession = $session !== null;

            $hadirCount = 0;
            $izinCount = 0;
            $sakitCount = 0;
            $alphaCount = 0;
            $attendancesList = [];

            if ($session) {
                foreach ($session->attendances as $att) {
                    $totalRecords++;
                    switch ($att->status) {
                        case 'Hadir':
                            $hadirCount++;
                            $totalHadir++;
                            break;
                        case 'Izin':
                            $izinCount++;
                            $totalIzin++;
                            break;
                        case 'Sakit':
                            $sakitCount++;
                            $totalSakit++;
                            break;
                        default:
                            $alphaCount++;
                            $totalAlpha++;
                            break;
                    }

                    $attendancesList[] = [
                        'id' => $att->id,
                        'member_id' => $att->member_id,
                        'name' => $att->member?->user?->name ?? 'Tidak Diketahui',
                        'nim' => $att->member?->nim,
                        'status' => $att->status,
                        'check_in_at' => $att->check_in_at?->toISOString(),
                        'method' => $att->method,
                    ];
                }
            }

            $dateStr = '';
            if ($schedule->date) {
                $dateStr = is_string($schedule->date) ? explode('T', $schedule->date)[0] : $schedule->date->format('Y-m-d');
            }

            $sessionsData[] = [
                'schedule_id' => $schedule->id,
                'schedule_title' => $schedule->title,
                'schedule_type' => $schedule->schedule_type,
                'date' => $dateStr,
                'start_time' => $schedule->start_time,
                'end_time' => $schedule->end_time,
                'location' => $schedule->location,
                'has_session' => $hasSession,
                'session_id' => $session?->id,
                'session_code' => $session?->code,
                'session_status' => $session?->status,
                'counts' => [
                    'hadir' => $hadirCount,
                    'izin' => $izinCount,
                    'sakit' => $sakitCount,
                    'alpha' => $alphaCount,
                    'total' => count($attendancesList),
                ],
                'attendances' => $attendancesList,
            ];
        }

        return response()->json([
            'success' => true,
            'message' => 'Rekap presensi program kerja berhasil diambil.',
            'data' => [
                'program_id' => $program->id,
                'program_name' => $program->name,
                'division_name' => $program->division?->name,
                'total_schedules' => $schedules->count(),
                'total_sessions' => collect($sessionsData)->where('has_session', true)->count(),
                'summary' => [
                    'hadir' => $totalHadir,
                    'izin' => $totalIzin,
                    'sakit' => $totalSakit,
                    'alpha' => $totalAlpha,
                    'total_records' => $totalRecords,
                    'attendance_rate' => $totalRecords > 0 ? round(($totalHadir / $totalRecords) * 100, 1) : 0,
                ],
                'sessions' => array_values($sessionsData),
            ],
        ]);
    }
}
