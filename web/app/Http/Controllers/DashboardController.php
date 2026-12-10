<?php

namespace App\Http\Controllers;

use App\Models\Polybag;
use App\Services\DashboardSummaryService;
use App\Services\ThresholdEvaluator;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;
use Illuminate\View\View;

class DashboardController extends Controller
{
    public function __invoke(
        Request $request,
        DashboardSummaryService $summaryService,
        ThresholdEvaluator $evaluator,
    ): View {
        $summary = $summaryService->summary();
        $web = $summary['web'];
        $search = (string) $request->query('q', '');
        $thresholds = $evaluator->thresholdValues();
        $polybags = Polybag::query()
            ->with(['latestReading', 'latestRipenessScan'])
            ->when($search !== '', fn (Builder $query) => $query->where(
                fn (Builder $filter) => $filter
                    ->where('code', 'like', '%'.$search.'%')
                    ->orWhere('location', 'like', '%'.$search.'%'),
            ))
            ->where('is_active', true)
            ->withMax('readings', 'recorded_at')
            ->orderByDesc('readings_max_recorded_at')
            ->orderByDesc('updated_at')
            ->limit(5)
            ->get();
        foreach ($polybags as $polybag) {
            $polybag->setAttribute(
                'web_status',
                $polybag->latestReading ? $evaluator->evaluate($polybag->latestReading, $thresholds)['status'] : 'unknown',
            );
        }

        return view('pages.dashboard', [
            ...$this->layoutData($web),
            'today' => Carbon::now()->locale('id')->translatedFormat('j F Y'),
            'search' => $search,
            'summary' => $web,
            'climate' => $web['climate'],
            'polybags' => $polybags,
            'diagnoses' => $web['diagnoses'],
            'activities' => $web['activities'],
            'updatedAt' => $web['updated_at']?->diffForHumans() ?? 'Belum ada data',
            'climateAge' => $this->telemetryAge($web['latest_climate']?->recorded_at),
            'soilAge' => $this->telemetryAge($web['latest_soil_reading']?->recorded_at),
            'title' => 'Dashboard',
            'breadcrumb' => 'Dashboard',
        ]);
    }

    private function telemetryAge(?Carbon $recordedAt): string
    {
        if ($recordedAt === null) {
            return 'Belum ada data';
        }

        if ($recordedAt->lt(now()->subMinutes(15))) {
            return 'Perangkat tidak mengirim data';
        }

        if ($recordedAt->isFuture()) {
            return 'Baru saja';
        }

        $minutes = max(0, (int) $recordedAt->diffInMinutes(now()));

        return $minutes === 0 ? 'Baru saja' : "{$minutes} menit lalu";
    }

    private function layoutData(array $summary): array
    {
        return [
            'systemStatus' => $summary['alerts_by_severity']['critical'] > 0
                ? 'Ada peringatan kritis aktif'
                : 'Status berdasarkan data terbaru',
            'lastSync' => $summary['updated_at']?->timezone(config('app.timezone'))->format('d M Y H:i')
                ?? 'Belum ada data',
        ];
    }
}
