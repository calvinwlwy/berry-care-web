@extends('layouts.app')

@section('content')
    @php($activeAlertTotal = array_sum($summary['alerts_by_severity']))
    <div class="flex flex-col gap-5">
        <section class="flex flex-col justify-between gap-3 sm:flex-row sm:items-center">
            <div>
                <h1 class="font-display text-[23px] leading-tight font-bold tracking-tight text-berry-ink">Ringkasan Kondisi Kebun</h1>
                <p class="mt-1.5 text-xs text-berry-muted">Data tersimpan untuk {{ $today }}.</p>
                <div class="mt-2 flex flex-wrap gap-2 text-[10px]">
                    <span class="rounded-full bg-berry-canvas px-2.5 py-1 text-berry-muted">Data iklim: {{ $climateAge }}</span>
                    <span class="rounded-full bg-berry-canvas px-2.5 py-1 text-berry-muted">Data tanah: {{ $soilAge }}</span>
                </div>
            </div>
            <div class="text-[10px] text-berry-muted">Pembaruan terakhir: {{ $updatedAt }}</div>
        </section>

        <section class="grid grid-cols-1 gap-3 sm:grid-cols-2 min-[1180px]:grid-cols-4">
            @foreach ([
                ['Pot Aktif', $summary['active_polybags'], 'sprout'],
                ['Pot Optimal', $summary['optimal_polybags'], 'check'],
                ['Kekurangan Hara', $summary['deficient_polybags'], 'alert'],
                ['Peringatan Aktif', $activeAlertTotal, 'bell'],
            ] as [$label, $value, $icon])
                <x-card class="relative overflow-hidden p-[17px]">
                    <span class="absolute top-4 right-4 grid size-[34px] place-items-center rounded-control bg-berry-green-soft text-berry-green"><x-icon :name="$icon"/></span>
                    <p class="pr-11 text-[10px] text-berry-muted">{{ $label }}</p>
                    <p class="mt-3.5 font-display text-xl font-bold tracking-tight">{{ $value }}</p>
                </x-card>
            @endforeach
        </section>

        <section>
            <x-card>
                <x-section-title title="Estimasi Kematangan Stroberi" description="Jumlah dari pemindaian terakhir tiap pot aktif dalam 7 hari">
                    <x-slot:action><span class="text-[9px] text-berry-muted">{{ $summary['ripeness_summary']['polybag_count'] }} pot dipindai</span></x-slot:action>
                </x-section-title>
                @if ($summary['ripeness_summary']['counts'])
                    <div class="flex flex-wrap gap-2">
                        @foreach ($summary['ripeness_summary']['counts'] as $class => $count)
                            <x-badge tone="green">{{ $class }}: {{ $count }}</x-badge>
                        @endforeach
                    </div>
                @else
                    <div class="grid min-h-20 place-items-center rounded-control border border-dashed border-berry-border text-center text-xs text-berry-muted">
                        Belum ada pemindaian kematangan dalam 7 hari terakhir.
                    </div>
                @endif
            </x-card>
        </section>

        <section class="grid grid-cols-1 gap-3 min-[1180px]:grid-cols-[minmax(0,1.85fr)_minmax(280px,.8fr)]">
            <x-card class="min-w-0">
                <x-section-title title="Mikroklimat 24 Jam" description="Pembacaan suhu dan kelembapan kebun yang tersimpan">
                    <x-slot:action>
                        @if ($summary['latest_climate'])
                            <span class="text-[9px] text-berry-muted">Terbaru {{ \Illuminate\Support\Carbon::parse($summary['latest_climate']->recorded_at)->format('d M H:i') }}</span>
                        @endif
                    </x-slot:action>
                </x-section-title>
                @if (count($climate['labels']))
                    <div class="h-[230px] w-full">
                        <canvas id="climate-chart" data-chart='@json($climate)' aria-label="Grafik suhu dan kelembapan 24 jam" role="img"></canvas>
                    </div>
                @else
                    <div class="grid min-h-48 place-items-center rounded-control border border-dashed border-berry-border text-center text-xs text-berry-muted">
                        Belum ada pembacaan iklim dalam 24 jam terakhir.
                    </div>
                @endif
            </x-card>

            <x-card class="flex flex-col">
                <x-section-title title="Peringatan Aktif" description="Peringatan terbaru dari sistem">
                    <x-slot:action><a href="{{ route('polybags.index') }}#active-alerts" class="text-[10px] font-semibold text-berry-green hover:underline">Lihat di Lahan & Polybag</a></x-slot:action>
                </x-section-title>
                @forelse ($summary['active_alerts'] as $alert)
                    @php($tone = ['critical' => 'red', 'warning' => 'amber', 'info' => 'blue'][$alert->severity] ?? 'slate')
                    <div class="border-b border-slate-100 py-2.5 last:border-0">
                        <div class="flex items-center justify-between gap-2">
                            <x-badge :tone="$tone">{{ ['critical' => 'Kritis', 'warning' => 'Waspada', 'info' => 'Informasi'][$alert->severity] ?? $alert->severity }}</x-badge>
                            <span class="text-[9px] text-berry-muted">{{ $alert->created_at?->diffForHumans() }}</span>
                        </div>
                        <p class="mt-2 text-[11px] font-semibold text-berry-ink">{{ $alert->message }}</p>
                        <p class="mt-1 text-[10px] text-berry-muted">{{ $alert->polybag?->code ?? 'Kebun' }}</p>
                    </div>
                @empty
                    <p class="grid min-h-32 place-items-center text-center text-xs text-berry-muted">Tidak ada peringatan aktif.</p>
                @endforelse
            </x-card>
        </section>

        <section class="grid grid-cols-1 gap-3 min-[1180px]:grid-cols-[1.25fr_1fr]">
            <x-card>
                <x-section-title title="Pot Terbaru Diperbarui" description="Pembacaan terakhir yang tersimpan">
                    <x-slot:action><a href="{{ route('polybags.index') }}" class="text-[10px] font-semibold text-berry-green hover:underline">Lihat semua</a></x-slot:action>
                </x-section-title>
                <x-table>
                    <thead><tr class="border-y border-berry-border bg-berry-canvas text-berry-muted"><th class="px-4 py-2.5">ID Pot</th><th class="px-4 py-2.5">Blok</th><th class="px-4 py-2.5">Kadar air</th><th class="px-4 py-2.5">Status</th><th class="px-4 py-2.5">Waktu</th></tr></thead>
                    <tbody>
                        @forelse ($polybags as $pot)
                            @php($reading = $pot->latestReading)
                            <tr class="border-b border-slate-100 last:border-0">
                                <td class="px-4 py-3 font-semibold">{{ $pot->code }}</td>
                                <td class="px-4 py-3">{{ $pot->block }}</td>
                                <td class="px-4 py-3">{{ $reading && $reading->soil_moisture !== null ? number_format($reading->soil_moisture, 1).'%' : '—' }}</td>
                                <td class="px-4 py-3"><x-badge :tone="['optimal' => 'green', 'deficient' => 'amber', 'unknown' => 'slate'][$pot->web_status]">{{ ['optimal' => 'Optimal', 'deficient' => 'Kekurangan hara', 'unknown' => 'Belum ada data'][$pot->web_status] }}</x-badge></td>
                                <td class="px-4 py-3 text-berry-muted">{{ $reading?->recorded_at?->format('d M H:i') ?? '—' }}</td>
                            </tr>
                        @empty
                            <tr><td colspan="5" class="px-4 py-8 text-center text-berry-muted">Belum ada pot. Klik Tambah Pot untuk memulai.</td></tr>
                        @endforelse
                    </tbody>
                </x-table>
            </x-card>

            <x-card>
                <x-section-title title="Aktivitas Terbaru" description="Peringatan, diagnosis, dan pembacaan sensor">
                    <x-slot:action><span class="text-[10px] text-berry-muted">{{ $summary['diagnoses_today'] }} diagnosis hari ini</span></x-slot:action>
                </x-section-title>
                <div class="flex flex-col">
                    @forelse ($activities as $activity)
                        <div class="flex items-start justify-between gap-3 border-b border-slate-100 py-2.5 last:border-0">
                            <div class="min-w-0">
                                <p class="text-[11px] font-semibold text-berry-ink">{{ $activity['label'] }}</p>
                                <p class="mt-1 text-[10px] text-berry-muted">{{ ['alert' => 'Peringatan', 'diagnosis' => 'Diagnosis', 'reading' => 'Pembacaan'][$activity['kind']] ?? ucfirst($activity['kind']) }} • {{ $activity['detail'] }}</p>
                            </div>
                            <time class="shrink-0 text-[9px] text-berry-muted">{{ $activity['created_at']?->format('d M H:i') }}</time>
                        </div>
                    @empty
                        <p class="grid min-h-32 place-items-center text-center text-xs text-berry-muted">Belum ada aktivitas tersimpan.</p>
                    @endforelse
                </div>
            </x-card>
        </section>
    </div>
@endsection
