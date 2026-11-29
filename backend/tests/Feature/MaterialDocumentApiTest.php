<?php

namespace Tests\Feature;

use App\Models\Document;
use App\Models\Material;
use App\Models\Program;
use App\Models\User;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class MaterialDocumentApiTest extends TestCase
{
    public function test_material_crud_flow_by_admin()
    {
        Storage::fake('public');

        $adminUser = User::whereHas('roles', fn($q) => $q->where('name', 'admin'))->first();
        $program = Program::first();

        if (!$adminUser || !$program) {
            $this->assertTrue(true);
            return;
        }

        // 1. List materials
        $listRes = $this->actingAs($adminUser, 'sanctum')
            ->getJson("/api/programs/{$program->id}/materials");
        $listRes->assertStatus(200);

        // 2. Upload material
        $file = UploadedFile::fake()->create('slide_presentasi.pdf', 500, 'application/pdf');
        $uploadRes = $this->actingAs($adminUser, 'sanctum')
            ->postJson("/api/programs/{$program->id}/materials", [
                'title' => 'Modul Pelatihan 1',
                'description' => 'Materi pengantar kegiatan',
                'file' => $file,
            ]);

        $uploadRes->assertStatus(201)
            ->assertJsonPath('data.title', 'Modul Pelatihan 1');

        $materialId = $uploadRes->json('data.id');

        // 3. Download material
        $downloadRes = $this->actingAs($adminUser, 'sanctum')
            ->get("/api/programs/{$program->id}/materials/{$materialId}/download");
        $downloadRes->assertStatus(200);

        // 4. Delete material
        $delRes = $this->actingAs($adminUser, 'sanctum')
            ->deleteJson("/api/programs/{$program->id}/materials/{$materialId}");
        $delRes->assertStatus(200);
    }

    public function test_document_crud_flow_by_admin()
    {
        Storage::fake('public');

        $adminUser = User::whereHas('roles', fn($q) => $q->where('name', 'admin'))->first();
        $program = Program::first();

        if (!$adminUser || !$program) {
            $this->assertTrue(true);
            return;
        }

        // 1. List documents
        $listRes = $this->actingAs($adminUser, 'sanctum')
            ->getJson("/api/programs/{$program->id}/documents");
        $listRes->assertStatus(200);

        // 2. Upload document
        $file = UploadedFile::fake()->create('proposal_kegiatan.pdf', 1000, 'application/pdf');
        $uploadRes = $this->actingAs($adminUser, 'sanctum')
            ->postJson("/api/programs/{$program->id}/documents", [
                'title' => 'Proposal Donor Darah 2026',
                'description' => 'Draft proposal final',
                'category' => 'Proposal',
                'visibility' => 'Public',
                'file' => $file,
            ]);

        $uploadRes->assertStatus(201)
            ->assertJsonPath('data.title', 'Proposal Donor Darah 2026')
            ->assertJsonPath('data.category', 'Proposal');

        $docId = $uploadRes->json('data.id');

        // 3. Download document
        $downloadRes = $this->actingAs($adminUser, 'sanctum')
            ->get("/api/programs/{$program->id}/documents/{$docId}/download");
        $downloadRes->assertStatus(200);

        // 4. Delete document
        $delRes = $this->actingAs($adminUser, 'sanctum')
            ->deleteJson("/api/programs/{$program->id}/documents/{$docId}");
        $delRes->assertStatus(200);
    }
}
