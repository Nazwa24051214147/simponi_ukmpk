<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\StoreAccountRequest;
use App\Http\Requests\UpdateAccountRequest;
use App\Models\Division;
use App\Models\Member;
use App\Models\Role;
use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

class AccountController extends Controller
{
    // ----------------------------------------------------------------
    // GET /api/admin/accounts
    // Menampilkan daftar akun dengan pencarian dan pagination
    // ----------------------------------------------------------------
    public function index(Request $request)
    {
        $query = User::with([
            'member.division',
            'roles',
        ]);

        // Pencarian berdasarkan nama, email, atau NIM
        if ($request->filled('search')) {
            $search = $request->search;

            $query->where(function ($q) use ($search) {
                $q->where('name', 'ilike', "%{$search}%")
                    ->orWhere('email', 'ilike', "%{$search}%")
                    ->orWhereHas('member', function ($memberQuery) use ($search) {
                        $memberQuery->where('nim', 'ilike', "%{$search}%");
                    });
            });
        }

        $perPage = $request->integer('per_page', 10);
        if ($perPage <= 0 || $perPage > 200) {
            $perPage = 10;
        }

        $accounts = $query
            ->orderBy('name')
            ->paginate($perPage);

        return response()->json([
            'success' => true,
            'message' => 'Daftar akun berhasil diambil.',
            'data'    => $accounts,
        ]);
    }

    // ----------------------------------------------------------------
    // GET /api/admin/accounts/{account}
    // Menampilkan detail satu akun
    // ----------------------------------------------------------------
    public function show(User $account)
    {
        $account->load(['member.division', 'roles']);

        return response()->json([
            'success' => true,
            'message' => 'Detail akun berhasil diambil.',
            'data'    => $account,
        ]);
    }

    // ----------------------------------------------------------------
    // POST /api/admin/accounts
    // Membuat akun baru beserta data anggota dan role
    // ----------------------------------------------------------------
    public function store(StoreAccountRequest $request)
    {
        // Generate password sementara sebelum transaksi
        $temporaryPassword = Str::random(10);

        $user = DB::transaction(function () use ($request, $temporaryPassword) {

            // 1. Ambil role di dalam transaksi agar konsisten
            $role = Role::where('name', $request->role)->first();

            if (!$role) {
                throw new \RuntimeException('Role tidak ditemukan.');
            }

            // 2. Buat akun user
            $user = User::create([
                'name'                 => $request->name,
                'email'                => $request->email,
                'password'             => $temporaryPassword, // di-hash otomatis oleh cast 'hashed'
                'is_active'            => true,
                'must_change_password' => true,
            ]);

            // 3. Buat profil anggota
            Member::create([
                'user_id'     => $user->id,
                'nim'         => $request->nim,
                'phone'       => $request->phone,
                'division_id' => $request->division_id,
                'position'    => $request->position,
                'generation'  => $request->generation,
                'status'      => $request->status ?? 'Active',
            ]);

            // 4. Pasang role (sync memastikan hanya satu role)
            $user->roles()->sync([$role->id]);

            return $user;
        });

        // Load relasi untuk response
        $user->load(['member.division', 'roles']);

        return response()->json([
            'success'  => true,
            'message'  => 'Akun berhasil dibuat.',
            'data'     => [
                'account'            => $user,
                'temporary_password' => $temporaryPassword,
            ],
        ], 201);
    }

