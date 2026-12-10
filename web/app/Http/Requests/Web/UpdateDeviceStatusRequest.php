<?php

namespace App\Http\Requests\Web;

use Illuminate\Foundation\Http\FormRequest;

class UpdateDeviceStatusRequest extends FormRequest
{
    public function authorize(): bool
    {
        return $this->user()?->can('update', $this->route('device')) ?? false;
    }

    public function rules(): array
    {
        return ['is_active' => ['required', 'boolean']];
    }

    public function messages(): array
    {
        return [
            'is_active.required' => 'Status perangkat wajib dipilih.',
            'is_active.boolean' => 'Status perangkat tidak valid.',
        ];
    }
}
