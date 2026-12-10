<?php

namespace App\Services;

use App\Http\Resources\ClimateReadingResource;
use App\Http\Resources\SensorReadingResource;
use App\Models\Alert;
use App\Models\ClimateReading;
use App\Models\Diagnosis;
use App\Models\Polybag;
use App\Models\RipenessScan;
use App\Models\SensorReading;
use Illuminate\Support\Carbon;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;

class DashboardSummaryService
{
    public function summary(): array
    {
        $evaluator = app(ThresholdEvaluator::class);
        $thresholds = $evaluator->thresholdValues();
        $polybags = Polybag::query()->with(['latestReading', 'latestRipenessScan'])->get();
        $statusCounts = ['optimal' => 0, 'deficient' => 0, 'unknown' => 0];

        foreach ($polybags as $polybag) {
            $latest = $polybag->latestReading;
            $status = $latest === null ? 'unknown' : $evaluator->evaluate($latest, $thresholds)['status'];
            $statusCounts[$status]++;
            $polybag->setAttribute('summary_status', $status);
        }

        $activeAlerts = Alert::query()->where('status', 'active');
        $alertCounts = $activeAlerts
            ->select('severity', DB::raw('COUNT(*) as total'))
            ->groupBy('severity')
            ->pluck('total', 'severity');
        $alertCounts = [
            'info' => (int) ($alertCounts['info'] ?? 0),
            'warning' => (int) ($alertCounts['warning'] ?? 0),
            'critical' => (int) ($alertCounts['critical'] ?? 0),
        ];

        $from = Carbon::today()->subDays(6);
        $averages = SensorReading::query()
            ->where('recorded_at', '>=', $from)
            ->whereNotNull('soil_moisture')
            ->selectRaw('DATE(recorded_at) as date, AVG(soil_moisture) as average')
            ->groupBy('date')
            ->pluck('average', 'date');
        $dailyAverage = collect(range(0, 6))->map(function (int $offset) use ($from, $averages): array {
            $date = $from->copy()->addDays($offset);

            return [
                'date' => $date->toDateString(),
                'average_soil_moisture' => isset($averages[$date->toDateString()])
                    ? round((float) $averages[$date->toDateString()], 2)
                    : null,
            ];
        })->all();

        $now = now();
        $climateReadings = ClimateReading::query()
            ->where('recorded_at', '>=', $now->copy()->subHours(24))
            ->where('recorded_at', '<=', $now)
            ->orderBy('recorded_at')
            ->get();
        $threshold = $thresholds['humidity_max'] ?? null;

        $activePolybagCount = $polybags->where('is_active', true)->count();
        $activeOptimalCount = $polybags->where('is_active', true)->where('summary_status', 'optimal')->count();
        $activeDeficientCount = $polybags->where('is_active', true)->where('summary_status', 'deficient')->count();
        $latestClimate = ClimateReading::query()->latest('recorded_at')->first();
        $latestSoilReading = SensorReading::query()->latest('recorded_at')->first();
        $diagnosesToday = Diagnosis::query()->whereDate('scanned_at', Carbon::today())->count();
        $latestRipenessScans = $polybags
            ->where('is_active', true)
            ->map(fn (Polybag $polybag) => $polybag->latestRipenessScan)
            ->filter(fn (?RipenessScan $scan) => $scan !== null && $scan->scanned_at->gte($from))
            ->values();
        $ripenessCounts = [];
        foreach ($latestRipenessScans as $scan) {
            foreach ($scan->counts ?? [] as $class => $count) {
                $ripenessCounts[$class] = ($ripenessCounts[$class] ?? 0) + (int) $count;
            }
        }
        ksort($ripenessCounts);
        $ripenessSummary = [
            'polybag_count' => $latestRipenessScans->count(),
            'counts' => $ripenessCounts,
            'latest_scanned_at' => $latestRipenessScans->max('scanned_at')?->toISOString(),
        ];

        $activeAlerts = Alert::query()
            ->with('polybag:id,code')
            ->where('status', 'active')
            ->latest()
            ->limit(5)
            ->get();
        $latestAlertsForActivity = Alert::query()
            ->with('polybag:id,code')
            ->latest()
            ->limit(8)
            ->get();
        $latestReadings = SensorReading::query()
            ->with('polybag:id,code')
            ->latest('recorded_at')
            ->limit(8)
            ->get();
        $latestDiagnoses = Diagnosis::query()
            ->with('polybag:id,code')
            ->latest('scanned_at')
            ->limit(8)
            ->get();

        $activities = $this->recentActivities($latestAlertsForActivity, $latestReadings, $latestDiagnoses);

        return [
            'api' => [
                'active_polybags' => $activePolybagCount,
                'polybags_by_status' => $statusCounts,
                'active_alerts_by_severity' => $alertCounts,
                'latest_climate' => $latestClimate
                    ? (new ClimateReadingResource($latestClimate))->resolve()
                    : null,
                'latest_soil_reading' => $latestSoilReading
                    ? (new SensorReadingResource($latestSoilReading))->resolve()
                    : null,
                'diagnoses_today' => $diagnosesToday,
                'average_soil_moisture_last_7_days' => $dailyAverage,
                'ripeness_summary' => $ripenessSummary,
            ],
            'web' => [
                'active_polybags' => $activePolybagCount,
                'optimal_polybags' => $activeOptimalCount,
                'deficient_polybags' => $activeDeficientCount,
                'alerts_by_severity' => $alertCounts,
                'latest_climate' => $latestClimate,
                'latest_soil_reading' => $latestSoilReading,
                'diagnoses_today' => $diagnosesToday,
                'climate' => [
                    'labels' => $climateReadings->map(fn (ClimateReading $reading) => $reading->recorded_at->format('H:i'))->all(),
                    'temperature' => $climateReadings->pluck('temperature')->all(),
                    'humidity' => $climateReadings->pluck('humidity')->all(),
                    'threshold' => $threshold,
                ],
                'active_alerts' => $activeAlerts,
                'diagnoses' => $latestDiagnoses,
                'ripeness_summary' => $ripenessSummary,
                'activities' => $activities,
                'updated_at' => $this->latestUpdateAt(),
            ],
        ];
    }

