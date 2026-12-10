<?php

namespace App\Http\Controllers;

use App\Http\Requests\Web\IndexUsersRequest;
use App\Http\Requests\Web\StorePolybagRequest;
use App\Http\Requests\Web\StoreUserRequest;
use App\Http\Requests\Web\UpdatePolybagRequest;
use App\Http\Requests\Web\UpdateUserRequest;
use App\Http\Requests\Web\UpdateWebThresholdsRequest;
use App\Models\Alert;
use App\Models\Device;
use App\Models\Diagnosis;
use App\Models\Polybag;
use App\Models\RipenessScan;
use App\Models\SensorReading;
use App\Models\Threshold;
use App\Models\User;
use App\Services\DashboardSummaryService;
use App\Services\ThresholdEvaluator;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\View\View;

class ManagementController extends Controller
{
    public function __construct(
        private readonly DashboardSummaryService $summary,
        private readonly ThresholdEvaluator $evaluator,
    ) {}

    public function polybags(Request $request): View
    {
        $filters = $request->validate([
            'q' => ['nullable', 'string', 'max:100'],
            'block' => ['nullable', 'string', 'max:10'],
            'status' => ['nullable', 'in:optimal,deficient,unknown,alert'],
            'severity' => ['nullable', 'in:info,warning,critical'],
            'page' => ['nullable', 'integer', 'min:1'],
        ]);
        $thresholds = $this->evaluator->thresholdValues();
        $query = Polybag::query()
            ->with([
                'latestReading',
                'latestRipenessScan',
                'ripenessScans' => fn (HasMany $scans) => $scans->latest('scanned_at')->limit(10),
                'alerts' => fn (HasMany $alerts) => $alerts->where('status', 'active')->latest(),
                'readings' => fn (HasMany $readings) => $readings->latest('recorded_at')->limit(30),
            ])
            ->orderBy('code');

        if (! empty($filters['q'])) {
            $search = $filters['q'];
            $query->where(fn (Builder $builder) => $builder
                ->where('code', 'like', '%'.$search.'%')
                ->orWhere('location', 'like', '%'.$search.'%'));
        }
        if (! empty($filters['block'])) {
            $query->where('block', $filters['block']);
        }
        if (($filters['status'] ?? null) === 'unknown') {
            $query->whereDoesntHave('latestReading');
        } elseif (($filters['status'] ?? null) === 'deficient') {
            $this->applyReadingViolationFilter($query, $thresholds, true);
        } elseif (($filters['status'] ?? null) === 'optimal') {
            $this->applyReadingViolationFilter($query, $thresholds, false);
        } elseif (($filters['status'] ?? null) === 'alert') {
            $query->whereHas('alerts', fn (Builder $alerts) => $alerts->where('status', 'active'));
        }

        $polybags = $query->paginate(10)->withQueryString();
        foreach ($polybags as $polybag) {
            $evaluation = $polybag->latestReading
                ? $this->evaluator->evaluate($polybag->latestReading, $thresholds)
                : ['status' => 'unknown'];
            $polybag->setAttribute('web_status', $evaluation['status']);
            $polybag->setAttribute('active_alert_count', $polybag->alerts->count());
            $polybag->setAttribute('highest_alert_severity', $this->highestAlertSeverity($polybag->alerts));
            $polybag->setAttribute('seven_day_readings', $polybag->readings
                ->filter(fn (SensorReading $reading) => $reading->recorded_at->gte(now()->subDays(7)))
                ->sortBy('recorded_at')
                ->values());
        }

        $webSummary = $this->summary->summary()['web'];

        return view('pages.polybag', $this->layoutData('Lahan & Polybag') + [
            'polybags' => $polybags,
            'query' => $filters['q'] ?? '',
            'block' => $filters['block'] ?? '',
            'status' => $filters['status'] ?? '',
            'blocks' => Polybag::query()->select('block')->distinct()->orderBy('block')->pluck('block'),
            'summary' => $webSummary,
            'thresholds' => $thresholds,
            'alerts' => Alert::query()
                ->with('polybag:id,code')
                ->where('status', 'active')
                ->when(! empty($filters['severity']), fn (Builder $alerts) => $alerts->where('severity', $filters['severity']))
                ->latest()
                ->paginate(10, ['*'], 'alerts_page')
                ->withQueryString(),
            'alertSeverity' => $filters['severity'] ?? '',
            'devices' => $request->user()->role === 'admin'
                ? Device::query()->with('polybag:id,code')->orderBy('name')->get()
                : collect(),
            'devicePolybags' => $request->user()->role === 'admin'
                ? Polybag::query()->where('is_active', true)->orderBy('code')->get(['id', 'code', 'block'])
                : collect(),
            'newDeviceKey' => session('newDeviceKey'),
        ]);
    }

