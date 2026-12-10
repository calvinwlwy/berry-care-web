<?php

use App\Http\Controllers\Auth\AuthenticatedSessionController;
use App\Http\Controllers\Auth\GoogleAuthController;
use App\Http\Controllers\Auth\PasswordHelpController;
use App\Http\Controllers\DashboardController;
use App\Http\Controllers\DeviceManagementController;
use App\Http\Controllers\ManagementController;
use App\Http\Middleware\PreventAuthenticatedPageCaching;
use Illuminate\Support\Facades\Route;

Route::middleware('guest')->group(function () {
    Route::get('/login', [AuthenticatedSessionController::class, 'create'])->name('login');
    Route::post('/login', [AuthenticatedSessionController::class, 'store'])
        ->middleware('throttle:web-login-ip')
        ->name('login.store');
    Route::get('/auth/google', [GoogleAuthController::class, 'redirect'])
        ->middleware('throttle:10,1')
        ->name('auth.google');
    Route::get('/auth/google/callback', [GoogleAuthController::class, 'callback'])
        ->middleware('throttle:10,1')
        ->name('auth.google.callback');
    Route::get('/forgot-password', PasswordHelpController::class)->name('password.help');
});

Route::middleware(['auth', PreventAuthenticatedPageCaching::class])->group(function () {
    Route::get('/', DashboardController::class)->name('dashboard');
    Route::get('/polybags', [ManagementController::class, 'polybags'])->name('polybags.index');
    Route::get('/alerts', fn () => redirect()->route('polybags.index', [], 301))->name('alerts.redirect');
    Route::post('/polybags', [ManagementController::class, 'storePolybag'])->middleware('admin')->name('polybags.store');
    Route::patch('/alerts/{alert}/resolve', [ManagementController::class, 'resolveAlert'])->name('alerts.resolve');
    Route::get('/diagnosis', [ManagementController::class, 'diagnosis'])->name('diagnosis.index');
    Route::get('/thresholds', [ManagementController::class, 'thresholds'])->name('thresholds.index');
    Route::middleware('admin')->group(function () {
        Route::post('/devices', [DeviceManagementController::class, 'store'])->name('devices.store');
        Route::put('/devices/{device}', [DeviceManagementController::class, 'update'])->name('devices.update');
        Route::post('/devices/{device}/key', [DeviceManagementController::class, 'rotateKey'])->name('devices.key.rotate');
        Route::patch('/devices/{device}/status', [DeviceManagementController::class, 'updateStatus'])->name('devices.status');
        Route::delete('/devices/{device}', [DeviceManagementController::class, 'destroy'])->name('devices.destroy');
        Route::put('/thresholds', [ManagementController::class, 'saveThresholds'])->name('thresholds.update');
        Route::put('/polybags/{polybag}', [ManagementController::class, 'updatePolybag'])->name('polybags.update');
        Route::delete('/polybags/{polybag}', [ManagementController::class, 'deletePolybag'])->name('polybags.destroy');
        Route::get('/users', [ManagementController::class, 'users'])->name('users.index');
        Route::post('/users', [ManagementController::class, 'storeUser'])->name('users.store');
        Route::put('/users/{user}', [ManagementController::class, 'updateUser'])->name('users.update');
        Route::delete('/users/{user}', [ManagementController::class, 'deleteUser'])->name('users.destroy');
    });
    Route::post('/logout', [AuthenticatedSessionController::class, 'destroy'])->name('logout');
});
