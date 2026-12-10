<?php

namespace Tests\Feature;

use App\Models\Polybag;
use App\Models\RipenessScan;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class RipenessScanApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_authenticated_user_can_store_and_list_ripeness_scans(): void
    {
        Storage::fake('public');
        $user = User::factory()->create(['role' => 'petani']);
        $polybag = Polybag::factory()->create();
        $token = $user->createToken('test')->plainTextToken;

        $response = $this->withToken($token)->post('/api/ripeness-scans', [
            'polybag_id' => $polybag->id,
            'counts' => json_encode(['Green' => 2, 'Ripe' => 1]),
            'detections' => json_encode([
                ['label' => 'Ripe', 'confidence' => 82.4, 'box' => [0.1, 0.2, 0.6, 0.8]],
            ]),
            'model_name' => 'strawberry_ripeness.tflite',
            'scanned_at' => now()->toISOString(),
            'image' => UploadedFile::fake()->image('fruit.jpg'),
        ])->assertCreated()
            ->assertJsonPath('message', 'Pemindaian kematangan berhasil disimpan.')
            ->assertJsonPath('data.polybag_code', $polybag->code)
            ->assertJsonPath('data.counts.Green', 2)
            ->assertJsonPath('data.counts.Ripe', 1)
            ->assertJsonPath('data.detections.0.label', 'Ripe')
            ->assertJsonPath('data.is_ai_assisted', true);

        $scan = RipenessScan::query()->firstOrFail();
        Storage::disk('public')->assertExists($scan->image_path);

        $this->getJson('/api/ripeness-scans?polybag_id='.$polybag->id.'&per_page=1')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('meta.total', 1)
            ->assertJsonPath('data.0.counts.Ripe', 1);
    }

    public function test_invalid_ripeness_scan_payload_returns_field_errors(): void
    {
        $user = User::factory()->create();
        $token = $user->createToken('test')->plainTextToken;
        $inactive = Polybag::factory()->create(['is_active' => false]);

        $this->withToken($token)->postJson('/api/ripeness-scans', [
            'polybag_id' => $inactive->id,
            'counts' => ['Ripe' => -1],
            'detections' => [
                ['label' => 'Ripe', 'confidence' => 101, 'box' => [0.1, 0.2, 1.1, 0.8]],
            ],
            'scanned_at' => now()->toISOString(),
        ])->assertUnprocessable()
            ->assertJsonPath('message', 'Data yang diberikan tidak valid.')
            ->assertJsonStructure(['errors' => ['polybag_id', 'counts.Ripe', 'detections.0.confidence', 'detections.0.box.2', 'image']]);

        $this->assertDatabaseCount('ripeness_scans', 0);
    }

    public function test_ai_scan_without_detections_can_be_saved_without_manual_counts(): void
    {
        Storage::fake('public');
        $user = User::factory()->create(['role' => 'petani']);
        $polybag = Polybag::factory()->create();
        $token = $user->createToken('test')->plainTextToken;

        $this->withToken($token)->post('/api/ripeness-scans', [
            'polybag_id' => $polybag->id,
            'counts' => json_encode([]),
            'detections' => json_encode([]),
            'model_name' => 'strawberry_ripeness.tflite',
            'scanned_at' => now()->toISOString(),
            'image' => UploadedFile::fake()->image('fruit.jpg'),
        ])->assertCreated()
            ->assertJsonPath('data.counts', [])
            ->assertJsonPath('data.detections', [])
            ->assertJsonPath('data.is_ai_assisted', true);

        $this->assertDatabaseCount('ripeness_scans', 1);
    }

    public function test_ripeness_scans_require_authentication_and_protect_pots_from_deletion(): void
    {
        $this->getJson('/api/ripeness-scans')->assertUnauthorized();

        $user = User::factory()->create(['role' => 'admin']);
        $polybag = Polybag::factory()->create();
        RipenessScan::factory()->create([
            'polybag_id' => $polybag->id,
            'user_id' => $user->id,
        ]);
        $token = $user->createToken('test')->plainTextToken;

        $this->withToken($token)
            ->deleteJson("/api/polybags/{$polybag->id}")
            ->assertStatus(409);
        $this->assertDatabaseHas('polybags', ['id' => $polybag->id]);
    }
}