    public function storePolybag(StorePolybagRequest $request): RedirectResponse
    {
        $values = $request->validated();
        $code = $values['code'];
        Polybag::query()->create([
            'code' => $code,
            'block' => $values['block'],
            'location' => $values['location'] ?? null,
            'is_active' => true,
        ]);

        return redirect()->route('polybags.index')->with('status', "Pot {$code} berhasil ditambahkan.");
    }

    public function updatePolybag(UpdatePolybagRequest $request, Polybag $polybag): RedirectResponse
    {
        $polybag->update($request->validated());

        return redirect()->route('polybags.index')->with('status', 'Data pot berhasil diperbarui.');
    }

    public function deletePolybag(Polybag $polybag): RedirectResponse
    {
        $this->authorize('delete', $polybag);
        if ($polybag->readings()->exists() || $polybag->diagnoses()->exists()) {
            return back()
                ->withErrors(['delete' => 'Pot memiliki riwayat pembacaan atau diagnosis dan tidak dapat dihapus. Nonaktifkan pot sebagai gantinya.'])
                ->withInput(['_form' => 'delete-polybag', 'polybag_id' => $polybag->id]);
        }
        if ($polybag->ripenessScans()->exists()) {
            return back()
                ->withErrors(['delete' => 'Pot memiliki riwayat pemindaian kematangan dan tidak dapat dihapus. Nonaktifkan pot sebagai gantinya.'])
                ->withInput(['_form' => 'delete-polybag', 'polybag_id' => $polybag->id]);
        }

        $polybag->delete();

        return redirect()->route('polybags.index')->with('status', 'Pot berhasil dihapus.');
    }

    public function resolveAlert(Request $request, Alert $alert): RedirectResponse
    {
        $this->authorize('resolve', $alert);

        if ($alert->status === 'active') {
            $alert->update([
                'status' => 'resolved',
                'resolved_at' => now(),
                'resolved_by' => $request->user()->id,
            ]);
        }

        return redirect()->route('polybags.index', ['severity' => $request->input('severity')])
            ->with('status', 'Peringatan ditandai selesai.');
    }

    public function diagnosis(Request $request): View
    {
        $filters = $request->validate([
            'q' => ['nullable', 'string', 'max:100'],
            'type' => ['nullable', 'string', 'max:10'],
            'polybag_id' => ['nullable', 'integer', 'exists:polybags,id'],
        ]);
        $query = Diagnosis::query()
            ->with(['polybag:id,code', 'kategori:id,nama_kategori'])
            ->latest('scanned_at');

        if (! empty($filters['q'])) {
            $search = $filters['q'];
            $query->where(fn (Builder $builder) => $builder
                ->where('label', 'like', '%'.$search.'%')
                ->orWhereHas('polybag', fn (Builder $polybag) => $polybag->where('code', 'like', '%'.$search.'%')));
        }
        if (! empty($filters['type'])) {
            $query->where('type', $filters['type']);
        }
        if (! empty($filters['polybag_id'])) {
            $query->where('polybag_id', $filters['polybag_id']);
        }

        $ripenessQuery = RipenessScan::query()
            ->with('polybag:id,code')
            ->latest('scanned_at');
        if (! empty($filters['q'])) {
            $search = $filters['q'];
            $ripenessQuery->whereHas('polybag', fn (Builder $polybag) => $polybag
                ->where('code', 'like', '%'.$search.'%'));
        }
        if (! empty($filters['polybag_id'])) {
            $ripenessQuery->where('polybag_id', $filters['polybag_id']);
        }

        return view('pages.diagnosis', $this->layoutData('Riwayat Diagnosis AI') + [
            'scans' => $query->paginate(10)->withQueryString(),
            'ripenessScans' => $ripenessQuery->paginate(10, ['*'], 'ripeness_page')->withQueryString(),
            'query' => $filters['q'] ?? '',
            'type' => $filters['type'] ?? '',
            'polybagId' => $filters['polybag_id'] ?? '',
            'polybags' => Polybag::query()->orderBy('code')->get(['id', 'code']),
            'typeOptions' => Diagnosis::query()->whereNotNull('type')->distinct()->orderBy('type')->pluck('type'),
        ]);
    }

