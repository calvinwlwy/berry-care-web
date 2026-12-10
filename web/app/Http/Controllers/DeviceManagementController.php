<?php

namespace App\Http\Controllers;

use App\Http\Requests\Web\StoreDeviceRequest;
use App\Http\Requests\Web\UpdateDeviceRequest;
use App\Http\Requests\Web\UpdateDeviceStatusRequest;
use App\Models\Device;
use Illuminate\Http\RedirectResponse;
use Illuminate\Support\Str;

class DeviceManagementController extends Controller
{
    public function store(StoreDeviceRequest $request): RedirectResponse
    {
        $plainTextKey = $this->newKey();
        $device = Device::query()->create([
            ...$request->validated(),
            'key_prefix' => substr($plainTextKey, 0, 8),
            'api_key_hash' => hash('sha256', $plainTextKey),
            'is_active' => true,
        ]);

        return redirect()->route('polybags.index')
            ->with('status', "Perangkat {$device->name} berhasil ditambahkan.")
            ->with('newDeviceKey', $plainTextKey);
    }

    public function update(UpdateDeviceRequest $request, Device $device): RedirectResponse
    {
        $device->update($request->validated());

        return redirect()->route('polybags.index')->with('status', 'Data perangkat berhasil diperbarui.');
    }

    public function rotateKey(Device $device): RedirectResponse
    {
        $this->authorize('rotateKey', $device);
        $plainTextKey = $this->newKey();
        $device->update([
            'key_prefix' => substr($plainTextKey, 0, 8),
            'api_key_hash' => hash('sha256', $plainTextKey),
        ]);

        return redirect()->route('polybags.index')
            ->with('status', "Kunci perangkat {$device->name} berhasil dibuat ulang.")
            ->with('newDeviceKey', $plainTextKey);
    }

    public function updateStatus(UpdateDeviceStatusRequest $request, Device $device): RedirectResponse
    {
        $device->update($request->validated());

        return redirect()->route('polybags.index')->with('status', 'Status perangkat berhasil diperbarui.');
    }

    public function destroy(Device $device): RedirectResponse
    {
        $this->authorize('delete', $device);
        $device->delete();

        return redirect()->route('polybags.index')->with('status', 'Perangkat berhasil dihapus.');
    }

    private function newKey(): string
    {
        return 'bc_'.Str::random(48);
    }
}
