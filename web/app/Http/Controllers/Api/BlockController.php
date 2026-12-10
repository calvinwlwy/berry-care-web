<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Polybag;
use Illuminate\Http\JsonResponse;

class BlockController extends Controller
{
    public function index(): JsonResponse
    {
        return response()->json([
            'data' => Polybag::query()
                ->select('block')
                ->selectRaw('COUNT(*) as polybags_count')
                ->groupBy('block')
                ->orderBy('block')
                ->get()
                ->map(fn (Polybag $polybag) => [
                    'block' => $polybag->block,
                    'polybags_count' => (int) $polybag->polybags_count,
                ]),
        ]);
    }
}
