<?php

namespace Tests\Feature;

use App\Models\Alert;
use App\Models\ClimateReading;
use App\Models\Device;
use App\Models\Polybag;
use App\Models\SensorReading;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\Str;
use Tests\TestCase;

class DeviceIngestionTest extends TestCase
{
    use RefreshDatabase;

    public function test_missing_wrong_and_inactive_device_keys_are_rejected_without_exposing_key(): void
    {
        Log::spy();
        $this->postJson('/api/device/readings', ['humidity' => 80])
            ->assertUnauthorized()
            ->assertExactJson(['message' => 'Kunci perangkat tidak valid.']);

        [$device] = $this->makeDevice(['is_active' => false]);
        $this->withHeader('X-Device-Key', 'bc_wrong-key')
            ->postJson('/api/device/readings', ['humidity' => 80])
            ->assertUnauthorized()
            ->assertExactJson(['message' => 'Kunci perangkat tidak valid.']);

        $secret = $this->keyFor($device);
        $this->withHeader('X-Device-Key', $secret)
            ->postJson('/api/device/readings', ['humidity' => 80])
            ->assertUnauthorized()
            ->assertExactJson(['message' => 'Kunci perangkat tidak valid.']);
        $this->assertDatabaseCount('climate_readings', 0);
        Log::shouldHaveReceived('warning')
            ->with('Invalid device authentication attempt.', \Mockery::on(
                fn (array $context): bool => array_keys($context) === ['ip', 'path'],
            ))
            ->times(3);
    }

    public function test_device_ingests_soil_data_and_empty_moisture_does_not_create_or_resolve_moisture_alerts(): void
    {
        $polybag = Polybag::factory()->create(['code' => 'POT-05']);
        [$device, $key] = $this->makeDevice(['polybag_id' => $polybag->id]);
        $headers = ['X-Device-Key' => $key];

        $this->postJson('/api/device/readings', [
            'nitrogen' => 10,
            'phosphorus' => 5,
            'potassium' => 50,
        ], $headers)->assertCreated();
        $this->assertDatabaseMissing('alerts', [
            'polybag_id' => $polybag->id,
            'type' => 'soil_moisture_low',
            'status' => 'active',
        ]);

        $this->postJson('/api/device/readings', [
            'nitrogen' => 10,
            'phosphorus' => 5,
            'potassium' => 50,
            'soil_moisture' => 10,
        ], $headers)->assertCreated()
            ->assertJsonPath('message', 'Data diterima.')
            ->assertJsonPath('data.climate_reading_id', null);
        $lastUsedAt = $device->fresh()->last_used_at;

        $moistureAlert = Alert::query()->where('type', 'soil_moisture_low')->firstOrFail();
        $this->assertDatabaseHas('sensor_readings', [
            'polybag_id' => $polybag->id,
            'soil_moisture' => 10,
        ]);

        $response = $this->postJson('/api/device/readings', [
            'nitrogen' => 40,
            'phosphorus' => 25,
            'potassium' => 140,
            'soil_moisture' => null,
        ], $headers)->assertCreated();
        $readingId = $response->json('data.sensor_reading_id');

        $this->assertDatabaseHas('sensor_readings', [
            'id' => $readingId,
            'soil_moisture' => null,
        ]);
        $this->assertDatabaseHas('alerts', [
            'id' => $moistureAlert->id,
            'status' => 'active',
        ]);
        $this->assertSame(1, Alert::query()
            ->where('polybag_id', $polybag->id)
            ->where('type', 'soil_moisture_low')
            ->where('status', 'active')
            ->count());
        $this->assertDatabaseHas('alerts', [
            'polybag_id' => $polybag->id,
            'type' => 'soil_moisture_low',
            'status' => 'active',
        ]);
        $this->assertNotNull($device->fresh()->last_used_at);
        $this->assertTrue($lastUsedAt->equalTo($device->fresh()->last_used_at));
        $this->assertSame('127.0.0.1', $device->fresh()->last_ip);
    }

