<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\StoreDeviceReadingRequest;
use App\Models\ClimateReading;
use App\Services\ThresholdEvaluator;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\DB;

class DeviceReadingController extends Controller
{
    public function store(
        StoreDeviceReadingRequest $request,
        ThresholdEvaluator $evaluator,
    ): JsonResponse {
        $values = $request->validated();
        $polybag = $request->attributes->get('resolved_polybag');
        $hasSoil = isset($values['nitrogen'], $values['phosphorus'], $values['potassium']);
        $hasAir = isset($values['temperature'], $values['humidity']);

        $ids = DB::transaction(function () use ($values, $polybag, $hasSoil, $hasAir, $evaluator): array {
            $sensorReadingId = null;
            $climateReadingId = null;

            if ($hasSoil) {
                $reading = $polybag->readings()->create([
                    'soil_moisture' => $values['soil_moisture'] ?? null,
                    'nitrogen' => $values['nitrogen'],
                    'phosphorus' => $values['phosphorus'],
                    'potassium' => $values['potassium'],
                    'recorded_at' => $values['recorded_at'],
                ]);
                $evaluator->synchronizeReadingAlerts($reading->load('polybag'));
                $sensorReadingId = $reading->id;
            }

            if ($hasAir) {
                $reading = ClimateReading::query()->create([
                    'temperature' => $values['temperature'],
                    'humidity' => $values['humidity'],
                    'recorded_at' => $values['recorded_at'],
                ]);
                $evaluator->synchronizeClimateAlert($reading);
                $climateReadingId = $reading->id;
            }

            return [
                'sensor_reading_id' => $sensorReadingId,
                'climate_reading_id' => $climateReadingId,
            ];
        });

        return response()->json([
            'message' => 'Data diterima.',
            'data' => $ids,
        ], 201);
    }
}