    // ----------------------------------------------------------------
    // PUT /api/admin/accounts/{account}
    // Memperbarui data akun dan anggota
    // ----------------------------------------------------------------
    public function update(UpdateAccountRequest $request, User $account)
    {
        // Flag untuk membedakan error "role tidak ditemukan" dari error DB lainnya
        $roleNotFound = false;

        try {
            DB::transaction(function () use ($request, $account, &$roleNotFound) {

                // 1. Perbarui data user jika ada field yang dikirim
                $userFields = $request->only(['name', 'email']);
                if ($request->filled('status')) {
                    $userFields['is_active'] = $request->status === 'Active';
                } elseif ($request->has('is_active')) {
                    $userFields['is_active'] = filter_var($request->is_active, FILTER_VALIDATE_BOOLEAN);
                }
                if (!empty($userFields)) {
                    $account->update($userFields);
                }

                // 2. Perbarui data member jika ada field yang dikirim
                $memberFields = $request->only([
                    'nim', 'phone', 'division_id', 'position', 'generation', 'status',
                ]);
                if (!isset($memberFields['status']) && array_key_exists('is_active', $userFields)) {
                    $memberFields['status'] = $userFields['is_active'] ? 'Active' : 'Inactive';
                }
                if (!empty($memberFields) && $account->member) {
                    $account->member->update($memberFields);
                }

                // 3. Perbarui role jika dikirim (sync = satu role saja)
                if ($request->filled('role')) {
                    $role = Role::where('name', $request->role)->first();

                    if (!$role) {
                        // Tandai sebagai error aplikasi (bukan error DB)
                        // lalu lempar agar transaksi rollback
                        $roleNotFound = true;
                        throw new \Exception('Role tidak ditemukan.');
                    }

                    $account->roles()->sync([$role->id]);
                }
            });
        } catch (\Exception $e) {
            if ($roleNotFound) {
                // Error terkontrol: kembalikan 422 bukan 500
                return response()->json([
                    'success' => false,
                    'message' => 'Role tidak ditemukan.',
                ], 422);
            }

            // Error tidak terduga (mis. query DB gagal): lempar kembali
            throw $e;
        }

        $account->load(['member.division', 'roles']);

        return response()->json([
            'success' => true,
            'message' => 'Akun berhasil diperbarui.',
            'data'    => $account,
        ]);
    }

    // ----------------------------------------------------------------
    // PATCH /api/admin/accounts/{account}/toggle-status
    // Mengaktifkan atau menonaktifkan akun
    // ----------------------------------------------------------------
    public function toggleStatus(Request $request, User $account)
    {
        // Mencegah Admin menonaktifkan akunnya sendiri
        if ($request->user()->id === $account->id) {
            return response()->json([
                'success' => false,
                'message' => 'Anda tidak dapat menonaktifkan akun Anda sendiri.',
            ], 422);
        }

        // Tentukan status baru secara eksplisit sebelum update
        // agar niat kode jelas dan tidak bergantung pada urutan operasi Eloquent
        $newStatus = !$account->is_active;

        DB::transaction(function () use ($account, $newStatus) {
            $account->update(['is_active' => $newStatus]);

            if ($account->member) {
                $account->member->update([
                    'status' => $newStatus ? 'Active' : 'Inactive',
                ]);
            }
        });

        $statusLabel = $newStatus ? 'diaktifkan' : 'dinonaktifkan';

        return response()->json([
            'success' => true,
            'message' => "Akun berhasil {$statusLabel}.",
            'data'    => [
                'id'        => $account->id,
                'name'      => $account->name,
                'is_active' => $account->is_active,
            ],
        ]);
    }