    public function thresholds(): View
    {
        $thresholds = Threshold::query()->get()->keyBy('key');

        return view('pages.thresholds', $this->layoutData('Konfigurasi Threshold') + [
            'values' => [
                'humidity' => $thresholds['humidity_max']?->value,
                'water' => $thresholds['soil_moisture_min']?->value,
                'n' => $thresholds['nitrogen_min']?->value,
                'p' => $thresholds['phosphorus_min']?->value,
                'k' => $thresholds['potassium_min']?->value,
            ],
            'updatedAt' => $thresholds->max('updated_at'),
        ]);
    }

    public function saveThresholds(UpdateWebThresholdsRequest $request): RedirectResponse
    {
        $keys = [
            'humidity' => 'humidity_max',
            'water' => 'soil_moisture_min',
            'n' => 'nitrogen_min',
            'p' => 'phosphorus_min',
            'k' => 'potassium_min',
        ];
        foreach ($request->validated() as $input => $value) {
            Threshold::query()->where('key', $keys[$input])->update(['value' => $value]);
        }

        return back()->with('status', 'Pengaturan berhasil diperbarui.');
    }

    public function users(IndexUsersRequest $request): View
    {
        $filters = $request->validated();
        $query = User::query()->orderBy('name')->orderBy('id');

        if (! empty($filters['q'])) {
            $search = $filters['q'];
            $query->where(static function (Builder $builder) use ($search): void {
                $builder->where('name', 'like', '%'.$search.'%')
                    ->orWhere('email', 'like', '%'.$search.'%');
            });
        }
        if (! empty($filters['role'])) {
            $query->where('role', $filters['role']);
        }

        return view('pages.users', $this->layoutData('Manajemen Pengguna') + [
            'users' => $query->paginate(10)->withQueryString(),
            'totalUsers' => User::query()->count(),
            'query' => $filters['q'] ?? '',
            'role' => $filters['role'] ?? '',
        ]);
    }

    public function storeUser(StoreUserRequest $request): RedirectResponse
    {
        User::query()->create($request->safe()->only(['name', 'email', 'password', 'role']));

        return redirect()->route('users.index')->with('status', 'Pengguna baru berhasil ditambahkan.');
    }

    public function updateUser(UpdateUserRequest $request, User $user): RedirectResponse
    {
        $values = $request->safe()->only(['name', 'email', 'role', 'password']);
        $result = DB::transaction(function () use ($request, $user, $values): ?string {
            $adminIds = User::query()
                ->where('role', 'admin')
                ->orderBy('id')
                ->lockForUpdate()
                ->pluck('id');
            $lockedUser = User::query()->lockForUpdate()->findOrFail($user->id);

            if ($request->user()->is($lockedUser) && $values['role'] !== 'admin') {
                return 'Anda tidak dapat menurunkan peran akun admin yang sedang digunakan.';
            }

            if ($lockedUser->role === 'admin' && $values['role'] !== 'admin' && $adminIds->count() <= 1) {
                return 'Peran admin terakhir tidak dapat diubah.';
            }

            $passwordChanged = isset($values['password'])
                && ! Hash::check($values['password'], $lockedUser->password);
            if (! $passwordChanged) {
                unset($values['password']);
            }
            $roleChanged = $lockedUser->role !== $values['role'];

            $lockedUser->fill($values)->save();
            if ($passwordChanged || $roleChanged) {
                $lockedUser->tokens()->delete();
            }

            return null;
        });

        if ($result !== null) {
            return back()
                ->withErrors(['role' => $result])
                ->withInput($request->only(['name', 'email', 'role', '_form', 'user_id']));
        }

        return redirect()->route('users.index')->with('status', 'Data pengguna berhasil diperbarui.');
    }

