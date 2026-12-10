<?php

namespace Tests\Feature;

use App\Models\ClimateReading;
use App\Models\Polybag;
use App\Models\RipenessScan;
use App\Models\SensorReading;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Tests\TestCase;

class DashboardTest extends TestCase
{
    use RefreshDatabase;

    public function test_dashboard_renders_database_climate_and_real_date(): void
    {
        ClimateReading::factory()->create([
            'temperature' => 22,
            'humidity' => 72,
            'recorded_at' => now()->subHour(),
        ]);
        $today = Carbon::now()->locale('id')->translatedFormat('j F Y');

        $this->actingAs(User::factory()->create(['role' => 'admin']))
            ->get(route('dashboard'))
            ->assertOk()
            ->assertSee('Mikroklimat 24 Jam')
            ->assertSee('id="climate-chart"', false)
            ->assertSee('22')
            ->assertSee($today)
            ->assertSee('Tidak ada peringatan aktif.');
    }

    public function test_dashboard_search_filters_recent_polybag_rows_using_code_or_location(): void
    {
        $pot = Polybag::factory()->create(['code' => 'POT-08', 'location' => 'Bedeng Utara']);
        SensorReading::factory()->create(['polybag_id' => $pot->id, 'recorded_at' => now()]);
        Polybag::factory()->create(['code' => 'POT-01', 'location' => 'Bedeng Selatan']);

        $this->actingAs(User::factory()->create(['role' => 'admin']))
            ->get(route('dashboard', ['q' => 'POT-08']))
            ->assertOk()
            ->assertSee('POT-08')
            ->assertDontSee('POT-01');

        $this->get(route('dashboard', ['q' => 'Utara']))
            ->assertOk()
            ->assertSee('POT-08')
            ->assertDontSee('POT-01');
    }

    public function test_dashboard_shows_ripeness_counts_from_latest_scans_per_active_pot(): void
    {
        $user = User::factory()->create(['role' => 'admin']);
        $pot = Polybag::factory()->create(['is_active' => true]);
        RipenessScan::factory()->create([
            'polybag_id' => $pot->id,
            'user_id' => $user->id,
            'counts' => ['Ripe' => 1],
            'scanned_at' => now()->subHour(),
        ]);
        RipenessScan::factory()->create([
            'polybag_id' => $pot->id,
            'user_id' => $user->id,
            'counts' => ['Ripe' => 3, 'Unripe' => 2],
            'scanned_at' => now(),
        ]);

        $this->actingAs($user)
            ->get(route('dashboard'))
            ->assertOk()
            ->assertSee('Estimasi Kematangan Stroberi')
            ->assertSee('Ripe: 3')
            ->assertSee('Unripe: 2');
    }
}
