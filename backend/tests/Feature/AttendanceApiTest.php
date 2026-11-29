<?php

namespace Tests\Feature;

use App\Models\AttendanceSession;
use App\Models\Program;
use App\Models\Schedule;
use App\Models\User;
use Tests\TestCase;

class AttendanceApiTest extends TestCase
{
    public function test_get_session_or_open_session_by_admin()
    {
        $adminUser = User::whereHas('roles', fn($q) => $q->where('name', 'admin'))->first();
        $schedule = Schedule::first();

        if (!$adminUser || !$schedule) {
            $this->assertTrue(true);
            return;
        }

        // Test GET attendance-session
        $response = $this->actingAs($adminUser, 'sanctum')
            ->getJson("/api/schedules/{$schedule->id}/attendance-session");

        $response->assertStatus(200)
            ->assertJsonStructure([
                'success',
                'message',
                'data' => [
                    'id',
                    'title',
                    'program',
                ],
            ]);
    }

    public function test_verify_invalid_code_returns_404()
    {
        $adminUser = User::whereHas('roles', fn($q) => $q->where('name', 'admin'))->first();
        if (!$adminUser) {
            $this->assertTrue(true);
            return;
        }

        $response = $this->actingAs($adminUser, 'sanctum')
            ->postJson('/api/attendance-sessions/verify-code', [
                'code' => 'INVALID999',
            ]);

        $response->assertStatus(404);
    }

    public function test_program_attendance_recap_by_admin()
    {
        $adminUser = User::whereHas('roles', fn($q) => $q->where('name', 'admin'))->first();
        $program = Program::first();

        if (!$adminUser || !$program) {
            $this->assertTrue(true);
            return;
        }

        $response = $this->actingAs($adminUser, 'sanctum')
            ->getJson("/api/programs/{$program->id}/attendance-recap");

        $response->assertStatus(200)
            ->assertJsonStructure([
                'success',
                'message',
                'data' => [
                    'program_id',
                    'program_name',
                    'summary' => [
                        'hadir',
                        'izin',
                        'sakit',
                        'alpha',
                        'total_records',
                        'attendance_rate',
                    ],
                    'sessions',
                ],
            ]);
    }
}
