<?php

namespace Database\Factories;

use App\Models\Polybag;
use App\Models\RipenessScan;
use App\Models\User;
use Illuminate\Database\Eloquent\Factories\Factory;

/** @extends Factory<RipenessScan> */
class RipenessScanFactory extends Factory
{
    protected $model = RipenessScan::class;

    public function definition(): array
    {
        return [
            'polybag_id' => Polybag::factory(),
            'user_id' => User::factory(),
            'counts' => [],
            'detections' => null,
            'model_name' => null,
            'image_path' => null,
            'scanned_at' => now(),
        ];
    }
}
