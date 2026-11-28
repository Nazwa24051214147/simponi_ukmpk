<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Program;
use App\Models\Schedule;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class ScheduleController extends Controller
{
    // Helper otorisasi pengelolaan jadwal:
    // Admin dapat mengelola semua jadwal.
    // Pengurus hanya dapat mengelola jadwal pada proker divisinya.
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
                    'message' => 'Pengurus hanya dapat mengelola jadwal kegiatan pada program kerja divisi yang menjadi kewenangannya.',
                ];
            }
            return null;
        }

        return [
            'code'    => 403,
            'message' => 'Anggota tidak memiliki hak akses untuk mengelola jadwal kegiatan.',
        ];
    }

    // ----------------------------------------------------------------
    // GET /api/schedules
    // Menampilkan daftar jadwal kegiatan sesuai kewenangan role:
    // - Admin: dapat melihat seluruh jadwal kegiatan.
    // - Pengurus: dapat melihat seluruh jadwal atau difilter divisi kewenangannya.
    // - Anggota: melihat jadwal dari proker yang diikuti (sebagai peserta aktif atau panitia).
    // Parameter filter opsional: program_id, month, year, date, search.
    // ----------------------------------------------------------------
    public function index(Request $request)
    {
        $user = $request->user()->load(['roles', 'member']);
        $isAdmin = $user->roles->contains('name', 'admin');
        $isPengurus = $user->roles->contains('name', 'pengurus');
        $memberId = $user->member?->id;

        $query = Schedule::with(['program.division', 'attendanceSession']);

        if ($isAdmin) {
            // Admin bebas melihat semua jadwal
        } elseif ($isPengurus) {
            // Jika ada param scope 'my_division' atau jika role pengurus ingin melihat kewenangannya
            if ($request->boolean('my_division_only') && $user->member?->division_id) {
                $query->whereHas('program', function ($q) use ($user) {
                    $q->where('division_id', $user->member->division_id);
                });
            }
        } else {
            // Role Anggota: hanya jadwal dari Proker yang diikuti
            // Baik sebagai peserta aktif di program_members atau sebagai panitia di program_assignments/pic
            if (!$memberId) {
                return response()->json([
                    'success' => true,
                    'message' => 'Profil anggota tidak ditemukan.',
                    'data'    => [],
                ]);
            }

            $query->whereHas('program', function ($q) use ($memberId) {
                $q->where('pic_id', $memberId)
                  ->orWhereHas('members', function ($mQuery) use ($memberId) {
                      $mQuery->where('program_members.member_id', $memberId)
                             ->whereNull('program_members.withdrawn_at')
                             ->whereNotIn('program_members.status', [
                                 'Ditolak', 'Dibatalkan', 'Rejected', 'Cancelled', 'Withdrawn'
                             ]);
                  })
                  ->orWhereHas('sections.assignments', function ($aQuery) use ($memberId) {
                      $aQuery->where('member_id', $memberId);
                  });
            });
        }

        // Filter Program Kerja
        if ($request->filled('program_id')) {
            $query->where('program_id', $request->program_id);
        }

        // Filter Tanggal
        if ($request->filled('date')) {
            $query->whereDate('date', $request->date);
        }

        // Filter Bulan & Tahun
        if ($request->filled('month')) {
            $query->whereMonth('date', $request->month);
        }
        if ($request->filled('year')) {
            $query->whereYear('date', $request->year);
        }

        // Filter Pencarian
        if ($request->filled('search')) {
            $search = $request->search;
            $query->where(function ($q) use ($search) {
                $q->where('title', 'ilike', "%{$search}%")
                  ->orWhere('description', 'ilike', "%{$search}%")
                  ->orWhere('location', 'ilike', "%{$search}%")
                  ->orWhereHas('program', function ($pq) use ($search) {
                      $pq->where('name', 'ilike', "%{$search}%");
                  });
            });
        }

        $schedules = $query->orderBy('date', 'asc')
            ->orderBy('start_time', 'asc')
            ->get();

        return response()->json([
            'success' => true,
            'message' => 'Daftar jadwal kegiatan berhasil diambil.',
            'data'    => $schedules,
        ]);
    }

    // ----------------------------------------------------------------
    // GET /api/programs/{program}/schedules
    // Menampilkan jadwal kegiatan khusus suatu program kerja
    // ----------------------------------------------------------------
    public function programSchedules(Request $request, Program $program)
    {
        $user = $request->user()->load(['roles', 'member']);
        $isAdmin = $user->roles->contains('name', 'admin');
        $isPengurus = $user->roles->contains('name', 'pengurus');
        $memberId = $user->member?->id;

        // Jika bukan admin/pengurus, cek apakah anggota mengikuti proker ini
        if (!$isAdmin && !$isPengurus) {
            $isEnrolled = false;
            if ($memberId) {
                $isEnrolled = ($program->pic_id === $memberId) ||
                    $program->members()
                        ->where('program_members.member_id', $memberId)
                        ->whereNull('program_members.withdrawn_at')
                        ->whereNotIn('program_members.status', ['Ditolak', 'Dibatalkan', 'Rejected', 'Cancelled', 'Withdrawn'])
                        ->exists() ||
                    $program->sections()
                        ->whereHas('assignments', fn($aq) => $aq->where('member_id', $memberId))
                        ->exists();
            }

            if (!$isEnrolled) {
                return response()->json([
                    'success' => false,
                    'message' => 'Anda hanya dapat melihat jadwal dari program kerja yang Anda ikuti.',
                ], 403);
            }
        }

        $schedules = Schedule::where('program_id', $program->id)
            ->with(['program.division', 'attendanceSession'])
            ->orderBy('date', 'asc')
            ->orderBy('start_time', 'asc')
            ->get();

        return response()->json([
            'success' => true,
            'message' => 'Jadwal program kerja berhasil diambil.',
            'data'    => $schedules,
        ]);
    }

    // ----------------------------------------------------------------
    // POST /api/programs/{program}/schedules
    // Menambahkan jadwal kegiatan baru pada program kerja
    // Akses: Admin & Pengurus divisi penyelenggara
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

        $validated = $request->validate([
            'title'         => 'required|string|max:150',
            'description'   => 'nullable|string',
            'date'          => 'required|date',
            'schedule_type' => ['required', 'string', 'max:20', Rule::in(['Online', 'Offline', 'Hybrid'])],
            'start_time'    => 'required|date_format:H:i',
            'end_time'      => 'required|date_format:H:i|after:start_time',
            'location'      => 'nullable|string|max:255',
        ], [
            'title.required'         => 'Judul jadwal kegiatan wajib diisi.',
            'date.required'          => 'Tanggal kegiatan wajib diisi.',
            'schedule_type.required' => 'Tipe pelaksanaan (Online/Offline/Hybrid) wajib dipilih.',
            'start_time.required'    => 'Waktu mulai wajib diisi (format HH:mm).',
            'end_time.required'      => 'Waktu selesai wajib diisi (format HH:mm).',
            'end_time.after'         => 'Waktu selesai harus setelah waktu mulai.',
        ]);

        $schedule = Schedule::create([
            'program_id'    => $program->id,
            'title'         => $validated['title'],
            'description'   => $validated['description'] ?? null,
            'date'          => $validated['date'],
            'schedule_type' => $validated['schedule_type'],
            'start_time'    => $validated['start_time'],
            'end_time'      => $validated['end_time'],
            'location'      => $validated['location'] ?? null,
        ]);

        $schedule->load(['program.division', 'attendanceSession']);

        return response()->json([
            'success' => true,
            'message' => 'Jadwal kegiatan berhasil ditambahkan.',
            'data'    => $schedule,
        ], 201);
    }

    // ----------------------------------------------------------------
    // GET /api/schedules/{schedule}
    // Menampilkan detail jadwal kegiatan
    // ----------------------------------------------------------------
    public function show(Request $request, Schedule $schedule)
    {
        $schedule->load(['program.division', 'attendanceSession']);

        return response()->json([
            'success' => true,
            'message' => 'Detail jadwal berhasil diambil.',
            'data'    => $schedule,
        ]);
    }

    // ----------------------------------------------------------------
    // PUT /api/programs/{program}/schedules/{schedule}
    // Memperbarui jadwal kegiatan
    // Akses: Admin & Pengurus divisi penyelenggara
    // ----------------------------------------------------------------
    public function update(Request $request, Program $program, Schedule $schedule)
    {
        $user = $request->user()->load(['roles', 'member']);
        $denial = $this->checkManagePermission($user, $program);
        if ($denial) {
            return response()->json([
                'success' => false,
                'message' => $denial['message'],
            ], $denial['code']);
        }

        if ((int)$schedule->program_id !== (int)$program->id) {
            return response()->json([
                'success' => false,
                'message' => 'Jadwal tidak ditemukan pada program kerja ini.',
            ], 404);
        }

        $validated = $request->validate([
            'title'         => 'required|string|max:150',
            'description'   => 'nullable|string',
            'date'          => 'required|date',
            'schedule_type' => ['required', 'string', 'max:20', Rule::in(['Online', 'Offline', 'Hybrid'])],
            'start_time'    => 'required|date_format:H:i',
            'end_time'      => 'required|date_format:H:i|after:start_time',
            'location'      => 'nullable|string|max:255',
        ], [
            'title.required'         => 'Judul jadwal kegiatan wajib diisi.',
            'date.required'          => 'Tanggal kegiatan wajib diisi.',
            'schedule_type.required' => 'Tipe pelaksanaan (Online/Offline/Hybrid) wajib dipilih.',
            'start_time.required'    => 'Waktu mulai wajib diisi (format HH:mm).',
            'end_time.required'      => 'Waktu selesai wajib diisi (format HH:mm).',
            'end_time.after'         => 'Waktu selesai harus setelah waktu mulai.',
        ]);

        $schedule->update($validated);
        $schedule->load(['program.division', 'attendanceSession']);

        return response()->json([
            'success' => true,
            'message' => 'Jadwal kegiatan berhasil diperbarui.',
            'data'    => $schedule,
        ]);
    }

    // ----------------------------------------------------------------
    // DELETE /api/programs/{program}/schedules/{schedule}
    // Menghapus jadwal kegiatan
    // Akses: Admin & Pengurus divisi penyelenggara
    // ----------------------------------------------------------------
    public function destroy(Request $request, Program $program, Schedule $schedule)
    {
        $user = $request->user()->load(['roles', 'member']);
        $denial = $this->checkManagePermission($user, $program);
        if ($denial) {
            return response()->json([
                'success' => false,
                'message' => $denial['message'],
            ], $denial['code']);
        }

        if ((int)$schedule->program_id !== (int)$program->id) {
            return response()->json([
                'success' => false,
                'message' => 'Jadwal tidak ditemukan pada program kerja ini.',
            ], 404);
        }

        $schedule->delete();

        return response()->json([
            'success' => true,
            'message' => 'Jadwal kegiatan berhasil dihapus.',
        ]);
    }
}