    // ----------------------------------------------------------------
    // GET /api/admin/accounts/import-template
    // Mengunduh file template CSV import anggota UKMPK
    // ----------------------------------------------------------------
    public function downloadCsvTemplate()
    {
        $headers = [
            'name',
            'email',
            'nim',
            'role',
            'division',
            'position',
            'generation',
            'phone',
            'status',
            'is_active',
            'password',
        ];

        $sampleRows = [
            [
                'Contoh Admin',
                'admin.baru@mhs.unesa.ac.id',
                '24051214001',
                'admin',
                'BPH',
                'Wakil Ketua Umum',
                '2024',
                '081234567890',
                'Active',
                '1',
                '',
            ],
            [
                'Contoh Pengurus',
                'pengurus.baru@mhs.unesa.ac.id',
                '24051214002',
                'pengurus',
                'Pendidikan',
                'Kepala Divisi',
                '2024',
                '081234567891',
                'Active',
                '1',
                '',
            ],
            [
                'Contoh Anggota',
                'anggota.baru@mhs.unesa.ac.id',
                '25051214003',
                'anggota',
                'Kesehatan',
                'Staf Divisi',
                '2025',
                '081234567892',
                'Active',
                '1',
                '',
            ],
        ];

        $handle = fopen('php://temp', 'r+');
        // Tambahkan UTF-8 BOM agar kolom terbaca rapi saat dibuka di Microsoft Excel
        fwrite($handle, "\xEF\xBB\xBF");
        fputcsv($handle, $headers);
        foreach ($sampleRows as $row) {
            fputcsv($handle, $row);
        }
        rewind($handle);
        $csvContent = stream_get_contents($handle);
        fclose($handle);

        return response($csvContent, 200, [
            'Content-Type'        => 'text/csv; charset=UTF-8',
            'Content-Disposition' => 'attachment; filename="template_import_anggota_ukmpk.csv"',
        ]);
    }

