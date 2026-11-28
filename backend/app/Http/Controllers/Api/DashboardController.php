<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Division;
use App\Models\Program;
use App\Models\User;
use Illuminate\Http\Request;

class DashboardController extends Controller
{
    /**
     * Mengambil ringkasan organisasi aktual untuk Dashboard Admin.
     * Menghitung total data langsung dari database tanpa terpengaruh pagination.
     */
    public function index(Request $request)
    {
        $totalAccounts = User::count();
        $activeAccounts = User::where('is_active', true)->count();
        $inactiveAccounts = User::where('is_active', false)->count();
        $totalDivisions = Division::count();
        $totalPrograms = Program::count();

        // 5 akun anggota terbaru beserta relasi role dan divisinya
        $recentAccounts = User::with(['roles', 'member.division'])
            ->orderBy('id', 'desc')
            ->limit(5)
            ->get();

        return response()->json([
            'success' => true,
            'message' => 'Ringkasan organisasi dashboard admin berhasil diambil.',
            'data'    => [
                'total_accounts'    => $totalAccounts,
                'active_accounts'   => $activeAccounts,
                'inactive_accounts' => $inactiveAccounts,
                'total_divisions'   => $totalDivisions,
                'total_programs'    => $totalPrograms,
                'recent_accounts'   => $recentAccounts,
            ],
        ]);
    }
}