    private function recentActivities(Collection $alerts, Collection $readings, Collection $diagnoses): Collection
    {
        return $alerts->map(fn (Alert $alert) => [
            'kind' => 'alert',
            'label' => $alert->message,
            'detail' => $alert->polybag?->code ?? 'Kebun',
            'created_at' => $alert->created_at,
            'severity' => $alert->severity,
        ])->concat($diagnoses->map(fn (Diagnosis $diagnosis) => [
            'kind' => 'diagnosis',
            'label' => $diagnosis->label,
            'detail' => $diagnosis->polybag?->code ?? 'Tanpa pot',
            'created_at' => $diagnosis->scanned_at,
            'severity' => $diagnosis->severity,
        ]))->concat($readings->map(fn (SensorReading $reading) => [
            'kind' => 'reading',
            'label' => 'Pembacaan sensor tersimpan',
            'detail' => $reading->polybag?->code ?? 'Pot tidak tersedia',
            'created_at' => $reading->recorded_at,
            'severity' => 'reading',
        ]))
            ->sortByDesc('created_at')
            ->take(8)
            ->values();
    }

    private function latestUpdateAt(): ?Carbon
    {
        $timestamps = collect([
            Polybag::query()->max('updated_at'),
            Alert::query()->max('updated_at'),
            Diagnosis::query()->max('updated_at'),
            ClimateReading::query()->max('updated_at'),
            SensorReading::query()->max('updated_at'),
            RipenessScan::query()->max('updated_at'),
        ])->filter();

        return $timestamps->isEmpty()
            ? null
            : Carbon::parse($timestamps->max());
    }
}
