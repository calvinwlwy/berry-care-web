<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Facades\DB;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('diagnoses', function (Blueprint $table): void {
            $table->decimal('confidence', 5, 2)->nullable()->change();
        });
    }

    public function down(): void
    {
        DB::table('diagnoses')->whereNull('confidence')->update(['confidence' => 0]);

        Schema::table('diagnoses', function (Blueprint $table): void {
            $table->decimal('confidence', 5, 2)->nullable(false)->change();
        });
    }
};
