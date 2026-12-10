<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class RipenessScanResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'polybag_id' => $this->polybag_id,
            'polybag_code' => $this->whenLoaded('polybag', fn () => $this->polybag?->code),
            'user_id' => $this->user_id,
            'counts' => $this->counts,
            'detections' => $this->detections,
            'model_name' => $this->model_name,
            'is_ai_assisted' => $this->model_name !== null || $this->detections !== null,
            'image_path' => $this->image_path,
            'image_url' => $this->image_path ? asset('storage/'.$this->image_path) : null,
            'scanned_at' => $this->scanned_at?->toISOString(),
            'created_at' => $this->created_at?->toISOString(),
        ];
    }
}
