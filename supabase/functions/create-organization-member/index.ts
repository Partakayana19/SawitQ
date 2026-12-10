import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, apikey, content-type, x-client-info',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

const jsonResponse = (status: number, body: Record<string, unknown>) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  });

const errorMessage = (error: unknown): string => {
  if (error instanceof Error) return error.message;
  if (typeof error === 'object' && error !== null && 'message' in error) {
    return String(error.message);
  }
  return 'Kesalahan tidak diketahui dari Supabase.';
};

Deno.serve(async (request: Request) => {
  if (request.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }
  if (request.method !== 'POST') {
    return jsonResponse(405, { error: 'Metode tidak diizinkan.' });
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL');
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY');
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  const authorization = request.headers.get('Authorization');
  if (!supabaseUrl || !anonKey || !serviceRoleKey || !authorization) {
    return jsonResponse(500, { error: 'Konfigurasi layanan akun belum lengkap.' });
  }

  const token = authorization.replace(/^Bearer\s+/i, '');
  const callerClient = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: authorization } },
    auth: { autoRefreshToken: false, persistSession: false },
  });
  const adminClient = createClient(supabaseUrl, serviceRoleKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });

  const { data: callerData, error: callerError } = await callerClient.auth.getUser(token);
  if (callerError || !callerData.user) {
    return jsonResponse(401, { error: 'Sesi pengurus tidak valid. Silakan masuk kembali.' });
  }

  // Read the caller's own profile using their JWT and the profile RLS policy;
  // this avoids relying on the service-role key for manager authorization.
  const { data: manager, error: managerError } = await callerClient
    .from('profiles')
    .select('id, role, organization_name')
    .eq('id', callerData.user.id)
    .maybeSingle();
  if (managerError) {
    console.error('Manager profile lookup failed:', managerError.message);
    return jsonResponse(500, {
      error: 'Profil pengurus gagal dibaca. Periksa konfigurasi Supabase Edge Function.',
    });
  }
  if (!manager) {
    return jsonResponse(403, {
      error: 'Profil akun login ini tidak ditemukan di tabel profiles.',
    });
  }
  if (!['kelompok', 'kud'].includes(manager.role)) {
    return jsonResponse(403, {
      error: `Role akun ini adalah "${manager.role}". Gunakan akun dengan role kelompok atau kud.`,
    });
  }

  let payload: Record<string, unknown>;
  try {
    payload = await request.json();
  } catch {
    return jsonResponse(400, { error: 'Data anggota tidak valid.' });
  }

  const fullName = typeof payload.full_name === 'string' ? payload.full_name.trim() : '';
  const farmNumber = typeof payload.farm_number === 'string' ? payload.farm_number.trim() : '';
  const email = typeof payload.email === 'string' ? payload.email.trim().toLowerCase() : '';
  const password = typeof payload.password === 'string' ? payload.password : '';

  if (!fullName || fullName.length > 120 || !farmNumber || farmNumber.length > 64) {
    return jsonResponse(400, { error: 'Nama dan nomor kebun wajib diisi dengan benar.' });
  }
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) || email.length > 254) {
    return jsonResponse(400, { error: 'Alamat email tidak valid.' });
  }
  if (password.length < 8 || password.length > 72) {
    return jsonResponse(400, { error: 'Password awal harus terdiri dari 8 sampai 72 karakter.' });
  }

  let memberId: string | null = null;
  let authUserId: string | null = null;
  let failureStage = 'menyimpan data anggota';
  try {
    const { data: member, error: memberError } = await adminClient
      .from('organization_members')
      .insert({
        organization_id: manager.id,
        member_name: fullName,
        farm_number: farmNumber,
        email,
      })
      .select('id')
      .single();
    if (memberError) {
      if (memberError.code === '23505') {
        return jsonResponse(409, { error: 'Email ini sudah digunakan anggota lain.' });
      }
      throw memberError;
    }
    memberId = member.id as string;

    // Supabase Auth is the only password store. The trigger creates a normal
    // profile role, then this trusted function promotes it to anggota below.
    failureStage = 'membuat akun login Supabase';
    const { data: created, error: createError } = await adminClient.auth.admin.createUser({
      email,
      password,
      email_confirm: true,
      user_metadata: {
        full_name: fullName,
        organization_name: manager.organization_name ?? '',
        role: 'petani_mandiri',
      },
    });
    if (createError || !created.user) {
      throw createError ?? new Error('Akun anggota tidak dapat dibuat.');
    }
    authUserId = created.user.id;

    failureStage = 'mengubah role profil anggota';
    const { error: profileError } = await adminClient
      .from('profiles')
      .update({ role: 'anggota' })
      .eq('id', authUserId);
    if (profileError) throw profileError;

    failureStage = 'menghubungkan akun ke data anggota';
    const { error: linkError } = await adminClient
      .from('organization_members')
      .update({ user_id: authUserId })
      .eq('id', memberId)
      .eq('organization_id', manager.id);
    if (linkError) throw linkError;

    return jsonResponse(201, {
      member_id: memberId,
      email,
      message: 'Akun anggota berhasil dibuat. Password tidak disimpan di data kelompok.',
    });
  } catch (error) {
    if (authUserId) {
      await adminClient.auth.admin.deleteUser(authUserId);
    }
    if (memberId) {
      await adminClient
        .from('organization_members')
        .delete()
        .eq('id', memberId)
        .eq('organization_id', manager.id);
    }
    // Never log request bodies or passwords.
    const message = errorMessage(error);
    console.error(`Create organization member account failed at ${failureStage}:`, message);
    return jsonResponse(400, {
      error: `Gagal ${failureStage}: ${message}`,
    });
  }
});
