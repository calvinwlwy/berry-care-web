<?php

namespace App\Console\Commands;

use App\Models\Alert;
use App\Models\ClimateReading;
use App\Models\Diagnosis;
use App\Models\Polybag;
use App\Models\RipenessScan;
use App\Models\SensorReading;
use Illuminate\Console\Command;
use Illuminate\Database\Eloquent\Collection as EloquentCollection;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;

class HapusDataDemo extends Command
{
    protected $signature = 'app:hapus-data-demo {--hapus : Hapus data setelah konfirmasi YA}';

    protected $description = 'Tinjau dan hapus data demo Berry Care tanpa menyentuh akun atau threshold';

    public function handle(): int
    {
        if (app()->isProduction()) {
            $this->error('Perintah ini tidak dapat dijalankan di production.');

            return self::FAILURE;
        }

        $polybags = Polybag::query()
            ->where(function ($query): void {
                $query->whereIn('code', array_map(static fn (int $number) => sprintf('POT-%02d', $number), range(1, 8)))
                    ->orWhere('code', 'like', 'POT-PM-%')
                    ->orWhere('code', 'like', 'POT-CRUD-%');
            })
            ->orderBy('code')
            ->get(['id', 'code', 'block', 'location']);
        $polybagIds = $polybags->modelKeys();

        $readings = SensorReading::query()
            ->whereIn('polybag_id', $polybagIds)
            ->with('polybag:id,code')
            ->orderBy('recorded_at')
            ->get(['id', 'polybag_id', 'soil_moisture', 'nitrogen', 'phosphorus', 'potassium', 'recorded_at']);
        $diagnoses = Diagnosis::query()
            ->whereIn('polybag_id', $polybagIds)
            ->with('polybag:id,code')
            ->orderBy('scanned_at')
            ->get(['id', 'polybag_id', 'label', 'scanned_at', 'image_path']);
        $ripenessScans = RipenessScan::query()
            ->whereIn('polybag_id', $polybagIds)
            ->with('polybag:id,code')
            ->orderBy('scanned_at')
            ->get(['id', 'polybag_id', 'counts', 'scanned_at']);
        $polybagAlerts = Alert::query()->whereIn('polybag_id', $polybagIds)->orderBy('id')->get(['id', 'polybag_id', 'type', 'message']);
        $demoAlerts = Alert::query()
            ->whereIn('type', ['demo_humidity_risk', 'demo_nitrogen_low'])
            ->where('source', 'manual')
            ->get(['id', 'type']);
        $climateReadings = $this->demoClimateReadings();

        $this->info('Kandidat pot: '.$polybags->count());
        foreach ($polybags as $polybag) {
            $this->line("  {$polybag->code} | Blok {$polybag->block} | ".($polybag->location ?: 'tanpa lokasi'));
        }
        $this->line('Pembacaan sensor turunan: '.$readings->count());
        foreach ($readings as $reading) {
            $this->line("  #{$reading->id} {$reading->polybag?->code} | {$reading->recorded_at->format('d M Y H:i')} | air {$reading->soil_moisture}%, N {$reading->nitrogen}, P {$reading->phosphorus}, K {$reading->potassium}");
        }
        $this->line('Diagnosis turunan: '.$diagnoses->count());
        foreach ($diagnoses as $diagnosis) {
            $this->line("  #{$diagnosis->id} {$diagnosis->polybag?->code} | {$diagnosis->label} | {$diagnosis->scanned_at->format('d M Y H:i')}");
        }
        $this->line('Pemindaian kematangan turunan: '.$ripenessScans->count());
        foreach ($ripenessScans as $scan) {
            $counts = collect($scan->counts)->map(fn ($count, $class) => $class.': '.$count)->join(', ');
            $this->line("  #{$scan->id} {$scan->polybag?->code} | {$scan->scanned_at->format('d M Y H:i')} | {$counts}");
        }
        $this->line('Peringatan terkait pot: '.$polybagAlerts->count());
        foreach ($polybagAlerts as $alert) {
            $this->line("  #{$alert->id} {$alert->type} | {$alert->message}");
        }
        $this->line('Peringatan demo kebun: '.$demoAlerts->count());
        foreach ($demoAlerts as $alert) {
            $this->line("  #{$alert->id} {$alert->type}");
        }
        $this->line('Pembacaan iklim demo yang cocok: '.$climateReadings->count());
        foreach ($climateReadings as $reading) {
            $this->line("  #{$reading->id} | {$reading->recorded_at->format('d M Y H:i')} | {$reading->temperature}°C, {$reading->humidity}% RH");
        }
        $this->line('Tabel users, personal_access_tokens, dan thresholds tidak disentuh.');

        if (! $this->option('hapus')) {
            $this->comment('Dry-run: tidak ada data yang dihapus. Gunakan --hapus lalu ketik YA untuk melanjutkan.');

            return self::SUCCESS;
        }

        if ($this->ask('Ketik YA untuk menghapus kandidat di atas', '') !== 'YA') {
            $this->info('Penghapusan dibatalkan.');

            return self::SUCCESS;
        }

        $imagePaths = $diagnoses->pluck('image_path')->filter()->all();
        DB::transaction(function () use ($polybagIds, $diagnoses, $ripenessScans, $demoAlerts, $climateReadings): void {
            Alert::query()->whereIn('polybag_id', $polybagIds)->delete();
            Alert::query()->whereIn('id', $demoAlerts->modelKeys())->delete();
            Diagnosis::query()->whereIn('id', $diagnoses->modelKeys())->delete();
            RipenessScan::query()->whereIn('id', $ripenessScans->modelKeys())->delete();
            SensorReading::query()->whereIn('polybag_id', $polybagIds)->delete();
            Polybag::query()->whereIn('id', $polybagIds)->delete();
            ClimateReading::query()->whereIn('id', $climateReadings->modelKeys())->delete();
        });

        foreach ($imagePaths as $path) {
            Storage::disk('public')->delete($path);
        }

        $this->info('Data demo terpilih berhasil dihapus.');

        return self::SUCCESS;
    }

    private function demoClimateReadings(): EloquentCollection
    {
        return ClimateReading::query()
            ->where(function ($query): void {
                foreach ([
                    ['08:00:00', 20.5, 76],
                    ['12:00:00', 23.2, 87],
                    ['16:00:00', 21.8, 82],
                ] as [$time, $temperature, $humidity]) {
                    $query->orWhere(function ($row) use ($time, $temperature, $humidity): void {
                        $row->whereTime('recorded_at', $time)
                            ->where('temperature', $temperature)
                            ->where('humidity', $humidity);
                    });
                }
            })
            ->get(['id', 'temperature', 'humidity', 'recorded_at']);
    }
}
