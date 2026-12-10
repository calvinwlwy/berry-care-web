<?php

namespace App\Http\Requests\Web;

use App\Models\Polybag;
use Illuminate\Foundation\Http\FormRequest;

class StorePolybagRequest extends FormRequest
{
    protected function prepareForValidation(): void
    {
        $number = $this->input('number');
        $this->merge([
            'code' => is_numeric($number)
                ? 'POT-'.str_pad((string) (int) $number, 2, '0', STR_PAD_LEFT)
                : null,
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
        return $this->user()?->can('create', Polybag::class) ?? false;
    }

    public function rules(): array
    {
        return [
            'number' => ['required', 'integer', 'between:1,999'],
            'code' => ['required', 'string', 'unique:polybags,code'],
            'block' => ['required', 'string', 'max:10', 'regex:/^[A-Z0-9]+$/'],
            'location' => ['nullable', 'string', 'max:255'],
        ];
    }

    public function messages(): array
    {
        return [
            'number.required' => 'Nomor pot wajib diisi.',
            'number.integer' => 'Nomor pot harus berupa angka.',
            'number.between' => 'Nomor pot harus antara 1 sampai 999.',
            'code.unique' => 'Pot :input sudah ada.',
            'block.required' => 'Blok wajib diisi.',
            'block.regex' => 'Blok hanya boleh berisi huruf dan angka.',
            'block.max' => 'Nama blok maksimal 10 karakter.',
            'location.string' => 'Lokasi harus berupa teks.',
            'location.max' => 'Lokasi maksimal 255 karakter.',
        ];
    }
}
