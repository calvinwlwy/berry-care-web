<?php

namespace App\Http\Requests\Web;

use App\Models\Threshold;
use Illuminate\Foundation\Http\FormRequest;

class UpdateWebThresholdsRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()?->can('update', Threshold::class) ?? false;
    }

    public function rules(): array
    {
        return [
            'humidity' => ['required', 'numeric', 'between:0,100'],
            'water' => ['required', 'numeric', 'between:0,100'],
            'n' => ['required', 'numeric', 'between:0,1000'],
            'p' => ['required', 'numeric', 'between:0,1000'],
            'k' => ['required', 'numeric', 'between:0,1000'],
        ];
    }

    public function messages(): array
    {
        return [
            '*.required' => 'Nilai ambang wajib diisi.',
            '*.numeric' => 'Nilai ambang harus berupa angka.',
            '*.between' => 'Nilai ambang harus berada antara :min dan :max.',
        ];
    }
}
