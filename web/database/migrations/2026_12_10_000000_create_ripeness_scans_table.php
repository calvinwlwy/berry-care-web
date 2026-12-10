<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('ripeness_scans', function (Blueprint $table) {
            $table->id();
            $table->foreignId('polybag_id')->constrained()->restrictOnDelete();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->json('counts');
            $table->json('detections')->nullable();
            $table->string('model_name', 100)->nullable();
            $table->string('image_path')->nullable();
            $table->timestamp('scanned_at')->index();
            $table->timestamps();
            $table->index(['polybag_id', 'scanned_at']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('ripeness_scans');
    }
};
