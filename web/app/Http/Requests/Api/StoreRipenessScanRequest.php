<?php

namespace App\Http\Requests\Api;

class StoreRipenessScanRequest extends ApiFormRequest
{
    protected function prepareForValidation(): void
    {
        $values = [];
        foreach (['counts', 'detections'] as $field) {
            $input = $this->input($field);
            if (! is_string($input)) {
                continue;
            }

            try {
                $decoded = json_decode($input, true, 512, JSON_THROW_ON_ERROR);
            } catch (\JsonException) {
                continue;
            }

            if (is_array($decoded)) {
                $values[$field] = $decoded;
            }
        }

        if ($values !== []) {
            $this->merge($values);
        }
    }

    public function authorize(): bool
    {
        return $this->user() !== null;
    }

    public function rules(): array
    {
        return [
            'polybag_id' => ['required', 'integer', 'exists:polybags,id,is_active,1'],
            'counts' => ['present', 'array', 'max:20'],
            'counts.*' => ['required', 'integer', 'min:0'],
            'detections' => ['nullable', 'array', 'max:100'],
            'detections.*.label' => ['required', 'string', 'max:100'],
            'detections.*.confidence' => ['required', 'numeric', 'between:0,100'],
            'detections.*.box' => ['required', 'array', 'size:4'],
            'detections.*.box.*' => ['required', 'numeric', 'between:0,1'],
            'model_name' => ['nullable', 'string', 'max:100'],
            'scanned_at' => ['required', 'date', 'before_or_equal:'.now()->addMinutes(5)->toDateTimeString()],
            'image' => ['required', 'image', 'mimes:jpg,jpeg,png', 'max:5120'],
        ];
    }

    public function messages(): array
    {
        return [
            'polybag_id.required' => 'Pot wajib dipilih.',
            'polybag_id.exists' => 'Pot tidak ditemukan atau tidak aktif.',
            'counts.present' => 'Jumlah per kelas wajib dikirim.',
            'counts.array' => 'Jumlah per kelas harus berupa objek JSON.',
            'counts.max' => 'Maksimal 20 kelas dapat dikirim.',
            'counts.*.integer' => 'Jumlah tiap kelas harus berupa bilangan bulat.',
            'counts.*.min' => 'Jumlah tiap kelas tidak boleh negatif.',
            'detections.array' => 'Daftar deteksi harus berupa array JSON yang valid.',
            'detections.max' => 'Maksimal 100 kotak deteksi dapat dikirim.',
            'detections.*.label.required' => 'Nama kelas deteksi wajib diisi.',
            'detections.*.label.max' => 'Nama kelas deteksi maksimal 100 karakter.',
            'detections.*.confidence.required' => 'Confidence deteksi wajib diisi.',
            'detections.*.confidence.between' => 'Confidence deteksi harus 0 sampai 100.',
            'detections.*.box.required' => 'Kotak deteksi wajib diisi.',
            'detections.*.box.size' => 'Kotak deteksi harus berisi empat angka.',
            'detections.*.box.*.between' => 'Koordinat kotak harus 0 sampai 1.',
            'model_name.max' => 'Nama model maksimal 100 karakter.',
            'scanned_at.required' => 'Waktu pemindaian wajib diisi.',
            'scanned_at.before_or_equal' => 'Waktu pemindaian tidak boleh lebih dari 5 menit di masa depan.',
            'image.required' => 'Foto wajib diunggah.',
            'image.image' => 'File harus berupa gambar.',
            'image.mimes' => 'Foto harus berformat JPG atau PNG.',
            'image.max' => 'Ukuran foto maksimal 5 MB.',
        ];
    }
}
