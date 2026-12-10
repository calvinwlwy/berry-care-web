<?php

namespace App\Http\Requests\Api;

use App\Models\Diagnosis;

class StoreDiagnosisRequest extends ApiFormRequest
{
    protected function prepareForValidation(): void
    {
        $detections = $this->input('detections');
        if (! is_string($detections)) {
            return;
        }

        try {
            $decoded = json_decode($detections, true, 512, JSON_THROW_ON_ERROR);
        } catch (\JsonException) {
            return;
        }

        if (is_array($decoded)) {
            $this->merge(['detections' => $decoded]);
        }
    }

    public function authorize(): bool
    {
        return $this->user()?->can('create', Diagnosis::class) ?? false;
    }

    public function rules(): array
    {
        return [
            'polybag_id' => ['nullable', 'integer', 'exists:polybags,id'],
            'kategori_id' => ['nullable', 'integer', 'exists:kategori,id'],
            'type' => ['required', 'in:leaf,fruit'],
            'label' => ['required', 'string', 'max:255'],
            'confidence' => ['nullable', 'numeric', 'between:0,100'],
            'severity' => ['required', 'in:ok,watch,action'],
            'notes' => ['nullable', 'string', 'max:5000'],
            'image' => ['nullable', 'image', 'mimes:jpg,jpeg,png', 'max:5120'],
            'scanned_at' => ['required', 'date', 'before_or_equal:'.now()->addMinutes(5)->toDateTimeString()],
            'detections' => ['nullable', 'array', 'max:20'],
            'detections.*.label' => ['required', 'string', 'max:100'],
            'detections.*.confidence' => ['required', 'numeric', 'between:0,100'],
            'detections.*.box' => ['required', 'array', 'size:4'],
            'detections.*.box.*' => ['required', 'numeric', 'between:0,1'],
            'model_name' => ['nullable', 'string', 'max:100'],
        ];
    }

    public function messages(): array
    {
        return [
            'type.in' => 'Jenis diagnosis harus leaf atau fruit.',
            'kategori_id.integer' => 'Kategori diagnosis harus berupa ID angka.',
            'kategori_id.exists' => 'Kategori diagnosis yang dipilih tidak ditemukan.',
            'confidence.between' => 'Akurasi harus 0 sampai 100.',
            'severity.in' => 'Tingkat diagnosis harus ok, watch, atau action.',
            'image.image' => 'File harus berupa gambar.',
            'image.mimes' => 'Foto harus berformat JPG atau PNG.',
            'image.max' => 'Ukuran foto maksimal 5 MB.',
            'scanned_at.before_or_equal' => 'Waktu pemindaian tidak boleh lebih dari 5 menit di masa depan.',
            'detections.array' => 'Daftar deteksi harus berupa array JSON yang valid.',
            'detections.max' => 'Maksimal 20 deteksi dapat dikirim.',
            'detections.*.label.required' => 'Nama kelas deteksi wajib diisi.',
            'detections.*.label.max' => 'Nama kelas deteksi maksimal 100 karakter.',
            'detections.*.confidence.required' => 'Confidence deteksi wajib diisi.',
            'detections.*.confidence.between' => 'Confidence deteksi harus 0 sampai 100.',
            'detections.*.box.required' => 'Kotak deteksi wajib diisi.',
            'detections.*.box.size' => 'Kotak deteksi harus berisi empat angka.',
            'detections.*.box.*.between' => 'Koordinat kotak harus 0 sampai 1.',
            'model_name.max' => 'Nama model maksimal 100 karakter.',
        ];
    }
}
