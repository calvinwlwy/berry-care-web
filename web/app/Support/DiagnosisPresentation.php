<?php

namespace App\Support;

use Illuminate\Support\Str;

class DiagnosisPresentation
{
    public static function category(string $label, string $type, ?string $storedCategory = null): string
    {
        if ($storedCategory !== null && trim($storedCategory) !== '') {
            return $storedCategory;
        }

        $normalized = Str::lower($label);
        if (str_contains($normalized, 'angular leafspot') || str_contains($normalized, 'bercak daun bersudut')) {
            return 'Infeksi Bakteri';
        }

        foreach (['powdery mildew', 'embun tepung', 'gray mold', 'kapang kelabu', 'anthracnose', 'antraknosa', 'blossom blight', 'hawar bunga'] as $term) {
            if (str_contains($normalized, $term)) {
                return 'Infeksi Jamur';
            }
        }

        return 'Bagian tanaman: '.($type === 'leaf' ? 'Daun' : 'Buah');
    }

    public static function recommendation(string $label): ?string
    {
        $normalized = Str::lower($label);

        return match (true) {
            str_contains($normalized, 'angular leafspot'), str_contains($normalized, 'bercak daun bersudut') => 'Singkirkan daun yang sangat terdampak, bersihkan alat, dan hindari memindahkan air dari tanaman yang dicurigai sakit.',
            str_contains($normalized, 'anthracnose'), str_contains($normalized, 'antraknosa') => 'Pisahkan dan buang buah yang busuk; jaga buah agar tidak menyentuh tanah dan bersihkan alat setelah digunakan.',
            str_contains($normalized, 'blossom blight'), str_contains($normalized, 'hawar bunga') => 'Periksa bunga dan buah di sekitarnya, singkirkan bagian yang membusuk, dan minta konfirmasi agronom.',
            str_contains($normalized, 'gray mold'), str_contains($normalized, 'kapang kelabu') => 'Singkirkan buah atau bagian yang berjamur, tingkatkan sirkulasi udara, dan hindari kondisi tanaman terlalu lama basah.',
            str_contains($normalized, 'leaf spot'), str_contains($normalized, 'bercak daun') => 'Singkirkan daun yang sangat terdampak, jaga sirkulasi udara, dan pantau penyebaran pada daun lain.',
            str_contains($normalized, 'powdery mildew fruit'), str_contains($normalized, 'embun tepung pada buah') => 'Pisahkan buah yang terdampak dan periksa buah di sekitarnya; konfirmasikan temuan dengan agronom sebelum tindakan lanjutan.',
            str_contains($normalized, 'powdery mildew leaf'), str_contains($normalized, 'embun tepung pada daun') => 'Periksa permukaan daun, singkirkan bagian yang sangat terdampak, dan jaga sirkulasi udara di sekitar tanaman.',
            default => null,
        };
    }
}
