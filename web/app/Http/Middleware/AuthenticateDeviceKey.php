<?php

namespace App\Http\Middleware;

use App\Models\Device;
use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Log;
use Symfony\Component\HttpFoundation\Response;

class AuthenticateDeviceKey
{
    public function handle(Request $request, Closure $next): Response
    {
        $providedKey = $request->header('X-Device-Key');
        $keyHash = is_string($providedKey) && $providedKey !== ''
            ? hash('sha256', $providedKey)
            : '';
        $device = $keyHash === ''
            ? null
            : Device::query()->where('api_key_hash', $keyHash)->first();

        if (
            $device === null
            || ! $device->is_active
            || ! hash_equals($device->api_key_hash, $keyHash)
        ) {
            Log::warning('Invalid device authentication attempt.', [
                'ip' => $request->ip(),
                'path' => $request->path(),
            ]);

            return response()->json(['message' => 'Kunci perangkat tidak valid.'], 401);
        }

        $request->attributes->set('device', $device);
        if ($device->last_used_at === null || $device->last_used_at->lte(now()->subMinute())) {
            $device->forceFill([
                'last_used_at' => now(),
                'last_ip' => $request->ip(),
            ])->save();
        }

        return $next($request);
    }
}
