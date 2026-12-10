<?php

namespace Database\Factories;

use App\Models\Device;
use App\Models\Polybag;
use Illuminate\Database\Eloquent\Factories\Factory;
use Illuminate\Support\Str;

/** @extends Factory<Device> */
class DeviceFactory extends Factory
{
    protected $model = Device::class;

    public function definition(): array
    {
        $key = 'bc_'.Str::random(48);

        return [
            'name' => fake()->words(2, true),
            'polybag_id' => Polybag::factory(),
            'key_prefix' => substr($key, 0, 8),
            'api_key_hash' => hash('sha256', $key),
            'is_active' => true,
            'last_used_at' => null,
            'last_ip' => null,
        ];
    }
}
