<?php

namespace App\Http\Requests\Api;

use App\Models\Device;
use App\Models\Polybag;
use Illuminate\Validation\Validator;

class StoreDeviceReadingRequest extends ApiFormRequest
{
    protected function prepareForValidation(): void
    {
        $this->merge([
            'recorded_at' => $this->input('recorded_at', now()->toISOString()),
        ]);
    }

    public function authorize(): bool
    {
        return $this->attributes->get('device') instanceof Device;
    }

    public function rules(): array
    {
        return [
            'polybag_code' => ['nullable', 'string', 'max:255'],
            'nitrogen' => ['sometimes', 'numeric', 'between:0,1000'],
            'phosphorus' => ['sometimes', 'numeric', 'between:0,1000'],
            'potassium' => ['sometimes', 'numeric', 'between:0,1000'],
            'soil_moisture' => ['sometimes', 'nullable', 'numeric', 'between:0,100'],
            'temperature' => ['sometimes', 'numeric', 'between:-10,60'],
            'humidity' => ['sometimes', 'numeric', 'between:0,100'],
            'recorded_at' => [
                'required',
                'date',
                'after_or_equal:'.now()->subHours(24)->toDateTimeString(),
                'before_or_equal:'.now()->addMinutes(5)->toDateTimeString(),
            ],
        ];
    }

    public function messages(): array
    {
        return [
            'nitrogen.numeric' => 'Nitrogen harus berupa angka.',
            'nitrogen.between' => 'Nitrogen harus 0 sampai 1000.',
            'phosphorus.numeric' => 'Fosfor harus berupa angka.',
            'phosphorus.between' => 'Fosfor harus 0 sampai 1000.',
            'potassium.numeric' => 'Kalium harus berupa angka.',
            'potassium.between' => 'Kalium harus 0 sampai 1000.',
            'soil_moisture.numeric' => 'Kadar air tanah harus berupa angka.',
            'soil_moisture.between' => 'Kadar air tanah harus 0 sampai 100 persen.',
            'temperature.numeric' => 'Suhu harus berupa angka.',
            'temperature.between' => 'Suhu harus -10 sampai 60 derajat Celsius.',
            'humidity.numeric' => 'Kelembapan harus berupa angka.',
            'humidity.between' => 'Kelembapan harus 0 sampai 100 persen.',
            'recorded_at.date' => 'Waktu pembacaan tidak valid.',
            'recorded_at.after_or_equal' => 'Waktu pembacaan tidak boleh lebih lama dari 24 jam.',
            'recorded_at.before_or_equal' => 'Waktu pembacaan tidak boleh lebih dari 5 menit di masa depan.',
        ];
    }

    public function withValidator(Validator $validator): void
    {
        $validator->after(function (Validator $validator): void {
            $soilFields = ['nitrogen', 'phosphorus', 'potassium', 'soil_moisture'];
            $airFields = ['temperature', 'humidity'];
            $hasSoil = collect($soilFields)->contains(fn (string $field) => $this->exists($field));
            $hasAir = collect($airFields)->contains(fn (string $field) => $this->exists($field));

            if (! $hasSoil && ! $hasAir) {
                $validator->errors()->add('nitrogen', 'Minimal satu kelompok data tanah atau udara harus dikirim.');

                return;
            }

            if ($hasSoil) {
                foreach (['nitrogen', 'phosphorus', 'potassium'] as $field) {
                    if (! $this->exists($field)) {
                        $validator->errors()->add($field, 'Kelompok tanah harus memuat nitrogen, fosfor, dan kalium sekaligus.');
                    }
                }

                $this->resolveSoilPolybag($validator);
            }

            if ($hasAir && (! $this->exists('temperature') || ! $this->exists('humidity'))) {
                foreach ($airFields as $field) {
                    if (! $this->exists($field)) {
                        $validator->errors()->add($field, 'Kelompok udara harus memuat suhu dan kelembapan sekaligus.');
                    }
                }
            }
        });
    }

    private function resolveSoilPolybag(Validator $validator): void
    {
        $device = $this->attributes->get('device');
        $boundPolybag = $device->polybag_id === null
            ? null
            : Polybag::query()->whereKey($device->polybag_id)->where('is_active', true)->first();
        $code = $this->input('polybag_code');
        $codedPolybag = is_string($code) && $code !== ''
            ? Polybag::query()->where('code', $code)->where('is_active', true)->first()
            : null;

        if ($device->polybag_id !== null && $boundPolybag === null) {
            $validator->errors()->add('polybag_code', 'Pot tidak ditemukan.');
        } elseif (is_string($code) && $code !== '' && $codedPolybag === null) {
            $validator->errors()->add('polybag_code', 'Pot tidak ditemukan.');
        } elseif ($boundPolybag !== null && $codedPolybag !== null && $boundPolybag->isNot($codedPolybag)) {
            $validator->errors()->add('polybag_code', 'Kode pot berbeda dengan pot yang terikat pada perangkat.');
        } elseif ($boundPolybag === null && $codedPolybag === null) {
            $validator->errors()->add('polybag_code', 'Data tanah memerlukan pot terikat atau polybag_code.');
        } else {
            $this->attributes->set('resolved_polybag', $boundPolybag ?? $codedPolybag);
        }
    }
}
