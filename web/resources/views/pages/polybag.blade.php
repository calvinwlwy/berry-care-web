@extends('layouts.app')

@section('content')
    <div class="flex flex-col gap-5">
        <section class="flex flex-col justify-between gap-3 sm:flex-row sm:items-center">
            <div>
                <h1 class="font-display text-[23px] leading-tight font-bold tracking-tight">Lahan & Polybag</h1>
                <p class="mt-1.5 text-xs text-berry-muted">Pantau pot, pembacaan sensor, dan peringatan aktif dari data kebun.</p>
            </div>
            <div class="flex flex-wrap gap-2">
                @if (auth()->user()->role === 'admin')
                    <x-button variant="secondary" @click="$dispatch('open-modal', 'device-manager')">Perangkat</x-button>
                    <x-button icon="plus" @click="$dispatch('open-modal', 'add-polybag')">Tambah Pot</x-button>
                @endif
            </div>
        </section>

        <section class="grid grid-cols-2 gap-3 sm:grid-cols-3 xl:grid-cols-6" aria-label="Ringkasan pot dan peringatan">
            @foreach ([
                ['Pot aktif', $summary['active_polybags'], 'green'],
                ['Optimal', $summary['optimal_polybags'], 'green'],
                ['Kekurangan hara', $summary['deficient_polybags'], 'amber'],
                ['Kritis', $summary['alerts_by_severity']['critical'], 'red'],
                ['Waspada', $summary['alerts_by_severity']['warning'], 'amber'],
                ['Informasi', $summary['alerts_by_severity']['info'], 'blue'],
            ] as [$label, $count, $tone])
                <x-card class="p-3.5">
                    <p class="text-[10px] text-berry-muted">{{ $label }}</p>
                    <strong @class([
                        'mt-1 block font-display text-xl',
                        'text-berry-green' => $tone === 'green',
                        'text-berry-amber' => $tone === 'amber',
                        'text-berry-crimson' => $tone === 'red',
                        'text-berry-blue' => $tone === 'blue',
                    ])>{{ $count }}</strong>
                </x-card>
            @endforeach
        </section>

        <details id="active-alerts" open class="overflow-hidden rounded-card border border-berry-border bg-white shadow-card">
            <summary class="flex cursor-pointer list-none flex-wrap items-center justify-between gap-3 px-4 py-3.5">
                <span>
                    <strong class="font-display text-sm">Peringatan Aktif</strong>
                    <span class="ml-2 text-[10px] text-berry-muted">{{ $alerts->total() }} aktif</span>
                </span>
                <form action="{{ route('polybags.index') }}" method="GET" class="flex items-center gap-2" @click.stop>
                    @if ($query !== '')<input type="hidden" name="q" value="{{ $query }}">@endif
                    @if ($block !== '')<input type="hidden" name="block" value="{{ $block }}">@endif
                    @if ($status !== '')<input type="hidden" name="status" value="{{ $status }}">@endif
                    <label class="sr-only" for="alert-severity">Filter tingkat peringatan</label>
                    <x-select name="severity" id="alert-severity" class="h-8" onchange="this.form.submit()">
                        <option value="">Semua tingkat</option>
                        <option value="critical" @selected($alertSeverity === 'critical')>Kritis</option>
                        <option value="warning" @selected($alertSeverity === 'warning')>Waspada</option>
                        <option value="info" @selected($alertSeverity === 'info')>Informasi</option>
                    </x-select>
                </form>
            </summary>
            <div class="overflow-x-auto">
                <table class="w-full text-left text-[11px]">
                    <thead class="border-y border-berry-border bg-berry-canvas text-berry-muted">
                        <tr>
                            <th class="px-4 py-2.5">Tingkat</th>
                            <th class="px-4 py-2.5">Pesan</th>
                            <th class="px-4 py-2.5">Pot</th>
                            <th class="px-4 py-2.5">Waktu</th>
                            <th class="px-4 py-2.5">Aksi</th>
                        </tr>
                    </thead>
                    <tbody>
                        @forelse ($alerts as $alert)
                            @php($alertTone = ['critical' => 'red', 'warning' => 'amber', 'info' => 'blue'][$alert->severity] ?? 'slate')
                            <tr class="border-b border-slate-100 last:border-0">
                                <td class="px-4 py-3"><x-badge :tone="$alertTone">{{ ['critical' => 'Kritis', 'warning' => 'Waspada', 'info' => 'Informasi'][$alert->severity] ?? $alert->severity }}</x-badge></td>
                                <td class="max-w-[520px] px-4 py-3 text-berry-slate-700">{{ $alert->message }}</td>
                                <td class="px-4 py-3 font-semibold">{{ $alert->polybag?->code ?? 'Kebun' }}</td>
                                <td class="whitespace-nowrap px-4 py-3 text-berry-muted">{{ $alert->created_at?->format('d M Y H:i') }}</td>
                                <td class="px-4 py-3">
                                    <form action="{{ route('alerts.resolve', $alert) }}" method="POST">
                                        @csrf
                                        @method('PATCH')
                                        <input type="hidden" name="severity" value="{{ $alertSeverity }}">
                                        <x-button type="submit" variant="secondary">Tandai selesai</x-button>
                                    </form>
                                </td>
                            </tr>
                        @empty
                            <tr><td colspan="5" class="px-4 py-8 text-center text-berry-muted">Tidak ada peringatan aktif.</td></tr>
                        @endforelse
                    </tbody>
                </table>
            </div>
            <div class="px-4 pb-3"><x-pagination :paginator="$alerts"/></div>
        </details>

        <x-card class="flex flex-col gap-2.5 p-3.5">
            <form action="{{ route('polybags.index') }}" method="GET" class="flex flex-col gap-2.5 lg:flex-row lg:items-center">
                <label class="sr-only" for="polybag-search">Cari kode pot atau lokasi</label>
                <input id="polybag-search" name="q" value="{{ $query }}" placeholder="Cari kode pot atau lokasi..." class="h-9 min-w-0 flex-1 rounded-control border border-berry-border px-3 text-[11px] outline-none focus:border-berry-green">
                <label class="sr-only" for="block-filter">Filter blok</label>
                <x-select name="block" id="block-filter" class="h-9 lg:w-40">
                    <option value="">Semua blok</option>
                    @foreach ($blocks as $blockOption)
                        <option value="{{ $blockOption }}" @selected($block === $blockOption)>{{ $blockOption }}</option>
                    @endforeach
                </x-select>
                <label class="sr-only" for="status-filter">Filter status</label>
                <x-select name="status" id="status-filter" class="h-9 lg:w-48">
                    <option value="">Semua status</option>
                    <option value="optimal" @selected($status === 'optimal')>Optimal</option>
                    <option value="deficient" @selected($status === 'deficient')>Kekurangan hara</option>
                    <option value="unknown" @selected($status === 'unknown')>Belum ada data</option>
                    <option value="alert" @selected($status === 'alert')>Ada peringatan</option>
                </x-select>
                <x-button type="submit" variant="secondary">Terapkan</x-button>
            </form>
        </x-card>

        <x-card>
            <x-section-title title="Data Pot" description="{{ $polybags->total() }} pot sesuai filter">
                <x-slot:action><span class="text-[10px] text-berry-muted">Halaman {{ $polybags->currentPage() }} • 10 pot per halaman</span></x-slot:action>
            </x-section-title>
            <x-table>
                <thead>
                    <tr class="border-y border-berry-border bg-berry-canvas text-berry-muted">
                        <th class="px-4 py-2.5">ID Pot</th><th class="px-4 py-2.5">Blok</th><th class="px-4 py-2.5">Lokasi</th>
                        <th class="px-4 py-2.5">Kadar Air</th><th class="px-4 py-2.5">N</th><th class="px-4 py-2.5">P</th><th class="px-4 py-2.5">K</th><th class="px-4 py-2.5">Kematangan terakhir</th>
                        <th class="px-4 py-2.5">Status</th><th class="px-4 py-2.5">Peringatan</th><th class="px-4 py-2.5">Pot</th><th class="px-4 py-2.5">Aksi</th>
                    </tr>
                </thead>
                <tbody>
                    @forelse ($polybags as $pot)
                        @php($reading = $pot->latestReading)
                        @php($statusTone = ['optimal' => 'green', 'deficient' => 'amber', 'unknown' => 'slate'][$pot->web_status])
                        @php($alertTone = ['critical' => 'red', 'warning' => 'amber', 'info' => 'blue'][$pot->highest_alert_severity] ?? 'slate')
                        <tr class="border-b border-slate-100 text-berry-slate-700 last:border-0 hover:bg-green-50/40">
                            <td class="px-4 py-3 font-semibold text-berry-ink">{{ $pot->code }}</td>
                            <td class="px-4 py-3">{{ $pot->block }}</td>
                            <td class="px-4 py-3">{{ $pot->location ?: '—' }}</td>
                            <td class="px-4 py-3">{{ $reading ? number_format($reading->soil_moisture, 1) . '%' : '—' }}</td>
                            <td class="px-4 py-3">{{ $reading ? number_format($reading->nitrogen, 1) : '—' }}</td>
                            <td class="px-4 py-3">{{ $reading ? number_format($reading->phosphorus, 1) : '—' }}</td>
                            <td class="px-4 py-3">{{ $reading ? number_format($reading->potassium, 1) : '—' }}</td>
                            <td class="px-4 py-3">
                                @if ($pot->latestRipenessScan)
                                    <span>{{ collect($pot->latestRipenessScan->counts)->map(fn ($count, $class) => $class.': '.$count)->join(' • ') ?: 'Tidak ada jumlah' }}</span>
                                    <span class="mt-1 block text-[9px] text-berry-muted">{{ $pot->latestRipenessScan->scanned_at?->diffForHumans() }}</span>
                                @else
                                    —
                                @endif
                            </td>
                            <td class="px-4 py-3">
                                <x-badge :tone="$statusTone">{{ ['optimal' => 'Optimal', 'deficient' => 'Kekurangan hara', 'unknown' => 'Belum ada data'][$pot->web_status] }}</x-badge>
                                @unless ($pot->is_active)<span class="mt-1 block text-[9px] text-berry-muted">Nonaktif</span>@endunless
                            </td>
                            <td class="px-4 py-3">
                                @if ($pot->active_alert_count)
                                    <x-badge :tone="$alertTone">{{ $pot->active_alert_count }} • {{ ['critical' => 'Kritis', 'warning' => 'Waspada', 'info' => 'Info'][$pot->highest_alert_severity] ?? 'Aktif' }}</x-badge>
                                @else
                                    <span class="text-berry-muted">—</span>
                                @endif
                            </td>
                            <td class="px-4 py-3"><x-badge :tone="$pot->is_active ? 'green' : 'slate'">{{ $pot->is_active ? 'Aktif' : 'Nonaktif' }}</x-badge></td>
                            <td class="px-4 py-3">
                                <div class="flex flex-wrap gap-1">
                                    <x-button variant="ghost" icon="history" @click="$dispatch('open-modal', 'history-{{ $pot->id }}')">Riwayat</x-button>
                                    @if (auth()->user()->role === 'admin')
                                        <x-button variant="ghost" @click="$dispatch('open-modal', 'edit-pot-{{ $pot->id }}')">Ubah</x-button>
                                        @if (! $pot->readings->count() && ! $pot->diagnoses()->exists() && ! $pot->ripenessScans()->exists())
                                            <x-button variant="ghost" class="text-berry-crimson" @click="$dispatch('open-modal', 'delete-pot-{{ $pot->id }}')">Hapus</x-button>
                                        @endif
                                    @endif
                                </div>
                            </td>
                        </tr>
                    @empty
                        <tr><td colspan="12" class="px-4 py-10 text-center text-berry-muted">Belum ada pot. Klik Tambah Pot untuk memulai.</td></tr>
                    @endforelse
                </tbody>
            </x-table>
            <x-pagination :paginator="$polybags"/>
        </x-card>

        @foreach ($polybags as $pot)
            <x-modal id="history-{{ $pot->id }}" title="Riwayat {{ $pot->code }}" wide>
                <div class="space-y-4">
                    <div class="flex flex-wrap items-center gap-2 text-[10px] text-berry-muted">
                        <x-badge :tone="$pot->is_active ? 'green' : 'slate'">{{ $pot->is_active ? 'Aktif' : 'Nonaktif' }}</x-badge>
                        <span>Blok {{ $pot->block }}</span>
                        @if ($pot->location)<span>• {{ $pot->location }}</span>@endif
                    </div>
                    <div>
                        <div class="mb-2 flex flex-wrap items-center justify-between gap-2">
                            <h3 class="text-xs font-semibold">Pembacaan sensor terbaru</h3>
                            <span class="text-[10px] text-berry-muted">{{ $pot->latestReading?->recorded_at?->format('d M Y H:i') ?? 'Belum ada pembacaan' }}</span>
                        </div>
                        <p class="mb-2 text-[10px] text-berry-muted">Data diterima otomatis dari perangkat.</p>
                        <x-table>
                            <thead><tr class="bg-berry-canvas text-berry-muted"><th class="px-3 py-2">Waktu</th><th class="px-3 py-2">Kadar air</th><th class="px-3 py-2">N</th><th class="px-3 py-2">P</th><th class="px-3 py-2">K</th></tr></thead>
                            <tbody>
                                @forelse ($pot->readings as $reading)
                                    <tr class="border-b border-slate-100"><td class="px-3 py-2">{{ $reading->recorded_at->format('d M Y H:i') }}</td><td class="px-3 py-2">{{ $reading->soil_moisture !== null ? $reading->soil_moisture.'%' : '—' }}</td><td class="px-3 py-2">{{ $reading->nitrogen }}</td><td class="px-3 py-2">{{ $reading->phosphorus }}</td><td class="px-3 py-2">{{ $reading->potassium }}</td></tr>
                                @empty
                                    <tr><td colspan="5" class="px-3 py-5 text-center text-berry-muted">Belum ada pembacaan sensor untuk pot ini.</td></tr>
                                @endforelse
                            </tbody>
                        </x-table>
                    </div>
                    <div>
                        <div class="mb-2 flex flex-wrap items-center justify-between gap-2">
                            <h3 class="text-xs font-semibold">Riwayat estimasi kematangan</h3>
                            <span class="text-[10px] text-berry-muted">Pemindaian terbaru (maks. 10)</span>
                        </div>
                        <x-table>
                            <thead><tr class="bg-berry-canvas text-berry-muted"><th class="px-3 py-2">Waktu</th><th class="px-3 py-2">Jumlah per kelas</th><th class="px-3 py-2">Sumber</th></tr></thead>
                            <tbody>
                                @forelse ($pot->ripenessScans as $scan)
                                    <tr class="border-b border-slate-100">
                                        <td class="px-3 py-2">{{ $scan->scanned_at?->format('d M Y H:i') }}</td>
                                        <td class="px-3 py-2">{{ collect($scan->counts)->map(fn ($count, $class) => $class.': '.$count)->join(' • ') ?: 'Tidak ada jumlah' }}</td>
                                        <td class="px-3 py-2">{{ $scan->model_name ? 'Saran model, disimpan pengguna' : 'Input manual' }}</td>
                                    </tr>
                                @empty
                                    <tr><td colspan="3" class="px-3 py-5 text-center text-berry-muted">Belum ada pemindaian kematangan.</td></tr>
                                @endforelse
                            </tbody>
                        </x-table>
                    </div>
                    @if ($pot->seven_day_readings->isNotEmpty())
                        <div>
                            <h3 class="mb-2 text-xs font-semibold">Kadar air • 7 hari terakhir</h3>
                            <div class="h-40"><canvas class="soil-history-chart" data-chart='@json(["labels" => $pot->seven_day_readings->map(fn ($reading) => $reading->recorded_at->format("d/m H:i")), "values" => $pot->seven_day_readings->pluck("soil_moisture")])' aria-label="Grafik kadar air tujuh hari {{ $pot->code }}"></canvas></div>
                        </div>
                    @endif
                </div>
            </x-modal>

            @if (auth()->user()->role === 'admin')
                <x-modal id="edit-pot-{{ $pot->id }}" title="Ubah {{ $pot->code }}" :open="$errors->any() && old('_form') === 'edit-pot-'.$pot->id">
                    <form action="{{ route('polybags.update', $pot) }}" method="POST" class="space-y-3">
                        @csrf
                        @method('PUT')
                        <input type="hidden" name="_form" value="edit-pot-{{ $pot->id }}">
                        <x-input label="Nomor Pot" :value="str_replace('POT-', '', $pot->code)" disabled/>
                        <x-input name="block" label="Blok" :value="old('_form') === 'edit-pot-'.$pot->id ? old('block') : $pot->block" :error="old('_form') === 'edit-pot-'.$pot->id ? $errors->first('block') : null" required pattern="[A-Za-z0-9]{1,10}" list="known-blocks-edit-{{ $pot->id }}"/>
                        <datalist id="known-blocks-edit-{{ $pot->id }}">@foreach ($blocks as $blockOption)<option value="{{ $blockOption }}">@endforeach</datalist>
                        <x-input name="location" label="Lokasi (opsional)" :value="old('_form') === 'edit-pot-'.$pot->id ? old('location') : $pot->location" :error="old('_form') === 'edit-pot-'.$pot->id ? $errors->first('location') : null"/>
                        <x-select name="is_active" label="Status" :error="old('_form') === 'edit-pot-'.$pot->id ? $errors->first('is_active') : null" required>
                            <option value="1" @selected(old('_form') === 'edit-pot-'.$pot->id ? old('is_active') === '1' : $pot->is_active)>Aktif</option>
                            <option value="0" @selected(old('_form') === 'edit-pot-'.$pot->id ? old('is_active') === '0' : ! $pot->is_active)>Nonaktif</option>
                        </x-select>
                        <div class="flex justify-end gap-2 border-t border-berry-border pt-4"><x-button type="submit">Simpan Perubahan</x-button></div>
                    </form>
                </x-modal>

                @if (! $pot->readings->count() && ! $pot->diagnoses()->exists() && ! $pot->ripenessScans()->exists())
                    <x-modal id="delete-pot-{{ $pot->id }}" title="Hapus {{ $pot->code }}">
                        <p class="text-sm text-berry-slate-700">Hapus pot {{ $pot->code }}? Pot dengan riwayat tidak dapat dihapus.</p>
                        <form action="{{ route('polybags.destroy', $pot) }}" method="POST" class="mt-5 flex justify-end gap-2">
                            @csrf
                            @method('DELETE')
                            <x-button type="submit" variant="danger">Hapus Pot</x-button>
                        </form>
                    </x-modal>
                @endif
            @endif
        @endforeach

        @if (auth()->user()->role === 'admin')
            <x-modal id="add-polybag" title="Tambah Pot" :open="$errors->any() && old('_form') === 'add-polybag'">
                <form action="{{ route('polybags.store') }}" method="POST" class="space-y-3">
                    @csrf
                    <input type="hidden" name="_form" value="add-polybag">
                    <label class="block text-[11px] font-semibold text-berry-slate-700" for="pot-number">Nomor Pot</label>
                    <div class="flex h-10 items-center overflow-hidden rounded-control border border-berry-border focus-within:border-berry-green">
                        <span class="bg-berry-canvas px-3 py-2.5 text-xs font-semibold text-berry-slate-600">POT-</span>
                        <input id="pot-number" name="number" type="number" min="1" max="999" value="{{ old('_form') === 'add-polybag' ? old('number') : '' }}" placeholder="mis. 5" class="h-full min-w-0 flex-1 px-3 text-xs outline-none" required>
                    </div>
                    @error('number')<p class="text-[10px] text-berry-crimson">{{ $message }}</p>@enderror
                    @error('code')<p class="text-[10px] text-berry-crimson">{{ $message }}</p>@enderror
                    <label class="block text-[11px] font-semibold text-berry-slate-700" for="pot-block">Blok</label>
                    <input id="pot-block" name="block" value="{{ old('_form') === 'add-polybag' ? old('block') : '' }}" list="known-blocks" maxlength="10" pattern="[A-Za-z0-9]{1,10}" placeholder="Pilih atau ketik nama blok" class="h-10 w-full rounded-control border border-berry-border px-3 text-xs outline-none focus:border-berry-green" required>
                    <datalist id="known-blocks">@foreach ($blocks as $blockOption)<option value="{{ $blockOption }}">@endforeach</datalist>
                    @error('block')<p class="text-[10px] text-berry-crimson">{{ $message }}</p>@enderror
                    <x-input name="location" label="Lokasi (opsional)" :value="old('_form') === 'add-polybag' ? old('location') : ''" placeholder="Contoh: Bedeng 1"/>
                    @error('location')<p class="text-[10px] text-berry-crimson">{{ $message }}</p>@enderror
                    <div class="flex justify-end gap-2 border-t border-berry-border pt-4"><x-button type="submit">Tambah Pot</x-button></div>
                </form>
            </x-modal>

        @endif

        @if (auth()->user()->role === 'admin')
            <x-modal id="device-manager" title="Perangkat" wide :open="$newDeviceKey !== null || ($errors->any() && str_starts_with((string) old('_form'), 'device-'))">
                <div class="space-y-5">
                    @if ($newDeviceKey !== null)
                        <section class="rounded-control border border-berry-amber/40 bg-amber-50 p-4">
                            <p class="text-xs font-bold text-berry-ink">Simpan sekarang, kunci tidak akan ditampilkan lagi.</p>
                            <div x-data="{ copied: false }" class="mt-3 flex flex-col gap-2 sm:flex-row">
                                <input x-ref="deviceKey" value="{{ $newDeviceKey }}" readonly class="h-10 min-w-0 flex-1 rounded-control border border-berry-border bg-white px-3 font-mono text-xs">
                                <button type="button" @click="navigator.clipboard.writeText($refs.deviceKey.value).then(() => copied = true)" class="h-10 rounded-control border border-berry-border bg-white px-4 text-xs font-semibold hover:bg-berry-canvas">Salin kunci</button>
                                <span x-show="copied" x-cloak class="self-center text-xs text-berry-green">Tersalin</span>
                            </div>
                        </section>
                    @endif

                    <form action="{{ route('devices.store') }}" method="POST" class="grid gap-3 rounded-control border border-berry-border p-4 sm:grid-cols-[1fr_1fr_auto] sm:items-end">
                        @csrf
                        <input type="hidden" name="_form" value="device-create">
                        <x-input name="name" label="Nama perangkat" :value="old('_form') === 'device-create' ? old('name') : ''" :error="old('_form') === 'device-create' ? $errors->first('name') : null" required maxlength="100"/>
                        <x-select name="polybag_id" label="Pot terikat (opsional)" :error="old('_form') === 'device-create' ? $errors->first('polybag_id') : null">
                            <option value="">Kebun (tanpa pot)</option>
                            @foreach ($devicePolybags as $polybagOption)
                                <option value="{{ $polybagOption->id }}" @selected(old('_form') === 'device-create' && (string) old('polybag_id') === (string) $polybagOption->id)>{{ $polybagOption->code }} • Blok {{ $polybagOption->block }}</option>
                            @endforeach
                        </x-select>
                        <x-button type="submit">Tambah Perangkat</x-button>
                    </form>

                    <div class="space-y-3">
                        @forelse ($devices as $device)
                            @php($deviceNotSending = $device->last_used_at === null || $device->last_used_at->lt(now()->subMinutes(15)))
                            <section class="rounded-control border border-berry-border p-4">
                                <div class="flex flex-wrap items-center justify-between gap-2">
                                    <div>
                                        <h3 class="text-sm font-bold">{{ $device->name }}</h3>
                                        <p class="mt-1 text-[10px] text-berry-muted">{{ $device->polybag?->code ? $device->polybag->code.' • Blok '.$device->polybag->block : 'Kebun' }} • Awalan kunci <code>{{ $device->key_prefix }}</code></p>
                                    </div>
                                    <div class="flex flex-wrap gap-1">
                                        <x-badge :tone="$device->is_active ? 'green' : 'slate'">{{ $device->is_active ? 'Aktif' : 'Nonaktif' }}</x-badge>
                                        @if ($device->is_active && $deviceNotSending)
                                            <x-badge tone="amber">Tidak mengirim data</x-badge>
                                        @endif
                                    </div>
                                </div>
                                <p class="mt-2 text-[10px] text-berry-muted">Terakhir terlihat: {{ $device->last_used_at?->diffForHumans() ?? 'Belum pernah terlihat' }}{{ $device->last_ip ? ' • '.$device->last_ip : '' }}</p>
                                <form action="{{ route('devices.update', $device) }}" method="POST" class="mt-3 grid gap-2 sm:grid-cols-[1fr_1fr_auto] sm:items-end">
                                    @csrf
                                    @method('PUT')
                                    <input type="hidden" name="_form" value="device-{{ $device->id }}">
                                    <x-input name="name" label="Nama" :value="old('_form') === 'device-'.$device->id ? old('name') : $device->name" :error="old('_form') === 'device-'.$device->id ? $errors->first('name') : null" required maxlength="100"/>
                                    <x-select name="polybag_id" label="Pot terikat" :error="old('_form') === 'device-'.$device->id ? $errors->first('polybag_id') : null">
                                        <option value="">Kebun (tanpa pot)</option>
                                        @foreach ($devicePolybags as $polybagOption)
                                            <option value="{{ $polybagOption->id }}" @selected(old('_form') === 'device-'.$device->id ? (string) old('polybag_id') === (string) $polybagOption->id : $device->polybag_id === $polybagOption->id)>{{ $polybagOption->code }} • Blok {{ $polybagOption->block }}</option>
                                        @endforeach
                                    </x-select>
                                    <x-button type="submit" variant="secondary">Simpan</x-button>
                                </form>
                                <div class="mt-3 flex flex-wrap gap-2 border-t border-berry-border pt-3">
                                    <form action="{{ route('devices.key.rotate', $device) }}" method="POST" onsubmit="return confirm('Kunci lama langsung tidak berlaku. Buat ulang kunci perangkat ini?')">
                                        @csrf
                                        <x-button type="submit" variant="secondary">Buat ulang kunci</x-button>
                                    </form>
                                    <form action="{{ route('devices.status', $device) }}" method="POST">
                                        @csrf
                                        @method('PATCH')
                                        <input type="hidden" name="is_active" value="{{ $device->is_active ? '0' : '1' }}">
                                        <x-button type="submit" variant="secondary">{{ $device->is_active ? 'Nonaktifkan' : 'Aktifkan' }}</x-button>
                                    </form>
                                    <form action="{{ route('devices.destroy', $device) }}" method="POST" onsubmit="return confirm('Hapus perangkat {{ addslashes($device->name) }}? Kunci perangkat akan langsung dicabut.')">
                                        @csrf
                                        @method('DELETE')
                                        <x-button type="submit" variant="danger">Hapus</x-button>
                                    </form>
                                </div>
                            </section>
                        @empty
                            <p class="rounded-control border border-dashed border-berry-border px-4 py-6 text-center text-xs text-berry-muted">Belum ada perangkat terdaftar.</p>
                        @endforelse
                    </div>
                </div>
            </x-modal>
        @endif
    </div>
@endsection
