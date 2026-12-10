<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('diagnoses', function (Blueprint $table): void {
            $table->json('detections')->nullable();
            $table->string('model_name', 100)->nullable();
        });
    }

    public function down(): void
    {
        Schema::table('diagnoses', function (Blueprint $table): void {
            $table->dropColumn(['detections', 'model_name']);
        });
    }
};
