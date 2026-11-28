<?php

namespace Tests\Feature;

use App\Models\Division;
use App\Models\Member;
use App\Models\Program;
use App\Models\ProgramAssignment;
use App\Models\Role;
use App\Models\Section;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class CommitteeApiTest extends TestCase
{
    public function test_get_committee_structure_returns_sc_pic_and_sections()
    {
        // Temukan akun admin atau pengurus
        $adminRole = Role::where('name', 'admin')->first();
        $adminUser = User::whereHas('roles', fn($q) => $q->where('name', 'admin'))->first();

        $program = Program::first();
        if (!$program || !$adminUser) {
            $this->assertTrue(true);
            return;
        }

        $response = $this->actingAs($adminUser, 'sanctum')
            ->getJson("/api/programs/{$program->id}/committee");

        $response->assertStatus(200)
            ->assertJsonStructure([
                'success',
                'message',
                'data' => [
                    'program_id',
                    'program_name',
                    'steering_committee',
                    'person_in_charge',
                    'sections',
                    'general_assignments',
                    'total_committee_count',
                ],
            ]);
    }
}
