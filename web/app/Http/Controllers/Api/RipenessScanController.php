<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\StoreRipenessScanRequest;
use App\Http\Resources\RipenessScanResource;
use App\Models\RipenessScan;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Support\Arr;

class RipenessScanController extends Controller
{
    public function index(Request $request): AnonymousResourceCollection
    {
        $filters = $request->validate([
            'polybag_id' => ['nullable', 'integer', 'exists:polybags,id'],
            'per_page' => ['nullable', 'integer', 'min:1', 'max:100'],
        ]);
        $query = RipenessScan::query()
            ->with('polybag:id,code')
            ->latest('scanned_at');
        if (isset($filters['polybag_id'])) {
            $query->where('polybag_id', $filters['polybag_id']);
        }

        return RipenessScanResource::collection(
            $query->paginate($filters['per_page'] ?? 15),
        );
    }

    public function store(StoreRipenessScanRequest $request): JsonResponse
    {
        $data = Arr::except($request->validated(), ['image']);
        $data['user_id'] = $request->user()->id;
        $data['image_path'] = $request->file('image')->store('ripeness-scans', 'public');
        $scan = RipenessScan::query()->create($data)->load('polybag:id,code');

        return (new RipenessScanResource($scan))
            ->additional(['message' => 'Pemindaian kematangan berhasil disimpan.'])
            ->response()
            ->setStatusCode(201);
    }
}
