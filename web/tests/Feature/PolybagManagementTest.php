<?php

namespace Tests\Feature;

use App\Models\Alert;
use App\Models\ClimateReading;
use App\Models\Diagnosis;
use App\Models\Polybag;
use App\Models\RipenessScan;
use App\Models\SensorReading;
use App\Models\Threshold;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\File;
use Laravel\Sanctum\PersonalAccessToken;
use Tests\TestCase;

class PolybagManagementTest extends TestCase
{
    use RefreshDatabase;

    public function test_admin_can_create_update_and_delete_a_pot_with_normalized_number_and_block(): void
    {
        $this->actingAs(User::factory()->create(['role' => 'admin']));

        $this->post(route('polybags.store'), ['number' => '5', 'block' => 'north2'])
            ->assertRedirect(route('polybags.index'))
            ->assertSessionHas('status', 'Pot POT-05 berhasil ditambahkan.');
        $pot = Polybag::query()->where('code', 'POT-05')->firstOrFail();
        $this->assertSame('NORTH2', $pot->block);

        $this->put(route('polybags.update', $pot), [
            'block' => 'east3',
            'location' => 'Bedeng Timur',
            'is_active' => '0',
        ])->assertRedirect();
        $this->assertDatabaseHas('polybags', [
            'id' => $pot->id,
            'block' => 'EAST3',
            'location' => 'Bedeng Timur',
            'is_active' => false,
        ]);

        $this->delete(route('polybags.destroy', $pot))->assertRedirect(route('polybags.index'));
        $this->assertDatabaseMissing('polybags', ['id' => $pot->id]);
    }

    public function test_duplicate_numbers_and_invalid_block_are_rejected(): void
    {
        $admin = User::factory()->create(['role' => 'admin']);
        Polybag::factory()->create(['code' => 'POT-05']);

        $this->actingAs($admin)
            ->from(route('polybags.index'))
            ->post(route('polybags.store'), ['number' => 5, 'block' => 'A'])
            ->assertSessionHasErrors(['code']);
        $this->from(route('polybags.index'))
            ->post(route('polybags.store'), ['number' => 6, 'block' => 'A-?'])
            ->assertSessionHasErrors(['block']);
        $this->from(route('polybags.index'))
            ->post(route('polybags.store'), ['number' => 1000, 'block' => 'A'])
            ->assertSessionHasErrors(['number']);
    }

    public function test_api_accepts_number_returns_saved_active_default_and_blocks_are_real(): void
    {
        $admin = User::factory()->create(['role' => 'admin']);
        $token = $admin->createToken('test')->plainTextToken;
        $pot = $this->withToken($token)->postJson('/api/polybags', [
            'number' => 12,
            'block' => 'green2',
        ])->assertCreated()
            ->assertJsonPath('data.code', 'POT-12')
            ->assertJsonPath('data.block', 'GREEN2')
            ->assertJsonPath('data.is_active', true)
            ->assertJsonMissingPath('data.number');

        $this->getJson('/api/blocks')
            ->assertOk()
            ->assertJsonPath('data.0.block', 'GREEN2')
            ->assertJsonPath('data.0.polybags_count', 1);
        $this->assertDatabaseHas('polybags', [
            'id' => $pot->json('data.id'),
            'is_active' => true,
        ]);
    }

    public function test_api_pot_delete_conflicts_when_readings_or_diagnoses_exist(): void
    {
        $admin = User::factory()->create(['role' => 'admin']);
        $token = $admin->createToken('test')->plainTextToken;
        $pot = Polybag::factory()->create();
        SensorReading::factory()->create(['polybag_id' => $pot->id]);

        $this->withToken($token)
            ->deleteJson("/api/polybags/{$pot->id}")
            ->assertStatus(409)
            ->assertExactJson(['message' => 'Pot memiliki riwayat pembacaan atau diagnosis dan tidak dapat dihapus. Nonaktifkan pot sebagai gantinya.']);
        $this->assertDatabaseHas('polybags', ['id' => $pot->id]);

        $secondPot = Polybag::factory()->create();
        Diagnosis::factory()->create([
            'user_id' => $admin->id,
            'polybag_id' => $secondPot->id,
        ]);
        $this->deleteJson("/api/polybags/{$secondPot->id}")->assertStatus(409);
    }

