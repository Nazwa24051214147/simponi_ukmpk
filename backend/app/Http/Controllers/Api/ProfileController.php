<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Storage;

class ProfileController extends Controller
{
    /**
     * Ambil file foto profil pengguna yang login atau pengguna tertentu via user_id.
     */
    public function showPhoto(Request $request)
    {
        $targetUser = $request->filled('user_id')
            ? User::find($request->integer('user_id'))
            : $request->user();

        $path = $targetUser?->profile_photo;

        if (!$path || !Storage::disk('public')->exists($path)) {
            return response()->json([
                'success' => false,
                'message' => 'Foto profil belum tersedia.',
            ], 404);
        }

        return response()->file(Storage::disk('public')->path($path));
    }

    /**
     * Upload atau perbarui foto profil pengguna yang sedang login.
     */
    public function uploadPhoto(Request $request): JsonResponse
    {
        $request->validate([
            'photo' => ['required', 'image', 'mimes:jpg,jpeg,png,webp', 'max:2048'],
        ], [
            'photo.required' => 'Foto profil wajib dipilih.',
            'photo.image'    => 'File yang diunggah harus berupa gambar.',
            'photo.mimes'    => 'Format gambar harus JPG, JPEG, PNG, atau WEBP.',
            'photo.max'      => 'Ukuran foto profil maksimal 2 MB.',
        ]);

        $user = $request->user();
        $oldPhoto = $user->profile_photo;

        $path = $request->file('photo')->store('profile-photos', 'public');

        $user->update([
            'profile_photo' => $path,
        ]);

        if ($oldPhoto && $oldPhoto !== $path && Storage::disk('public')->exists($oldPhoto)) {
            Storage::disk('public')->delete($oldPhoto);
        }

        return response()->json([
            'success' => true,
            'message' => 'Foto profil berhasil diperbarui.',
            'data'    => [
                'profile_photo'     => $path,
                'profile_photo_url' => asset('storage/' . $path),
                'user'              => $user->fresh(['member.division', 'roles']),
            ],
        ], 200);
    }

    /**
     * Hapus foto profil pengguna yang sedang login.
     */
    public function deletePhoto(Request $request): JsonResponse
    {
        $user = $request->user();
        $oldPhoto = $user->profile_photo;

        if ($oldPhoto && Storage::disk('public')->exists($oldPhoto)) {
            Storage::disk('public')->delete($oldPhoto);
        }

        $user->update([
            'profile_photo' => null,
        ]);

        return response()->json([
            'success' => true,
            'message' => 'Foto profil berhasil dihapus.',
            'data'    => [
                'profile_photo'     => null,
                'profile_photo_url' => null,
                'user'              => $user->fresh(['member.division', 'roles']),
            ],
        ], 200);
    }
}
