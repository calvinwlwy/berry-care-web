<?php

namespace App\Models;

use Database\Factories\RipenessScanFactory;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class RipenessScan extends Model
{
    /** @use HasFactory<RipenessScanFactory> */
    use HasFactory;

    protected $fillable = [
        'polybag_id', 'user_id', 'counts', 'detections', 'model_name', 'image_path', 'scanned_at',
    ];

    protected function casts(): array
    {
        return [
            'counts' => 'array',
            'detections' => 'array',
            'scanned_at' => 'datetime',
        ];
    }

    public function polybag(): BelongsTo
    {
        return $this->belongsTo(Polybag::class);
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
