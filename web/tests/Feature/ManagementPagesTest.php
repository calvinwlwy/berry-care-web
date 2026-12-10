<?php

namespace Tests\Feature;

use App\Models\Alert;
use App\Models\Diagnosis;
use App\Models\Polybag;
use App\Models\RipenessScan;
use App\Models\Threshold;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Route;
use Tests\TestCase;

class ManagementPagesTest extends TestCase
{
    use RefreshDatabase;

    public function test_authenticated_users_can_open_management_screens_and_old_alert_url_redirects(): void
    {
        $this->actingAs(User::factory()->create(['role' => 'admin']));

        $this->get(route('polybags.index'))->assertOk()->assertSee('Data Pot');
        $this->get(route('diagnosis.index'))->assertOk()->assertSee('Riwayat Diagnosis AI');
        $this->get(route('alerts.redirect'))->assertStatus(301)->assertRedirect(route('polybags.index'));
        $this->get(route('thresholds.index'))->assertOk()->assertSee('Konfigurasi Threshold');
        $this->get(route('users.index'))->assertOk()->assertSee('Manajemen Pengguna');
        $this->assertFalse(Route::has('alerts.index'));
    }

    public function test_polybag_page_is_readable_by_farmer_without_write_actions(): void
    {
        $farmer = User::factory()->create(['role' => 'petani']);
        Polybag::factory()->create(['code' => 'POT-21', 'block' => 'X1']);

        $this->actingAs($farmer)
            ->get(route('polybags.index'))
            ->assertOk()
            ->assertSee('POT-21')
            ->assertSee('Data diterima otomatis dari perangkat')
            ->assertDontSee('Tambah Pot')
            ->assertDontSee('Catat Iklim')
            ->assertDontSee('Catat Pembacaan')
            ->assertSee('Peringatan Aktif');
        $this->assertFalse(Route::has('polybags.readings.store'));
        $this->assertFalse(Route::has('climate-readings.store'));
    }

    public function test_polybag_search_and_block_filters_use_database_records(): void
    {
        Polybag::factory()->create(['code' => 'POT-21', 'block' => 'X1', 'location' => 'Bedeng Utara']);
        Polybag::factory()->create(['code' => 'POT-22', 'block' => 'X2', 'location' => 'Bedeng Selatan']);

        $this->actingAs(User::factory()->create(['role' => 'admin']));
        $this->get(route('polybags.index', ['q' => 'Utara', 'block' => 'X1']))
            ->assertOk()
            ->assertViewHas('polybags', fn ($page) => $page->getCollection()->pluck('code')->all() === ['POT-21']);
        $this->get(route('polybags.index', ['block' => 'X2']))
            ->assertOk()
            ->assertViewHas('polybags', fn ($page) => $page->getCollection()->pluck('code')->all() === ['POT-22']);
    }

    public function test_polybag_history_displays_saved_ripeness_counts_and_source(): void
    {
        $admin = User::factory()->create(['role' => 'admin']);
        $pot = Polybag::factory()->create(['code' => 'POT-45']);
        RipenessScan::factory()->create([
            'polybag_id' => $pot->id,
            'user_id' => $admin->id,
            'counts' => ['Ripe' => 3],
            'model_name' => 'strawberry_ripeness.tflite',
        ]);

        $this->actingAs($admin)
            ->get(route('polybags.index'))
            ->assertOk()
            ->assertSee('Kematangan terakhir')
            ->assertSee('Ripe: 3')
            ->assertSee('Riwayat estimasi kematangan')
            ->assertSee('Saran model, disimpan pengguna')
            ->assertDontSee('Catat Pembacaan');
    }

    public function test_diagnosis_filters_use_stored_diagnoses_and_show_no_fake_images(): void
    {
        $user = User::factory()->create(['role' => 'admin']);
        $leaf = Diagnosis::factory()->create([
            'user_id' => $user->id,
            'type' => 'leaf',
            'label' => 'Bercak Daun Nyata',
            'image_path' => null,
        ]);
        Diagnosis::factory()->create([
            'user_id' => $user->id,
            'type' => 'fruit',
            'label' => 'Buah Matang Nyata',
        ]);

        $this->actingAs($user)
            ->get(route('diagnosis.index', ['type' => 'leaf', 'q' => $leaf->label]))
            ->assertOk()
            ->assertSee('Bercak Daun Nyata')
            ->assertDontSee('Buah Matang Nyata')
            ->assertSee('Tidak ada foto untuk diagnosis ini.');
    }

