<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Services\DashboardSummaryService;
use Illuminate\Http\JsonResponse;

class DashboardSummaryController extends Controller
{
    public function __invoke(DashboardSummaryService $summary): JsonResponse
    {
        return response()->json(['data' => $summary->summary()['api']]);
    }
}