    public function test_device_ingests_air_only_and_combined_readings_with_alert_evaluation(): void
    {
        [$device, $key] = $this->makeDevice();
        $headers = ['X-Device-Key' => $key];

        $airResponse = $this->postJson('/api/device/readings', [
            'temperature' => 24.5,
            'humidity' => 95,
        ], $headers)->assertCreated()
            ->assertJsonPath('data.sensor_reading_id', null);

        $this->assertNotNull($airResponse->json('data.climate_reading_id'));
        $this->assertDatabaseHas('climate_readings', [
            'id' => $airResponse->json('data.climate_reading_id'),
            'humidity' => 95,
        ]);
        $this->assertDatabaseHas('alerts', [
            'type' => 'humidity_high',
            'status' => 'active',
            'polybag_id' => null,
        ]);

        $polybag = Polybag::factory()->create(['code' => 'POT-08']);
        [$soilDevice, $soilKey] = $this->makeDevice(['polybag_id' => $polybag->id]);
        $combined = $this->postJson('/api/device/readings', [
            'nitrogen' => 42,
            'phosphorus' => 25,
            'potassium' => 130,
            'soil_moisture' => 55,
            'temperature' => 24.5,
            'humidity' => 82,
            'recorded_at' => now()->subMinute()->toISOString(),
        ], ['X-Device-Key' => $soilKey])->assertCreated();

        $this->assertNotNull($combined->json('data.sensor_reading_id'));
        $this->assertNotNull($combined->json('data.climate_reading_id'));
        $this->assertDatabaseCount('sensor_readings', 1);
        $this->assertDatabaseCount('climate_readings', 2);
        $this->assertTrue($soilDevice->fresh()->is_active);
    }

    public function test_bound_pot_must_match_optional_code_and_unbound_device_needs_active_pot(): void
    {
        $bound = Polybag::factory()->create(['code' => 'POT-05']);
        $other = Polybag::factory()->create(['code' => 'POT-06']);
        [, $boundKey] = $this->makeDevice(['polybag_id' => $bound->id]);
        $soil = ['nitrogen' => 40, 'phosphorus' => 25, 'potassium' => 130];

        $this->postJson('/api/device/readings', [...$soil, 'polybag_code' => $other->code], [
            'X-Device-Key' => $boundKey,
        ])->assertUnprocessable()
            ->assertJsonPath('errors.polybag_code.0', 'Kode pot berbeda dengan pot yang terikat pada perangkat.');

        [, $unboundKey] = $this->makeDevice(['polybag_id' => null]);
        $this->postJson('/api/device/readings', $soil, ['X-Device-Key' => $unboundKey])
            ->assertUnprocessable()
            ->assertJsonStructure(['errors' => ['polybag_code']]);

        $inactive = Polybag::factory()->create(['is_active' => false]);
        $this->postJson('/api/device/readings', [...$soil, 'polybag_code' => $inactive->code], [
            'X-Device-Key' => $unboundKey,
        ])->assertUnprocessable()
            ->assertJsonPath('errors.polybag_code.0', 'Pot tidak ditemukan.');

        $accepted = $this->postJson('/api/device/readings', [...$soil, 'polybag_code' => $other->code], [
            'X-Device-Key' => $unboundKey,
        ])->assertCreated();
        $this->assertDatabaseHas('sensor_readings', [
            'id' => $accepted->json('data.sensor_reading_id'),
            'polybag_id' => $other->id,
        ]);
    }

