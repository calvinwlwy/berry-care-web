<?php

namespace App\Http\Requests\Api;

use App\Models\Polybag;

class IndexPolybagRequest extends ApiFormRequest
{
    protected function prepareForValidation(): void
    {
        if (is_string($this->input('block'))) {
            $this->merge(['block' => mb_strtoupper(trim($this->input('block')))]);
        }
    }

    public function authorize(): bool
    {
        return $this->user()?->can('viewAny', Polybag::class) ?? false;
    }

    public function rules(): array
    {
        return [
            'q' => ['sometimes', 'string', 'max:100'],
            'block' => ['sometimes', 'string', 'max:10'],
            'is_active' => ['sometimes', 'boolean'],
            'per_page' => ['sometimes', 'integer', 'between:1,100'],
        ];
    }

    public function messages(): array
    {
        return [
            'block.max' => 'Nama blok maksimal 10 karakter.',
            'per_page.between' => 'Jumlah data per halaman harus 1 sampai 100.',
        ];
    }
}
