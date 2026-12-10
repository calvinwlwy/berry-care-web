<?php

namespace App\Http\Requests\Web;

use Illuminate\Foundation\Http\FormRequest;

class UpdatePolybagRequest extends FormRequest
{
    protected function prepareForValidation(): void
    {
        $this->merge([
            'block' => is_string($this->input('block'))
                ? mb_strtoupper(trim($this->input('block')))
                : $this->input('block'),
            'location' => is_string($this->input('location'))
                ? trim($this->input('location'))
                : $this->input('location'),
        ]);
    }

    public function authorize(): bool
    {
        return $this->user()?->can('update', $this->route('polybag')) ?? false;
    }

    public function rules(): array
    {
        return [
            'block' => ['required', 'string', 'max:10', 'regex:/^[A-Z0-9]+$/'],
            'location' => ['nullable', 'string', 'max:255'],
            'is_active' => ['required', 'boolean'],
        ];
    }

    public function messages(): array
    {
        return [
            'block.required' => 'Blok wajib diisi.',
            'block.regex' => 'Blok hanya boleh berisi huruf dan angka.',
            'block.max' => 'Nama blok maksimal 10 karakter.',
            'location.string' => 'Lokasi harus berupa teks.',
            'location.max' => 'Lokasi maksimal 255 karakter.',
            'is_active.required' => 'Status aktif wajib dipilih.',
            'is_active.boolean' => 'Status aktif tidak valid.',
        ];
    }
}