    public function test_device_payload_rejects_empty_incomplete_non_numeric_out_of_range_and_stale_values(): void
    {
        [, $key] = $this->makeDevice(['polybag_id' => Polybag::factory()]);
        $headers = ['X-Device-Key' => $key];
        $soil = [
            'nitrogen' => 42,
            'phosphorus' => 25,
            'potassium' => 130,
        ];

        $this->postJson('/api/device/readings', [], $headers)
            ->assertUnprocessable()
            ->assertJsonStructure(['errors' => ['nitrogen']]);
        $this->postJson('/api/device/readings', ['temperature' => 24], $headers)
            ->assertUnprocessable()
            ->assertJsonStructure(['errors' => ['humidity']]);
        $this->postJson('/api/device/readings', ['nitrogen' => 42], $headers)
            ->assertUnprocessable()
            ->assertJsonStructure(['errors' => ['phosphorus', 'potassium']]);
        $this->postJson('/api/device/readings', [
            ...$soil,
            'temperature' => 'NaN',
            'humidity' => 80,
        ], $headers)->assertUnprocessable()
            ->assertJsonStructure(['errors' => ['temperature']]);
        $this->postJson('/api/device/readings', [
            'temperature' => '',
            'humidity' => 80,
        ], $headers)->assertUnprocessable()
            ->assertJsonStructure(['errors' => ['temperature']]);
        $this->postJson('/api/device/readings', [
            ...$soil,
            'soil_moisture' => 101,
        ], $headers)->assertUnprocessable()
            ->assertJsonStructure(['errors' => ['soil_moisture']]);
        $this->postJson('/api/device/readings', [
            'temperature' => -11,
            'humidity' => 80,
        ], $headers)->assertUnprocessable()
            ->assertJsonStructure(['errors' => ['temperature']]);
        $this->postJson('/api/device/readings', [
            'temperature' => 24,
            'humidity' => 80,
            'recorded_at' => now()->subHours(25)->toISOString(),
        ], $headers)->assertUnprocessable()
            ->assertJsonStructure(['errors' => ['recorded_at']]);
        $this->postJson('/api/device/readings', [
            'temperature' => 24,
            'humidity' => 80,
            'recorded_at' => now()->addMinutes(6)->toISOString(),
        ], $headers)->assertUnprocessable()
            ->assertJsonStructure(['errors' => ['recorded_at']]);

        $this->assertDatabaseCount('sensor_readings', 0);
        $this->assertDatabaseCount('climate_readings', 0);
    }

    public function test_device_limits_are_applied_per_device_and_per_ip_with_retry_after(): void
    {
        [$device, $key] = $this->makeDevice();
        $deviceKey = 'device-ingest-device|'.$device->id;
        $ipKey = 'device-ingest-ip|127.0.0.1';
        RateLimiter::clear($deviceKey);
        RateLimiter::clear($ipKey);

        for ($attempt = 0; $attempt < 30; $attempt++) {
            $this->postJson('/api/device/readings', [
                'temperature' => 24,
                'humidity' => 80,
            ], ['X-Device-Key' => $key])->assertCreated();
        }
        $this->postJson('/api/device/readings', [
            'temperature' => 24,
            'humidity' => 80,
        ], ['X-Device-Key' => $key])->assertTooManyRequests()->assertHeader('Retry-After');

        RateLimiter::clear($deviceKey);
        RateLimiter::clear($ipKey);
        for ($attempt = 0; $attempt < 120; $attempt++) {
            RateLimiter::hit($ipKey, 60);
        }
        [, $otherKey] = $this->makeDevice();
        $this->postJson('/api/device/readings', [
            'temperature' => 24,
            'humidity' => 80,
        ], ['X-Device-Key' => $otherKey])->assertTooManyRequests()->assertHeader('Retry-After');

        RateLimiter::clear($deviceKey);
        RateLimiter::clear($ipKey);
    }

