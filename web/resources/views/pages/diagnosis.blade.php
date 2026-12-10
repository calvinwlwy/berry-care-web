@extends('layouts.app')

@section('content')
    @php
        $typeLabels = ['leaf' => 'Daun', 'fruit' => 'Buah'];
        $severityLabels = ['ok' => 'Normal', 'watch' => 'Perlu dipantau', 'action' => 'Perlu tindakan'];
    @endphp
    <div class="flex flex-col gap-5">
        <section>
            <h1 class="font-display text-[23px] leading-tight font-bold tracking-tight">Riwayat Diagnosis AI</h1>
            <p class="mt-1.5 text-xs text-berry-muted">Hasil diagnosis tanaman yang tersimpan dari pemindaian kebun.</p>
        </section>

        <x-card>
            <form action="{{ route('diagnosis.index') }}" method="GET" class="grid grid-cols-1 gap-2 sm:grid-cols-2 lg:grid-cols-[minmax(0,1fr)_180px_200px_auto]">
                <label class="sr-only" for="diagnosis-search">Cari diagnosis atau pot</label>
                <x-input id="diagnosis-search" name="q" :value="$query" placeholder="Cari diagnosis atau kode pot..."/>
                <label class="sr-only" for="diagnosis-type">Filter jenis</label>
                <x-select id="diagnosis-type" name="type">
                    <option value="">Semua jenis</option>
                    @foreach ($typeOptions as $option)
                        <option value="{{ $option }}" @selected($type === $option)>{{ $typeLabels[$option] ?? ucfirst($option) }}</option>
                    @endforeach
                </x-select>
                <label class="sr-only" for="diagnosis-pot">Filter pot</label>
                <x-select id="diagnosis-pot" name="polybag_id">
                    <option value="">Semua pot</option>
                    @foreach ($polybags as $pot)
                        <option value="{{ $pot->id }}" @selected((string) $polybagId === (string) $pot->id)>{{ $pot->code }}</option>
                    @endforeach
                </x-select>
                <div class="flex gap-2">
                    <x-button type="submit" variant="secondary">Terapkan</x-button>
                    @if ($query !== '' || $type !== '' || $polybagId !== '')
                        <a href="{{ route('diagnosis.index') }}" class="inline-flex min-h-9 items-center rounded-control px-3 text-[11px] font-semibold text-berry-muted hover:bg-berry-canvas">Reset</a>
                    @endif
                </div>
            </form>
        </x-card>

        <x-card>
            <x-section-title title="Data Diagnosis" description="{{ $scans->total() }} hasil sesuai filter">
                <x-slot:action><span class="text-[10px] text-berry-muted">{{ $scans->total() }} data tersimpan</span></x-slot:action>
            </x-section-title>
            <x-table>
                <thead>
                    <tr class="border-y border-berry-border bg-berry-canvas text-berry-muted">
                        <th class="px-4 py-2.5">Waktu</th><th class="px-4 py-2.5">Pot</th><th class="px-4 py-2.5">Jenis</th>
                        <th class="px-4 py-2.5">Hasil</th><th class="px-4 py-2.5">Keyakinan</th><th class="px-4 py-2.5">Tingkat</th><th class="px-4 py-2.5">Detail</th>
                    </tr>
                </thead>
                <tbody>
                    @forelse ($scans as $scan)
                        @php($severityTone = ['ok' => 'green', 'watch' => 'amber', 'action' => 'red'][$scan->severity] ?? 'slate')
                        <tr class="border-b border-slate-100 last:border-0">
                            <td class="whitespace-nowrap px-4 py-3 text-berry-muted">{{ $scan->scanned_at?->format('d M Y H:i') ?? '—' }}</td>
                            <td class="px-4 py-3 font-semibold">{{ $scan->polybag?->code ?? '—' }}</td>
                            <td class="px-4 py-3">{{ $typeLabels[$scan->type] ?? ucfirst($scan->type) }}</td>
                            <td class="px-4 py-3"><x-badge :tone="$severityTone">{{ $scan->label }}</x-badge></td>
                            <td class="px-4 py-3">{{ number_format($scan->confidence, 1) }}%</td>
                            <td class="px-4 py-3">{{ $severityLabels[$scan->severity] ?? ucfirst($scan->severity) }}</td>
                            <td class="px-4 py-3"><x-button variant="ghost" @click="$dispatch('open-modal', 'diagnosis-{{ $scan->id }}')">Lihat</x-button></td>
                        </tr>
                    @empty
                        <tr><td colspan="7" class="px-4 py-10 text-center text-berry-muted">Belum ada data diagnosis yang sesuai.</td></tr>
                    @endforelse
                </tbody>
            </x-table>
            <x-pagination :paginator="$scans"/>
        </x-card>

        <x-card>
            <x-section-title title="Riwayat Estimasi Kematangan" description="{{ $ripenessScans->total() }} hasil tersimpan">
                <x-slot:action><span class="text-[10px] text-berry-muted">{{ $ripenessScans->total() }} pemindaian</span></x-slot:action>
            </x-section-title>
            <x-table>
                <thead>
                    <tr class="border-y border-berry-border bg-berry-canvas text-berry-muted">
                        <th class="px-4 py-2.5">Waktu</th><th class="px-4 py-2.5">Pot</th>
                        <th class="px-4 py-2.5">Jumlah per kelas</th><th class="px-4 py-2.5">Sumber</th>
                        <th class="px-4 py-2.5">Detail</th>
                    </tr>
                </thead>
                <tbody>
                    @forelse ($ripenessScans as $scan)
                        <tr class="border-b border-slate-100 last:border-0">
                            <td class="whitespace-nowrap px-4 py-3 text-berry-muted">{{ $scan->scanned_at?->format('d M Y H:i') ?? '—' }}</td>
                            <td class="px-4 py-3 font-semibold">{{ $scan->polybag?->code ?? '—' }}</td>
                            <td class="px-4 py-3">{{ collect($scan->counts)->map(fn ($count, $class) => $class.': '.$count)->join(' • ') ?: 'Tidak ada deteksi di atas ambang' }}</td>
                            <td class="px-4 py-3">{{ $scan->model_name ? 'Saran model, disimpan pengguna' : 'Input manual' }}</td>
                            <td class="px-4 py-3"><x-button variant="ghost" @click="$dispatch('open-modal', 'ripeness-scan-{{ $scan->id }}')">Lihat</x-button></td>
                        </tr>
                    @empty
                        <tr><td colspan="5" class="px-4 py-10 text-center text-berry-muted">Belum ada hasil estimasi kematangan.</td></tr>
                    @endforelse
                </tbody>
            </x-table>
            <x-pagination :paginator="$ripenessScans"/>
        </x-card>

        @foreach ($scans as $scan)
            @php($severityTone = ['ok' => 'green', 'watch' => 'amber', 'action' => 'red'][$scan->severity] ?? 'slate')
            @php($categoryLabel = \App\Support\DiagnosisPresentation::category($scan->label, $scan->type, $scan->kategori?->nama_kategori))
            @php($recommendation = \App\Support\DiagnosisPresentation::recommendation($scan->label))
            @php($aiAssisted = $scan->model_name !== null || $scan->detections !== null)
            <x-modal id="diagnosis-{{ $scan->id }}" title="Detail Diagnosis" wide>
                <div class="grid gap-5 sm:grid-cols-2">
                    <div data-diagnosis-image class="relative grid min-h-64 place-items-center overflow-hidden rounded-control bg-berry-canvas text-center text-xs text-berry-muted">
                        @if ($scan->image_path)
                            <img src="{{ asset('storage/'.$scan->image_path) }}" alt="Gambar diagnosis {{ $scan->label }}" class="size-full max-h-[440px] object-contain">
                            @if ($scan->detections)
                                <canvas
                                    data-detections="{{ json_encode($scan->detections, JSON_HEX_APOS | JSON_HEX_QUOT | JSON_HEX_TAG | JSON_HEX_AMP) }}"
                                    class="pointer-events-none absolute inset-0 size-full"
                                    aria-hidden="true"
                                ></canvas>
                            @endif
                        @else
                            <div class="p-6"><x-icon name="camera" class="mx-auto mb-2"/><p>Tidak ada foto untuk diagnosis ini.</p></div>
                        @endif
                    </div>
                    <div>
                        <div class="flex flex-wrap gap-2">
                            <x-badge :tone="$aiAssisted ? 'green' : 'slate'">{{ $aiAssisted ? 'Saran AI (Disimpan Pengguna)' : 'Input Manual' }}</x-badge>
                            <x-badge :tone="$severityTone">{{ $scan->label }}</x-badge>
                            <x-badge tone="slate">{{ $typeLabels[$scan->type] ?? ucfirst($scan->type) }}</x-badge>
                            <x-badge :tone="$severityTone">{{ $severityLabels[$scan->severity] ?? ucfirst($scan->severity) }}</x-badge>
                        </div>
                        <h2 class="mt-4 font-display text-lg font-bold">{{ $scan->label }}</h2>
                        <dl class="mt-4 grid grid-cols-2 gap-3 text-xs">
                            <div><dt class="text-berry-muted">Pot</dt><dd class="mt-1 font-semibold">{{ $scan->polybag?->code ?? '—' }}</dd></div>
                            <div><dt class="text-berry-muted">Kategori</dt><dd class="mt-1 font-semibold">{{ $categoryLabel }}</dd></div>
                            <div><dt class="text-berry-muted">Keyakinan</dt><dd class="mt-1 font-semibold">{{ number_format($scan->confidence, 1) }}%</dd></div>
                            <div><dt class="text-berry-muted">Waktu</dt><dd class="mt-1 font-semibold">{{ $scan->scanned_at?->format('d M Y H:i') ?? '—' }}</dd></div>
                        </dl>
                        <div class="mt-4 rounded-control border border-berry-border bg-berry-canvas p-3">
                            <h3 class="text-[10px] font-bold text-berry-slate-700">Catatan</h3>
                            <p class="mt-1 whitespace-pre-line text-xs leading-relaxed text-berry-slate-600">{{ $scan->notes ?: 'Tidak ada catatan.' }}</p>
                        </div>
                        @if ($recommendation)
                            <div class="mt-3 rounded-control border border-berry-green-border bg-berry-green-soft p-3">
                                <h3 class="text-[10px] font-bold text-berry-green-dark">Rekomendasi Tindakan Awal</h3>
                                <p class="mt-1 text-xs leading-relaxed text-berry-slate-600">{{ $recommendation }}</p>
                                <p class="mt-2 text-[10px] text-berry-muted">Saran awal saja; konfirmasikan dengan agronom sebelum tindakan lanjutan.</p>
                            </div>
                        @endif
                        <div class="mt-5 flex justify-end border-t border-berry-border pt-4">
                            <x-button variant="secondary" @click="$dispatch('open-modal-close', 'diagnosis-{{ $scan->id }}')">Tutup</x-button>
                        </div>
                    </div>
                </div>
            </x-modal>
        @endforeach

        @foreach ($ripenessScans as $scan)
            @php($ripenessCounts = collect($scan->counts))
            @php($ripenessDetections = collect($scan->detections))
            <x-modal id="ripeness-scan-{{ $scan->id }}" title="Detail Estimasi Kematangan" wide>
                <div class="grid gap-5 sm:grid-cols-2">
                    <div class="grid min-h-64 place-items-center overflow-hidden rounded-control bg-berry-canvas text-center text-xs text-berry-muted">
                        @if ($scan->image_path)
                            <img src="{{ asset('storage/'.$scan->image_path) }}" alt="Foto estimasi kematangan {{ $scan->polybag?->code }}" class="size-full max-h-[440px] object-contain">
                        @else
                            <div class="p-6"><x-icon name="camera" class="mx-auto mb-2"/><p>Tidak ada foto untuk pemindaian ini.</p></div>
                        @endif
                    </div>
                    <div>
                        <div class="flex flex-wrap gap-2">
                            <x-badge :tone="$scan->model_name ? 'green' : 'slate'">{{ $scan->model_name ? 'Saran AI (Disimpan Pengguna)' : 'Input Manual' }}</x-badge>
                            <x-badge tone="slate">Kematangan buah</x-badge>
                        </div>
                        <dl class="mt-4 grid grid-cols-2 gap-3 text-xs">
                            <div><dt class="text-berry-muted">Pot</dt><dd class="mt-1 font-semibold">{{ $scan->polybag?->code ?? '—' }}</dd></div>
                            <div><dt class="text-berry-muted">Waktu</dt><dd class="mt-1 font-semibold">{{ $scan->scanned_at?->format('d M Y H:i') ?? '—' }}</dd></div>
                            @if ($scan->model_name)
                                <div class="col-span-2"><dt class="text-berry-muted">Model</dt><dd class="mt-1 font-semibold">{{ $scan->model_name }}</dd></div>
                            @endif
                        </dl>
                        <div class="mt-4 rounded-control border border-berry-border bg-berry-canvas p-3">
                            <h3 class="text-[10px] font-bold text-berry-slate-700">Jumlah hasil deteksi</h3>
                            @if ($ripenessCounts->isNotEmpty())
                                <ul class="mt-2 space-y-1 text-xs text-berry-slate-600">
                                    @foreach ($ripenessCounts as $class => $count)
                                        <li>{{ $class }}: {{ $count }}</li>
                                    @endforeach
                                </ul>
                            @else
                                <p class="mt-1 text-xs text-berry-slate-600">Tidak ada deteksi kematangan di atas ambang.</p>
                            @endif
                        </div>
                        @if ($ripenessDetections->isNotEmpty())
                            <div class="mt-3 rounded-control border border-berry-border p-3">
                                <h3 class="text-[10px] font-bold text-berry-slate-700">Deteksi model</h3>
                                <ul class="mt-2 space-y-1 text-xs text-berry-slate-600">
                                    @foreach ($ripenessDetections as $detection)
                                        <li>{{ $detection['label'] ?? 'Kelas tidak diketahui' }} • {{ number_format((float) ($detection['confidence'] ?? 0), 1) }}%</li>
                                    @endforeach
                                </ul>
                            </div>
                        @endif
                        <div class="mt-5 flex justify-end border-t border-berry-border pt-4">
                            <x-button variant="secondary" @click="$dispatch('open-modal-close', 'ripeness-scan-{{ $scan->id }}')">Tutup</x-button>
                        </div>
                    </div>
                </div>
            </x-modal>
        @endforeach
    </div>
@endsection
