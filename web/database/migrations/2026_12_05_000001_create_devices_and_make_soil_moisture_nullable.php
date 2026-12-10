<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('devices', function (Blueprint $table) {
            $table->id();
            $table->string('name', 100);
            $table->foreignId('polybag_id')->nullable()->constrained()->nullOnDelete();
            $table->string('key_prefix', 8);
            $table->string('api_key_hash', 64)->unique();
            $table->boolean('is_active')->default(true);
            $table->timestamp('last_used_at')->nullable();
            $table->string('last_ip', 45)->nullable();
            $table->timestamps();
            $table->index(['is_active', 'last_used_at']);
        });

        Schema::table('sensor_readings', function (Blueprint $table) {
            $table->decimal('soil_moisture', 5, 2)->nullable()->change();
        });
    }

    public function down(): void
    {
        if (DB::table('sensor_readings')->whereNull('soil_moisture')->exists()) {
            throw new RuntimeException('Cannot make soil_moisture required while null readings exist.');
        }

        Schema::table('sensor_readings', function (Blueprint $table) {
            $table->decimal('soil_moisture', 5, 2)->nullable(false)->change();
        });

        Schema::dropIfExists('devices');
    }
};