    public function test_device_web_management_is_admin_only_keys_are_hashed_and_displayed_once(): void
    {
        $admin = User::factory()->create(['role' => 'admin']);
        $farmer = User::factory()->create(['role' => 'petani']);
        $polybag = Polybag::factory()->create();

        $this->actingAs($farmer)
            ->get(route('polybags.index'))
            ->assertOk()
            ->assertDontSee('Perangkat');
        $this->post(route('devices.store'), ['name' => 'ESP32', 'polybag_id' => $polybag->id])
            ->assertForbidden();

        $response = $this->actingAs($admin)->followingRedirects()->post(route('devices.store'), [
            'name' => 'ESP32 Kebun A',
            'polybag_id' => $polybag->id,
        ])->assertOk()
            ->assertSee('Simpan sekarang, kunci tidak akan ditampilkan lagi.')
            ->assertSee('ESP32 Kebun A');

        preg_match('/value="(bc_[A-Za-z0-9]{48})"/', $response->getContent(), $matches);
        $this->assertArrayHasKey(1, $matches);
        $plainTextKey = $matches[1];
        $device = Device::query()->where('name', 'ESP32 Kebun A')->firstOrFail();
        $this->assertSame(hash('sha256', $plainTextKey), $device->api_key_hash);
        $this->assertSame(substr($plainTextKey, 0, 8), $device->key_prefix);
        $this->get(route('polybags.index'))->assertDontSee($plainTextKey);

        $this->put(route('devices.update', $device), [
            'name' => 'ESP32 Kebun B',
            'polybag_id' => '',
        ])->assertRedirect(route('polybags.index'));
        $this->assertDatabaseHas('devices', [
            'id' => $device->id,
            'name' => 'ESP32 Kebun B',
            'polybag_id' => null,
        ]);

        $this->post(route('devices.key.rotate', $device))->assertRedirect(route('polybags.index'));
        $rotatedKey = session('newDeviceKey');
        $this->assertIsString($rotatedKey);
        $this->assertNotSame($plainTextKey, $rotatedKey);
        $this->withHeader('X-Device-Key', $plainTextKey)
            ->postJson('/api/device/readings', ['temperature' => 24, 'humidity' => 80])
            ->assertUnauthorized();

        $this->patch(route('devices.status', $device), ['is_active' => 0])
            ->assertRedirect(route('polybags.index'));
        $this->assertDatabaseHas('devices', ['id' => $device->id, 'is_active' => false]);
        $this->delete(route('devices.destroy', $device))
            ->assertRedirect(route('polybags.index'));
        $this->assertDatabaseMissing('devices', ['id' => $device->id]);
    }

    public function test_dashboard_and_summary_ignore_null_soil_moisture_and_show_telemetry_age(): void
    {
        $polybag = Polybag::factory()->create();
        SensorReading::factory()->create([
            'polybag_id' => $polybag->id,
            'soil_moisture' => null,
            'recorded_at' => now(),
        ]);
        SensorReading::factory()->create([
            'polybag_id' => $polybag->id,
            'soil_moisture' => 60,
            'recorded_at' => now()->subDay(),
        ]);
        ClimateReading::factory()->create([
            'temperature' => 22,
            'humidity' => 70,
            'recorded_at' => now()->subMinutes(20),
        ]);

        $admin = User::factory()->create(['role' => 'admin']);
        $this->actingAs($admin)
            ->get(route('dashboard'))
            ->assertOk()
            ->assertSee('Data iklim: Perangkat tidak mengirim data')
            ->assertSee('Data tanah: Baru saja');

        $token = $admin->createToken('summary-test')->plainTextToken;
        $this->withToken($token)
            ->getJson("/api/polybags/{$polybag->id}/readings")
            ->assertOk()
            ->assertJsonPath('data.0.soil_moisture', null);

        $summary = $this->getJson('/api/dashboard/summary')->assertOk();
        $daily = collect($summary->json('data.average_soil_moisture_last_7_days'))
            ->firstWhere('date', now()->subDay()->toDateString());
        $this->assertEquals(60, $daily['average_soil_moisture']);
        $this->assertNull($summary->json('data.latest_soil_reading.soil_moisture'));
    }

    /**
     * @return array{Device, string}
     */
    private function makeDevice(array $attributes = []): array
    {
        $key = 'bc_'.Str::random(48);
        $device = Device::factory()->create([
            'polybag_id' => Polybag::factory(),
            ...$attributes,
            'key_prefix' => substr($key, 0, 8),
            'api_key_hash' => hash('sha256', $key),
        ]);

        return [$device, $key];
    }

    private function keyFor(Device $device): string
    {
        $key = 'bc_'.Str::random(48);
        $device->update([
            'key_prefix' => substr($key, 0, 8),
            'api_key_hash' => hash('sha256', $key),
        ]);

        return $key;
    }
}