    public function test_diagnosis_history_includes_saved_ripeness_scans(): void
    {
        $user = User::factory()->create(['role' => 'admin']);
        $polybag = Polybag::factory()->create(['code' => 'POT-81']);
        RipenessScan::factory()->create([
            'polybag_id' => $polybag->id,
            'user_id' => $user->id,
            'counts' => ['Ripe' => 2],
            'detections' => [
                ['label' => 'Ripe', 'confidence' => 83.5, 'box' => [0.1, 0.2, 0.8, 0.9]],
            ],
            'model_name' => 'strawberry_ripeness.tflite',
            'image_path' => 'ripeness-scans/fruit.jpg',
        ]);

        $this->actingAs($user)
            ->get(route('diagnosis.index', ['q' => 'POT-81']))
            ->assertOk()
            ->assertSee('Riwayat Estimasi Kematangan')
            ->assertSee('POT-81')
            ->assertSee('Ripe: 2')
            ->assertSee('Saran model, disimpan pengguna')
            ->assertSee('Detail Estimasi Kematangan')
            ->assertSee('83.5%');
    }

    public function test_diagnosis_detail_shows_detection_overlay_category_and_initial_recommendation(): void
    {
        $user = User::factory()->create(['role' => 'admin']);
        Diagnosis::factory()->create([
            'user_id' => $user->id,
            'type' => 'fruit',
            'label' => 'Embun Tepung pada Buah',
            'model_name' => 'strawberry_yolo.tflite',
            'detections' => [[
                'label' => 'Powdery Mildew Fruit',
                'confidence' => 76.3,
                'box' => [0.1, 0.2, 0.8, 0.9],
            ]],
            'image_path' => 'diagnoses/example.jpg',
        ]);

        $this->actingAs($user)
            ->get(route('diagnosis.index'))
            ->assertOk()
            ->assertSee('data-detections=')
            ->assertSee('Infeksi Jamur')
            ->assertSee('Saran AI (Disimpan Pengguna)')
            ->assertSee('Rekomendasi Tindakan Awal')
            ->assertSee('Pisahkan buah yang terdampak dan periksa buah di sekitarnya');
    }

    public function test_threshold_values_are_saved_in_database_and_validation_is_reported(): void
    {
        $this->actingAs(User::factory()->create(['role' => 'admin']));
        $initial = Threshold::query()->where('key', 'humidity_max')->firstOrFail()->value;

        $this->put(route('thresholds.update'), [
            'humidity' => 82,
            'water' => 40,
            'n' => 31,
            'p' => 21,
            'k' => 121,
        ])->assertRedirect();
        $this->assertSame(82.0, (float) Threshold::query()->where('key', 'humidity_max')->firstOrFail()->value);
        $this->assertNotSame((float) $initial, 82.0);

        $this->put(route('thresholds.update'), [
            'humidity' => 120,
            'water' => 40,
            'n' => 31,
            'p' => 21,
            'k' => 121,
        ])->assertSessionHasErrors('humidity');
    }

    public function test_alert_panel_reads_database_and_resolves_alert(): void
    {
        $farmer = User::factory()->create(['role' => 'petani']);
        $pot = Polybag::factory()->create(['code' => 'POT-24']);
        $alert = Alert::factory()->create([
            'polybag_id' => $pot->id,
            'message' => 'Kadar air perlu diperiksa',
            'status' => 'active',
            'severity' => 'warning',
        ]);

        $this->actingAs($farmer)
            ->get(route('polybags.index'))
            ->assertOk()
            ->assertSee('Kadar air perlu diperiksa')
            ->assertSee('POT-24');
        $this->patch(route('alerts.resolve', $alert))
            ->assertRedirect(route('polybags.index'));
        $this->assertDatabaseHas('alerts', [
            'id' => $alert->id,
            'status' => 'resolved',
            'resolved_by' => $farmer->id,
        ]);
    }

    public function test_diagnosis_history_remains_available_without_manual_upload(): void
    {
        $this->actingAs(User::factory()->create(['role' => 'admin']))
            ->get(route('diagnosis.index'))
            ->assertOk()
            ->assertSee('Riwayat Diagnosis AI')
            ->assertDontSee('Upload Foto Manual');

        $this->assertFalse(Route::has('diagnosis.upload'));
    }
}
