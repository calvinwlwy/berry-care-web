<?php

namespace App\Http\Requests\Api;

use App\Models\Polybag;

class StorePolybagRequest extends ApiFormRequest
{
    protected function prepareForValidation(): void
    {
        $number = $this->input('number');
        $code = $this->input('code');
        $this->merge([
            'code' => is_numeric($number)
                ? 'POT-'.str_pad((string) (int) $number, 2, '0', STR_PAD_LEFT)
                : (is_string($code) ? mb_strtoupper(trim($code)) : $code),
            'block' => is_string($this->input('block'))
                ? mb_strtoupper(trim($this->input('block')))
                : $this->input('block'),
        ]);
    }

    public function authorize(): bool
    {
        return $this->user()?->can('create', Polybag::class) ?? false;
    }

    public function rules(): array
    {
        return [
            'code' => ['required', 'string', 'max:50', 'regex:/^POT-[A-Z0-9-]+$/', 'unique:polybags,code'],
            'number' => ['sometimes', 'integer', 'between:1,999'],
            'block' => ['required', 'string', 'max:10', 'regex:/^[A-Z0-9]+$/'],
            'location' => ['nullable', 'string', 'max:255'],
            'is_active' => ['sometimes', 'boolean'],
        ];
    }

    public function messages(): array
    {
        return [
            'code.required' => 'Kode polybag wajib diisi.',
            'code.regex' => 'Format kode harus diawali POT-.',
            'code.unique' => 'Pot :input sudah ada.',
            'number.integer' => 'Nomor pot harus berupa angka.',
            'number.between' => 'Nomor pot harus antara 1 sampai 999.',
            'block.required' => 'Blok wajib diisi.',
            'block.regex' => 'Blok hanya boleh berisi huruf dan angka.',
            'block.max' => 'Nama blok maksimal 10 karakter.',
            'location.string' => 'Lokasi harus berupa teks.',
            'is_active.boolean' => 'Status aktif harus berupa boolean.',
        ];
    }
}