    public function deleteUser(Request $request, User $user): RedirectResponse
    {
        $result = DB::transaction(function () use ($request, $user): ?string {
            $adminIds = User::query()
                ->where('role', 'admin')
                ->orderBy('id')
                ->lockForUpdate()
                ->pluck('id');
            $lockedUser = User::query()->lockForUpdate()->findOrFail($user->id);

            if ($request->user()->is($lockedUser)) {
                return 'Anda tidak dapat menghapus akun yang sedang digunakan.';
            }
            if ($lockedUser->role === 'admin' && $adminIds->count() <= 1) {
                return 'Admin terakhir tidak dapat dihapus.';
            }

            $lockedUser->tokens()->delete();
            $lockedUser->delete();

            return null;
        });

        if ($result !== null) {
            return back()
                ->withErrors(['delete' => $result])
                ->withInput(['_form' => 'delete', 'user_id' => $user->id]);
        }

        return redirect()->route('users.index')->with('status', 'Pengguna berhasil dihapus.');
    }

    private function applyReadingViolationFilter(Builder $query, array $thresholds, bool $violating): void
    {
        $limits = [
            'soil_moisture' => $thresholds['soil_moisture_min'] ?? null,
            'nitrogen' => $thresholds['nitrogen_min'] ?? null,
            'phosphorus' => $thresholds['phosphorus_min'] ?? null,
            'potassium' => $thresholds['potassium_min'] ?? null,
        ];
        $limits = array_filter($limits, static fn ($value) => $value !== null);
        if ($limits === []) {
            if ($violating) {
                $query->whereRaw('1 = 0');
            } else {
                $query->whereHas('latestReading');
            }

            return;
        }

        $query->whereHas('latestReading', function (Builder $reading) use ($limits, $violating): void {
            if ($violating) {
                $reading->where(function (Builder $conditions) use ($limits): void {
                    foreach ($limits as $column => $limit) {
                        if ($limit !== null) {
                            $conditions->orWhere($column, '<', $limit);
                        }
                    }
                });
            } else {
                foreach ($limits as $column => $limit) {
                    if ($limit !== null) {
                        $reading->where($column, '>=', $limit);
                    }
                }
            }
        });
        if (! $violating) {
            $query->whereDoesntHave('latestReading', function (Builder $reading) use ($limits): void {
                $reading->where(function (Builder $conditions) use ($limits): void {
                    foreach ($limits as $column => $limit) {
                        if ($limit !== null) {
                            $conditions->orWhere($column, '<', $limit);
                        }
                    }
                });
            });
        }
    }

    private function highestAlertSeverity($alerts): ?string
    {
        $rank = ['critical' => 3, 'warning' => 2, 'info' => 1];

        return $alerts->sortByDesc(fn (Alert $alert) => $rank[$alert->severity] ?? 0)->first()?->severity;
    }

    private function layoutData(string $title): array
    {
        $summary = $this->summary->summary()['web'];

        return [
            'title' => $title,
            'breadcrumb' => $title,
            'search' => '',
            'systemStatus' => $summary['alerts_by_severity']['critical'] > 0
                ? 'Ada peringatan kritis aktif'
                : 'Status berdasarkan data terbaru',
            'lastSync' => $summary['updated_at']?->timezone(config('app.timezone'))->format('d M Y H:i')
                ?? 'Belum ada data',
        ];
    }
}