    public function test_polybag_list_paginates_ten_records_and_uses_real_block_values(): void
    {
        Polybag::factory()->count(11)->sequence(
            fn ($sequence) => ['code' => sprintf('POT-%02d', $sequence->index + 1), 'block' => 'BLOCK9'],
        )->create();

        $this->actingAs(User::factory()->create(['role' => 'admin']))
            ->get(route('polybags.index', ['page' => 2]))
            ->assertOk()
            ->assertSee('Halaman 2')
            ->assertSee('POT-11')
            ->assertSee('BLOCK9');
    }

    public function test_demo_cleanup_defaults_to_dry_run_and_removes_only_selected_data_after_exact_confirmation(): void
    {
        $user = User::factory()->create(['role' => 'petani']);
        $user->createToken('cleanup-test');
        $pot = Polybag::factory()->create([
            'code' => 'POT-PM-CASE',
            'block' => 'PM1',
        ]);
        SensorReading::factory()->create(['polybag_id' => $pot->id]);
        $diagnosis = Diagnosis::factory()->create([
            'user_id' => $user->id,
            'polybag_id' => $pot->id,
            'image_path' => null,
        ]);
        $ripenessScan = RipenessScan::factory()->create([
            'polybag_id' => $pot->id,
            'user_id' => $user->id,
            'counts' => ['Ripe' => 2],
        ]);
        Alert::factory()->create(['polybag_id' => $pot->id]);
        $unrelatedPot = Polybag::factory()->create(['code' => 'POT-99']);
        $climate = ClimateReading::factory()->create([
            'temperature' => 20.5,
            'humidity' => 76,
            'recorded_at' => now()->setTime(8, 0),
        ]);
        $usersCount = User::query()->count();
        $tokensCount = PersonalAccessToken::query()->count();
        $thresholdCount = Threshold::query()->count();

        Artisan::call('app:hapus-data-demo');
        $this->assertDatabaseHas('polybags', ['id' => $pot->id]);
        $this->assertDatabaseHas('climate_readings', ['id' => $climate->id]);

        $this->artisan('app:hapus-data-demo --hapus')
            ->expectsQuestion('Ketik YA untuk menghapus kandidat di atas', 'YA')
            ->assertExitCode(0);

        $this->assertDatabaseMissing('polybags', ['id' => $pot->id]);
        $this->assertDatabaseMissing('diagnoses', ['id' => $diagnosis->id]);
        $this->assertDatabaseMissing('ripeness_scans', ['id' => $ripenessScan->id]);
        $this->assertDatabaseMissing('climate_readings', ['id' => $climate->id]);
        $this->assertDatabaseHas('polybags', ['id' => $unrelatedPot->id]);
        $this->assertSame($usersCount, User::query()->count());
        $this->assertSame($tokensCount, PersonalAccessToken::query()->count());
        $this->assertSame($thresholdCount, Threshold::query()->count());
    }

    public function test_demo_cleanup_is_blocked_in_production(): void
    {
        $this->app['env'] = 'production';

        $this->artisan('app:hapus-data-demo')->assertExitCode(1);

        $this->app['env'] = 'testing';
    }

    public function test_application_code_has_no_dummy_data_service_references(): void
    {
        $appFiles = collect([
            ...File::allFiles(app_path()),
            ...File::allFiles(resource_path()),
            ...File::allFiles(base_path('routes')),
            ...File::allFiles(database_path('seeders')),
        ]);

        $this->assertFileDoesNotExist(app_path('Services/DummyDataService.php'));
        foreach ($appFiles as $file) {
            $this->assertStringNotContainsString('DummyDataService', $file->getContents(), $file->getPathname());
        }
    }
}