    // ----------------------------------------------------------------
    // POST /api/admin/accounts/import-csv
    // Import massal akun anggota UKMPK dari file CSV
    // ----------------------------------------------------------------
    public function importCsv(Request $request)
    {
        $request->validate([
            'file' => ['required', 'file', 'mimes:csv,txt', 'max:5120'],
        ], [
            'file.required' => 'Berkas CSV wajib dipilih.',
            'file.file'     => 'Berkas unggahan tidak valid.',
            'file.mimes'    => 'Format berkas harus berupa CSV (.csv atau .txt).',
            'file.max'      => 'Ukuran berkas CSV maksimal 5 MB.',
        ]);

        $file = $request->file('file');
        $rawContent = file_get_contents($file->getRealPath());

        if ($rawContent === false || trim($rawContent) === '') {
            return response()->json([
                'success' => false,
                'message' => 'Berkas CSV kosong atau tidak dapat dibaca.',
            ], 422);
        }

        // Hapus UTF-8 BOM jika ada (umum pada ekspor Excel)
        $rawContent = preg_replace('/^\xEF\xBB\xBF/', '', $rawContent) ?? $rawContent;
        $lines = preg_split('/\r\n|\r|\n/', $rawContent);
        if (!$lines || count($lines) < 2) {
            return response()->json([
                'success' => false,
                'message' => 'Berkas CSV harus memiliki baris header dan minimal satu baris data.',
            ], 422);
        }

        // Deteksi delimiter koma (,) atau titik koma (;)
        $firstLine = $lines[0];
        $delimiter = substr_count($firstLine, ';') > substr_count($firstLine, ',') ? ';' : ',';

        $handle = fopen('php://temp', 'r+');
        fwrite($handle, $rawContent);
        rewind($handle);

        $rawHeaders = fgetcsv($handle, 0, $delimiter);
        if (!$rawHeaders || empty($rawHeaders)) {
            fclose($handle);
            return response()->json([
                'success' => false,
                'message' => 'Header CSV tidak ditemukan.',
            ], 422);
        }

        $headers = array_map(
            fn($h) => strtolower(trim((string) $h)),
            $rawHeaders
        );

        $requiredCols = ['name', 'email', 'nim', 'role', 'position', 'generation'];
        $missingCols = array_values(array_diff($requiredCols, $headers));

        $hasDivisionCol = in_array('division', $headers, true)
            || in_array('division_id', $headers, true)
            || in_array('divisi', $headers, true);
        if (!$hasDivisionCol) {
            $missingCols[] = 'division (atau division_id)';
        }

        if (!empty($missingCols)) {
            fclose($handle);
            return response()->json([
                'success' => false,
                'message' => 'Kolom wajib CSV belum lengkap: ' . implode(', ', $missingCols) . '.',
            ], 422);
        }

        $rolesByName = Role::all()->keyBy(fn($r) => strtolower(trim($r->name)));
        $divisions = Division::all();
        $divisionsById = $divisions->keyBy('id');
        $divisionsByName = $divisions->keyBy(fn($d) => strtolower(trim($d->name)));

        $existingEmails = User::pluck('email')
            ->mapWithKeys(fn($e) => [strtolower(trim((string) $e)) => true])
            ->all();
        $existingNims = Member::pluck('nim')
            ->mapWithKeys(fn($n) => [strtolower(trim((string) $n)) => true])
            ->all();

        $imported = [];
        $errors = [];
        $rowNumber = 1; // baris 1 = header
        $dataRowCount = 0;

        while (($row = fgetcsv($handle, 0, $delimiter)) !== false) {
            $rowNumber++;

            // Lewati baris kosong sepenuhnya
            $nonEmpty = array_filter($row, fn($v) => trim((string) $v) !== '');
            if (empty($nonEmpty)) {
                continue;
            }

            $dataRowCount++;
            $assoc = [];
            foreach ($headers as $idx => $colName) {
                if ($colName === '') {
                    continue;
                }
                $assoc[$colName] = isset($row[$idx]) ? trim((string) $row[$idx]) : '';
            }

            $name = $assoc['name'] ?? '';
            $email = $assoc['email'] ?? '';
            $nim = $assoc['nim'] ?? '';
            $roleName = strtolower($assoc['role'] ?? '');
            $position = $assoc['position'] ?? '';
            $generation = $assoc['generation'] ?? '';
            $phone = ($assoc['phone'] ?? '') !== '' ? $assoc['phone'] : null;
            $rawDivision = $assoc['division'] ?? ($assoc['division_id'] ?? ($assoc['divisi'] ?? ''));
            $rawStatus = $assoc['status'] ?? '';
            $rawIsActive = $assoc['is_active'] ?? '';
            $rawPassword = $assoc['password'] ?? '';

            $rowErrors = [];

            if ($name === '' || mb_strlen($name) > 255) {
                $rowErrors[] = 'Nama wajib diisi (maks 255 karakter).';
            }
            if ($email === '' || !filter_var($email, FILTER_VALIDATE_EMAIL) || mb_strlen($email) > 255) {
                $rowErrors[] = 'Format email tidak valid.';
            } elseif (isset($existingEmails[strtolower($email)])) {
                $rowErrors[] = "Email '{$email}' sudah terdaftar atau duplikat di CSV.";
            }

            if ($nim === '' || mb_strlen($nim) > 20) {
                $rowErrors[] = 'NIM wajib diisi (maks 20 karakter).';
            } elseif (isset($existingNims[strtolower($nim)])) {
                $rowErrors[] = "NIM '{$nim}' sudah terdaftar atau duplikat di CSV.";
            }

            if (!in_array($roleName, ['admin', 'pengurus', 'anggota'], true) || !isset($rolesByName[$roleName])) {
                $rowErrors[] = "Role '{$roleName}' tidak valid (harus admin, pengurus, atau anggota).";
            }

            $division = null;
            if ($rawDivision === '') {
                $rowErrors[] = 'Divisi wajib diisi.';
            } elseif (ctype_digit($rawDivision) && isset($divisionsById[(int) $rawDivision])) {
                $division = $divisionsById[(int) $rawDivision];
            } elseif (isset($divisionsByName[strtolower($rawDivision)])) {
                $division = $divisionsByName[strtolower($rawDivision)];
            } else {
                $rowErrors[] = "Divisi '{$rawDivision}' tidak ditemukan di database.";
            }

            if ($position === '' || mb_strlen($position) > 50) {
                $rowErrors[] = 'Jabatan wajib diisi (maks 50 karakter).';
            }
            if ($generation === '' || mb_strlen($generation) > 20) {
                $rowErrors[] = 'Angkatan wajib diisi (maks 20 karakter).';
            }
            if ($phone !== null && mb_strlen($phone) > 20) {
                $rowErrors[] = 'Nomor telepon maksimal 20 karakter.';
            }

            $status = 'Active';
            if ($rawStatus !== '') {
                $normStatus = strtolower($rawStatus);
                if ($normStatus === 'active' || $normStatus === 'aktif') {
                    $status = 'Active';
                } elseif ($normStatus === 'inactive' || $normStatus === 'nonaktif') {
                    $status = 'Inactive';
                } else {
                    $rowErrors[] = "Status '{$rawStatus}' tidak valid (gunakan Active/Inactive).";
                }
            }

            $isActive = $status === 'Active';
            if ($rawIsActive !== '') {
                $normActive = strtolower($rawIsActive);
                if (in_array($normActive, ['1', 'true', 'yes', 'ya', 'aktif', 'active'], true)) {
                    $isActive = true;
                    if ($rawStatus === '') {
                        $status = 'Active';
                    }
                } elseif (in_array($normActive, ['0', 'false', 'no', 'tidak', 'nonaktif', 'inactive'], true)) {
                    $isActive = false;
                    if ($rawStatus === '') {
                        $status = 'Inactive';
                    }
                } else {
                    $rowErrors[] = "Nilai is_active '{$rawIsActive}' tidak valid.";
                }
            }

            if ($rawPassword !== '' && mb_strlen($rawPassword) < 8) {
                $rowErrors[] = 'Password opsional minimal 8 karakter jika diisi.';
            }

            if (!empty($rowErrors)) {
                $errors[] = [
                    'row'     => $rowNumber,
                    'name'    => $name,
                    'email'   => $email,
                    'nim'     => $nim,
                    'message' => implode(' ', $rowErrors),
                ];
                continue;
            }

            $passwordToUse = $rawPassword !== '' ? $rawPassword : Str::random(10);
            $role = $rolesByName[$roleName];

            try {
                DB::transaction(function () use (
                    $name,
                    $email,
                    $passwordToUse,
                    $isActive,
                    $nim,
                    $phone,
                    $division,
                    $position,
                    $generation,
                    $status,
                    $role
                ) {
                    $user = User::create([
                        'name'                 => $name,
                        'email'                => $email,
                        'password'             => $passwordToUse, // di-hash otomatis oleh cast 'hashed'
                        'is_active'            => $isActive,
                        'must_change_password' => true,
                    ]);

                    Member::create([
                        'user_id'     => $user->id,
                        'nim'         => $nim,
                        'phone'       => $phone,
                        'division_id' => $division->id,
                        'position'    => $position,
                        'generation'  => $generation,
                        'status'      => $status,
                    ]);

                    $user->roles()->sync([$role->id]);
                });

                // Tandai email & NIM sebagai sudah dipakai agar baris berikutnya tidak duplikat
                $existingEmails[strtolower($email)] = true;
                $existingNims[strtolower($nim)] = true;

                $imported[] = [
                    'row'                => $rowNumber,
                    'name'               => $name,
                    'email'              => $email,
                    'nim'                => $nim,
                    'role'               => $role->name,
                    'division'           => $division->name,
                    'temporary_password' => $passwordToUse,
                ];
            } catch (\Throwable $e) {
                $errors[] = [
                    'row'     => $rowNumber,
                    'name'    => $name,
                    'email'   => $email,
                    'nim'     => $nim,
                    'message' => 'Gagal menyimpan baris ke database: ' . $e->getMessage(),
                ];
            }
        }

        fclose($handle);

        if ($dataRowCount === 0) {
            return response()->json([
                'success' => false,
                'message' => 'Berkas CSV tidak berisi baris data.',
            ], 422);
        }

        $importedCount = count($imported);
        $skippedCount = count($errors);

        return response()->json([
            'success' => true,
            'message' => "Import selesai: {$importedCount} akun berhasil diimpor, {$skippedCount} baris dilewati.",
            'data'    => [
                'imported_count' => $importedCount,
                'skipped_count'  => $skippedCount,
                'imported'       => $imported,
                'errors'         => $errors,
            ],
        ], 200);
    }
}
